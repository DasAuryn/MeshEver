import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/radio/meshcore_protocol.dart';
import 'package:meshever/radio/meshcore_radio.dart';

String _id(int byte) =>
    List.filled(32, byte.toRadixString(16).padLeft(2, '0')).join();
List<int> _key(int byte) => List.filled(32, byte);

List<int> _contact(int byte, {String name = 'Peer', int path = 2}) {
  final frame = Uint8List(148)..[0] = MeshCoreProtocol.contact;
  frame.setRange(1, 33, _key(byte));
  frame[33] = 1;
  frame[34] = 3;
  frame[35] = path;
  frame.setRange(36, 40, [2, 3, 4, 5]);
  frame.setRange(100, 100 + utf8.encode(name).length, utf8.encode(name));
  final data = ByteData.sublistView(frame);
  data.setUint32(132, 1234567890, Endian.little);
  data.setInt32(136, 52520008, Endian.little);
  data.setInt32(140, 13404954, Endian.little);
  data.setUint32(144, 1234567891, Endian.little);
  return frame;
}

class _ContactDevice extends BluetoothDevice {
  _ContactDevice() : super(remoteId: const DeviceIdentifier('contacts-radio'));
  final notifications = StreamController<List<int>>.broadcast(sync: true);
  final connections = StreamController<BluetoothConnectionState>.broadcast(
    sync: true,
  );
  final writes = <List<int>>[];
  final contacts = <String, List<int>>{
    _id(4): _contact(4),
    _id(5): _contact(5, name: 'Other peer'),
  };
  bool connected = false;
  bool ignoreReset = false;
  bool dropResetResponse = false;
  bool wrongReadback = false;
  int protocolVersion = 9;
  String firmwareVersion = '';
  Completer<void>? heldRead;
  int? resetError;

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
    _ContactService([
      _ContactCharacteristic(this, MeshCoreProtocol.rxUuid),
      _ContactCharacteristic(this, MeshCoreProtocol.txUuid),
    ]),
  ];

  Future<void> write(List<int> frame) async {
    writes.add(List.of(frame));
    final List<int> response;
    switch (frame[0]) {
      case 1:
        final result = Uint8List(62)..[0] = MeshCoreProtocol.selfInfo;
        result.fillRange(4, 36, 1);
        result[2] = 20;
        result[3] = 22;
        result[44] = 4;
        result[45] = 1;
        result[46] = 0x26;
        result[47] = 1;
        result.setRange(58, 62, utf8.encode('Self'));
        final view = ByteData.sublistView(result);
        view.setUint32(48, 869525, Endian.little);
        view.setUint32(52, 250000, Endian.little);
        result[56] = 11;
        result[57] = 5;
        response = result;
      case 22:
        response = Uint8List(82)
          ..[0] = MeshCoreProtocol.deviceInfo
          ..[1] = protocolVersion
          ..[3] = 1
          ..setRange(
            60,
            60 + utf8.encode(firmwareVersion).length,
            utf8.encode(firmwareVersion),
          );
      case 4:
        notifications.add([
          MeshCoreProtocol.contactsStart,
          contacts.length,
          0,
          0,
          0,
        ]);
        for (final contact in contacts.values) {
          notifications.add(contact);
        }
        response = [MeshCoreProtocol.contactsEnd, 0, 0, 0, 0];
      case 10:
        response = [MeshCoreProtocol.noMoreMessages];
      case 31:
        response = [
          MeshCoreProtocol.channelInfo,
          0,
          ...utf8.encode('Team'),
          ...List.filled(28, 0),
          ...List.filled(16, 2),
        ];
      case 13:
        if (dropResetResponse) return;
        if (resetError != null) {
          response = [MeshCoreProtocol.error, resetError!];
        } else {
          final key = frame
              .sublist(1)
              .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
              .join();
          final contact = contacts[key];
          if (contact == null) {
            response = [MeshCoreProtocol.error, 2];
          } else {
            if (!ignoreReset) contact[35] = 0xff;
            response = [MeshCoreProtocol.ok];
          }
        }
      case 30:
        final key = frame
            .sublist(1)
            .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
            .join();
        response = List.of(
          contacts[wrongReadback ? _id(5) : key] ?? [MeshCoreProtocol.error, 2],
        );
        await heldRead?.future;
      default:
        response = [MeshCoreProtocol.error, 1];
    }
    notifications.add(response);
  }

  Future<void> close() async {
    if (heldRead != null && !heldRead!.isCompleted) heldRead!.complete();
    await notifications.close();
    await connections.close();
  }
}

class _ContactService extends Fake implements BluetoothService {
  _ContactService(this.characteristics);
  @override
  final List<BluetoothCharacteristic> characteristics;
  @override
  Guid get uuid => Guid(MeshCoreProtocol.serviceUuid);
}

class _ContactCharacteristic extends Fake implements BluetoothCharacteristic {
  _ContactCharacteristic(this.peer, this.id);
  final _ContactDevice peer;
  final String id;
  @override
  Guid get uuid => Guid(id);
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
  late _ContactDevice peer;
  late MeshCoreRadio radio;
  setUp(() async {
    peer = _ContactDevice();
    radio = MeshCoreRadio(deviceFactory: (_) => peer);
    await radio.connect(peer.remoteId.str, name: 'Test');
  });
  tearDown(() async {
    await radio.disconnect();
    radio.dispose();
    await peer.close();
  });
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  for (final (description, nameBytes, expectedName)
      in <(String, List<int>, String)>[
        (
          'unfinished UTF-8 before the name terminator',
          [...utf8.encode('N' * 22), 0xc3, 0],
          '${'N' * 22}\ufffd',
        ),
        (
          'an invalid UTF-8 continuation byte',
          [...utf8.encode('Peer '), 0xc3, 0x28],
          'Peer \ufffd(',
        ),
      ]) {
    test(
      'connection finishes and loads later contacts despite $description',
      () async {
        await radio.disconnect();
        peer.protocolVersion = 13;
        peer.firmwareVersion = 'MeshOS2.0(1.16)';
        final malformed = _contact(4, name: '');
        malformed.setRange(100, 100 + nameBytes.length, nameBytes);
        peer.contacts[_id(4)] = malformed;
        peer.contacts[_id(5)] = _contact(5, name: 'Fünkgerät 😀');
        peer.contacts[_id(6)] = _contact(6, name: 'Later contact');
        await radio.connect(peer.remoteId.str, name: 'Test');
        expect(radio.isReady, isTrue);
        expect(radio.lastError, isNull);
        expect(radio.nodes, hasLength(4));
        final decoded = radio.nodes.singleWhere((node) => node.id == _id(4));
        expect(decoded.name, expectedName);
        expect(decoded.latitude, 52.520008);
        expect(decoded.longitude, 13.404954);
        expect(
          radio.nodes.singleWhere((node) => node.id == _id(5)).name,
          'Fünkgerät 😀',
        );
        expect(
          radio.nodes.singleWhere((node) => node.id == _id(6)).name,
          'Later contact',
        );
        expect(radio.radioSummary, contains('MeshOS2.0(1.16)'));
        expect(peer.contacts[_id(4)]![35], 2);
        expect(peer.contacts[_id(4)]!.sublist(36, 40), [2, 3, 4, 5]);
      },
    );
  }

  test(
    'a new advert with clipped UTF-8 does not interrupt an established session',
    () async {
      final advert = _contact(6, name: '')..[0] = MeshCoreProtocol.newAdvert;
      final clippedName = [...utf8.encode('A' * 30), 0xf0, 0x9f];
      advert.setRange(100, 132, clippedName);
      peer.notifications.add(advert);
      await settle();
      expect(radio.isReady, isTrue);
      expect(radio.lastError, isNull);
      expect(
        radio.nodes.singleWhere((node) => node.id == _id(6)).name,
        '${'A' * 30}\ufffd',
      );
      peer.notifications.add(
        _contact(7, name: 'Later advert')..[0] = MeshCoreProtocol.newAdvert,
      );
      expect(
        radio.nodes.singleWhere((node) => node.id == _id(7)).name,
        'Later advert',
      );
      expect(radio.isReady, isTrue);
    },
  );

  test('path commands use exactly the complete 32-byte public key', () {
    expect(MeshCoreProtocol.resetPath(_id(4)), [13, ..._key(4)]);
    expect(MeshCoreProtocol.getContact(_id(4)), [30, ..._key(4)]);
    expect(() => MeshCoreProtocol.resetPath('04' * 6), throwsFormatException);
    expect(() => MeshCoreProtocol.resetPath('z' * 64), throwsFormatException);
  });

  test(
    'contact deletion removes only its exact key and preserves the session',
    () {
      peer.notifications.add([MeshCoreProtocol.contactDeleted, ..._key(4)]);
      expect(radio.nodes.map((node) => node.id), isNot(contains(_id(4))));
      expect(radio.nodes.map((node) => node.id), contains(_id(5)));
      expect(radio.nodes.where((node) => node.isSelf), hasLength(1));
      expect(radio.isReady, isTrue);
      expect(radio.lastError, isNull);
    },
  );

  test('malformed deletion or self deletion never remove valid contacts', () {
    peer.notifications.add([MeshCoreProtocol.contactDeleted, 4]);
    peer.notifications.add([MeshCoreProtocol.contactDeleted, ..._key(1)]);
    expect(radio.nodes, hasLength(3));
    expect(radio.isReady, isTrue);
  });

  test(
    'full contact storage is reported without disconnecting or clearing nodes',
    () {
      final before = peer.writes.length;
      peer.notifications.add([MeshCoreProtocol.contactsFull]);
      expect(radio.isReady, isTrue);
      expect(radio.nodes, hasLength(3));
      expect(radio.lastError, contains('Kontaktspeicher ist voll'));
      expect(peer.writes.length, before);
    },
  );

  test(
    'refresh not found removes the stale contact without a Bluetooth error',
    () async {
      peer.contacts.remove(_id(4));
      peer.notifications.add([MeshCoreProtocol.advert, ..._key(4)]);
      await settle();
      expect(radio.nodes.map((node) => node.id), isNot(contains(_id(4))));
      expect(radio.nodes.map((node) => node.id), contains(_id(5)));
      expect(radio.isReady, isTrue);
      expect(radio.lastError, isNull);
    },
  );

  test('a delayed refresh cannot restore a deleted contact', () async {
    peer.heldRead = Completer<void>();
    peer.notifications.add([MeshCoreProtocol.advert, ..._key(4)]);
    await settle();
    peer.notifications.add([MeshCoreProtocol.contactDeleted, ..._key(4)]);
    peer.heldRead!.complete();
    await settle();
    expect(radio.nodes.map((node) => node.id), isNot(contains(_id(4))));
    expect(radio.isReady, isTrue);
  });

  test('an old not-found reply cannot delete a newly added contact', () async {
    peer.contacts.remove(_id(4));
    peer.heldRead = Completer<void>();
    peer.notifications.add([MeshCoreProtocol.advert, ..._key(4)]);
    await settle();
    final added = _contact(4, name: 'New peer')
      ..[0] = MeshCoreProtocol.newAdvert;
    peer.notifications.add(added);
    peer.heldRead!.complete();
    await settle();
    expect(
      radio.nodes.singleWhere((node) => node.id == _id(4)).name,
      'New peer',
    );
    expect(radio.isReady, isTrue);
  });

  test('a new advert may add the same contact after its deletion', () {
    peer.notifications.add([MeshCoreProtocol.contactDeleted, ..._key(4)]);
    peer.notifications.add(_contact(4)..[0] = MeshCoreProtocol.newAdvert);
    expect(radio.nodes.map((node) => node.id), contains(_id(4)));
  });

  test(
    'path reset verifies unknown path and changes no other contact fields',
    () async {
      final previous = List.of(peer.contacts[_id(4)]!);
      final other = List.of(peer.contacts[_id(5)]!);
      final start = peer.writes.length;
      await radio.resetContactPath(_id(4));
      final expected = List.of(previous)..[35] = 0xff;
      expect(peer.contacts[_id(4)], expected);
      expect(peer.contacts[_id(5)], other);
      expect(peer.writes.skip(start), [
        [13, ..._key(4)],
        [30, ..._key(4)],
      ]);
      expect(radio.nodes, hasLength(3));
      expect(radio.isReady, isTrue);
    },
  );

  test('unknown and self contacts cannot emit a path reset command', () async {
    final start = peer.writes.length;
    await expectLater(radio.resetContactPath(_id(6)), throwsStateError);
    await expectLater(radio.resetContactPath(_id(1)), throwsStateError);
    await expectLater(radio.resetContactPath('04'), throwsFormatException);
    expect(peer.writes.length, start);
  });

  test('an OK without the requested path change remains unconfirmed', () async {
    peer.ignoreReset = true;
    await expectLater(radio.resetContactPath(_id(4)), throwsStateError);
    expect(peer.writes.where((frame) => frame[0] == 13), hasLength(1));
    expect(radio.isReady, isTrue);
    expect(peer.contacts[_id(4)]![35], 2);
  });

  test(
    'a rejected reset preserves contacts and does not retry or read back',
    () async {
      peer.resetError = 2;
      final start = peer.writes.length;
      final original = radio.nodes.map((node) => node.id).toList();
      await expectLater(radio.resetContactPath(_id(4)), throwsStateError);
      expect(radio.nodes.map((node) => node.id), original);
      expect(peer.writes.sublist(start), [
        [13, ..._key(4)],
      ]);
      expect(radio.isReady, isTrue);
    },
  );

  test('a readback for another contact cannot confirm path reset', () async {
    peer.wrongReadback = true;
    await expectLater(radio.resetContactPath(_id(4)), throwsStateError);
    expect(peer.writes.where((frame) => frame[0] == 13), hasLength(1));
    expect(radio.isReady, isTrue);
  });

  test(
    'a deleted contact between reset and readback cannot report success',
    () async {
      peer.heldRead = Completer<void>();
      final reset = radio.resetContactPath(_id(4));
      final checked = expectLater(reset, throwsStateError);
      await settle();
      peer.notifications.add([MeshCoreProtocol.contactDeleted, ..._key(4)]);
      peer.heldRead!.complete();
      await checked;
      expect(radio.nodes.map((node) => node.id), isNot(contains(_id(4))));
      expect(peer.writes.where((frame) => frame[0] == 13), hasLength(1));
    },
  );

  test('a reset timeout cannot report success or retry automatically', () {
    fakeAsync((time) {
      final timeoutPeer = _ContactDevice();
      final timeoutRadio = MeshCoreRadio(deviceFactory: (_) => timeoutPeer);
      unawaited(timeoutRadio.connect(timeoutPeer.remoteId.str, name: 'Test'));
      time.flushMicrotasks();
      expect(timeoutRadio.isReady, isTrue);
      timeoutPeer.dropResetResponse = true;
      Object? failure;
      var completed = false;
      unawaited(
        timeoutRadio
            .resetContactPath(_id(4))
            .then(
              (_) => completed = true,
              onError: (Object error) => failure = error,
            ),
      );
      time.flushMicrotasks();
      time.elapse(const Duration(seconds: 16));
      time.flushMicrotasks();
      expect(completed, isFalse);
      expect(failure, isA<StateError>());
      expect(failure.toString(), contains('Kontaktpfad nicht bestätigt'));
      expect(timeoutPeer.writes.where((frame) => frame[0] == 13), hasLength(1));
      expect(timeoutRadio.isReady, isFalse);
      unawaited(timeoutRadio.disconnect());
      timeoutRadio.dispose();
      unawaited(timeoutPeer.close());
      time.flushMicrotasks();
    });
  });
}
