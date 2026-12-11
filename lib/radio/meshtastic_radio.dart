import 'dart:async';
import 'dart:convert';
import 'dart:math';

import '../generated/meshtastic/mesh.pb.dart' as pb;
import '../generated/meshtastic/channel.pb.dart' as pb;
import '../generated/meshtastic/config.pb.dart' as pb;
import '../generated/meshtastic/portnums.pbenum.dart' as pb;
import 'meshtastic_admin.dart';
import 'meshtastic_session.dart';
import 'meshtastic_settings.dart';
import 'meshtastic_settings_groups.dart';
import 'meshtastic_transport.dart';
import 'radio_endpoint.dart';
import 'radio_settings.dart';

/// An independently implemented Meshtastic companion using official protobufs.
class MeshtasticRadio extends RadioEndpoint {
  MeshtasticRadio({
    MeshtasticTransport Function()? transportFactory,
    this.configurationTimeout = const Duration(seconds: 60),
  }) : _transportFactory = transportFactory ?? MeshtasticBleTransport.new;

  final MeshtasticTransport Function() _transportFactory;
  final Duration configurationTimeout;
  final _messages = StreamController<RadioMessage>.broadcast();
  final _deliveryAcks = StreamController<RadioDeliveryAck>.broadcast();
  // Keep echo identities independently of the smaller delivery-ACK cache and
  // across reconnects. Scope them to the BLE device as well as sender/packet ID.
  final _appSentMessageIds = <String>{};
  final _random = Random.secure();
  _RadioConnection? _connection;
  _RadioConnection? _retiring;
  Future<void>? _cleanup;
  RadioStatus _status = RadioStatus.disconnected;
  String? _deviceId;
  String _displayName = 'Meshtastic';
  String? _error;
  int _generation = 0;
  bool _disposed = false;
  bool _background = false;

  @override
  MeshProtocol get protocol => MeshProtocol.meshtastic;
  @override
  RadioStatus get status => _status;
  @override
  String? get deviceId => _deviceId;
  @override
  String get displayName => _displayName;
  @override
  String? get radioSummary => _connection?.session.summary;
  @override
  String? get lastError => _error;
  @override
  List<RadioChannel> get channels => _connection?.session.channels ?? const [];
  @override
  List<RadioNode> get nodes => _connection?.session.nodes ?? const [];
  @override
  Stream<RadioMessage> get messages => _messages.stream;
  @override
  Stream<RadioDeliveryAck> get deliveryAcks => _deliveryAcks.stream;
  @override
  int get maxTextBytes => pb.Constants.DATA_PAYLOAD_LEN.value;

  @override
  bool get supportsSettings => true;

  @override
  Object? get settingsSessionToken =>
      isReady ? _connection?.settingsToken : null;

  @override
  Future<RadioSettingsDocument> readSettingsGroup(String groupId) async {
    final connection = _settingsConnection();
    connection.settingsBusy = true;
    try {
      final groups = MeshtasticSettingsGroups(
        connection.admin!,
        firmwareVersion: connection.session.firmwareVersion,
      );
      final actual = await groups.read(groupId);
      _requireActive(connection);
      return actual.document(
        connection.settingsToken,
        _deviceId!,
        firmwareVersion: connection.session.firmwareVersion,
      );
    } finally {
      connection.settingsBusy = false;
    }
  }

  Future<SettingsWriteResult> _saveSettingsGroup(
    RadioSettingsGroupChange change,
  ) async {
    final connection = _settingsConnection();
    if (!identical(change.sessionToken, connection.settingsToken)) {
      throw StateError(
        'Die Einstellungen gehören zu einer früheren Verbindung. Bitte neu laden.',
      );
    }
    connection.settingsBusy = true;
    var attempted = false;
    try {
      final groups = MeshtasticSettingsGroups(
        connection.admin!,
        firmwareVersion: connection.session.firmwareVersion,
      );
      final before = await groups.read(change.groupId);
      _requireActive(connection);
      final intended = groups.prepare(before, change);
      if (change.values.isNotEmpty) {
        if (change.groupId.startsWith('channel:')) {
          connection.session.invalidateChannelPrivacy(
            int.parse(change.groupId.split(':')[1]),
          );
          notifyListeners();
        }
        attempted = true;
        await connection.admin!.request(intended, mutation: true);
        _requireActive(connection);
      }
      final actual = await groups.read(change.groupId);
      _requireActive(connection);
      if (!groups.matches(actual, intended, change.values.keys)) {
        throw StateError(
          'Das Gerät hat abweichende Einstellungen zurückgegeben. Bitte neu laden.',
        );
      }
      if (actual.message is pb.User) {
        connection.session.updateOwner(actual.message! as pb.User);
        _displayName = (actual.message! as pb.User).longName;
      } else if (actual.message is pb.Channel) {
        connection.session.accept(
          pb.FromRadio(channel: actual.message! as pb.Channel),
        );
      } else if (actual.message is pb.Config_LoRaConfig) {
        connection.session.accept(
          pb.FromRadio(
            config: pb.Config(lora: actual.message! as pb.Config_LoRaConfig),
          ),
        );
      }
      notifyListeners();
      return SettingsWriteResult(
        status: SettingsWriteStatus.verified,
        description: 'Vom Gerät erneut gelesen und bestätigt.',
        document: actual.document(
          connection.settingsToken,
          _deviceId!,
          firmwareVersion: connection.session.firmwareVersion,
        ),
      );
    } catch (error) {
      if (attempted && !_active(connection)) {
        return const SettingsWriteResult(
          status: SettingsWriteStatus.pendingReconnect,
          description:
              'Verbindung nach dem Speicherauftrag getrennt. Nach der Wiederverbindung neu laden, um die Übernahme zu prüfen.',
        );
      }
      rethrow;
    } finally {
      connection.settingsBusy = false;
    }
  }

  _RadioConnection _settingsConnection() {
    final connection = _connection;
    if (connection == null ||
        !_active(connection) ||
        !isReady ||
        connection.admin == null) {
      throw StateError('Meshtastic muss für Einstellungen verbunden sein.');
    }
    if (connection.settingsBusy) {
      throw StateError('Eine Einstellungsanfrage läuft bereits.');
    }
    return connection;
  }

  @override
  Future<RadioSettings> readSettings() async {
    final connection = _settingsConnection();
    connection.settingsBusy = true;
    try {
      final snapshot = await MeshtasticSettings(connection.admin!).read();
      _requireActive(connection);
      _applySettingsSnapshot(connection, snapshot);
      return snapshot.toSettings(
        connection.settingsToken,
        _deviceId!,
        localPosition: connection.session.localPosition,
      );
    } finally {
      connection.settingsBusy = false;
    }
  }

  @override
  Future<SettingsWriteResult> saveSettings(RadioSettingsChange change) async {
    if (change is RadioSettingsGroupChange) return _saveSettingsGroup(change);
    final connection = _settingsConnection();
    if (!identical(change.sessionToken, connection.settingsToken)) {
      throw StateError(
        'Die Einstellungen gehören zu einer früheren Verbindung. Bitte neu laden.',
      );
    }
    connection.settingsBusy = true;
    var attempted = false;
    try {
      final settings = MeshtasticSettings(connection.admin!);
      // Refresh before editing so invisible fields and keys from another client
      // are never overwritten by an old screen snapshot.
      final before = await settings.read();
      _requireActive(connection);
      _applySettingsSnapshot(connection, before);
      final commands = change is RadioPositionChange
          ? settings.preparePositionChanges(
              before,
              change.position,
              connection.session.localPosition,
            )
          : [settings.prepareChange(before, change)];
      if (change is RadioChannelChange) {
        connection.session.invalidateChannelPrivacy(change.channel.index);
        notifyListeners();
      }
      for (final command in commands) {
        attempted = true;
        await connection.admin!.request(command, mutation: true);
        _requireActive(connection);
      }
      final actual = await settings.read();
      _requireActive(connection);
      _applySettingsSnapshot(connection, actual);
      if (change is RadioPositionChange) {
        final position = await _readLocalPosition(connection);
        connection.session.updateLocalPosition(position);
        notifyListeners();
      }
      if (!commands.every((command) => settings.matches(actual, command)) ||
          commands.any(
            (command) =>
                command.hasSetFixedPosition() &&
                !MeshtasticSettings.sameCoordinates(
                  connection.session.localPosition,
                  command.setFixedPosition,
                ),
          )) {
        throw StateError(
          'Das Gerät hat abweichende Einstellungen zurückgegeben. Bitte neu laden.',
        );
      }
      return SettingsWriteResult(
        status: SettingsWriteStatus.verified,
        description: 'Vom Gerät erneut gelesen und bestätigt.',
        settings: actual.toSettings(
          connection.settingsToken,
          _deviceId!,
          localPosition: connection.session.localPosition,
        ),
      );
    } catch (error) {
      if (attempted && !_active(connection)) {
        return const SettingsWriteResult(
          status: SettingsWriteStatus.pendingReconnect,
          description:
              'Verbindung nach dem Speicherauftrag getrennt. Das Gerät kann neu starten. Nach der Wiederverbindung neu laden, um die Übernahme zu prüfen.',
        );
      }
      if (attempted && change is RadioPositionChange) {
        throw StateError(
          'Positionseinstellungen konnten nicht vollständig bestätigt werden; Änderungen können bereits wirksam sein. Bitte neu laden. $error',
        );
      }
      rethrow;
    } finally {
      connection.settingsBusy = false;
    }
  }

  /// A correlated full configuration download gives fresh local NodeDB data.
  /// The fixed-position admin command has no separate coordinate-getter RPC.
  Future<pb.Position?> _readLocalPosition(_RadioConnection connection) async {
    var id = _newId();
    while (id == 69420 ||
        id == 69421 ||
        id == connection.session.configurationId) {
      id = _newId();
    }
    final refresh = _PositionRefresh(id);
    connection.positionRefresh = refresh;
    final received = refresh.result.future.timeout(const Duration(seconds: 20));
    unawaited(
      received.then<void>((_) {}, onError: (Object _, StackTrace _) {}),
    );
    try {
      await _writeAdmin(
        connection,
        pb.ToRadio(wantConfigId: id).writeToBuffer(),
        () => identical(connection.positionRefresh, refresh),
      ).timeout(const Duration(seconds: 20));
      final position = await received;
      _requireActive(connection);
      return position;
    } finally {
      if (identical(connection.positionRefresh, refresh)) {
        connection.positionRefresh = null;
      }
    }
  }

  void _applySettingsSnapshot(
    _RadioConnection connection,
    MeshtasticSettingsSnapshot snapshot,
  ) {
    connection.session.updateOwner(snapshot.owner);
    connection.session.accept(
      pb.FromRadio(config: pb.Config(lora: snapshot.lora)),
    );
    for (final channel in snapshot.channels) {
      connection.session.accept(pb.FromRadio(channel: channel));
    }
    if (snapshot.owner.longName.trim().isNotEmpty) {
      _displayName = snapshot.owner.longName;
    }
    notifyListeners();
  }

  @override
  int maxTextBytesFor({required int channel, String? destination}) =>
      destination != null ||
          (_connection?.session.channelUsesAead(channel) ?? false)
      ? 222
      : maxTextBytes;

  @override
  Future<void> connect(String deviceId, {required String name}) =>
      _connect(deviceId, name: name, persistent: false);

  @override
  Future<void> reconnect(String deviceId, {required String name}) =>
      _connect(deviceId, name: name, persistent: true);

  Future<void> _connect(
    String deviceId, {
    required String name,
    required bool persistent,
  }) async {
    if (_disposed) throw StateError('Funkgerät wurde freigegeben.');
    final generation = ++_generation;
    await _detach();
    if (_disposed || generation != _generation) {
      throw StateError('Verbindungsversuch wurde abgebrochen.');
    }
    _deviceId = deviceId;
    _displayName = name.trim().isEmpty ? 'Meshtastic' : name;
    _error = null;
    var nonce = _newId();
    // These values select special firmware downloads instead of the full DB.
    while (nonce == 69420 || nonce == 69421) {
      nonce = _newId();
    }
    final connection = _RadioConnection(
      generation,
      _transportFactory(),
      MeshtasticSession(nonce),
    );
    _connection = connection;
    _changeStatus(RadioStatus.connecting);
    connection.lost = connection.transport.disconnected.listen(
      (_) {
        if (_active(connection)) {
          unawaited(
            _fail(connection, StateError('Bluetooth-Verbindung getrennt.')),
          );
        }
      },
      onError: (Object error) {
        if (_active(connection)) unawaited(_fail(connection, error));
      },
    );
    try {
      await connection.transport.open(deviceId, persistent: persistent);
      _requireActive(connection);
      connection.mailboxReady = true;
      connection.available = connection.transport.dataAvailable.listen((_) {
        _requestDrain(connection);
      });
      _changeStatus(RadioStatus.configuring);
      // Observe the deadline immediately so cancellation during a GATT write
      // cannot leave a rejected configuration future without an error handler.
      final ready = connection.ready.future.timeout(configurationTimeout);
      unawaited(ready.then<void>((_) {}, onError: (Object _, StackTrace _) {}));
      await connection.transport.write(
        pb.ToRadio(wantConfigId: nonce).writeToBuffer(),
      );
      _requireActive(connection);
      _updatePolling(connection);
      _requestDrain(connection);
      await ready;
      _requireActive(connection);
      if (connection.session.localNode == null) {
        throw StateError('Das Gerät hat keine eigene Node-ID geliefert.');
      }
      connection.admin = MeshtasticAdmin(
        localNode: connection.session.localNode!,
        nextId: _newId,
        write: (bytes, isCurrent) => _writeAdmin(connection, bytes, isCurrent),
      );
      _changeStatus(RadioStatus.ready);
    } catch (error) {
      if (_active(connection)) await _fail(connection, error);
      rethrow;
    }
  }

  @override
  void setAppBackground(bool value) {
    if (_background == value) return;
    _background = value;
    final connection = _connection;
    if (connection == null) return;
    _updatePolling(connection);
    if (!value && connection.mailboxReady) _requestDrain(connection);
  }

  void _updatePolling(_RadioConnection connection) {
    connection.poll?.cancel();
    connection.poll = null;
    if (_background || !_active(connection) || !connection.mailboxReady) return;
    connection.poll = Timer.periodic(const Duration(seconds: 2), (_) {
      _requestDrain(connection);
    });
  }

  @override
  Future<void> disconnect() async {
    final generation = ++_generation;
    await _detach();
    if (_disposed || generation != _generation) return;
    _deviceId = null;
    _error = null;
    _changeStatus(RadioStatus.disconnected);
  }

  @override
  Future<SendReceipt> sendText({
    required int channel,
    required String text,
    String? destination,
  }) => _sendText(channel: channel, text: text, destination: destination);

  @override
  bool get supportsNativeReplies => true;

  @override
  Future<SendReceipt> sendReply({
    required int channel,
    required String text,
    required String quotedSender,
    required String quotedText,
    String? destination,
    int? replyId,
  }) => _sendText(
    channel: channel,
    destination: destination,
    text: replyId == null
        ? quotedReplyText(quotedSender, quotedText, text)
        : text,
    replyId: replyId,
  );

  @override
  Future<SendReceipt> sendBridgedText({
    required int channel,
    required String text,
    required bool Function() isCurrent,
  }) => _sendText(channel: channel, text: text, isCurrent: isCurrent);

  Future<SendReceipt> _sendText({
    required int channel,
    required String text,
    String? destination,
    bool Function()? isCurrent,
    int? replyId,
  }) async {
    final connection = _connection;
    if (connection == null || !isReady || !_active(connection)) {
      throw StateError('Meshtastic ist noch nicht bereit.');
    }
    final bytes = utf8.encode(text);
    // 255 radio bytes minus 16 header, 12 authentication, and 5 Data bytes.
    final textLimit = maxTextBytesFor(
      channel: channel,
      destination: destination,
    );
    if (replyId != null && (replyId <= 0 || replyId > 0xffffffff)) {
      throw ArgumentError('Ungültiger Nachrichtenbezug.');
    }
    if (text.trim().isEmpty ||
        bytes.length + (replyId == null ? 0 : 5) > textLimit) {
      throw ArgumentError('Die Nachricht muss 1–$textLimit UTF-8-Bytes haben.');
    }
    if (!channels.any((entry) => entry.index == channel)) {
      throw ArgumentError('Dieser Kanal ist am Gerät nicht aktiv.');
    }
    final config = connection.session.lora;
    if (config != null && config.hasTxEnabled() && !config.txEnabled) {
      throw StateError('Senden ist in der Funkkonfiguration deaktiviert.');
    }
    final target = destination == null ? 0xffffffff : _destination(destination);
    final direct = target != 0xffffffff;
    final id = _newId();
    final packet = pb.MeshPacket(
      id: id,
      from: connection.session.localNode!,
      to: target,
      channel: direct ? 0 : channel,
      wantAck: true,
      // Modern firmware owns the keys and crypto. Explicit PKI prevents a
      // silent downgrade to shared-channel encryption on older configurations.
      pkiEncrypted: direct,
      publicKey: direct ? connection.session.publicKeyFor(target) : null,
      hopLimit: config?.hopLimit ?? 3,
      decoded: pb.Data(
        portnum: pb.PortNum.TEXT_MESSAGE_APP,
        payload: bytes,
        replyId: replyId,
      ),
    );
    final command = pb.ToRadio(packet: packet).writeToBuffer();
    final operation = connection.writes.then((_) async {
      _requireActive(connection);
      if (!isReady) throw StateError('Das Funkgerät ist nicht sendebereit.');
      if (isCurrent != null && !isCurrent()) {
        throw StateError('Bridge-Weiterleitung abgebrochen.');
      }
      _error = null;
      _appSentMessageIds.add(_appMessageKey(packet));
      if (_appSentMessageIds.length > 512) {
        _appSentMessageIds.remove(_appSentMessageIds.first);
      }
      // Register at the actual transport boundary: an ACK may arrive before
      // the GATT write's Future completes, but never confirms a queued send.
      connection.sent[id] = _SentMessage(
        localNode: connection.session.localNode!,
        destination: target,
        channel: packet.channel,
      );
      if (connection.sent.length > 128) {
        connection.sent.remove(connection.sent.keys.first);
      }
      await connection.transport.write(command);
      _requireActive(connection);
    });
    // A failed send does not prevent subsequent user-initiated sends.
    connection.writes = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    try {
      await operation;
      return SendReceipt(
        'Per Bluetooth an das Gerät übergeben',
        messageId: '${connection.session.localNode}:$id',
        radioMessageId: id,
      );
    } catch (error) {
      if (_active(connection)) {
        _error = 'Senden fehlgeschlagen: $error';
        notifyListeners();
      }
      rethrow;
    }
  }

  void _requestDrain(_RadioConnection connection) {
    if (!_active(connection)) return;
    connection.readRequested = true;
    if (connection.reading) return;
    connection.reading = true;
    unawaited(_drain(connection));
  }

  Future<void> _drain(_RadioConnection connection) async {
    try {
      do {
        connection.readRequested = false;
        while (_active(connection)) {
          final bytes = await connection.transport.read();
          if (!_active(connection) || bytes.isEmpty) break;
          pb.FromRadio response;
          try {
            response = pb.FromRadio.fromBuffer(bytes);
          } catch (_) {
            // One corrupt datagram must not stop the following mailbox entries.
            continue;
          }
          final message = connection.session.accept(
            response,
            isAppEcho:
                response.hasPacket() &&
                _appSentMessageIds.contains(_appMessageKey(response.packet)),
          );
          final refresh = connection.positionRefresh;
          if (refresh != null && !refresh.result.isCompleted) {
            if (response.hasNodeInfo() &&
                response.nodeInfo.num == connection.session.localNode) {
              refresh.sawLocalNode = true;
              refresh.position = response.nodeInfo.hasPosition()
                  ? pb.Position.fromBuffer(
                      response.nodeInfo.position.writeToBuffer(),
                    )
                  : null;
            }
            if (response.hasConfigCompleteId() &&
                response.configCompleteId == refresh.id) {
              if (refresh.sawLocalNode) {
                refresh.result.complete(refresh.position);
              } else {
                refresh.result.completeError(
                  StateError(
                    'Die lokale Position wurde vom Funkgerät nicht zurückgelesen.',
                  ),
                );
              }
            }
          }
          connection.admin?.accept(response);
          if (message != null && connection.messageIds.add(message.id)) {
            if (connection.messageIds.length > 512) {
              connection.messageIds.remove(connection.messageIds.first);
            }
            _messages.add(message);
          }
          _acceptDelivery(connection, response);
          if (connection.session.configurationComplete &&
              !connection.ready.isCompleted) {
            connection.ready.complete();
          }
          notifyListeners();
        }
      } while (_active(connection) && connection.readRequested);
    } catch (error) {
      if (_active(connection)) await _fail(connection, error);
    } finally {
      connection.reading = false;
    }
  }

  String _appMessageKey(pb.MeshPacket packet) =>
      jsonEncode([_deviceId?.toLowerCase(), packet.from, packet.id]);

  void _acceptDelivery(_RadioConnection connection, pb.FromRadio response) {
    if (!_active(connection)) return;
    if (response.hasQueueStatus()) {
      final queue = response.queueStatus;
      final sent = connection.sent[queue.meshPacketId];
      if (sent != null && queue.res != 0 && !sent.confirmed && !sent.rejected) {
        sent.rejected = true;
        _error =
            'Gerät hat Paket ${queue.meshPacketId} '
            'abgelehnt (Code ${queue.res}).';
      }
      // Success here means only acceptance by the device's transmit queue.
      return;
    }
    if (!response.hasPacket()) return;
    final packet = response.packet;
    if (!packet.hasDecoded() ||
        packet.decoded.portnum != pb.PortNum.ROUTING_APP ||
        packet.viaMqtt ||
        packet.transportMechanism.value >
            pb.MeshPacket_TransportMechanism.TRANSPORT_LORA_ALT3.value ||
        packet.ackProofStatus ==
            pb.MeshPacket_AckProofStatus.ACK_PROOF_INVALID ||
        packet.ackProofStatus ==
            pb.MeshPacket_AckProofStatus.ACK_PROOF_NO_KEY) {
      return;
    }
    final id = packet.decoded.requestId;
    final sent = connection.sent[id];
    if (sent == null ||
        sent.confirmed ||
        sent.rejected ||
        packet.to != sent.localNode ||
        packet.channel != sent.channel ||
        (packet.from != sent.localNode &&
            (sent.destination == 0xffffffff ||
                packet.from != sent.destination))) {
      return;
    }
    try {
      final routing = pb.Routing.fromBuffer(packet.decoded.payload);
      // An empty Routing message is not an acknowledgement. error_reason is a
      // protobuf oneof, including explicit NONE, and must actually be present.
      if (!routing.hasErrorReason()) return;
      if (routing.errorReason != pb.Routing_Error.NONE) {
        sent.rejected = true;
        _error = 'Funkzustellung fehlgeschlagen: ${routing.errorReason.name}.';
        return;
      }
      final broadcast = sent.destination == 0xffffffff;
      if (broadcast
          ? packet.from != sent.localNode
          : packet.from != sent.destination || packet.from == sent.localNode) {
        return;
      }
      // Broadcasts use the firmware's internal ACK after an overheard relay.
      // A DM requires the actual recipient's ACK, not that intermediate relay.
      // Explicit MQTT packets are excluded above. Firmware can erase the MQTT
      // origin while synthesizing an internal ACK; see protocol notes.
      sent.confirmed = true;
      _deliveryAcks.add(RadioDeliveryAck(messageId: '${sent.localNode}:$id'));
    } catch (_) {
      // A corrupt routing payload must not prevent later mailbox entries.
    }
  }

  Future<void> _fail(_RadioConnection connection, Object error) async {
    if (!_active(connection)) return;
    ++_generation;
    _error = error is TimeoutException
        ? 'Zeitüberschreitung beim Laden der Gerätedaten.'
        : error.toString();
    _changeStatus(RadioStatus.error);
    try {
      await _detach();
    } catch (_) {
      // The cleanup error remains visible and the transport is kept for retry.
      // This path also runs from stream callbacks without an awaiting caller.
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> _detach() {
    final old = _connection;
    _connection = null;
    if (old != null) {
      _retiring = old;
      old.admin?.close();
      final refresh = old.positionRefresh;
      old.positionRefresh = null;
      if (refresh != null && !refresh.result.isCompleted) {
        refresh.result.completeError(
          StateError(
            'Die Positionsprüfung wurde durch die getrennte Verbindung beendet.',
          ),
        );
      }
      old.poll?.cancel();
      if (!old.ready.isCompleted) {
        // Complete normally to wake a waiter; its generation check reports cancel.
        old.ready.complete();
      }
    }
    if (_cleanup != null) return _cleanup!;
    final retiring = _retiring;
    if (retiring == null) return Future.value();
    final cleanup = _closeRetiring(retiring).whenComplete(() {
      _cleanup = null;
    });
    _cleanup = cleanup;
    return cleanup;
  }

  Future<void> _closeRetiring(_RadioConnection retiring) async {
    try {
      await retiring.available?.cancel();
      retiring.available = null;
      await retiring.lost?.cancel();
      retiring.lost = null;
      await retiring.transport.close();
      if (identical(_retiring, retiring)) _retiring = null;
    } catch (error) {
      _error = 'Bluetooth konnte nicht sauber getrennt werden: $error';
      _changeStatus(RadioStatus.error);
      rethrow;
    }
  }

  Future<void> _disposeConnection() async {
    try {
      await _detach();
    } catch (_) {
      // Dispose cannot return a future. Preserve lastError without leaking an
      // unhandled asynchronous error; an explicit disconnect can still retry.
      _error ??=
          'Bluetooth-Verbindung konnte nicht vollständig beendet werden.';
    }
  }

  bool _active(_RadioConnection value) =>
      !_disposed &&
      identical(_connection, value) &&
      value.generation == _generation;

  void _requireActive(_RadioConnection value) {
    if (!_active(value)) {
      throw StateError('Verbindung wurde zwischenzeitlich beendet.');
    }
  }

  void _changeStatus(RadioStatus value) {
    _status = value;
    if (!_disposed) notifyListeners();
  }

  int _newId() => _random.nextInt(0xfffffffe) + 1;

  Future<void> _writeAdmin(
    _RadioConnection connection,
    List<int> bytes,
    bool Function() isCurrent,
  ) {
    final operation = connection.writes.then((_) async {
      _requireActive(connection);
      if (!isReady) throw StateError('Meshtastic ist noch nicht bereit.');
      if (!isCurrent()) {
        throw StateError('Einstellungsauftrag wurde abgebrochen.');
      }
      await connection.transport.write(bytes);
      _requireActive(connection);
      _requestDrain(connection);
    });
    connection.writes = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return operation;
  }

  int _destination(String value) {
    if (!RegExp(r'^![0-9a-fA-F]{8}$').hasMatch(value)) {
      throw ArgumentError('Ungültige Meshtastic Node-ID.');
    }
    final number = int.parse(value.substring(1), radix: 16);
    if (number == 0 || number == 0xffffffff) {
      throw ArgumentError('Ungültige Meshtastic Node-ID.');
    }
    return number;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    ++_generation;
    unawaited(_disposeConnection());
    unawaited(_messages.close());
    unawaited(_deliveryAcks.close());
    super.dispose();
  }
}

class _RadioConnection {
  _RadioConnection(this.generation, this.transport, this.session);
  final int generation;
  final MeshtasticTransport transport;
  final MeshtasticSession session;
  final ready = Completer<void>();
  final messageIds = <String>{};
  final sent = <int, _SentMessage>{};
  MeshtasticAdmin? admin;
  final settingsToken = Object();
  bool settingsBusy = false;
  _PositionRefresh? positionRefresh;
  StreamSubscription<void>? available;
  StreamSubscription<void>? lost;
  Timer? poll;
  bool readRequested = false;
  bool reading = false;
  bool mailboxReady = false;
  Future<void> writes = Future.value();
}

class _PositionRefresh {
  _PositionRefresh(this.id);
  final int id;
  final result = Completer<pb.Position?>();
  bool sawLocalNode = false;
  pb.Position? position;
}

class _SentMessage {
  _SentMessage({
    required this.localNode,
    required this.destination,
    required this.channel,
  });
  final int localNode;
  final int destination;
  final int channel;
  bool confirmed = false;
  bool rejected = false;
}
