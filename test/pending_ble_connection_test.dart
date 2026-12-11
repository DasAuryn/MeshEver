import 'dart:async';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/radio/meshcore_radio.dart';
import 'package:meshever/radio/meshtastic_transport.dart';
import 'package:meshever/radio/pending_ble_connection.dart';
import 'package:meshever/radio/radio_endpoint.dart';

class _Device extends BluetoothDevice {
  _Device(String id) : super(remoteId: DeviceIdentifier(id));

  final states = StreamController<BluetoothConnectionState>.broadcast();
  Future<void>? registerGate;
  Object? registerError;
  int connects = 0;
  int disconnects = 0;
  int discoveries = 0;
  final mtuRequests = <int>[];
  bool? lastAutoConnect;
  int? lastMtu;
  bool connected = false;
  bool failDisconnect = false;

  @override
  bool get isConnected => connected;
  @override
  bool get isDisconnected => !connected;
  @override
  Stream<BluetoothConnectionState> get connectionState => states.stream;
  @override
  Stream<void> get onServicesReset => const Stream.empty();

  @override
  Future<int> requestMtu(
    int desiredMtu, {
    double predelay = 0.35,
    int timeout = 15,
  }) async {
    expect(connected, isTrue);
    mtuRequests.add(desiredMtu);
    return desiredMtu;
  }

  @override
  Future<void> connect({
    Duration timeout = const Duration(seconds: 35),
    int? mtu = 512,
    bool autoConnect = false,
  }) async {
    connects++;
    lastAutoConnect = autoConnect;
    lastMtu = mtu;
    await registerGate;
    if (registerError != null) throw registerError!;
    if (!autoConnect) arrive();
  }

  void arrive() {
    connected = true;
    states.add(BluetoothConnectionState.connected);
  }

  @override
  Future<List<BluetoothService>> discoverServices({
    bool subscribeToServicesChanged = true,
    int timeout = 15,
  }) async {
    discoveries++;
    return [];
  }

  @override
  Future<void> disconnect({
    int timeout = 35,
    bool queue = true,
    int androidDelay = 2000,
  }) async {
    disconnects++;
    if (failDisconnect) throw StateError('Native cancellation failed.');
    connected = false;
    states.add(BluetoothConnectionState.disconnected);
  }
}

Future<void> _flush() => Future<void>.delayed(Duration.zero);

void main() {
  test(
    'native registration returns but readiness waits without a Dart timer',
    () async {
      var createdTimers = 0;
      await runZoned(
        () async {
          final device = _Device('a');
          final pending = PendingBleConnection(device);
          var ready = false;
          final connected = pending.connect().then((_) => ready = true);
          device.states.add(BluetoothConnectionState.disconnected);
          await pending.registrationSettled;
          expect(device.lastAutoConnect, isTrue);
          expect(device.lastMtu, isNull);
          expect(ready, isFalse);
          expect(createdTimers, 0);
          device.arrive();
          await connected;
          expect(ready, isTrue);
          expect(createdTimers, 0);
          await device.states.close();
        },
        zoneSpecification: ZoneSpecification(
          createTimer: (self, parent, zone, duration, callback) {
            createdTimers++;
            return parent.createTimer(zone, duration, callback);
          },
        ),
      );
    },
  );

  test('two radios wait independently and cancellation is isolated', () async {
    final first = _Device('a');
    final second = _Device('b');
    final pendingA = PendingBleConnection(first);
    final pendingB = PendingBleConnection(second);
    final cancelled = expectLater(pendingA.connect(), throwsStateError);
    final readyB = pendingB.connect();
    await _flush();
    expect(first.connects, 1);
    expect(second.connects, 1);
    pendingA.cancel();
    second.arrive();
    await cancelled;
    await readyB;
    await first.states.close();
    await second.states.close();
  });

  test(
    'cancel resolves waiter while late native registration is still tracked',
    () async {
      final device = _Device('a');
      final registerGate = Completer<void>();
      device.registerGate = registerGate.future;
      final pending = PendingBleConnection(device);
      final cancelled = expectLater(pending.connect(), throwsStateError);
      await _flush();
      pending.cancel();
      await cancelled;
      var registrationDone = false;
      unawaited(
        pending.registrationSettled.then((_) => registrationDone = true),
      );
      await _flush();
      expect(registrationDone, isFalse);
      registerGate.complete();
      await pending.registrationSettled;
      expect(registrationDone, isTrue);
      await device.states.close();
    },
  );

  test(
    'native registration failure propagates without a detached future error',
    () async {
      final device = _Device('a')..registerError = StateError('native failure');
      final pending = PendingBleConnection(device);
      await expectLater(pending.connect(), throwsStateError);
      await pending.registrationSettled;
      await device.states.close();
    },
  );

  test('cancel before connect never registers a native request', () async {
    final device = _Device('a');
    final pending = PendingBleConnection(device)..cancel();
    await expectLater(pending.connect(), throwsStateError);
    expect(device.connects, 0);
    await device.states.close();
  });

  test(
    'Bluetooth off waits for the adapter-on event without polling',
    () async {
      final device = _Device('a');
      final adapter = StreamController<BluetoothAdapterState>.broadcast();
      final pending = PendingBleConnection(
        device,
        adapterStates: adapter.stream,
      );
      final ready = pending.connect();
      adapter.add(BluetoothAdapterState.off);
      await _flush();
      expect(device.connects, 0);
      adapter.add(BluetoothAdapterState.on);
      await _flush();
      expect(device.connects, 1);
      device.arrive();
      await ready;
      await adapter.close();
      await device.states.close();
    },
  );

  test(
    'cancelling while adapter is off settles registration and starts no connect',
    () async {
      final device = _Device('a');
      final adapter = StreamController<BluetoothAdapterState>.broadcast();
      final pending = PendingBleConnection(
        device,
        adapterStates: adapter.stream,
      );
      final cancelled = expectLater(pending.connect(), throwsStateError);
      adapter.add(BluetoothAdapterState.off);
      await _flush();
      pending.cancel();
      await cancelled;
      await pending.registrationSettled;
      adapter.add(BluetoothAdapterState.on);
      await _flush();
      expect(device.connects, 0);
      await adapter.close();
      await device.states.close();
    },
  );

  test(
    'denied Bluetooth access fails without submitting a connection',
    () async {
      final device = _Device('a');
      final pending = PendingBleConnection(
        device,
        adapterStates: Stream.value(BluetoothAdapterState.unauthorized),
      );
      await expectLater(pending.connect(), throwsStateError);
      await pending.registrationSettled;
      expect(device.connects, 0);
      await device.states.close();
    },
  );

  test(
    'MeshCore starts handshake only after native persistent connection arrives',
    () async {
      final device = _Device('a');
      final radio = MeshCoreRadio(
        deviceFactory: (_) => device,
        adapterStates: () => Stream.value(BluetoothAdapterState.on),
      );
      // This test device deliberately has no service; handshake must fail only
      // once it has actually become connected.
      final result = expectLater(
        radio.reconnect('a', name: 'A'),
        throwsStateError,
      );
      await _flush();
      expect(device.lastAutoConnect, isTrue);
      expect(radio.status, RadioStatus.connecting);
      expect(device.discoveries, 0);
      device.arrive();
      await result;
      expect(device.discoveries, 1);
      expect(radio.status, RadioStatus.error);
      await radio.disconnect();
      radio.dispose();
      await _flush();
      await device.states.close();
    },
  );

  test(
    'MeshCore explicit disconnect cancels an absent-device reconnect',
    () async {
      final device = _Device('a');
      final radio = MeshCoreRadio(
        deviceFactory: (_) => device,
        adapterStates: () => Stream.value(BluetoothAdapterState.on),
      );
      final cancelled = expectLater(
        radio.reconnect('a', name: 'A'),
        throwsStateError,
      );
      await _flush();
      await radio.disconnect();
      await cancelled;
      expect(device.disconnects, 1);
      expect(device.discoveries, 0);
      expect(radio.status, RadioStatus.disconnected);
      radio.dispose();
      await _flush();
      await device.states.close();
    },
  );

  test(
    'Meshtastic transport waits before GATT discovery and close cancels it',
    () async {
      final device = _Device('a');
      final transport = MeshtasticBleTransport(
        deviceFactory: (_) => device,
        adapterStates: () => Stream.value(BluetoothAdapterState.on),
      );
      final cancelled = expectLater(
        transport.open('a', persistent: true),
        throwsStateError,
      );
      await _flush();
      expect(device.lastAutoConnect, isTrue);
      expect(device.discoveries, 0);
      await transport.close();
      await cancelled;
      expect(device.disconnects, greaterThanOrEqualTo(1));
      expect(device.discoveries, 0);
      await device.states.close();
    },
  );

  test(
    'MeshCore retains a pending request when native cancellation fails',
    () async {
      final device = _Device('a');
      final radio = MeshCoreRadio(
        deviceFactory: (_) => device,
        adapterStates: () => Stream.value(BluetoothAdapterState.on),
      );
      final cancelled = expectLater(
        radio.reconnect('a', name: 'A'),
        throwsStateError,
      );
      await _flush();
      device.failDisconnect = true;
      // A pending CoreBluetooth request still needs cancellation even while the
      // peripheral's current state is disconnected. Retain it across retries.
      await expectLater(radio.disconnect(), throwsStateError);
      await cancelled;
      expect(radio.deviceId, 'a');
      await expectLater(radio.disconnect(), throwsStateError);
      expect(radio.deviceId, 'a');
      device.failDisconnect = false;
      await radio.disconnect();
      expect(device.disconnects, 3);
      expect(radio.deviceId, isNull);
      radio.dispose();
      await _flush();
      await device.states.close();
    },
  );

  test(
    'Meshtastic close waits for late registration before final native cancel',
    () async {
      final device = _Device('a');
      final registerGate = Completer<void>();
      device.registerGate = registerGate.future;
      final transport = MeshtasticBleTransport(
        deviceFactory: (_) => device,
        adapterStates: () => Stream.value(BluetoothAdapterState.on),
      );
      final cancelled = expectLater(
        transport.open('a', persistent: true),
        throwsStateError,
      );
      await _flush();
      var closed = false;
      final closing = transport.close().then((_) => closed = true);
      await cancelled;
      expect(closed, isFalse);
      final earlyCancels = device.disconnects;
      registerGate.complete();
      await closing;
      expect(device.disconnects, greaterThan(earlyCancels));
      await device.states.close();
    },
  );
}
