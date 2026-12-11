import 'dart:async';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/radio/radio_scanner.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:meshever/radio/meshcore_protocol.dart';
import 'package:meshever/radio/meshtastic_transport.dart';

class _Transport implements BleScanTransport {
  final adapter = StreamController<BluetoothAdapterState>.broadcast();
  final found = StreamController<List<DiscoveredRadio>>.broadcast();
  final scanState = StreamController<bool>.broadcast();
  final events = <String>[];
  BluetoothAdapterState currentAdapter = BluetoothAdapterState.on;
  bool scanningNow = false;
  Completer<void>? nextStart;
  Completer<void>? nextStop;
  Object? stopError;
  Object? prepareError;
  bool prepared = false;
  int adapterSubscriptions = 0;
  Completer<void>? prepareGate;

  @override
  Future<void> prepare() async {
    prepared = true;
    await prepareGate?.future;
    if (prepareError != null) throw prepareError!;
  }

  @override
  Future<bool> get isSupported async => true;
  @override
  Stream<BluetoothAdapterState> get adapterState async* {
    expect(prepared, isTrue);
    adapterSubscriptions++;
    yield currentAdapter;
    yield* adapter.stream;
  }

  @override
  Stream<List<DiscoveredRadio>> get results => found.stream;
  @override
  Stream<bool> get scanning async* {
    yield scanningNow;
    yield* scanState.stream;
  }

  @override
  Future<void> start() async {
    events.add('start');
    final gate = nextStart;
    nextStart = null;
    await gate?.future;
    scanningNow = true;
    scanState.add(true);
  }

  @override
  Future<void> stop() async {
    events.add('stop');
    final gate = nextStop;
    nextStop = null;
    await gate?.future;
    final error = stopError;
    stopError = null;
    if (error != null) throw error;
    scanningNow = false;
    scanState.add(false);
  }

  void setAdapter(BluetoothAdapterState value) {
    currentAdapter = value;
    adapter.add(value);
  }

  Future<void> close() async {
    await adapter.close();
    await found.close();
    await scanState.close();
  }
}

Future<void> _flush() => Future<void>.delayed(Duration.zero);

void main() {
  late _Transport transport;
  late BleRadioScanner scanner;

  setUp(() {
    transport = _Transport();
    scanner = BleRadioScanner(
      transport: transport,
      readinessTimeout: const Duration(milliseconds: 100),
    );
  });
  tearDown(() async {
    await scanner.stop();
    scanner.dispose();
    await _flush();
    await transport.close();
  });

  test('advertisement mapping excludes arbitrary named Bluetooth devices', () {
    for (final name in [
      '',
      'AirPods',
      'Living room lamp',
      'Tracker',
      'Mesh',
      'My Meshtastic',
      'MeshCoreBluetooth',
      'Meshtasticity',
    ]) {
      expect(
        FlutterBlueScanTransport.fromAdvertisement(
          id: 'device',
          rssi: -40,
          advertisedName: name,
          serviceUuids: const ['180f'],
        ),
        isNull,
        reason: name,
      );
    }
  });

  test(
    'custom and unnamed radios are recognized by their advertised services',
    () {
      for (final (protocol, service) in [
        (MeshProtocol.meshtastic, MeshtasticBleTransport.serviceUuid),
        (MeshProtocol.meshcore, MeshCoreProtocol.serviceUuid),
      ]) {
        final custom = FlutterBlueScanTransport.fromAdvertisement(
          id: 'radio',
          rssi: -71,
          advertisedName: 'Custom team radio',
          serviceUuids: [service.toUpperCase()],
        );
        expect(custom!.protocolHint, protocol);
        expect(custom.name, 'Custom team radio');
        expect(custom.id, 'radio');
        expect(custom.rssi, -71);
        final unnamed = FlutterBlueScanTransport.fromAdvertisement(
          id: 'unnamed',
          rssi: -60,
          advertisedName: '',
          serviceUuids: [service],
        );
        expect(unnamed!.protocolHint, protocol);
        expect(unnamed.name, protocol.label);
      }
    },
  );

  test(
    'only explicit protocol-name prefixes are accepted without a service',
    () {
      for (final name in ['Meshtastic', 'Meshtastic_abcd', 'meshtastic 1234']) {
        expect(
          FlutterBlueScanTransport.fromAdvertisement(
            id: 'mt',
            rssi: -60,
            advertisedName: name,
          )!.protocolHint,
          MeshProtocol.meshtastic,
        );
      }
      for (final name in ['MeshCore', 'MeshCore-ABCD', 'MESHCORE Team']) {
        expect(
          FlutterBlueScanTransport.fromAdvertisement(
            id: 'mc',
            rssi: -60,
            advertisedName: name,
          )!.protocolHint,
          MeshProtocol.meshcore,
        );
      }
      expect(
        FlutterBlueScanTransport.fromAdvertisement(
          id: 'cached',
          rssi: -60,
          advertisedName: '',
          platformName: 'MeshCore-1234',
        )!.protocolHint,
        MeshProtocol.meshcore,
      );
    },
  );

  test('current service overrides a stale name after changing firmware', () {
    expect(
      FlutterBlueScanTransport.fromAdvertisement(
        id: 'reflashed',
        rssi: -60,
        advertisedName: 'Meshtastic_abcd',
        serviceUuids: [MeshCoreProtocol.serviceUuid],
      )!.protocolHint,
      MeshProtocol.meshcore,
    );
    expect(
      FlutterBlueScanTransport.fromAdvertisement(
        id: 'reflashed',
        rssi: -60,
        advertisedName: 'MeshCore-abcd',
        serviceUuids: [MeshtasticBleTransport.serviceUuid],
      )!.protocolHint,
      MeshProtocol.meshtastic,
    );
    expect(
      FlutterBlueScanTransport.fromAdvertisement(
        id: 'ambiguous',
        rssi: -60,
        advertisedName: 'MeshCore-abcd',
        serviceUuids: [
          MeshtasticBleTransport.serviceUuid,
          MeshCoreProtocol.serviceUuid,
        ],
      ),
      isNull,
    );
  });

  test(
    'current advertised name is not replaced by stale cached identification',
    () {
      expect(
        FlutterBlueScanTransport.fromAdvertisement(
          id: 'cached',
          rssi: -60,
          advertisedName: 'Unrelated device',
          platformName: 'Meshtastic_abcd',
        ),
        isNull,
      );
    },
  );

  test(
    'scanner keeps only recognized radios and sorts both protocols by RSSI',
    () async {
      await scanner.start();
      transport.found.add(const [
        DiscoveredRadio(id: 'lamp', name: 'Lamp', rssi: -20),
        DiscoveredRadio(
          id: 'mc',
          name: 'Core',
          rssi: -70,
          protocolHint: MeshProtocol.meshcore,
        ),
        DiscoveredRadio(
          id: 'mt',
          name: 'Mesh',
          rssi: -50,
          protocolHint: MeshProtocol.meshtastic,
        ),
      ]);
      await _flush();
      expect(scanner.results.map((radio) => radio.id), ['mt', 'mc']);
      transport.found.add(const [
        DiscoveredRadio(
          id: 'mc',
          name: 'Core',
          rssi: -30,
          protocolHint: MeshProtocol.meshcore,
        ),
      ]);
      await _flush();
      expect(scanner.results.map((radio) => radio.id), ['mc', 'mt']);
    },
  );

  test(
    'permissions are obtained before reading Android adapter state',
    () async {
      final gate = transport.prepareGate = Completer<void>();
      final started = scanner.start();
      await _flush();
      expect(transport.prepared, isTrue);
      expect(transport.adapterSubscriptions, 0);
      expect(transport.events, isEmpty);
      gate.complete();
      await started;
      expect(transport.adapterSubscriptions, 1);
      expect(transport.events, ['start']);
    },
  );

  test('denied Android permissions do not read the adapter or scan', () async {
    transport.prepareError = StateError('Bluetooth-Zugriff fehlt.');
    await scanner.start();
    expect(transport.adapterSubscriptions, 0);
    expect(transport.events, isEmpty);
    expect(scanner.isScanning, isFalse);
    expect(scanner.error, contains('Bluetooth-Zugriff'));
  });

  test(
    'stop cancels permission preparation and late permission starts no scan',
    () async {
      final gate = transport.prepareGate = Completer<void>();
      final started = scanner.start();
      await _flush();
      await scanner.stop();
      await started;
      expect(scanner.isScanning, isFalse);
      gate.complete();
      await _flush();
      expect(transport.adapterSubscriptions, 0);
      expect(transport.events, isEmpty);
    },
  );

  test(
    'first iOS use waits through unknown and turningOn before native scan',
    () async {
      transport.currentAdapter = BluetoothAdapterState.unknown;
      final started = scanner.start();
      await _flush();
      expect(scanner.isScanning, isTrue);
      expect(transport.events, isEmpty);
      transport.setAdapter(BluetoothAdapterState.turningOn);
      await _flush();
      expect(transport.events, isEmpty);
      transport.setAdapter(BluetoothAdapterState.on);
      await started;
      expect(transport.events, ['start']);
      expect(scanner.error, isNull);
    },
  );

  test(
    'denied iOS permission shows a recoverable error without starting',
    () async {
      transport.currentAdapter = BluetoothAdapterState.unauthorized;
      await scanner.start();
      expect(transport.events, isEmpty);
      expect(scanner.isScanning, isFalse);
      expect(scanner.error, contains('Bluetooth-Zugriff'));
      transport.setAdapter(BluetoothAdapterState.on);
      await scanner.start();
      expect(transport.events, ['start']);
      expect(scanner.error, isNull);
    },
  );

  test(
    'stop cancels readiness wait without waiting for the permission timeout',
    () async {
      transport.currentAdapter = BluetoothAdapterState.unknown;
      final started = scanner.start();
      await _flush();
      await scanner.stop();
      await started;
      expect(scanner.isScanning, isFalse);
      expect(transport.events, isEmpty);
      expect(scanner.error, isNull);
      transport.setAdapter(BluetoothAdapterState.on);
      await _flush();
      expect(transport.events, isEmpty);
    },
  );

  test(
    'stop waits for in-flight native start and cannot stop a newer scan',
    () async {
      final gate = transport.nextStart = Completer<void>();
      final first = scanner.start();
      await _flush();
      expect(transport.events, ['start']);
      var stopped = false;
      final stopping = scanner.stop().then((_) {
        stopped = true;
      });
      final second = scanner.start();
      await _flush();
      expect(stopped, isFalse);
      expect(transport.events, ['start']);
      gate.complete();
      await Future.wait([first, stopping, second]);
      await _flush();
      expect(transport.events, ['start', 'stop', 'start']);
      expect(transport.scanningNow, isTrue);
      expect(scanner.isScanning, isTrue);
    },
  );

  test(
    'a new scan waits for old native stop and keeps its subscriptions',
    () async {
      await scanner.start();
      final gate = transport.nextStop = Completer<void>();
      final stopping = scanner.stop();
      await _flush();
      final started = scanner.start();
      await _flush();
      expect(transport.events, ['start', 'stop']);
      gate.complete();
      await Future.wait([stopping, started]);
      transport.found.add([
        const DiscoveredRadio(
          id: 'new',
          name: 'Radio',
          rssi: -50,
          protocolHint: MeshProtocol.meshcore,
        ),
      ]);
      await _flush();
      expect(transport.events, ['start', 'stop', 'start']);
      expect(scanner.results.single.id, 'new');
      expect(scanner.isScanning, isTrue);
    },
  );

  test('late discovery after stopping does not repopulate results', () async {
    await scanner.start();
    await scanner.stop();
    transport.found.add([
      const DiscoveredRadio(id: 'old', name: 'Old', rssi: -90),
    ]);
    await _flush();
    expect(scanner.results, isEmpty);
  });

  test(
    'unknown adapter timeout ends pending state without native scan',
    () async {
      transport.currentAdapter = BluetoothAdapterState.unknown;
      await scanner.start();
      expect(scanner.isScanning, isFalse);
      expect(scanner.error, contains('Bluetooth-Freigabe'));
      expect(transport.events, isEmpty);
    },
  );

  test(
    'failed native stop propagates so a connection cannot assume scan stopped',
    () async {
      await scanner.start();
      transport.stopError = StateError('native stop failed');
      await expectLater(scanner.stop(), throwsStateError);
      expect(scanner.error, contains('nicht beendet'));
      expect(transport.scanningNow, isTrue);
      await scanner.stop();
      expect(transport.scanningNow, isFalse);
    },
  );
}
