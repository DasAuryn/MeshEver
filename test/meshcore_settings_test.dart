import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/radio/meshcore_protocol.dart';
import 'package:meshever/radio/meshcore_reception.dart';
import 'package:meshever/radio/meshcore_radio.dart';
import 'package:meshever/radio/radio_settings.dart';
import 'package:meshever/radio/radio_endpoint.dart';

/// Exercises the real adapter and command queue against a companion wire peer.
class _Companion extends BluetoothDevice {
  _Companion() : super(remoteId: const DeviceIdentifier('settings-radio')) {
    tx = _Characteristic(this, MeshCoreProtocol.txUuid);
    rx = _Characteristic(this, MeshCoreProtocol.rxUuid);
  }

  late final _Characteristic rx;
  late final _Characteristic tx;
  final notifications = StreamController<List<int>>.broadcast(sync: true);
  final connections = StreamController<BluetoothConnectionState>.broadcast(
    sync: true,
  );
  final writes = <List<int>>[];
  final channelNames = ['Public', 'Team'];
  final channelKeys = [List.filled(16, 1), List.filled(16, 2)];
  @override
  String name = 'Companion';
  int frequency = 869525;
  int bandwidth = 250000;
  int sf = 11;
  int cr = 5;
  int power = 20;
  bool repeat = true;
  bool connected = false;
  bool ignoreMutation = false;
  bool omitRepeatState = false;
  bool ignoreRepeat = false;
  int protocolVersion = 9;
  int pathHashMode = 0;
  bool omitPathHash = false;
  bool ignorePathHash = false;
  int latitude = 52520008;
  int longitude = 13404954;
  int multiAcks = 4;
  int advertLocationPolicy = 1;
  int telemetryModes = 0x26;
  int manualAddContacts = 1;
  bool? gpsEnabled = false;
  bool unsupportedCustomVars = false;
  String? customVariables;
  bool corruptOtherParams = false;
  int ackHash = 0x12345678;
  int ackTimeoutMillis = 5000;
  int? rejectCommand;
  int? dropOnCommand;
  int? holdCommand;
  Completer<void>? heldWrite;
  List<int>? heldReply;

  @override
  int get mtuNow => 185;
  @override
  bool get isConnected => connected;
  @override
  bool get isDisconnected => !connected;
  @override
  Stream<BluetoothConnectionState> get connectionState => connections.stream;
  @override
  Stream<void> get onServicesReset => const Stream.empty();
  @override
  Future<void> connect({
    Duration timeout = const Duration(seconds: 35),
    int? mtu = 512,
    bool autoConnect = false,
  }) async {
    connected = true;
  }

  @override
  Future<void> disconnect({
    int timeout = 35,
    bool queue = true,
    int androidDelay = 2000,
  }) async {
    connected = false;
  }

  @override
  Future<List<BluetoothService>> discoverServices({
    bool subscribeToServicesChanged = true,
    int timeout = 15,
  }) async => [
    _Service([rx, tx]),
  ];

  Future<void> write(List<int> frame) async {
    writes.add(List.of(frame));
    if (dropOnCommand == frame[0]) {
      connected = false;
      connections.add(BluetoothConnectionState.disconnected);
      return;
    }
    final reply = rejectCommand == frame[0]
        ? [MeshCoreProtocol.error, 6]
        : _reply(frame);
    if (holdCommand == frame[0]) {
      heldWrite = Completer<void>();
      heldReply = reply;
      await heldWrite!.future;
      return;
    }
    notifications.add(reply);
  }

  List<int> _reply(List<int> frame) {
    final data = ByteData.sublistView(Uint8List.fromList(frame));
    switch (frame[0]) {
      case 1:
        final result = Uint8List(58 + utf8.encode(name).length);
        final view = ByteData.sublistView(result);
        result[0] = MeshCoreProtocol.selfInfo;
        result[2] = power & 0xff;
        result[3] = 22;
        result.fillRange(4, 36, 3);
        view.setInt32(36, latitude, Endian.little);
        view.setInt32(40, longitude, Endian.little);
        result[44] = multiAcks;
        result[45] = advertLocationPolicy;
        result[46] = telemetryModes;
        result[47] = manualAddContacts;
        view.setUint32(48, frequency, Endian.little);
        view.setUint32(52, bandwidth, Endian.little);
        result[56] = sf;
        result[57] = cr;
        result.setRange(58, result.length, utf8.encode(name));
        return result;
      case 4:
        return [MeshCoreProtocol.contactsEnd, 0, 0, 0, 0];
      case 2:
        final response = ByteData(10)
          ..setUint8(0, MeshCoreProtocol.messageSent)
          ..setUint8(1, 1)
          ..setUint32(2, ackHash, Endian.little)
          ..setUint32(6, ackTimeoutMillis, Endian.little);
        return response.buffer.asUint8List();
      case 3:
        return [MeshCoreProtocol.ok];
      case 8:
        if (!ignoreMutation) name = utf8.decode(frame.sublist(1));
        return [MeshCoreProtocol.ok];
      case 10:
        return [MeshCoreProtocol.noMoreMessages];
      case 11:
        if (!ignoreMutation) {
          frequency = data.getUint32(1, Endian.little);
          bandwidth = data.getUint32(5, Endian.little);
          sf = frame[9];
          cr = frame[10];
          repeat = !ignoreRepeat && frame.length > 11 && frame[11] != 0;
        }
        return [MeshCoreProtocol.ok];
      case 12:
        if (!ignoreMutation) power = frame[1].toSigned(8);
        return [MeshCoreProtocol.ok];
      case 14:
        if (!ignoreMutation) {
          latitude = data.getInt32(1, Endian.little);
          longitude = data.getInt32(5, Endian.little);
        }
        return [MeshCoreProtocol.ok];
      case 38:
        if (!ignoreMutation) {
          manualAddContacts = corruptOtherParams ? 0 : frame[1];
          telemetryModes = frame[2];
          advertLocationPolicy = frame[3];
          multiAcks = frame[4];
        }
        return [MeshCoreProtocol.ok];
      case 40:
        if (unsupportedCustomVars) return [MeshCoreProtocol.error, 1];
        return [
          MeshCoreProtocol.customVars,
          ...utf8.encode(
            customVariables ??
                (gpsEnabled == null ? '' : 'gps:${gpsEnabled! ? 1 : 0}'),
          ),
        ];
      case 41:
        if (gpsEnabled == null) return [MeshCoreProtocol.error, 6];
        final setting = utf8.decode(frame.sublist(1));
        if (!ignoreMutation) {
          if (setting == 'gps:1') gpsEnabled = true;
          if (setting == 'gps:0') gpsEnabled = false;
        }
        return [MeshCoreProtocol.ok];
      case 22:
        final result = List.filled(protocolVersion >= 10 ? 82 : 81, 0);
        result[0] = MeshCoreProtocol.deviceInfo;
        result[1] = protocolVersion;
        result[3] = 2;
        result[80] = repeat ? 1 : 0;
        if (result.length >= 82) result[81] = pathHashMode;
        if (omitPathHash) return result.sublist(0, 81);
        return omitRepeatState ? result.sublist(0, 80) : result;
      case 61:
        if (!ignoreMutation && !ignorePathHash) pathHashMode = frame[2];
        return [MeshCoreProtocol.ok];
      case 31:
        final slot = frame[1];
        if (slot >= 2) return [MeshCoreProtocol.error, 2];
        final nameBytes = utf8.encode(channelNames[slot]);
        return [
          MeshCoreProtocol.channelInfo,
          slot,
          ...nameBytes,
          ...List.filled(32 - nameBytes.length, 0),
          ...channelKeys[slot],
        ];
      case 32:
        final slot = frame[1];
        if (slot >= 2) return [MeshCoreProtocol.error, 2];
        if (!ignoreMutation) {
          channelNames[slot] = utf8.decode(
            frame.sublist(2, 34).takeWhile((byte) => byte != 0).toList(),
          );
          channelKeys[slot] = frame.sublist(34, 50);
        }
        return [MeshCoreProtocol.ok];
      default:
        throw StateError('Unexpected wire command ${frame[0]}');
    }
  }

  Future<void> close() async {
    if (heldWrite != null && !heldWrite!.isCompleted) heldWrite!.complete();
    await notifications.close();
    await connections.close();
  }
}

class _Service implements BluetoothService {
  _Service(this.characteristics);
  @override
  final List<BluetoothCharacteristic> characteristics;
  @override
  Guid get uuid => Guid(MeshCoreProtocol.serviceUuid);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Characteristic extends BluetoothCharacteristic {
  _Characteristic(this.peer, String uuid)
    : super(
        remoteId: peer.remoteId,
        serviceUuid: Guid(MeshCoreProtocol.serviceUuid),
        characteristicUuid: Guid(uuid),
      );
  final _Companion peer;
  @override
  CharacteristicProperties get properties =>
      const CharacteristicProperties(write: true, notify: true);
  @override
  Stream<List<int>> get onValueReceived => peer.notifications.stream;
  @override
  Future<bool> setNotifyValue(
    bool notify, {
    int timeout = 15,
    bool forceIndications = false,
  }) async => true;
  @override
  Future<void> write(
    List<int> value, {
    bool withoutResponse = false,
    bool allowLongWrite = false,
    int timeout = 15,
  }) => peer.write(value);
}

void main() {
  late _Companion peer;
  late MeshCoreRadio radio;
  setUp(() async {
    peer = _Companion();
    radio = MeshCoreRadio(deviceFactory: (_) => peer);
    await radio.connect(peer.remoteId.str, name: 'Test');
  });
  tearDown(() async {
    await radio.disconnect();
    radio.dispose();
    await peer.close();
  });

  String addContact() {
    final frame = List.filled(148, 0);
    frame[0] = MeshCoreProtocol.newAdvert;
    frame.fillRange(1, 33, 4);
    frame.setRange(100, 104, utf8.encode('Peer'));
    peer.notifications.add(frame);
    return List.filled(32, '04').join();
  }

  List<int> ackFrame(int hash) =>
      (ByteData(9)
            ..setUint8(0, MeshCoreProtocol.sendConfirmed)
            ..setUint32(1, hash, Endian.little)
            ..setUint32(5, 512, Endian.little))
          .buffer
          .asUint8List();

  test('firmware ACK deadline reports missing confirmation and accepts late ACK', () async {
    peer.ackTimeoutMillis = 20;
    final timeouts = <RadioDeliveryTimeout>[];
    final acks = <RadioDeliveryAck>[];
    final timeoutSub = radio.deliveryTimeouts.listen(timeouts.add);
    final ackSub = radio.deliveryAcks.listen(acks.add);
    final contact = addContact();
    final nextTimeout = radio.deliveryTimeouts.first;
    final receipt = await radio.sendText(channel: 0, text: 'Wait', destination: contact);
    expect(receipt.messageId, isNotNull);
    final timeout = await nextTimeout.timeout(const Duration(seconds: 1));
    expect(timeout.messageId, receipt.messageId);
    expect(radio.isReady, isTrue);
    expect(acks, isEmpty);
    peer.notifications.add(ackFrame(peer.ackHash));
    expect(acks.single.messageId, receipt.messageId);
    expect(timeouts, hasLength(1));
    expect(peer.writes.where((frame) => frame[0] == 2), hasLength(1));
    await timeoutSub.cancel();
    await ackSub.cancel();
  });

  test('received ACK cancels its firmware deadline', () async {
    peer.ackTimeoutMillis = 40;
    final timeouts = <RadioDeliveryTimeout>[];
    final subscription = radio.deliveryTimeouts.listen(timeouts.add);
    final contact = addContact();
    await radio.sendText(channel: 0, text: 'Fast', destination: contact);
    peer.notifications.add(ackFrame(peer.ackHash));
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(timeouts, isEmpty);
    await subscription.cancel();
  });

  test('disconnect cancels pending recipient confirmation deadline', () async {
    peer.ackTimeoutMillis = 40;
    final timeouts = <RadioDeliveryTimeout>[];
    final subscription = radio.deliveryTimeouts.listen(timeouts.add);
    final contact = addContact();
    await radio.sendText(channel: 0, text: 'Lost', destination: contact);
    await radio.disconnect();
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(timeouts, isEmpty);
    await subscription.cancel();
  });

  test(
    'direct local acceptance is unconfirmed until a matching radio ACK',
    () async {
      final acks = <RadioDeliveryAck>[];
      final subscription = radio.deliveryAcks.listen(acks.add);
      final receipt = await radio.sendText(
        channel: 0,
        text: 'Direct',
        destination: addContact(),
      );
      expect(receipt.messageId, isNotNull);
      expect(acks, isEmpty);
      peer.notifications.add(ackFrame(peer.ackHash + 1));
      peer.notifications.add(ackFrame(peer.ackHash).sublist(0, 8));
      expect(acks, isEmpty);
      expect(radio.isReady, isTrue);
      peer.notifications.add(ackFrame(peer.ackHash));
      peer.notifications.add(ackFrame(peer.ackHash));
      expect(acks.map((ack) => ack.messageId), [receipt.messageId]);
      await subscription.cancel();
    },
  );

  test(
    'ACK before native write completion still correlates to its receipt',
    () async {
      final acks = <RadioDeliveryAck>[];
      final subscription = radio.deliveryAcks.listen(acks.add);
      peer.holdCommand = 2;
      var finished = false;
      final sending = radio
          .sendText(channel: 0, text: 'Race', destination: addContact())
          .then((receipt) {
            finished = true;
            return receipt;
          });
      await Future<void>.delayed(Duration.zero);
      peer.notifications.add(peer.heldReply!);
      peer.notifications.add(ackFrame(peer.ackHash));
      expect(finished, isFalse);
      expect(acks, hasLength(1));
      peer.heldWrite!.complete();
      expect((await sending).messageId, acks.single.messageId);
      await subscription.cancel();
    },
  );

  test(
    'channel OK and unsolicited direct ACK do not confirm a group message',
    () async {
      final acks = <RadioDeliveryAck>[];
      final subscription = radio.deliveryAcks.listen(acks.add);
      final receipt = await radio.sendText(channel: 0, text: 'Group');
      peer.notifications.add(ackFrame(peer.ackHash));
      expect(receipt.messageId, isNotNull);
      expect(acks, isEmpty);
      await subscription.cancel();
    },
  );

  test('channel RF repeats are correlated and never become recipient ACKs', () async {
    final evidence = <RadioReceptionEvidence>[];
    final acks = <RadioDeliveryAck>[];
    final receptionSub = radio.receptionEvidence.listen(evidence.add);
    final ackSub = radio.deliveryAcks.listen(acks.add);
    final receipt = await radio.sendText(channel: 0, text: 'Channel echo');
    final command = peer.writes.lastWhere((frame) => frame[0] == 3);
    final payload = MeshCoreReception.expectedChannelPayload(
      command: command,
      nodeName: peer.name,
      key: peer.channelKeys[0],
    );
    final repeat = [0x88, 0xec, 0x90, 0x15, 1, 0xab, ...payload];
    peer.notifications.add(repeat);
    peer.notifications.add(repeat);
    peer.notifications.add([0x88, 0, 0, 0x15, 0x41, 0xcd, 0xef, ...payload]);
    expect(evidence.map((event) => event.messageId), [
      receipt.messageId,
      receipt.messageId,
    ]);
    expect(evidence.map((event) => event.repeatCount), [1, 2]);
    expect(acks, isEmpty);
    expect(radio.isReady, isTrue);
    await receptionSub.cancel();
    await ackSub.cancel();
  });

  test('RF repeats cannot be assigned to a different channel message', () async {
    final evidence = <RadioReceptionEvidence>[];
    final subscription = radio.receptionEvidence.listen(evidence.add);
    await radio.sendText(channel: 0, text: 'Own');
    final command = peer.writes.lastWhere((frame) => frame[0] == 3);
    for (final payload in [
      MeshCoreReception.expectedChannelPayload(
        command: [...command, 65],
        nodeName: peer.name,
        key: peer.channelKeys[0],
      ),
      MeshCoreReception.expectedChannelPayload(
        command: command,
        nodeName: peer.name,
        key: peer.channelKeys[1],
      ),
    ]) {
      peer.notifications.add([0x88, 0, 0, 0x15, 1, 0xab, ...payload]);
    }
    peer.notifications.add([0x88, 0, 0, 0x15, 0xff]);
    expect(evidence, isEmpty);
    expect(radio.isReady, isTrue);
    await subscription.cancel();
  });

  test('early RF repeat is associated before native channel write completes', () async {
    final evidence = <RadioReceptionEvidence>[];
    final subscription = radio.receptionEvidence.listen(evidence.add);
    peer.holdCommand = 3;
    final sending = radio.sendText(channel: 0, text: 'Race');
    await Future<void>.delayed(Duration.zero);
    final command = peer.writes.lastWhere((frame) => frame[0] == 3);
    final payload = MeshCoreReception.expectedChannelPayload(
      command: command,
      nodeName: peer.name,
      key: peer.channelKeys[0],
    );
    peer.notifications.add(peer.heldReply!);
    peer.notifications.add([0x88, 0, 0, 0x15, 1, 0xab, ...payload]);
    expect(evidence, hasLength(1));
    peer.heldWrite!.complete();
    expect((await sending).messageId, evidence.single.messageId);
    await subscription.cancel();
  });

  test('reconnection discards old channel repeat correlation', () async {
    final evidence = <RadioReceptionEvidence>[];
    final subscription = radio.receptionEvidence.listen(evidence.add);
    await radio.sendText(channel: 0, text: 'Before reconnect');
    final command = peer.writes.lastWhere((frame) => frame[0] == 3);
    final payload = MeshCoreReception.expectedChannelPayload(
      command: command,
      nodeName: peer.name,
      key: peer.channelKeys[0],
    );
    await radio.disconnect();
    await radio.connect('settings-radio', name: 'Companion');
    peer.notifications.add([0x88, 0, 0, 0x15, 1, 0xab, ...payload]);
    expect(evidence, isEmpty);
    await subscription.cancel();
  });

  test('reused ACK hash cannot confirm either ambiguous direct send', () async {
    final acks = <RadioDeliveryAck>[];
    final subscription = radio.deliveryAcks.listen(acks.add);
    final contact = addContact();
    await radio.sendText(channel: 0, text: 'First', destination: contact);
    final second = await radio.sendText(
      channel: 0,
      text: 'Second',
      destination: contact,
    );
    peer.notifications.add(ackFrame(peer.ackHash));
    expect(second.messageId, isNull);
    expect(acks, isEmpty);
    await subscription.cancel();
  });

  test(
    'reconnect clears pending delivery and rejects a reused old-session hash',
    () async {
      final acks = <RadioDeliveryAck>[];
      final subscription = radio.deliveryAcks.listen(acks.add);
      await radio.sendText(channel: 0, text: 'Old', destination: addContact());
      await radio.disconnect();
      await radio.connect(peer.remoteId.str, name: 'Again');
      peer.notifications.add(ackFrame(peer.ackHash));
      expect(acks, isEmpty);
      final second = await radio.sendText(
        channel: 0,
        text: 'New',
        destination: addContact(),
      );
      peer.notifications.add(ackFrame(peer.ackHash));
      expect(second.messageId, isNull);
      expect(acks, isEmpty);
      peer.ackHash++;
      final third = await radio.sendText(
        channel: 0,
        text: 'Fresh',
        destination: addContact(),
      );
      peer.notifications.add(ackFrame(peer.ackHash));
      expect(acks.single.messageId, third.messageId);
      await subscription.cancel();
    },
  );

  test(
    'position settings expose only reported hardware and supported controls',
    () async {
      peer.gpsEnabled = true;
      final settings = await radio.readSettings();
      final position = settings.position!;
      expect(position.gpsEnabled, isTrue);
      expect(position.fixedPosition, isFalse);
      expect(position.latitude, 52.520008);
      expect(position.longitude, 13.404954);
      expect(position.sharePosition, isTrue);
      expect(position.altitudeMeters, isNull);
      expect(position.smartEnabled, isNull);
      expect(position.gpsUpdateIntervalSeconds, isNull);
      expect(position.broadcastIntervalSeconds, isNull);
    },
  );

  test(
    'unsupported optional GPS discovery leaves other settings readable',
    () async {
      peer.unsupportedCustomVars = true;
      final settings = await radio.readSettings();
      expect(settings.position!.gpsEnabled, isNull);
      expect(settings.position!.sharePosition, isTrue);
      expect(settings.channels, hasLength(2));
      expect(radio.isReady, isTrue);
      peer.unsupportedCustomVars = false;
      peer.customVariables = 'gps:invalid';
      expect((await radio.readSettings()).position!.gpsEnabled, isNull);
    },
  );

  test(
    'fixed position disables GPS, preserves other fields and verifies all changes',
    () async {
      peer.gpsEnabled = true;
      final settings = await radio.readSettings();
      final result = await radio.saveSettings(
        RadioPositionChange(
          sessionToken: settings.sessionToken,
          position: const RadioPositionSettings(
            gpsEnabled: false,
            fixedPosition: true,
            latitude: -33.1234567,
            longitude: 151.6543214,
            sharePosition: false,
          ),
        ),
      );
      expect(result.status, SettingsWriteStatus.verified);
      expect(result.settings!.position!.gpsEnabled, isFalse);
      expect(result.settings!.position!.fixedPosition, isTrue);
      expect(result.settings!.position!.latitude, -33.123457);
      expect(result.settings!.position!.longitude, 151.654321);
      expect(result.settings!.position!.sharePosition, isFalse);
      expect(
        peer.writes
            .where((frame) => [14, 38, 41].contains(frame[0]))
            .map((frame) => frame[0]),
        [41, 14, 38],
      );
      expect(peer.writes.firstWhere((frame) => frame[0] == 38), [
        38,
        1,
        0x26,
        0,
        4,
      ]);
      expect(peer.manualAddContacts, 1);
      expect(peer.telemetryModes, 0x26);
      expect(peer.multiAcks, 4);
      expect(peer.writes.where((frame) => frame[0] == 7), isEmpty);
    },
  );

  test(
    'GPS enable verifies the variable without overwriting live coordinates',
    () async {
      final settings = await radio.readSettings();
      final result = await radio.saveSettings(
        RadioPositionChange(
          sessionToken: settings.sessionToken,
          position: const RadioPositionSettings(
            gpsEnabled: true,
            fixedPosition: false,
            sharePosition: true,
          ),
        ),
      );
      expect(result.settings!.position!.gpsEnabled, isTrue);
      expect(result.settings!.position!.fixedPosition, isFalse);
      expect(peer.writes.where((frame) => frame[0] == 14), isEmpty);
    },
  );

  test(
    'zero coordinates are valid and boards without GPS retain fixed position support',
    () async {
      peer.gpsEnabled = null;
      final settings = await radio.readSettings();
      final result = await radio.saveSettings(
        RadioPositionChange(
          sessionToken: settings.sessionToken,
          position: const RadioPositionSettings(
            fixedPosition: true,
            latitude: 0,
            longitude: 0,
            sharePosition: false,
          ),
        ),
      );
      expect(result.settings!.position!.latitude, 0);
      expect(result.settings!.position!.longitude, 0);
      expect(peer.writes.where((frame) => frame[0] == 41), isEmpty);
    },
  );

  test('unsupported GPS and intervals are rejected before mutation', () async {
    peer.gpsEnabled = null;
    final settings = await radio.readSettings();
    for (final position in [
      const RadioPositionSettings(gpsEnabled: true, fixedPosition: false),
      const RadioPositionSettings(
        fixedPosition: true,
        latitude: 1,
        longitude: 2,
        gpsUpdateIntervalSeconds: 30,
      ),
      const RadioPositionSettings(
        fixedPosition: true,
        latitude: 1,
        longitude: 2,
        smartEnabled: true,
      ),
    ]) {
      await expectLater(
        radio.saveSettings(
          RadioPositionChange(
            sessionToken: settings.sessionToken,
            position: position,
          ),
        ),
        throwsUnsupportedError,
      );
    }
    expect(
      peer.writes.where((frame) => [14, 38, 41].contains(frame[0])),
      isEmpty,
    );
  });

  test(
    'firmware OK is insufficient if GPS or hidden fields do not read back',
    () async {
      final settings = await radio.readSettings();
      peer.ignoreMutation = true;
      await expectLater(
        radio.saveSettings(
          RadioPositionChange(
            sessionToken: settings.sessionToken,
            position: const RadioPositionSettings(
              gpsEnabled: true,
              fixedPosition: false,
            ),
          ),
        ),
        throwsStateError,
      );
      peer.ignoreMutation = false;
      peer.corruptOtherParams = true;
      await expectLater(
        radio.saveSettings(
          RadioPositionChange(
            sessionToken: settings.sessionToken,
            position: const RadioPositionSettings(
              gpsEnabled: false,
              fixedPosition: true,
              latitude: 52.520008,
              longitude: 13.404954,
              sharePosition: false,
            ),
          ),
        ),
        throwsStateError,
      );
    },
  );

  test(
    'accepted position with failed readback reports possibly applied changes',
    () async {
      final settings = await radio.readSettings();
      peer.rejectCommand = 22;
      await expectLater(
        radio.saveSettings(
          RadioPositionChange(
            sessionToken: settings.sessionToken,
            position: const RadioPositionSettings(
              gpsEnabled: false,
              fixedPosition: true,
              latitude: 48,
              longitude: 11,
            ),
          ),
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'partial change',
            contains('bereits wirksam'),
          ),
        ),
      );
      expect(peer.latitude, 48000000);
      expect(radio.isReady, isTrue);
    },
  );

  test(
    'failed channel readback clears stale private bridge eligibility',
    () async {
      final before = await radio.readSettings();
      expect(radio.channels.first.privacy, RadioChannelPrivacy.private);
      peer.rejectCommand = 22; // Reject only the post-SET settings refresh.
      await expectLater(
        radio.saveSettings(
          RadioChannelChange(
            sessionToken: before.sessionToken,
            channel: RadioChannelSettings(
              index: 0,
              name: 'Now public',
              key: List.filled(16, 0),
            ),
          ),
        ),
        throwsStateError,
      );
      expect(peer.channelKeys[0], List.filled(16, 0));
      expect(radio.isReady, isTrue);
      expect(radio.channels.first.privacy, RadioChannelPrivacy.unknown);
      peer.rejectCommand = null;
      await radio.readSettings();
      expect(radio.channels.first.privacy, RadioChannelPrivacy.public);
    },
  );

  test('companion peer completes the production handshake', () {
    expect(radio.isReady, isTrue);
    expect(radio.displayName, 'Companion');
    expect(radio.channels, hasLength(2));
    expect(radio.nodes.single.latitude, 52.520008);
    expect(radio.nodes.single.longitude, 13.404954);
  });

  test(
    'reads actual radio values including channel keys without fabricated admin support',
    () async {
      final settings = await radio.readSettings();
      expect(settings.name, 'Companion');
      expect(settings.deviceId, peer.remoteId.str);
      expect(settings.channels, hasLength(2));
      expect(settings.channels[1].key, List.filled(16, 2));
      expect(settings.publicKey, List.filled(32, 3));
      expect(settings.adminKeys, isNull);
      expect(settings.lora.region, isNull);
      expect(settings.lora.presets, isEmpty);
      expect(settings.lora.frequencyMhz, 869.525);
      expect(settings.lora.maxTxPower, 22);
    },
  );

  test(
    'name is firmware acknowledged and read back before reporting saved',
    () async {
      final settings = await radio.readSettings();
      final result = await radio.saveSettings(
        RadioNameChange(sessionToken: settings.sessionToken, name: 'Brücke'),
      );
      expect(result.status, SettingsWriteStatus.verified);
      expect(result.settings!.name, 'Brücke');
      expect(radio.displayName, 'Brücke');
      expect(radio.nodes.single.name, 'Brücke');
      expect(peer.writes.where((frame) => frame[0] == 8), hasLength(1));
      expect(peer.channelKeys[1], List.filled(16, 2));
    },
  );

  test(
    'LoRa change keeps existing client repeat and applies signed power',
    () async {
      final settings = await radio.readSettings();
      final result = await radio.saveSettings(
        RadioLoRaChange(
          sessionToken: settings.sessionToken,
          lora: const RadioLoRaSettings(
            frequencyMhz: 868.3,
            bandwidthKhz: 125,
            spreadingFactor: 9,
            codingRate: 6,
            txPower: -5,
          ),
        ),
      );
      expect(result.status, SettingsWriteStatus.verified);
      expect(result.settings!.lora.frequencyMhz, 868.3);
      expect(result.settings!.lora.txPower, -5);
      expect(peer.repeat, isTrue);
      expect(peer.writes.lastWhere((frame) => frame[0] == 11).last, 1);
      expect(peer.channelKeys[0], List.filled(16, 1));
    },
  );

  RadioLoRaSettings presetValues({int? pathHashSize}) => RadioLoRaSettings(
    frequencyMhz: 910.525,
    bandwidthKhz: 62.5,
    spreadingFactor: 7,
    codingRate: 5,
    pathHashSize: pathHashSize,
  );

  test('community preset applies and verifies v10 path hash size', () async {
    peer.protocolVersion = 10;
    final settings = await radio.readSettings();
    expect(settings.lora.pathHashSize, 1);
    final result = await radio.saveSettings(
      RadioLoRaChange(
        sessionToken: settings.sessionToken,
        lora: presetValues(pathHashSize: 3),
      ),
    );
    expect(result.status, SettingsWriteStatus.verified);
    expect(result.settings!.lora.pathHashSize, 3);
    expect(result.settings!.lora.frequencyMhz, 910.525);
    expect(peer.writes.where((frame) => frame[0] == 61).single, [61, 0, 2]);
    expect(peer.repeat, isTrue);
  });

  test(
    'preset without a hash requirement preserves the current mode',
    () async {
      peer.protocolVersion = 10;
      peer.pathHashMode = 2;
      final settings = await radio.readSettings();
      await radio.saveSettings(
        RadioLoRaChange(
          sessionToken: settings.sessionToken,
          lora: presetValues(),
        ),
      );
      expect(peer.pathHashMode, 2);
      expect(peer.writes.where((frame) => frame[0] == 61), isEmpty);
    },
  );

  test(
    'hash-dependent preset cannot mutate unsupported or incomplete firmware',
    () async {
      for (final version in [9, 10]) {
        peer.protocolVersion = version;
        peer.omitPathHash = true;
        final settings = await radio.readSettings();
        expect(settings.lora.pathHashSize, isNull);
        final before = peer.writes.length;
        await expectLater(
          radio.saveSettings(
            RadioLoRaChange(
              sessionToken: settings.sessionToken,
              lora: presetValues(pathHashSize: 3),
            ),
          ),
          throwsFormatException,
        );
        expect(
          peer.writes.skip(before).where((f) => [11, 12, 61].contains(f[0])),
          isEmpty,
        );
      }
    },
  );

  test('ACK without the requested path hash readback is not success', () async {
    peer.protocolVersion = 10;
    peer.ignorePathHash = true;
    final settings = await radio.readSettings();
    await expectLater(
      radio.saveSettings(
        RadioLoRaChange(
          sessionToken: settings.sessionToken,
          lora: presetValues(pathHashSize: 3),
        ),
      ),
      throwsStateError,
    );
  });

  test(
    'channel update and deletion affect exactly the selected slot',
    () async {
      final settings = await radio.readSettings();
      final key = List.filled(16, 7);
      final result = await radio.saveSettings(
        RadioChannelChange(
          sessionToken: settings.sessionToken,
          channel: RadioChannelSettings(index: 1, name: 'Einsatz', key: key),
        ),
      );
      expect(result.settings!.channels[1].key, key);
      expect(radio.channels[1].name, 'Einsatz');
      expect(peer.channelNames[0], 'Public');
      expect(peer.channelKeys[0], List.filled(16, 1));
      final removed = await radio.saveSettings(
        RadioChannelChange(
          sessionToken: settings.sessionToken,
          channel: RadioChannelSettings(
            index: 1,
            name: '',
            key: const [],
            role: RadioChannelRole.disabled,
          ),
        ),
      );
      expect(removed.status, SettingsWriteStatus.verified);
      expect(removed.settings!.channels[1].role, RadioChannelRole.disabled);
      expect(radio.channels, hasLength(1));
    },
  );

  test('no mutation for invalid input or unsupported admin list', () async {
    final settings = await radio.readSettings();
    final before = peer.writes.length;
    await expectLater(
      radio.saveSettings(
        RadioLoRaChange(
          sessionToken: settings.sessionToken,
          lora: const RadioLoRaSettings(
            frequencyMhz: 869.525,
            bandwidthKhz: 250,
            spreadingFactor: 11,
            codingRate: 5,
            txPower: 25,
          ),
        ),
      ),
      throwsFormatException,
    );
    await expectLater(
      radio.saveSettings(
        RadioAdminKeysChange(
          sessionToken: settings.sessionToken,
          keys: [List.filled(32, 1)],
        ),
      ),
      throwsUnsupportedError,
    );
    expect(peer.writes.length, before);
  });

  test(
    'reconnect invalidates settings from the previous device session',
    () async {
      final settings = await radio.readSettings();
      await radio.disconnect();
      await radio.connect(peer.remoteId.str, name: 'Again');
      await expectLater(
        radio.saveSettings(
          RadioNameChange(
            sessionToken: settings.sessionToken,
            name: 'Wrong session',
          ),
        ),
        throwsStateError,
      );
      expect(peer.writes.where((frame) => frame[0] == 8), isEmpty);
    },
  );

  test(
    'firmware rejection is surfaced without claiming saved or retrying',
    () async {
      final settings = await radio.readSettings();
      peer.rejectCommand = 8;
      await expectLater(
        radio.saveSettings(
          RadioNameChange(
            sessionToken: settings.sessionToken,
            name: 'Rejected',
          ),
        ),
        throwsA(predicate((error) => error.toString().contains('abgelehnt'))),
      );
      expect(radio.displayName, 'Companion');
      expect(radio.isReady, isTrue);
      expect(peer.writes.where((frame) => frame[0] == 8), hasLength(1));
    },
  );

  test(
    'firmware OK with unchanged readback is not a successful save',
    () async {
      final settings = await radio.readSettings();
      peer.ignoreMutation = true;
      await expectLater(
        radio.saveSettings(
          RadioNameChange(sessionToken: settings.sessionToken, name: 'Ignored'),
        ),
        throwsA(
          predicate((error) => error.toString().contains('nicht vollständig')),
        ),
      );
      expect(radio.displayName, 'Companion');
    },
  );

  test(
    'disconnect while writing does not report saved or send another command',
    () async {
      final settings = await radio.readSettings();
      peer.dropOnCommand = 8;
      await expectLater(
        radio.saveSettings(
          RadioNameChange(sessionToken: settings.sessionToken, name: 'Dropped'),
        ),
        throwsStateError,
      );
      expect(radio.isReady, isFalse);
      expect(peer.writes.where((frame) => frame[0] == 8), hasLength(1));
    },
  );

  test(
    'LoRa save refuses to overwrite an unknown existing repeat mode',
    () async {
      final settings = await radio.readSettings();
      peer.omitRepeatState = true;
      await expectLater(
        radio.saveSettings(
          RadioLoRaChange(
            sessionToken: settings.sessionToken,
            lora: settings.lora,
          ),
        ),
        throwsFormatException,
      );
      expect(peer.writes.where((frame) => frame[0] == 11), isEmpty);
      expect(peer.repeat, isTrue);
    },
  );

  test('LoRa readback also verifies the preserved repeat mode', () async {
    final settings = await radio.readSettings();
    peer.ignoreRepeat = true;
    await expectLater(
      radio.saveSettings(
        RadioLoRaChange(
          sessionToken: settings.sessionToken,
          lora: settings.lora,
        ),
      ),
      throwsStateError,
    );
  });

  test(
    'partial LoRa save reports uncertainty and does not retry accepted parameters',
    () async {
      final settings = await radio.readSettings();
      peer.rejectCommand = 12;
      await expectLater(
        radio.saveSettings(
          RadioLoRaChange(
            sessionToken: settings.sessionToken,
            lora: const RadioLoRaSettings(
              frequencyMhz: 868.3,
              bandwidthKhz: 125,
              spreadingFactor: 9,
              codingRate: 6,
              txPower: 10,
            ),
          ),
        ),
        throwsA(
          predicate((error) => error.toString().contains('bereits wirksam')),
        ),
      );
      expect(peer.frequency, 868300);
      expect(peer.power, 20);
      expect(peer.writes.where((frame) => frame[0] == 11), hasLength(1));
      expect(peer.writes.where((frame) => frame[0] == 12), hasLength(1));
      peer.rejectCommand = null;
      final actual = await radio.readSettings();
      expect(actual.lora.frequencyMhz, 868.3);
      expect(actual.lora.txPower, 20);
    },
  );

  test(
    'readback waits for both firmware response and native write completion',
    () async {
      final settings = await radio.readSettings();
      peer.holdCommand = 8;
      var completed = false;
      final save = radio
          .saveSettings(
            RadioNameChange(sessionToken: settings.sessionToken, name: 'Held'),
          )
          .then((result) {
            completed = true;
            return result;
          });
      await Future<void>.delayed(Duration.zero);
      final before = peer.writes.length;
      peer.notifications.add(peer.heldReply!);
      await Future<void>.delayed(Duration.zero);
      expect(completed, isFalse);
      expect(peer.writes.length, before);
      await expectLater(radio.readSettings(), throwsStateError);
      peer.heldWrite!.complete();
      final result = await save;
      expect(result.status, SettingsWriteStatus.verified);
      expect(result.settings!.name, 'Held');
    },
  );

  test(
    'bridge sends remain operational during a read-only settings refresh',
    () async {
      peer.holdCommand = 1;
      final read = radio.readSettings();
      await Future<void>.delayed(Duration.zero);
      final send = radio.sendBridgedText(
        channel: 0,
        text: 'Forwarded',
        isCurrent: () => true,
      );
      peer.notifications.add(peer.heldReply!);
      peer.heldWrite!.complete();
      await send;
      final settings = await read;
      expect(settings.name, 'Companion');
      expect(peer.writes.where((frame) => frame[0] == 3), hasLength(1));
    },
  );
}
