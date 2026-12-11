import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'ble_permissions.dart';
import 'ble_connection_diagnostics.dart';
import 'channel_privacy.dart';
import 'meshcore_command_queue.dart';
import 'meshcore_protocol.dart';
import 'meshcore_reception.dart';
import 'pending_ble_connection.dart';
import 'radio_endpoint.dart';
import 'radio_settings.dart';
import 'meshcore_settings_groups.dart';

/// One independent BLE companion session; two instances can run concurrently.
class MeshCoreRadio extends RadioEndpoint {
  MeshCoreRadio({
    BluetoothDevice Function(String deviceId)? deviceFactory,
    Stream<BluetoothAdapterState> Function()? adapterStates,
    Future<void> Function()? prepareBluetooth,
  }) : _createDevice = deviceFactory ?? BluetoothDevice.fromId,
       _adapterStates = adapterStates ?? (() => FlutterBluePlus.adapterState),
       _diagnosticAdapterStates =
           adapterStates ??
           (deviceFactory == null ? () => FlutterBluePlus.adapterState : null),
       _prepareBluetooth =
           prepareBluetooth ??
           (deviceFactory == null ? ensureBlePermissions : () async {});

  final BluetoothDevice Function(String deviceId) _createDevice;
  final Stream<BluetoothAdapterState> Function() _adapterStates;
  final Stream<BluetoothAdapterState> Function()? _diagnosticAdapterStates;
  final Future<void> Function() _prepareBluetooth;
  final BleConnectionDiagnostics _diagnostics = BleConnectionDiagnostics();
  StreamSubscription<BluetoothConnectionState>? _diagnosticConnection;
  StreamSubscription<BluetoothAdapterState>? _diagnosticAdapter;
  Timer? _diagnosticWait;
  final StreamController<RadioMessage> _messages = StreamController.broadcast();
  final StreamController<RadioDeliveryAck> _deliveryAcks =
      StreamController.broadcast(sync: true);
  final Map<int, _DirectDelivery> _pendingDelivery = {};
  final StreamController<RadioReceptionEvidence> _receptionEvidence =
      StreamController.broadcast(sync: true);
  final StreamController<RadioDeliveryTimeout> _deliveryTimeouts =
      StreamController.broadcast(sync: true);
  final Map<int, List<int>> _channelSecrets = {};
  final Map<String, _ChannelReception> _pendingChannelReception = {};
  final Map<String, DateTime> _usedChannelHashes = {};
  DateTime? _channelCorrelationPausedUntil;
  // Retain used hashes across reconnects: the wire ACK has no connection ID.
  final Map<int, DateTime> _usedDeliveryHashes = {};
  DateTime? _deliveryCorrelationPausedUntil;
  _DirectDelivery? _activeDirectDelivery;
  int _deliverySequence = 0;
  final Map<String, RadioNode> _nodes = {};
  final Map<String, int> _contactRevisions = {};
  final Set<String> _deletedContacts = {};
  final List<RadioChannel> _channels = [];
  BluetoothDevice? _device;
  BluetoothCharacteristic? _rx;
  StreamSubscription<List<int>>? _notifications;
  StreamSubscription<BluetoothConnectionState>? _connection;
  StreamSubscription<void>? _servicesReset;
  MeshCoreCommandQueue? _commands;
  Timer? _poll;
  PendingBleConnection? _pending;
  MeshCoreSelfInfo? _self;
  MeshCoreDeviceInfo? _deviceInfo;
  RadioStatus _status = RadioStatus.disconnected;
  String? _deviceId;
  String _displayName = 'MeshCore';
  String? _summary;
  String? _lastError;
  int _generation = 0;
  bool _disposed = false;
  bool _background = false;
  bool _draining = false;
  bool _drainRequested = false;
  final Set<String> _refreshingContacts = {};
  Future<void> _teardown = Future.value();
  final Map<String, BluetoothDevice> _pendingDisconnects = {};
  final Set<String> _pendingConnectionCancellations = {};
  Object? _settingsSession;
  Object? _settingsOperation;
  Object? _settingsWriteOperation;

  @override
  MeshProtocol get protocol => MeshProtocol.meshcore;
  @override
  RadioStatus get status => _status;
  @override
  String? get deviceId => _deviceId;
  @override
  String get displayName => _displayName;
  @override
  String? get radioSummary => _summary;
  @override
  String? get lastError => _lastError;
  @override
  BleConnectionDiagnostics get connectionDiagnostics => _diagnostics;
  @override
  List<RadioChannel> get channels => List.unmodifiable(_channels);
  @override
  List<RadioNode> get nodes => List.unmodifiable(_nodes.values);
  @override
  Stream<RadioMessage> get messages => _messages.stream;
  @override
  Stream<RadioDeliveryAck> get deliveryAcks => _deliveryAcks.stream;
  @override
  Stream<RadioReceptionEvidence> get receptionEvidence =>
      _receptionEvidence.stream;
  @override
  Stream<RadioDeliveryTimeout> get deliveryTimeouts => _deliveryTimeouts.stream;
  @override
  bool get supportsSettings => true;
  @override
  bool get supportsContactPathReset => true;
  @override
  int get maxTextBytes => math.max(
    0,
    math.min(
      MeshCoreProtocol.channelTextLimit(_self?.name ?? ''),
      (_device?.mtuNow ?? 176) - 3 - 7,
    ),
  );

  @override
  int maxTextBytesFor({required int channel, String? destination}) =>
      destination == null
      ? maxTextBytes
      : math.max(0, math.min(160, (_device?.mtuNow ?? 176) - 3 - 13));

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
    if (_disposed) throw StateError('MeshCore-Verbindung wurde geschlossen.');
    _diagnostics.start(persistent: persistent);
    _diagnostics.step('Previous connection cleanup');
    final disconnected = disconnect();
    final cleanupGeneration = _generation;
    try {
      await disconnected;
    } catch (error) {
      if (cleanupGeneration == _generation) {
        _diagnostics.failure(error, context: 'Previous connection cleanup');
      }
      rethrow;
    }
    if (_disposed || cleanupGeneration != _generation) {
      throw StateError('MeshCore-Verbindungsaufbau wurde abgebrochen.');
    }
    final generation = ++_generation;
    final device = _createDevice(deviceId);
    _device = device;
    _deviceId = deviceId;
    _displayName = name.isEmpty ? 'MeshCore' : name;
    _lastError = null;
    _status = RadioStatus.connecting;
    _changed();
    try {
      _observeConnectionDiagnostics(device, generation);
      _diagnostics.step('Bluetooth permissions');
      await _prepareBluetooth();
      _checkSession(generation);
      _diagnostics.step(
        persistent
            ? 'BLE connection (autoConnect; waiting for device)'
            : 'BLE connection (timeout 30s)',
      );
      if (persistent) {
        final pending = _pending = PendingBleConnection(
          device,
          adapterStates: _adapterStates(),
        );
        await pending.connect();
      } else {
        await device.connect(timeout: const Duration(seconds: 30), mtu: 185);
      }
      _checkSession(generation);
      _diagnostics.add('BLE connected; MTU=${device.mtuNow}');
      _status = RadioStatus.configuring;
      _changed();
      _connection = device.connectionState.listen((state) {
        if (state == BluetoothConnectionState.disconnected &&
            generation == _generation) {
          _fail(
            StateError('Bluetooth-Verbindung zum MeshCore-Gerät unterbrochen.'),
            generation,
          );
        }
      });
      _servicesReset = device.onServicesReset.listen(
        (_) => _fail(
          StateError(
            'Bluetooth-Dienste wurden geändert. Bitte erneut verbinden.',
          ),
          generation,
        ),
      );
      if (persistent && defaultTargetPlatform == TargetPlatform.android) {
        _diagnostics.step('Request MTU 185');
        await device.requestMtu(185);
        _checkSession(generation);
        _diagnostics.add('Negotiated MTU=${device.mtuNow}');
      }
      _diagnostics.step('Discover GATT services');
      final services = await device.discoverServices();
      _checkSession(generation);
      _diagnostics.add(
        'GATT services (${services.length}): '
        '${services.map((entry) => entry.uuid.str).join(', ')}',
      );
      final service = services
          .where((entry) => entry.uuid == Guid(MeshCoreProtocol.serviceUuid))
          .firstOrNull;
      if (service == null) {
        throw StateError(
          'Dieses Gerät bietet keinen MeshCore-Companion-Dienst an.',
        );
      }
      _diagnostics.step('Check MeshCore characteristics');
      for (final characteristic in service.characteristics) {
        _diagnostics.add(
          'Characteristic ${characteristic.uuid.str}: '
          'write=${characteristic.properties.write}, '
          'writeWithoutResponse=${characteristic.properties.writeWithoutResponse}, '
          'notify=${characteristic.properties.notify}, '
          'indicate=${characteristic.properties.indicate}',
        );
      }
      final rx = service.characteristics
          .where((entry) => entry.uuid == Guid(MeshCoreProtocol.rxUuid))
          .firstOrNull;
      final tx = service.characteristics
          .where((entry) => entry.uuid == Guid(MeshCoreProtocol.txUuid))
          .firstOrNull;
      if (rx == null ||
          tx == null ||
          !rx.properties.write ||
          !tx.properties.notify) {
        throw StateError('MeshCore-Bluetooth-Eigenschaften fehlen.');
      }
      _rx = rx;
      final commands = _commands = MeshCoreCommandQueue(
        write: (frame) => _write(frame, generation),
        onFatalError: (error) => _fail(error, generation),
      );
      _notifications = tx.onValueReceived.listen(
        (frame) => _onFrame(frame, generation),
        onError: (Object error) => _fail(error, generation),
      );
      _diagnostics.step(
        'Enable notifications (pairing may be requested by iOS)',
      );
      await tx.setNotifyValue(true, timeout: 30);
      _checkSession(generation);
      _diagnostics.add('Notifications enabled');

      _diagnostics.step('MeshCore AppStart / SelfInfo (timeout 45s)');
      _self = MeshCoreProtocol.parseSelfInfo(
        await commands.send(
          MeshCoreProtocol.appStart(),
          responses: {MeshCoreProtocol.selfInfo},
          timeout: const Duration(seconds: 45),
        ),
      );
      _checkSession(generation);
      final self = _self!;
      _diagnostics.step('MeshCore DeviceInfo');
      final deviceInfo = _deviceInfo = MeshCoreProtocol.parseDeviceInfo(
        await commands.send(
          MeshCoreProtocol.queryDevice(),
          responses: {MeshCoreProtocol.deviceInfo},
        ),
      );
      _checkSession(generation);
      _applySelfInfo(self);
      _diagnostics.add(
        'DeviceInfo: protocol=${deviceInfo.protocolVersion}, '
        'firmware=${deviceInfo.firmwareVersion ?? 'unknown'}, '
        'maxChannels=${deviceInfo.maxChannels}',
      );

      _diagnostics.step('MeshCore contacts (timeout 90s)');
      final contactsEnd = await commands.send(
        MeshCoreProtocol.getContacts(),
        responses: {MeshCoreProtocol.contactsEnd},
        intermediate: {
          MeshCoreProtocol.contactsStart,
          MeshCoreProtocol.contact,
        },
        onIntermediate: (frame) {
          if (frame[0] == MeshCoreProtocol.contact) _updateContact(frame);
          if (frame[0] == MeshCoreProtocol.contactsStart && frame.length < 5) {
            throw const FormatException(
              'Unvollständiger MeshCore-Kontaktlistenanfang.',
            );
          }
        },
        timeout: const Duration(seconds: 90),
      );
      if (contactsEnd.length < 5) {
        throw const FormatException(
          'Unvollständiger MeshCore-Kontaktlistenabschluss.',
        );
      }
      _checkSession(generation);
      _diagnostics.add('Contact list received; entries=${_nodes.length}');
      for (var index = 0; index < deviceInfo.maxChannels; index++) {
        try {
          _diagnostics.step('MeshCore channel $index');
          final frame = await commands.send(
            MeshCoreProtocol.getChannel(index),
            responses: {MeshCoreProtocol.channelInfo},
          );
          _checkSession(generation);
          final channel = MeshCoreProtocol.parseChannel(frame);
          if (channel.index != index) {
            throw const FormatException(
              'MeshCore hat einen unerwarteten Kanal zurückgegeben.',
            );
          }
          if (channel.isConfigured) {
            _channels.add(
              RadioChannel(
                index: index,
                privacy: channel.privacy,
                name: channel.name.isEmpty ? 'Kanal $index' : channel.name,
                nameKind: channel.name.isEmpty
                    ? RadioChannelNameKind.fallback
                    : RadioChannelNameKind.custom,
              ),
            );
          }
        } on MeshCoreCommandException catch (error) {
          // Older firmware may return NOT_FOUND for an empty slot.
          if (error.code != 2) rethrow;
          _diagnostics.add('Channel $index: not configured (code=2)');
        }
      }
      _checkSession(generation);
      _settingsSession = Object();
      _status = RadioStatus.ready;
      _diagnosticWait?.cancel();
      _diagnosticWait = null;
      _diagnostics.step('Ready');
      _diagnostics.add(
        'MeshCore connected; channels=${_channels.length}; MTU=${device.mtuNow}',
      );
      _changed();
      _updatePolling();
      _requestDrain(generation);
    } catch (error) {
      if (generation == _generation) {
        _recordConnectionFailure(error, device);
        _lastError = error.toString();
        _status = RadioStatus.error;
        ++_generation;
        try {
          await _release();
        } catch (cleanupError) {
          _diagnostics.failure(cleanupError, context: 'Connection cleanup');
          _lastError =
              '$error; Bluetooth konnte nicht getrennt werden: $cleanupError';
          rethrow;
        } finally {
          _changed();
        }
      }
      rethrow;
    }
  }

  void _applySelfInfo(MeshCoreSelfInfo self) {
    _self = self;
    if (self.name.isNotEmpty) _displayName = self.name;
    final hasPosition =
        (self.latitude != 0 || self.longitude != 0) &&
        self.latitude.abs() <= 90 &&
        self.longitude.abs() <= 180;
    _nodes[self.publicKey] = RadioNode(
      id: self.publicKey,
      name: _displayName,
      shortName: self.publicKey.substring(0, 8),
      latitude: hasPosition ? self.latitude : null,
      longitude: hasPosition ? self.longitude : null,
      isSelf: true,
    );
    final version = _deviceInfo?.firmwareVersion;
    _summary =
        '${self.frequency.toStringAsFixed(3)} MHz · '
        'SF${self.spreadingFactor} / BW${self.bandwidth.toStringAsFixed(1)}'
        '${version == null || version.isEmpty ? '' : ' · $version'}';
  }

  @override
  Future<RadioSettings> readSettings() =>
      _settingsTask(() => _readSettings(_generation));

  @override
  Future<void> resetContactPath(String publicKey) => _settingsTask(() async {
    final id = publicKey.toLowerCase();
    final command = MeshCoreProtocol.resetPath(publicKey);
    if (!_nodes.containsKey(id) || id == _self?.publicKey) {
      throw StateError('MeshCore-Empfänger ist kein bekannter Kontakt.');
    }
    final generation = _generation;
    final sessionToken = _settingsSession;
    final deviceId = _deviceId;
    try {
      await _commands!.send(
        command,
        responses: {MeshCoreProtocol.ok},
        canWrite: () =>
            isReady &&
            generation == _generation &&
            identical(sessionToken, _settingsSession) &&
            _nodes.containsKey(id),
      );
      _checkSession(generation);
      final frame = await _commands!.send(
        MeshCoreProtocol.getContact(publicKey),
        responses: {MeshCoreProtocol.contact},
      );
      _checkSession(generation);
      final contact = MeshCoreProtocol.parseContact(frame);
      if (_deviceId != deviceId ||
          !identical(sessionToken, _settingsSession) ||
          !_nodes.containsKey(id) ||
          contact.publicKey != id ||
          contact.outPathLength != 0xff) {
        throw StateError('MeshCore-Kontaktpfad nicht bestätigt.');
      }
      _updateContact(frame);
    } catch (_) {
      throw StateError(
        'MeshCore-Kontaktpfad nicht bestätigt. Kontakt erneut laden.',
      );
    }
  });

  @override
  Object? get settingsSessionToken => isReady ? _settingsSession : null;

  @override
  Future<RadioSettingsDocument> readSettingsGroup(String groupId) =>
      _settingsTask(() async {
        final (document, _, _) = await _readSettingsGroupState(
          _generation,
          groupId,
        );
        return document;
      });

  Future<(RadioSettingsDocument, List<int>, MeshCoreDeviceInfo)>
  _readSettingsGroupState(int generation, String groupId) async {
    _checkSession(generation);
    final info = MeshCoreProtocol.parseDeviceInfo(
      await _commands!.send(
        MeshCoreProtocol.queryDevice(),
        responses: {MeshCoreProtocol.deviceInfo},
      ),
    );
    _checkSession(generation);
    if (!MeshCoreSettingsGroups.catalog(
      info,
    ).any((group) => group.id == groupId)) {
      throw UnsupportedError(
        'Die Firmware stellt diese Einstellungsgruppe nicht bereit.',
      );
    }
    final List<int> frame;
    switch (groupId) {
      case 'other':
        frame = await _commands!.send(
          MeshCoreProtocol.appStart(),
          responses: {MeshCoreProtocol.selfInfo},
        );
      case 'tuning':
        frame = await _commands!.send([0x2b], responses: {0x17});
      case 'autoAdd':
        frame = await _commands!.send([0x3b], responses: {0x19});
      case 'custom':
        frame = await _commands!.send(
          MeshCoreProtocol.getCustomVariables(),
          responses: {MeshCoreProtocol.customVars},
        );
      case 'scope':
        frame = await _commands!.send([0x40], responses: {0x1c});
      case 'repeater' || 'pin':
        frame = const [];
      default:
        throw ArgumentError('Unbekannte MeshCore-Einstellungsgruppe.');
    }
    _checkSession(generation);
    _deviceInfo = info;
    final document = MeshCoreSettingsGroups.document(
      id: groupId,
      token: _settingsSession!,
      deviceId: _deviceId!,
      info: info,
      frame: frame,
    );
    return (document, frame, info);
  }

  Future<SettingsWriteResult> _saveSettingsGroup(
    RadioSettingsGroupChange change,
    int generation,
  ) async {
    final (before, source, info) = await _readSettingsGroupState(
      generation,
      change.groupId,
    );
    final writes = MeshCoreSettingsGroups.prepare(
      before,
      change.values,
      source,
    );
    if (change.groupId == 'repeater' && change.values.isNotEmpty) {
      final enabled = change.values['enabled'];
      if (enabled is! bool || info.repeatEnabled == null) {
        throw ArgumentError('Ungültiger Repeater-Modus.');
      }
      final self = MeshCoreProtocol.parseSelfInfo(
        await _commands!.send(
          MeshCoreProtocol.appStart(),
          responses: {MeshCoreProtocol.selfInfo},
        ),
      );
      _checkSession(generation);
      if (enabled) {
        final allowed = await _commands!.send([0x3c], responses: {0x1a});
        _checkSession(generation);
        MeshCoreSettingsGroups.require(allowed, 0x1a, 1);
        if ((allowed.length - 1) % 8 != 0) {
          throw const FormatException('Ungültige Repeater-Frequenzbereiche.');
        }
        final frequency = (self.frequency * 1000).round();
        final valid = [
          for (var offset = 1; offset + 7 < allowed.length; offset += 8)
            frequency >= MeshCoreSettingsGroups.uint32(allowed, offset) &&
                frequency <= MeshCoreSettingsGroups.uint32(allowed, offset + 4),
        ].any((value) => value);
        if (!valid) {
          throw ArgumentError(
            'Die aktuelle Frequenz ist für den MeshCore-Repeater-Modus nicht freigegeben.',
          );
        }
      }
      writes.add(
        MeshCoreProtocol.setRadioParameters(
          frequency: self.frequency,
          bandwidth: self.bandwidth,
          spreadingFactor: self.spreadingFactor,
          codingRate: self.codingRate,
          repeatEnabled: enabled,
        ),
      );
    }
    for (final write in writes) {
      _checkFrameLength(write);
    }
    var accepted = 0;
    try {
      for (final write in writes) {
        _checkSession(generation);
        await _commands!.send(write, responses: {MeshCoreProtocol.ok});
        accepted++;
        _checkSession(generation);
      }
      final (actual, _, _) = await _readSettingsGroupState(
        generation,
        change.groupId,
      );
      if (!MeshCoreSettingsGroups.matches(actual, change.values)) {
        throw StateError(
          'Das Gerät hat abweichende Einstellungen zurückgegeben. Bitte neu laden.',
        );
      }
      return SettingsWriteResult(
        status: SettingsWriteStatus.verified,
        description: 'Vom Gerät erneut gelesen und bestätigt.',
        document: actual,
      );
    } catch (error) {
      if (accepted > 0) {
        throw StateError(
          'MeshCore-Einstellungen konnten nicht vollständig geprüft werden; Änderungen können bereits wirksam sein. Bitte neu laden.',
        );
      }
      rethrow;
    }
  }

  Future<T> _settingsTask<T>(
    Future<T> Function() action, {
    bool mutation = false,
  }) async {
    if (!isReady || _commands == null || _settingsSession == null) {
      throw StateError('MeshCore ist noch nicht bereit.');
    }
    if (_settingsOperation != null) {
      throw StateError('MeshCore-Einstellungen werden bereits bearbeitet.');
    }
    final operation = _settingsOperation = Object();
    if (mutation) _settingsWriteOperation = operation;
    try {
      return await action();
    } finally {
      if (identical(_settingsOperation, operation)) _settingsOperation = null;
      if (identical(_settingsWriteOperation, operation)) {
        _settingsWriteOperation = null;
      }
    }
  }

  Future<RadioSettings> _readSettings(int generation) async {
    _checkSession(generation);
    final commands = _commands!;
    final self = MeshCoreProtocol.parseSelfInfo(
      await commands.send(
        MeshCoreProtocol.appStart(),
        responses: {MeshCoreProtocol.selfInfo},
      ),
    );
    _checkSession(generation);
    final info = MeshCoreProtocol.parseDeviceInfo(
      await commands.send(
        MeshCoreProtocol.queryDevice(),
        responses: {MeshCoreProtocol.deviceInfo},
      ),
    );
    _checkSession(generation);
    final gpsEnabled = await _readGpsEnabled(generation);
    final channels = <RadioChannelSettings>[];
    for (var index = 0; index < info.maxChannels; index++) {
      try {
        final frame = await commands.send(
          MeshCoreProtocol.getChannel(index),
          responses: {MeshCoreProtocol.channelInfo},
        );
        _checkSession(generation);
        final channel = MeshCoreProtocol.parseChannel(frame);
        if (channel.index != index) {
          throw const FormatException(
            'MeshCore hat einen unerwarteten Kanal zurückgegeben.',
          );
        }
        channels.add(
          RadioChannelSettings(
            index: index,
            name: channel.name,
            key: MeshCoreProtocol.parseChannelKey(frame),
            role: channel.isConfigured
                ? RadioChannelRole.primary
                : RadioChannelRole.disabled,
          ),
        );
      } on MeshCoreCommandException catch (error) {
        if (error.code != 2) rethrow;
        // Older firmware reports NOT_FOUND for unconfigured channel slots.
        channels.add(
          RadioChannelSettings(
            index: index,
            name: '',
            key: List.filled(16, 0),
            role: RadioChannelRole.disabled,
          ),
        );
      }
    }
    _checkSession(generation);
    _deviceInfo = info;
    _applySelfInfo(self);
    _channels
      ..clear()
      ..addAll(
        channels
            .where((channel) => channel.role != RadioChannelRole.disabled)
            .map(
              (channel) => RadioChannel(
                index: channel.index,
                privacy: ChannelPrivacy.meshcore(
                  name: channel.name,
                  key: channel.key,
                ),
                name: channel.name.isEmpty
                    ? 'Kanal ${channel.index}'
                    : channel.name,
                nameKind: channel.name.isEmpty
                    ? RadioChannelNameKind.fallback
                    : RadioChannelNameKind.custom,
              ),
            ),
      );
    _changed();
    return RadioSettings(
      sessionToken: _settingsSession!,
      deviceId: _deviceId!,
      name: self.name,
      groups: MeshCoreSettingsGroups.catalog(info),
      position: RadioPositionSettings(
        gpsEnabled: gpsEnabled,
        fixedPosition: gpsEnabled != true,
        latitude: self.latitude,
        longitude: self.longitude,
        sharePosition: self.advertLocationPolicy != 0,
      ),
      channels: channels,
      lora: RadioLoRaSettings(
        bandwidthKhz: self.bandwidth,
        spreadingFactor: self.spreadingFactor,
        codingRate: self.codingRate,
        frequencyMhz: self.frequency,
        txPower: self.txPower,
        maxTxPower: self.maxTxPower,
        pathHashSize: info.pathHashSize,
      ),
      publicKey: List.generate(
        32,
        (index) => int.parse(
          self.publicKey.substring(index * 2, index * 2 + 2),
          radix: 16,
        ),
      ),
    );
  }

  Future<bool?> _readGpsEnabled(int generation) async {
    _checkSession(generation);
    try {
      final frame = await _commands!.send(
        MeshCoreProtocol.getCustomVariables(),
        responses: {MeshCoreProtocol.customVars},
      );
      _checkSession(generation);
      return MeshCoreProtocol.parseGpsEnabled(frame);
    } on MeshCoreCommandException catch (error) {
      // Optional capability discovery must not break other settings on older
      // firmware which explicitly rejects this command as unsupported.
      if (error.code != 1) rethrow;
      _checkSession(generation);
      return null;
    } on FormatException {
      // A malformed optional variable value is not evidence of GPS hardware.
      _checkSession(generation);
      return null;
    }
  }

  @override
  Future<SettingsWriteResult> saveSettings(
    RadioSettingsChange change,
  ) => _settingsTask(() async {
    if (!identical(change.sessionToken, _settingsSession)) {
      throw StateError(
        'Die Verbindung hat sich geändert. Bitte Einstellungen neu laden.',
      );
    }
    final generation = _generation;
    final commands = _commands!;
    final writes = <List<int>>[];
    bool? preservedRepeat;
    MeshCoreSelfInfo? preservedOtherParams;
    switch (change) {
      case RadioSettingsGroupChange():
        return _saveSettingsGroup(change, generation);
      case RadioNameChange():
        if (change.shortName != null) {
          throw UnsupportedError(
            'MeshCore unterstützt keinen separaten Kurznamen.',
          );
        }
        writes.add(MeshCoreProtocol.setName(change.name));
      case RadioChannelChange():
        final channel = change.channel;
        if (channel.index < 0 ||
            channel.index >= (_deviceInfo?.maxChannels ?? 0)) {
          throw const FormatException('Ungültiger MeshCore-Kanal.');
        }
        if (channel.role == RadioChannelRole.secondary) {
          throw UnsupportedError(
            'MeshCore unterscheidet nicht zwischen primären und sekundären Kanälen.',
          );
        }
        writes.add(
          MeshCoreProtocol.setChannel(
            index: channel.index,
            name: channel.role == RadioChannelRole.disabled ? '' : channel.name,
            key: channel.role == RadioChannelRole.disabled
                ? List.filled(16, 0)
                : channel.key,
          ),
        );
      case RadioLoRaChange():
        final lora = change.lora;
        if (lora.frequencyMhz == null ||
            lora.region != null ||
            lora.usePreset ||
            lora.preset != null ||
            lora.frequencySlot != null ||
            lora.hopLimit != null ||
            lora.txEnabled != null) {
          throw const FormatException(
            'MeshCore verwendet Frequenz, Bandbreite, SF und Coding Rate.',
          );
        }
        // All input validation happens before the first mutating command.
        MeshCoreProtocol.setRadioParameters(
          frequency: lora.frequencyMhz!,
          bandwidth: lora.bandwidthKhz,
          spreadingFactor: lora.spreadingFactor,
          codingRate: lora.codingRate,
        );
        final pathCommand = lora.pathHashSize == null
            ? null
            : MeshCoreProtocol.setPathHashSize(lora.pathHashSize!);
        final powerCommand = lora.txPower == null
            ? null
            : MeshCoreProtocol.setTxPower(
                lora.txPower!,
                maximum: _self!.maxTxPower,
              );
        final info = MeshCoreProtocol.parseDeviceInfo(
          await commands.send(
            MeshCoreProtocol.queryDevice(),
            responses: {MeshCoreProtocol.deviceInfo},
          ),
        );
        _checkSession(generation);
        if (info.protocolVersion >= 9 && info.repeatEnabled == null) {
          throw const FormatException(
            'MeshCore hat den bestehenden Wiederholungsmodus nicht gemeldet; LoRa-Änderung abgebrochen.',
          );
        }
        if (pathCommand != null && info.pathHashSize == null) {
          throw const FormatException(
            'Diese MeshCore-Firmware unterstützt keine überprüfbare Pfadkennung.',
          );
        }
        _deviceInfo = info;
        preservedRepeat = info.repeatEnabled;
        writes.add(
          MeshCoreProtocol.setRadioParameters(
            frequency: lora.frequencyMhz!,
            bandwidth: lora.bandwidthKhz,
            spreadingFactor: lora.spreadingFactor,
            codingRate: lora.codingRate,
            repeatEnabled: info.repeatEnabled,
          ),
        );
        if (powerCommand != null && lora.txPower != _self!.txPower) {
          writes.add(powerCommand);
        }
        if (pathCommand != null && lora.pathHashSize != info.pathHashSize) {
          writes.add(pathCommand);
        }
      case RadioAdminKeysChange():
        throw UnsupportedError(
          'MeshCore Companion bietet keine Liste von Admin-Public-Keys an.',
        );
      case RadioPositionChange():
        final position = change.position;
        if (position.altitudeMeters != null ||
            position.smartEnabled != null ||
            position.smartMinimumDistanceMeters != null ||
            position.smartMinimumIntervalSeconds != null ||
            position.broadcastIntervalSeconds != null ||
            position.gpsUpdateIntervalSeconds != null) {
          throw UnsupportedError(
            'MeshCore Companion unterstützt diese Positionseinstellung nicht überprüfbar.',
          );
        }
        if (position.fixedPosition &&
            (position.latitude == null || position.longitude == null)) {
          throw const FormatException(
            'Feste MeshCore-Position benötigt Breiten- und Längengrad.',
          );
        }
        // Validate all coordinates before the first changing command.
        final coordinateCommand = position.fixedPosition
            ? MeshCoreProtocol.setAdvertPosition(
                latitude: position.latitude!,
                longitude: position.longitude!,
              )
            : null;
        final currentSelf = MeshCoreProtocol.parseSelfInfo(
          await commands.send(
            MeshCoreProtocol.appStart(),
            responses: {MeshCoreProtocol.selfInfo},
          ),
        );
        _checkSession(generation);
        final currentGps = await _readGpsEnabled(generation);
        if (position.gpsEnabled != null && currentGps == null) {
          throw UnsupportedError(
            'MeshCore hat keinen steuerbaren GPS-Empfänger gemeldet.',
          );
        }
        final effectiveGps = position.gpsEnabled ?? currentGps;
        if (position.fixedPosition == (effectiveGps == true)) {
          throw const FormatException(
            'Für eine feste MeshCore-Position muss Geräte-GPS ausgeschaltet sein.',
          );
        }
        preservedOtherParams = currentSelf;
        if (position.gpsEnabled != null && position.gpsEnabled != currentGps) {
          writes.add(MeshCoreProtocol.setGpsEnabled(position.gpsEnabled!));
        }
        if (coordinateCommand != null &&
            ((position.latitude! - currentSelf.latitude).abs() >= 0.0000005 ||
                (position.longitude! - currentSelf.longitude).abs() >=
                    0.0000005)) {
          writes.add(coordinateCommand);
        }
        if (position.sharePosition != null &&
            position.sharePosition != (currentSelf.advertLocationPolicy != 0)) {
          writes.add(
            MeshCoreProtocol.setAdvertLocationPolicy(
              current: currentSelf,
              sharePosition: position.sharePosition!,
            ),
          );
        }
    }
    for (final frame in writes) {
      _checkSession(generation);
      _checkFrameLength(frame);
    }
    if (change is RadioChannelChange) {
      final index = _channels.indexWhere(
        (channel) => channel.index == change.channel.index,
      );
      if (index >= 0) {
        final previous = _channels[index];
        _channels[index] = RadioChannel(
          index: previous.index,
          name: previous.name,
          nameKind: previous.nameKind,
          privacy: RadioChannelPrivacy.unknown,
        );
        _changed();
      }
    }
    var accepted = 0;
    try {
      for (final frame in writes) {
        await commands.send(frame, responses: {MeshCoreProtocol.ok});
        accepted++;
        _checkSession(generation);
      }
      final actual = await _readSettings(generation);
      if (!_matchesSettingsChange(change, actual) ||
          (preservedRepeat != null &&
              _deviceInfo?.repeatEnabled != preservedRepeat) ||
          (preservedOtherParams != null &&
              (_self?.manualAddContacts !=
                      preservedOtherParams.manualAddContacts ||
                  _self?.telemetryModes !=
                      preservedOtherParams.telemetryModes ||
                  _self?.multiAcks != preservedOtherParams.multiAcks))) {
        throw StateError(
          'MeshCore hat die Änderung nicht vollständig bestätigt. Bitte die neu gelesenen Einstellungen prüfen.',
        );
      }
      return SettingsWriteResult(
        status: SettingsWriteStatus.verified,
        description: 'Vom Funkgerät gespeichert und zurückgelesen.',
        settings: actual,
      );
    } catch (error) {
      // No rollback or automatic resend: a radio can accept a command and then
      // disconnect before verification. Never turn a transport ACK into success.
      if (accepted > 0) {
        throw StateError(
          'MeshCore-Einstellungen konnten nicht vollständig geprüft werden; Änderungen können bereits wirksam sein. Bitte neu laden. $error',
        );
      }
      rethrow;
    }
  }, mutation: true);

  bool _matchesSettingsChange(
    RadioSettingsChange change,
    RadioSettings actual,
  ) {
    switch (change) {
      case RadioSettingsGroupChange():
        return false;
      case RadioNameChange():
        return change.name == actual.name;
      case RadioChannelChange():
        final wanted = change.channel;
        final channel = actual.channels
            .where((entry) => entry.index == wanted.index)
            .firstOrNull;
        if (channel == null) return false;
        if (wanted.role == RadioChannelRole.disabled) {
          return channel.role == RadioChannelRole.disabled &&
              channel.name.isEmpty &&
              channel.key.every((byte) => byte == 0);
        }
        return channel.role == RadioChannelRole.primary &&
            channel.name == wanted.name &&
            listEquals(channel.key, wanted.key);
      case RadioLoRaChange():
        final wanted = change.lora;
        final radio = actual.lora;
        // Firmware stores these decimal values as floats, so its *1000 integer
        // readback can be one unit below the request due to representation.
        return (radio.frequencyMhz! - wanted.frequencyMhz!).abs() <= 0.0011 &&
            (radio.bandwidthKhz - wanted.bandwidthKhz).abs() <= 0.0011 &&
            radio.spreadingFactor == wanted.spreadingFactor &&
            radio.codingRate == wanted.codingRate &&
            (wanted.pathHashSize == null ||
                radio.pathHashSize == wanted.pathHashSize) &&
            (wanted.txPower == null || radio.txPower == wanted.txPower);
      case RadioAdminKeysChange():
        return false;
      case RadioPositionChange():
        final wanted = change.position;
        final position = actual.position;
        if (position == null ||
            position.fixedPosition != wanted.fixedPosition ||
            (wanted.gpsEnabled != null &&
                position.gpsEnabled != wanted.gpsEnabled) ||
            (wanted.sharePosition != null &&
                position.sharePosition != wanted.sharePosition)) {
          return false;
        }
        if (!wanted.fixedPosition) return true;
        return position.latitude != null &&
            position.longitude != null &&
            (position.latitude! - wanted.latitude!).abs() <= 0.00000051 &&
            (position.longitude! - wanted.longitude!).abs() <= 0.00000051;
    }
  }

  @override
  void setAppBackground(bool value) {
    if (_background == value) return;
    _background = value;
    _updatePolling();
    if (!value && isReady) _requestDrain(_generation);
  }

  void _updatePolling() {
    _poll?.cancel();
    _poll = null;
    if (_background || _disposed || !isReady) return;
    final generation = _generation;
    _poll = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _requestDrain(generation),
    );
  }

  @override
  Future<SendReceipt> sendText({
    required int channel,
    required String text,
    String? destination,
  }) => _sendText(channel: channel, text: text, destination: destination);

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
  }) async {
    if (!isReady || _commands == null || _self == null) {
      throw StateError('MeshCore ist noch nicht bereit.');
    }
    if (_settingsWriteOperation != null) {
      throw StateError(
        'MeshCore-Einstellungen werden bearbeitet. Bitte kurz warten.',
      );
    }
    final generation = _generation;
    final now = DateTime.now().toUtc();
    final List<int> command;
    if (destination != null) {
      if (!_nodes.containsKey(destination) || destination == _self!.publicKey) {
        throw StateError('MeshCore-Empfänger ist kein bekannter Kontakt.');
      }
      if (_nodes.keys
              .where((key) => key.startsWith(destination.substring(0, 12)))
              .length !=
          1) {
        throw StateError(
          'MeshCore-Empfänger ist anhand seines Schlüsselpräfixes nicht eindeutig.',
        );
      }
      command = MeshCoreProtocol.sendDirectText(
        publicKey: destination,
        text: text,
        timestamp: now,
      );
    } else {
      if (!_channels.any((entry) => entry.index == channel)) {
        throw StateError('Dieser MeshCore-Kanal ist nicht eingerichtet.');
      }
      command = MeshCoreProtocol.sendChannelText(
        channel: channel,
        text: text,
        timestamp: now,
        nodeName: _self!.name,
      );
    }
    // A companion command is one BLE frame. Splitting it would send malformed
    // commands; long-write reassembly is not supported by every device.
    _checkFrameLength(command);
    final delivery = destination == null
        ? null
        : _DirectDelivery('mc:$generation:${++_deliverySequence}');
    final key = _channelSecrets[channel];
    final channelReception = destination == null && key != null
        ? _ChannelReception(
            'mc:$generation:${++_deliverySequence}',
            MeshCoreReception.expectedChannelHash(
              command: command,
              nodeName: _self!.name,
              key: key,
            ),
          )
        : null;
    try {
      final response = await _commands!.send(
        command,
        canWrite: () {
          _checkSession(generation);
          if (isCurrent != null && !isCurrent()) return false;
          // Only the command actually leaving the serialized queue owns SENT.
          _activeDirectDelivery = delivery;
          if (channelReception != null) {
            _rememberChannelSend(channelReception);
          }
          return true;
        },
        responses: {
          destination == null
              ? MeshCoreProtocol.ok
              : MeshCoreProtocol.messageSent,
        },
      );
      _checkSession(generation);
      if (destination != null && response.length < 10) {
        final error = const FormatException(
          'Unvollständige MeshCore-Sendebestätigung.',
        );
        _fail(error, generation);
        throw error;
      }
      return SendReceipt(
        destination == null
            ? 'Vom Funkgerät angenommen; Kanalnachrichten haben keine Empfangsbestätigung.'
            : 'Vom Funkgerät angenommen; warte auf Empfangsbestätigung.',
        messageId: delivery?.trackable == true
            ? delivery!.messageId
            : channelReception?.trackable == true
            ? channelReception!.messageId
            : null,
      );
    } finally {
      if (identical(_activeDirectDelivery, delivery)) {
        _activeDirectDelivery = null;
      }
    }
  }

  void _rememberChannelSend(_ChannelReception reception) {
    final now = DateTime.now();
    _usedChannelHashes.removeWhere(
      (_, time) => now.difference(time) > const Duration(minutes: 10),
    );
    _pendingChannelReception.removeWhere(
      (_, pending) =>
          now.difference(pending.createdAt) > const Duration(minutes: 10),
    );
    final hash = reception.packetHash;
    if (_usedChannelHashes.containsKey(hash)) {
      _usedChannelHashes[hash] = now;
      _pendingChannelReception.remove(hash);
      return;
    }
    if (_usedChannelHashes.length >= 2048 ||
        (_channelCorrelationPausedUntil?.isAfter(now) ?? false)) {
      _channelCorrelationPausedUntil = now.add(const Duration(minutes: 10));
      return;
    }
    _usedChannelHashes[hash] = now;
    reception.trackable = true;
    _pendingChannelReception[hash] = reception;
  }

  void _acceptChannelRepeat(List<int> frame) {
    final repeat = MeshCoreReception.parse(frame);
    if (repeat == null) return;
    final reception = _pendingChannelReception[repeat.packetHash];
    if (reception == null ||
        DateTime.now().difference(reception.createdAt) >
            const Duration(minutes: 10) ||
        reception.paths.length >= 1000 ||
        !reception.paths.add(repeat.path)) {
      return;
    }
    _receptionEvidence.add(
      RadioReceptionEvidence(
        messageId: reception.messageId,
        repeatCount: reception.paths.length,
      ),
    );
  }

  void _rememberExpectedAck(List<int> frame) {
    final delivery = _activeDirectDelivery;
    final hash = MeshCoreProtocol.expectedAck(frame);
    if (delivery == null || delivery.registered || hash == null) return;
    delivery.registered = true;
    if (hash == 0) return;
    final now = DateTime.now();
    _usedDeliveryHashes.removeWhere(
      (_, time) => now.difference(time) > const Duration(minutes: 10),
    );
    _pendingDelivery.removeWhere((_, pending) {
      final expired =
          now.difference(pending.createdAt) > const Duration(minutes: 10);
      if (expired) pending.timer?.cancel();
      return expired;
    });
    if (_usedDeliveryHashes.containsKey(hash)) {
      _usedDeliveryHashes[hash] = now;
      // Identical text/timestamp or a collision is ambiguous. Do not assign a
      // late ACK from the previous send to either candidate.
      _pendingDelivery.remove(hash)?.timer?.cancel();
      return;
    }
    // Refuse new correlation on overflow instead of forgetting tombstones and
    // risking a false confirmation. Normal LoRa rates stay far below this.
    if (_usedDeliveryHashes.length >= 2048 ||
        (_deliveryCorrelationPausedUntil?.isAfter(now) ?? false)) {
      _deliveryCorrelationPausedUntil = now.add(const Duration(minutes: 10));
      return;
    }
    _usedDeliveryHashes[hash] = now;
    delivery.trackable = true;
    _pendingDelivery[hash] = delivery;
    final timeout = MeshCoreProtocol.suggestedAckTimeout(frame);
    if (timeout != null && timeout > Duration.zero) {
      delivery.timer = Timer(timeout, () {
        if (_disposed || !identical(_pendingDelivery[hash], delivery)) return;
        _deliveryTimeouts.add(
          RadioDeliveryTimeout(messageId: delivery.messageId),
        );
      });
    }
  }

  void _acceptDeliveryAck(List<int> frame) {
    final hash = MeshCoreProtocol.confirmedAck(frame);
    if (hash == null || hash == 0) return;
    final delivery = _pendingDelivery.remove(hash);
    delivery?.timer?.cancel();
    if (delivery == null ||
        DateTime.now().difference(delivery.createdAt) >
            const Duration(minutes: 10)) {
      return;
    }
    _deliveryAcks.add(RadioDeliveryAck(messageId: delivery.messageId));
  }

  Future<void> _write(List<int> frame, int generation) async {
    _checkSession(generation);
    _checkFrameLength(frame);
    final configuring = _status == RadioStatus.configuring;
    if (configuring && frame.isNotEmpty) {
      _diagnostics.add(
        'GATT write: command=0x${frame[0].toRadixString(16).padLeft(2, '0')}, '
        'bytes=${frame.length}, MTU=${_device!.mtuNow}',
      );
    }
    if (frame.length > 1 && frame[0] == 0x20) {
      _channelSecrets.remove(frame[1]);
    }
    await _rx!.write(
      frame,
      withoutResponse: false,
      allowLongWrite: false,
      timeout: 30,
    );
    _checkSession(generation);
    if (configuring) _diagnostics.add('GATT write completed');
  }

  void _checkFrameLength(List<int> frame) {
    final payloadLimit = (_device?.mtuNow ?? 23) - 3;
    if (frame.length > payloadLimit) {
      throw StateError(
        'Bluetooth erlaubt aktuell $payloadLimit Bytes je Befehl; '
        'bitte Nachricht kürzen oder erneut verbinden.',
      );
    }
  }

  void _onFrame(List<int> frame, int generation) {
    if (generation != _generation || frame.isEmpty) return;
    if (_status == RadioStatus.configuring &&
        frame[0] != MeshCoreProtocol.contact &&
        frame[0] != MeshCoreProtocol.newAdvert) {
      _diagnostics.add(
        'GATT notification: type=0x${frame[0].toRadixString(16).padLeft(2, '0')}, '
        'bytes=${frame.length}'
        '${frame[0] == MeshCoreProtocol.error && frame.length > 1 ? ', errorCode=${frame[1]}' : ''}',
      );
    }
    try {
      if (frame[0] == MeshCoreProtocol.messageSent) {
        _rememberExpectedAck(frame);
      } else if (frame[0] == MeshCoreProtocol.sendConfirmed) {
        _acceptDeliveryAck(frame);
      } else if (frame[0] == 0x88) {
        _acceptChannelRepeat(frame);
      } else if (frame[0] == MeshCoreProtocol.channelInfo &&
          frame.length >= 50) {
        final channel = MeshCoreProtocol.parseChannel(frame);
        if (channel.isConfigured) {
          _channelSecrets[channel.index] = MeshCoreProtocol.parseChannelKey(
            frame,
          );
        } else {
          _channelSecrets.remove(channel.index);
        }
      } else if (frame[0] == MeshCoreProtocol.messageWaiting) {
        _requestDrain(generation);
      } else if (frame[0] == MeshCoreProtocol.newAdvert) {
        _updateContact(frame);
      } else if (frame[0] == MeshCoreProtocol.contactDeleted &&
          frame.length >= 33) {
        _removeContact(_contactId(frame.sublist(1, 33)));
      } else if (frame[0] == MeshCoreProtocol.contactsFull) {
        _lastError =
            'MeshCore-Kontaktspeicher ist voll. Neue Kontakte wurden nicht übernommen.';
        _changed();
      } else if (frame[0] == MeshCoreProtocol.advert && frame.length >= 33) {
        _refreshContact(frame.sublist(1, 33), generation);
      }
      _commands?.accept(frame);
    } catch (error) {
      _fail(error, generation);
    }
  }

  void _updateContact(List<int> frame) {
    final contact = MeshCoreProtocol.parseContact(frame);
    if (frame[0] == MeshCoreProtocol.newAdvert) {
      _deletedContacts.remove(contact.publicKey);
    } else if (_deletedContacts.contains(contact.publicKey)) {
      return;
    }
    _contactRevisions[contact.publicKey] =
        (_contactRevisions[contact.publicKey] ?? 0) + 1;
    _nodes[contact.publicKey] = RadioNode(
      id: contact.publicKey,
      name: contact.name.isEmpty
          ? contact.publicKey.substring(0, 8)
          : contact.name,
      shortName: contact.publicKey.substring(0, 8),
      lastSeen: contact.lastSeen,
      latitude: contact.latitude,
      longitude: contact.longitude,
    );
    _changed();
  }

  String _contactId(List<int> publicKey) =>
      publicKey.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();

  void _removeContact(String id) {
    if (id == _self?.publicKey) return;
    _contactRevisions[id] = (_contactRevisions[id] ?? 0) + 1;
    _deletedContacts.add(id);
    if (_nodes.remove(id) != null) _changed();
  }

  Future<void> _refreshContact(List<int> publicKey, int generation) async {
    if (!isReady || _commands == null) return;
    final key = _contactId(publicKey);
    if (!_refreshingContacts.add(key)) return;
    final revision = _contactRevisions[key] ?? 0;
    try {
      final frame = await _commands!.send(
        [0x1e, ...publicKey],
        responses: {MeshCoreProtocol.contact},
      );
      _checkSession(generation);
      if ((_contactRevisions[key] ?? 0) != revision) return;
      if (MeshCoreProtocol.parseContact(frame).publicKey != key) {
        throw const FormatException(
          'MeshCore-Kontaktantwort passt nicht zur Anfrage.',
        );
      }
      _updateContact(frame);
    } on MeshCoreCommandException catch (error) {
      if (error.code == 2) {
        if (generation == _generation &&
            (_contactRevisions[key] ?? 0) == revision) {
          _removeContact(key);
        }
      } else {
        _fail(error, generation);
      }
    } catch (error) {
      _fail(error, generation);
    } finally {
      if (generation == _generation) _refreshingContacts.remove(key);
    }
  }

  void _requestDrain(int generation) {
    if (generation != _generation) return;
    _drainRequested = true;
    if (isReady && !_draining) unawaited(_drain(generation));
  }

  Future<void> _drain(int generation) async {
    _draining = true;
    try {
      var count = 0;
      do {
        _drainRequested = false;
        while (generation == _generation && isReady && count++ < 256) {
          final frame = await _commands!.send(
            MeshCoreProtocol.syncNextMessage(),
            responses: MeshCoreProtocol.syncResponseTypes,
          );
          _checkSession(generation);
          if (frame[0] == MeshCoreProtocol.noMoreMessages) break;
          final message = MeshCoreProtocol.parseMessage(frame);
          if (message != null && message.text.isNotEmpty) _emitMessage(message);
        }
      } while (_drainRequested && count < 256);
    } catch (error) {
      _fail(error, generation);
    } finally {
      if (generation == _generation) _draining = false;
    }
  }

  void _emitMessage(MeshCoreIncoming message) {
    final isDirect = message.senderPrefix != null;
    final matchingNodes = isDirect
        ? _nodes.values
              .where((node) => node.id.startsWith(message.senderPrefix!))
              .toList()
        : <RadioNode>[];
    final node = matchingNodes.length == 1 ? matchingNodes.single : null;
    var sender = node?.name ?? message.senderPrefix ?? 'MeshCore';
    var body = message.text;
    if (!isDirect) {
      final separator = body.indexOf(': ');
      if (separator > 0) {
        sender = body.substring(0, separator);
        body = body.substring(separator + 2);
      }
    }
    _messages.add(
      RadioMessage(
        // Include the original body and timestamp; SNR/path are not identity.
        id: '${message.channel}:${message.senderPrefix}:${message.timestamp.millisecondsSinceEpoch}:${message.text}',
        sender: sender,
        senderId: node?.id ?? message.senderPrefix,
        recipientId: isDirect ? _self?.publicKey : null,
        channel: message.channel ?? 0,
        text: body,
        receivedAt: message.timestamp,
        isDirect: isDirect,
      ),
    );
  }

  void _checkSession(int generation) {
    if (_disposed || generation != _generation || _device == null) {
      throw StateError('MeshCore-Verbindung wurde beendet.');
    }
  }

  void _observeConnectionDiagnostics(BluetoothDevice device, int generation) {
    var initial = true;
    _diagnosticConnection = device.connectionState.listen(
      (state) {
        if (_disposed || generation != _generation) return;
        final wasInitial = initial;
        initial = false;
        _diagnostics.add(
          'Connection state: ${state.name}${wasInitial ? ' (initial cached state)' : ''}',
        );
        if (!wasInitial && state == BluetoothConnectionState.disconnected) {
          _recordDisconnectReason(device);
        }
      },
      onError: (Object error) {
        if (!_disposed && generation == _generation) {
          _diagnostics.failure(error, context: 'BLE connection state stream');
        }
      },
    );
    _diagnosticAdapter = _diagnosticAdapterStates?.call().listen(
      (state) {
        if (!_disposed && generation == _generation) {
          _diagnostics.add('Bluetooth adapter: ${state.name}');
        }
      },
      onError: (Object error) {
        if (!_disposed && generation == _generation) {
          _diagnostics.failure(
            error,
            context: 'Bluetooth adapter state stream',
          );
        }
      },
    );
    _diagnosticWait = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!_disposed && generation == _generation && !isReady) {
        _diagnostics.add('Still waiting: ${_diagnostics.currentStep}');
      }
    });
  }

  void _recordDisconnectReason(BluetoothDevice device) {
    final reason = device.disconnectReason;
    _diagnostics.add(
      reason == null
          ? 'Native disconnect: no reason provided by the operating system'
          : 'Native disconnect: platform=${reason.platform}, '
                'code=${reason.code}, description=${reason.description}',
    );
  }

  void _recordConnectionFailure(Object error, BluetoothDevice device) {
    _diagnostics.failure(error);
    if (device.isDisconnected) _recordDisconnectReason(device);
  }

  void _fail(Object error, int generation) {
    if (generation != _generation || _disposed) return;
    final device = _device;
    if (device != null) _recordConnectionFailure(error, device);
    ++_generation;
    _lastError = error.toString();
    _status = RadioStatus.error;
    _releaseInBackground();
    _changed();
  }

  void _releaseInBackground() {
    final generation = _generation;
    unawaited(
      _release().catchError((Object error) {
        if (!_disposed && generation != _generation) return;
        _diagnostics.failure(error, context: 'Background connection cleanup');
        _lastError = 'Bluetooth konnte nicht getrennt werden: $error';
        _status = RadioStatus.error;
        _changed();
      }),
    );
  }

  Future<void> _release() {
    for (final delivery in _pendingDelivery.values) {
      delivery.timer?.cancel();
    }
    _pendingDelivery.clear();
    _pendingChannelReception.clear();
    _channelSecrets.clear();
    _activeDirectDelivery = null;
    _settingsSession = null;
    _settingsOperation = null;
    _settingsWriteOperation = null;
    final pending = _pending;
    pending?.cancel();
    _pending = null;
    _poll?.cancel();
    _poll = null;
    _diagnosticWait?.cancel();
    _diagnosticWait = null;
    _commands?.close();
    _commands = null;
    _rx = null;
    _draining = false;
    _drainRequested = false;
    _refreshingContacts.clear();
    _contactRevisions.clear();
    _deletedContacts.clear();
    final notifications = _notifications;
    final connection = _connection;
    final servicesReset = _servicesReset;
    final diagnosticConnection = _diagnosticConnection;
    final diagnosticAdapter = _diagnosticAdapter;
    final device = _device;
    if (device != null) {
      final id = device.remoteId.str;
      _pendingDisconnects[id] = device;
      if (pending != null) _pendingConnectionCancellations.add(id);
    }
    _notifications = null;
    _connection = null;
    _servicesReset = null;
    _diagnosticConnection = null;
    _diagnosticAdapter = null;
    _device = null;
    // A reconnect must wait for an earlier failed session's disconnect too.
    final released = _teardown.then((_) async {
      await pending?.registrationSettled;
      await notifications?.cancel();
      await connection?.cancel();
      await servicesReset?.cancel();
      await diagnosticConnection?.cancel();
      await diagnosticAdapter?.cancel();
      for (final entry in _pendingDisconnects.entries.toList()) {
        try {
          await entry.value.disconnect(queue: false);
        } catch (_) {
          // Keep the native handle for retry while the peripheral is connected.
          // Only suppress errors if the native state confirms it is gone.
          if (!entry.value.isDisconnected ||
              _pendingConnectionCancellations.contains(entry.key)) {
            rethrow;
          }
        }
        if (!entry.value.isDisconnected) {
          throw StateError(
            'MeshCore-Gerät ist weiterhin über Bluetooth verbunden.',
          );
        }
        _pendingDisconnects.remove(entry.key);
        _pendingConnectionCancellations.remove(entry.key);
      }
    });
    // A failed attempt must not poison subsequent cleanup/reconnect attempts.
    _teardown = released.then<void>((_) {}, onError: (Object _) {});
    return released;
  }

  @override
  Future<void> disconnect() async {
    final generation = ++_generation;
    if (_diagnostics.startedAt != null) {
      _diagnostics.add('Disconnect / cancel pending connection requested');
    }
    try {
      await _release();
    } catch (error) {
      if (generation == _generation && !_disposed) {
        _diagnostics.failure(error, context: 'Disconnect cleanup');
        _status = RadioStatus.error;
        _lastError = 'Bluetooth konnte nicht getrennt werden: $error';
        _changed();
      }
      rethrow;
    }
    if (generation != _generation || _disposed) return;
    _status = RadioStatus.disconnected;
    _deviceId = null;
    _lastError = null;
    _summary = null;
    _self = null;
    _deviceInfo = null;
    _channels.clear();
    _nodes.clear();
    _changed();
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    ++_generation;
    _releaseInBackground();
    _diagnostics.dispose();
    unawaited(_messages.close());
    unawaited(_deliveryAcks.close());
    unawaited(_receptionEvidence.close());
    unawaited(_deliveryTimeouts.close());
    super.dispose();
  }
}

class _DirectDelivery {
  _DirectDelivery(this.messageId);
  final String messageId;
  final DateTime createdAt = DateTime.now();
  bool registered = false;
  bool trackable = false;
  Timer? timer;
}

class _ChannelReception {
  _ChannelReception(this.messageId, this.packetHash);

  final String messageId;
  final String packetHash;
  final DateTime createdAt = DateTime.now();
  final Set<String> paths = {};
  bool trackable = false;
}
