import 'dart:async';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/radio/meshcore_protocol.dart';
import 'package:meshever/radio/meshcore_radio.dart';
import 'package:meshever/radio/radio_endpoint.dart';

class _DiagnosticDevice extends BluetoothDevice {
  _DiagnosticDevice(String id) : super(remoteId: DeviceIdentifier(id));

  final states = StreamController<BluetoothConnectionState>.broadcast(
    sync: true,
  );
  final notifications = StreamController<List<int>>.broadcast(sync: true);
  bool connected = false;
  Object? connectError;
  Object? servicesError;
  Object? notifyError;
  Future<void>? servicesGate;
  Future<void>? notifyGate;
  DisconnectReason? reason;
  int connections = 0;

  @override
  bool get isConnected => connected;
  @override
  bool get isDisconnected => !connected;
  @override
  int get mtuNow => 185;
  @override
  DisconnectReason? get disconnectReason => reason;
  @override
  Stream<BluetoothConnectionState> get connectionState => states.stream;
  @override
  Stream<void> get onServicesReset => const Stream.empty();

  @override
  Future<void> connect({
    Duration timeout = const Duration(seconds: 35),
    int? mtu = 512,
    bool autoConnect = false,
  }) async {
    connections++;
    if (connectError case final error?) throw error;
    if (!autoConnect) {
      connected = true;
      states.add(BluetoothConnectionState.connected);
    } else {
      states.add(BluetoothConnectionState.disconnected);
    }
  }

  @override
  Future<void> disconnect({
    int timeout = 35,
    bool queue = true,
    int androidDelay = 2000,
  }) async {
    connected = false;
    reason = DisconnectReason(
      ErrorPlatform.apple,
      23789258,
      'connection canceled',
    );
    states.add(BluetoothConnectionState.disconnected);
  }

  @override
  Future<List<BluetoothService>> discoverServices({
    bool subscribeToServicesChanged = true,
    int timeout = 15,
  }) async {
    await servicesGate;
    if (servicesError case final error?) throw error;
    return [
      _DiagnosticService([
        _DiagnosticCharacteristic(this, MeshCoreProtocol.rxUuid),
        _DiagnosticCharacteristic(this, MeshCoreProtocol.txUuid),
      ]),
    ];
  }

  Future<void> close() async {
    await states.close();
    await notifications.close();
  }
}

class _DiagnosticService extends Fake implements BluetoothService {
  _DiagnosticService(this.characteristics);
  @override
  final List<BluetoothCharacteristic> characteristics;
  @override
  Guid get uuid => Guid(MeshCoreProtocol.serviceUuid);
}

class _DiagnosticCharacteristic extends Fake
    implements BluetoothCharacteristic {
  _DiagnosticCharacteristic(this.device, this.id);
  @override
  final _DiagnosticDevice device;
  final String id;

  @override
  Guid get uuid => Guid(id);
  @override
  CharacteristicProperties get properties =>
      const CharacteristicProperties(write: true, notify: true);
  @override
  Stream<List<int>> get onValueReceived => device.notifications.stream;
  @override
  Future<bool> setNotifyValue(
    bool notify, {
    int timeout = 15,
    bool forceIndications = false,
  }) async {
    await device.notifyGate;
    if (device.notifyError case final error?) throw error;
    return true;
  }
}

Future<void> _settle() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}

void main() {
  late _DiagnosticDevice device;
  late MeshCoreRadio radio;

  setUp(() {
    device = _DiagnosticDevice('diagnostic-radio');
    radio = MeshCoreRadio(
      deviceFactory: (_) => device,
      adapterStates: () => Stream.value(BluetoothAdapterState.on),
    );
  });

  tearDown(() async {
    await radio.disconnect();
    radio.dispose();
    await _settle();
    await device.close();
  });

  test('native connect failure remains available after disconnect', () async {
    device.connectError = FlutterBluePlusException(
      ErrorPlatform.apple,
      'connect',
      14,
      'Peer removed pairing information',
    );

    await expectLater(
      radio.connect(device.remoteId.str, name: 'Customer radio'),
      throwsA(isA<FlutterBluePlusException>()),
    );

    final report = radio.connectionDiagnostics.report;
    expect(report, contains('connect'));
    expect(report, contains('14'));
    expect(report, contains('Peer removed pairing information'));
    expect(radio.status, RadioStatus.error);

    await radio.disconnect();

    expect(
      radio.connectionDiagnostics.report,
      contains('Peer removed pairing information'),
    );
  });

  test('service failure identifies the active connection step', () async {
    final gate = Completer<void>();
    device.servicesGate = gate.future;
    device.servicesError = FlutterBluePlusException(
      ErrorPlatform.apple,
      'discoverServices',
      5,
      'Insufficient authentication',
    );

    final connecting = expectLater(
      radio.connect(device.remoteId.str, name: 'Customer radio'),
      throwsA(isA<FlutterBluePlusException>()),
    );
    await _settle();
    final step = radio.connectionDiagnostics.currentStep;
    expect(step, isNotNull);
    gate.complete();
    await connecting;

    final report = radio.connectionDiagnostics.report;
    expect(report, contains(step!));
    expect(report, contains('ERROR [$step]'));
    expect(report, contains('discoverServices'));
    expect(report, contains('Insufficient authentication'));
    expect(report, contains('5'));
  });

  test(
    'notification failure after pairing keeps its technical cause',
    () async {
      final gate = Completer<void>();
      device.notifyGate = gate.future;
      device.notifyError = FlutterBluePlusException(
        ErrorPlatform.apple,
        'setNotifyValue',
        15,
        'Insufficient encryption',
      );

      final connecting = expectLater(
        radio.connect(device.remoteId.str, name: 'Customer radio'),
        throwsA(isA<FlutterBluePlusException>()),
      );
      await _settle();
      final step = radio.connectionDiagnostics.currentStep;
      expect(step, isNotNull);
      gate.complete();
      await connecting;

      final report = radio.connectionDiagnostics.report;
      expect(report, contains(step!));
      expect(report, contains('ERROR [$step]'));
      expect(report, contains('setNotifyValue'));
      expect(report, contains('15'));
      expect(report, contains('Insufficient encryption'));
      expect(radio.status, RadioStatus.error);
    },
  );

  test(
    'pending reconnect records native disconnect before cleanup replaces it',
    () async {
      final connecting = expectLater(
        radio.reconnect(device.remoteId.str, name: 'Saved radio'),
        throwsStateError,
      );
      await _settle();
      expect(device.connections, 1);
      device.reason = DisconnectReason(
        ErrorPlatform.apple,
        14,
        'Pairing information was removed by the remote device',
      );
      device.states.add(BluetoothConnectionState.disconnected);
      await _settle();

      expect(
        radio.connectionDiagnostics.report,
        contains('Pairing information was removed by the remote device'),
      );
      expect(radio.connectionDiagnostics.report, contains('14'));
      expect(radio.status, RadioStatus.connecting);

      await radio.disconnect();
      await connecting;

      expect(device.disconnectReason?.code, 23789258);
      expect(
        radio.connectionDiagnostics.report,
        contains('Pairing information was removed by the remote device'),
      );
    },
  );

  test(
    'late failure from an old generation cannot alter a newer report',
    () async {
      final oldDevice = device;
      final gate = Completer<void>();
      oldDevice.servicesGate = gate.future;
      oldDevice.servicesError = FlutterBluePlusException(
        ErrorPlatform.apple,
        'discoverServices',
        22,
        'old-generation-error',
      );
      final oldConnecting = expectLater(
        radio.connect(oldDevice.remoteId.str, name: 'Old radio'),
        throwsA(isA<FlutterBluePlusException>()),
      );
      await _settle();
      await radio.disconnect();

      device = _DiagnosticDevice('new-radio')
        ..connectError = FlutterBluePlusException(
          ErrorPlatform.apple,
          'connect',
          14,
          'new-generation-error',
        );
      await expectLater(
        radio.connect(device.remoteId.str, name: 'New radio'),
        throwsA(isA<FlutterBluePlusException>()),
      );
      final report = radio.connectionDiagnostics.report;
      expect(report, contains('new-generation-error'));

      gate.complete();
      await oldConnecting;

      expect(radio.connectionDiagnostics.report, report);
      expect(
        radio.connectionDiagnostics.report,
        isNot(contains('old-generation-error')),
      );
      await oldDevice.close();
    },
  );
}
