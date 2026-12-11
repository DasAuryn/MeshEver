import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'ble_permissions.dart';
import 'meshcore_protocol.dart';
import 'meshtastic_transport.dart';
import 'radio_endpoint.dart';

class DiscoveredRadio {
  const DiscoveredRadio({
    required this.id,
    required this.name,
    required this.rssi,
    this.protocolHint,
  });

  final String id;
  final String name;
  final int rssi;
  final MeshProtocol? protocolHint;
}

abstract class RadioScanner extends ChangeNotifier {
  bool get isScanning;
  List<DiscoveredRadio> get results;
  String? get error;
  Future<void> start();
  Future<void> stop();
}

/// Native boundary, injectable to exercise permission and cancellation races.
abstract class BleScanTransport {
  Future<bool> get isSupported;
  Stream<BluetoothAdapterState> get adapterState;
  Stream<List<DiscoveredRadio>> get results;
  Stream<bool> get scanning;
  Future<void> start();
  Future<void> stop();
  Future<void> prepare();
}

class FlutterBlueScanTransport implements BleScanTransport {
  @override
  Future<void> prepare() => ensureBlePermissions();

  /// A service UUID or an explicit protocol name is required. A cached iOS
  /// name may predate reflashing, so advertised services take precedence.
  /// Nordic UART is shared by other products; the companion handshake still
  /// verifies that this service actually speaks MeshCore.
  static DiscoveredRadio? fromAdvertisement({
    required String id,
    required int rssi,
    required String advertisedName,
    String platformName = '',
    Iterable<String> serviceUuids = const [],
  }) {
    final services = serviceUuids
        .map((uuid) => uuid.trim().toLowerCase())
        .toSet();
    final meshtastic = services.contains(MeshtasticBleTransport.serviceUuid);
    final meshcore = services.contains(MeshCoreProtocol.serviceUuid);
    if (meshtastic && meshcore) return null;
    final name = advertisedName.trim().isNotEmpty
        ? advertisedName.trim()
        : platformName.trim();
    final MeshProtocol? hint;
    if (meshtastic) {
      hint = MeshProtocol.meshtastic;
    } else if (meshcore) {
      hint = MeshProtocol.meshcore;
    } else if (RegExp(
      r'^meshtastic(?:$|[_\s-])',
      caseSensitive: false,
    ).hasMatch(name)) {
      hint = MeshProtocol.meshtastic;
    } else if (RegExp(
      r'^meshcore(?:$|[_\s-])',
      caseSensitive: false,
    ).hasMatch(name)) {
      hint = MeshProtocol.meshcore;
    } else {
      return null;
    }
    return DiscoveredRadio(
      id: id,
      name: name.isEmpty ? hint.label : name,
      rssi: rssi,
      protocolHint: hint,
    );
  }

  @override
  Future<bool> get isSupported => FlutterBluePlus.isSupported;
  @override
  Stream<BluetoothAdapterState> get adapterState =>
      FlutterBluePlus.adapterState;
  @override
  Stream<bool> get scanning => FlutterBluePlus.isScanning;
  @override
  Stream<List<DiscoveredRadio>> get results =>
      FlutterBluePlus.onScanResults.map((results) {
        final radios = <DiscoveredRadio>[];
        for (final result in results) {
          final radio = fromAdvertisement(
            id: result.device.remoteId.str,
            rssi: result.rssi,
            advertisedName: result.advertisementData.advName,
            platformName: result.device.platformName,
            serviceUuids: result.advertisementData.serviceUuids.map(
              (uuid) => uuid.str,
            ),
          );
          if (radio != null) radios.add(radio);
        }
        return radios;
      });
  @override
  Future<void> start() =>
      FlutterBluePlus.startScan(timeout: const Duration(seconds: 12));
  @override
  Future<void> stop() => FlutterBluePlus.stopScan();
}

/// One scanner for both slots. The native lifecycle is serialized so stopping
/// an old scan can never stop a newer scan or race a subsequent connection.
class BleRadioScanner extends RadioScanner {
  BleRadioScanner({
    BleScanTransport? transport,
    this.readinessTimeout = const Duration(seconds: 45),
  }) : _transport = transport ?? FlutterBlueScanTransport();

  final BleScanTransport _transport;
  final Duration readinessTimeout;
  final Map<String, DiscoveredRadio> _devices = {};
  StreamSubscription<List<DiscoveredRadio>>? _resultsSubscription;
  StreamSubscription<bool>? _stateSubscription;
  Future<void> _operations = Future.value();
  Completer<void>? _cancelSetup;
  bool _nativeScanStarted = false;
  bool _scanning = false;
  bool _disposed = false;
  int _generation = 0;
  String? _error;

  @override
  bool get isScanning => _scanning;
  @override
  String? get error => _error;
  @override
  List<DiscoveredRadio> get results => List.unmodifiable(
    _devices.values.toList()..sort((a, b) => b.rssi.compareTo(a.rssi)),
  );

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  bool _current(int generation) => !_disposed && generation == _generation;

  Future<void> _enqueue(Future<void> Function() operation) {
    final result = _operations.then((_) => operation());
    // Keep cleanup possible even if a native operation fails.
    _operations = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  @override
  Future<void> start() {
    if (_scanning || _disposed) return Future.value();
    final generation = ++_generation;
    final cancellation = _cancelSetup = Completer<void>();
    _error = null;
    _devices.clear();
    _scanning = true;
    _notify();
    return _enqueue(() async {
      if (!_current(generation)) return;
      try {
        await _stopNative();
        if (!_current(generation)) return;
        final prepared = await Future.any([
          _transport.prepare().then((_) => true),
          cancellation.future.then((_) => false),
        ]);
        if (!prepared || !_current(generation)) return;
        if (!await _transport.isSupported) {
          throw StateError(
            'Bluetooth LE ist auf diesem Gerät nicht verfügbar.',
          );
        }
        if (!_current(generation)) return;
        // CBCentralManager begins at unknown on first use and while the iOS
        // permission prompt is visible. isSupported does not mean powered on.
        final adapter = await _waitForAdapter(cancellation.future);
        if (!_current(generation) || adapter == null) return;
        if (adapter != BluetoothAdapterState.on) {
          throw StateError(switch (adapter) {
            BluetoothAdapterState.unauthorized =>
              'Bluetooth-Zugriff fehlt. Bitte MeshEver in den Geräteeinstellungen erlauben.',
            BluetoothAdapterState.off =>
              'Bitte Bluetooth in den Geräteeinstellungen einschalten.',
            _ => 'Bluetooth ist derzeit nicht verfügbar.',
          });
        }
        _resultsSubscription = _transport.results.listen(
          (radios) {
            if (!_current(generation)) return;
            for (final radio in radios) {
              if (radio.protocolHint == null) continue;
              _devices[radio.id] = radio;
            }
            _notify();
          },
          onError: (Object error) {
            if (!_current(generation)) return;
            _error = 'Bluetooth-Suche fehlgeschlagen: $error';
            unawaited(stop().catchError((Object _) {}));
          },
        );
        _nativeScanStarted = true;
        await _transport.start();
        if (!_current(generation)) {
          await _stopNative();
          return;
        }
        _stateSubscription = _transport.scanning.listen(
          (value) {
            if (!_current(generation)) return;
            _scanning = value;
            _notify();
          },
          onError: (Object error) {
            if (!_current(generation)) return;
            _error = 'Bluetooth-Status fehlgeschlagen: $error';
            unawaited(stop().catchError((Object _) {}));
          },
        );
      } catch (error) {
        if (_current(generation)) {
          _error = 'Bluetooth-Suche fehlgeschlagen: $error';
          _scanning = false;
          _notify();
        }
        try {
          // Inline cleanup: queuing stop() here would await our own operation.
          await _stopNative();
        } catch (cleanupError) {
          if (_current(generation)) {
            _error =
                'Bluetooth-Suche konnte nicht beendet werden: $cleanupError';
          }
        }
      } finally {
        if (identical(_cancelSetup, cancellation)) _cancelSetup = null;
        if (_current(generation)) _notify();
      }
    });
  }

  Future<BluetoothAdapterState?> _waitForAdapter(Future<void> cancelled) async {
    final result = Completer<BluetoothAdapterState?>();
    final subscription = _transport.adapterState.listen(
      (state) {
        if (!result.isCompleted &&
            state != BluetoothAdapterState.unknown &&
            state != BluetoothAdapterState.turningOn) {
          result.complete(state);
        }
      },
      onError: (Object error) {
        if (!result.isCompleted) result.completeError(error);
      },
    );
    final timeout = Timer(readinessTimeout, () {
      if (!result.isCompleted) {
        result.completeError(
          TimeoutException(
            'Bluetooth-Freigabe wurde nicht abgeschlossen.',
            readinessTimeout,
          ),
        );
      }
    });
    unawaited(
      cancelled.then((_) {
        if (!result.isCompleted) result.complete(null);
      }),
    );
    try {
      return await result.future;
    } finally {
      timeout.cancel();
      await subscription.cancel();
    }
  }

  Future<void> _stopNative() async {
    final results = _resultsSubscription;
    final state = _stateSubscription;
    _resultsSubscription = null;
    _stateSubscription = null;
    await results?.cancel();
    await state?.cancel();
    if (_nativeScanStarted) {
      await _transport.stop();
      _nativeScanStarted = false;
    }
  }

  @override
  Future<void> stop() {
    final generation = ++_generation;
    if (_cancelSetup case final cancellation? when !cancellation.isCompleted) {
      cancellation.complete();
    }
    _scanning = false;
    _notify();
    return _enqueue(() async {
      try {
        await _stopNative();
      } catch (error) {
        if (_current(generation)) {
          _error = 'Bluetooth-Suche konnte nicht beendet werden: $error';
        }
        // A caller connecting a radio must know that native scanning persists.
        rethrow;
      } finally {
        if (_current(generation)) _notify();
      }
    });
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(stop().catchError((Object _) {}));
    super.dispose();
  }
}
