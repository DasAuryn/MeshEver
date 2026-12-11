import 'dart:async';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/radio/meshcore_radio.dart';
import 'package:meshever/radio/radio_endpoint.dart';

class _Device extends BluetoothDevice {
  _Device() : super(remoteId: const DeviceIdentifier('test-radio'));

  final serviceResult = Completer<List<BluetoothService>>();
  final resets = StreamController<void>.broadcast();
  bool connected = false;
  bool failDisconnect = false;
  bool goneDespiteError = false;
  int connects = 0;
  int disconnects = 0;

  @override
  bool get isConnected => connected;
  @override
  bool get isDisconnected => !connected;
  @override
  Stream<BluetoothConnectionState> get connectionState =>
      Stream.value(BluetoothConnectionState.connected);
  @override
  Stream<void> get onServicesReset => resets.stream;
  @override
  Future<void> connect({
    Duration timeout = const Duration(seconds: 35),
    int? mtu = 512,
    bool autoConnect = false,
  }) async {
    connects++;
    connected = true;
  }

  @override
  Future<List<BluetoothService>> discoverServices({
    bool subscribeToServicesChanged = true,
    int timeout = 15,
  }) => serviceResult.future;
  @override
  Future<void> disconnect({
    int timeout = 35,
    bool queue = true,
    int androidDelay = 2000,
  }) async {
    disconnects++;
    if (failDisconnect) {
      if (goneDespiteError) connected = false;
      throw StateError('native disconnect failed');
    }
    connected = false;
  }
}

Future<void> _flush() => Future<void>.delayed(Duration.zero);

void main() {
  late _Device device;
  late MeshCoreRadio radio;
  var disposed = false;
  setUp(() {
    device = _Device();
    radio = MeshCoreRadio(deviceFactory: (_) => device);
    disposed = false;
  });
  tearDown(() async {
    device.failDisconnect = false;
    await radio.disconnect();
    if (!disposed) radio.dispose();
    if (!device.serviceResult.isCompleted) device.serviceResult.complete([]);
    await _flush();
    await device.resets.close();
  });

  test(
    'explicit disconnect retains connected identity on error and retries the handle',
    () async {
      final connectError = expectLater(
        radio.connect('test-radio', name: 'Test'),
        throwsStateError,
      );
      await _flush();
      expect(device.connected, isTrue);
      device.failDisconnect = true;
      await expectLater(radio.disconnect(), throwsStateError);
      expect(radio.deviceId, 'test-radio');
      expect(radio.status, RadioStatus.error);
      expect(radio.lastError, contains('native disconnect failed'));
      expect(device.connected, isTrue);
      device.serviceResult.complete([]);
      await connectError;
      device.failDisconnect = false;
      await radio.disconnect();
      expect(device.disconnects, 2);
      expect(device.connected, isFalse);
      expect(radio.deviceId, isNull);
      expect(radio.status, RadioStatus.disconnected);
      expect(radio.lastError, isNull);
    },
  );

  test(
    'background service reset catches cleanup error and later reconnect retries',
    () async {
      final connectError = expectLater(
        radio.connect('test-radio', name: 'Test'),
        throwsStateError,
      );
      await _flush();
      device.failDisconnect = true;
      device.resets.add(null);
      await _flush();
      await _flush();
      expect(radio.status, RadioStatus.error);
      expect(radio.lastError, contains('native disconnect failed'));
      expect(radio.deviceId, 'test-radio');
      device.serviceResult.complete([]);
      await connectError;
      device.failDisconnect = false;
      // Empty mocked services fail the handshake, but a new native connect must
      // occur after retrying the retained handle rather than a poisoned Future.
      await expectLater(
        radio.connect('test-radio', name: 'Retry'),
        throwsStateError,
      );
      expect(device.connects, 2);
      expect(device.disconnects, 3);
      expect(device.connected, isFalse);
      expect(radio.lastError, contains('Companion-Dienst'));
    },
  );

  test(
    'native error is suppressed when native state confirms device is gone',
    () async {
      final connectError = expectLater(
        radio.connect('test-radio', name: 'Test'),
        throwsStateError,
      );
      await _flush();
      device.failDisconnect = true;
      device.goneDespiteError = true;
      await radio.disconnect();
      expect(radio.status, RadioStatus.disconnected);
      expect(radio.deviceId, isNull);
      expect(radio.lastError, isNull);
      device.serviceResult.complete([]);
      await connectError;
    },
  );

  test(
    'dispose consumes cleanup failure and records it without unhandled Future',
    () async {
      final connectError = expectLater(
        radio.connect('test-radio', name: 'Test'),
        throwsStateError,
      );
      await _flush();
      device.failDisconnect = true;
      radio.dispose();
      disposed = true;
      await _flush();
      expect(radio.lastError, contains('native disconnect failed'));
      expect(device.connected, isTrue);
      device.serviceResult.complete([]);
      await connectError;
    },
  );
}
