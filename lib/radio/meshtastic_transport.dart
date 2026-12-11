import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'ble_permissions.dart';
import 'pending_ble_connection.dart';

/// The documented Meshtastic BLE mailbox, isolated for protocol/lifecycle tests.
abstract interface class MeshtasticTransport {
  Stream<void> get dataAvailable;
  Stream<void> get disconnected;
  Future<void> open(String deviceId, {bool persistent = false});
  Future<List<int>> read();
  Future<void> write(List<int> bytes);
  Future<void> close();
}

class MeshtasticBleTransport implements MeshtasticTransport {
  MeshtasticBleTransport({
    BluetoothDevice Function(String deviceId)? deviceFactory,
    Stream<BluetoothAdapterState> Function()? adapterStates,
    Future<void> Function()? prepareBluetooth,
  }) : _createDevice = deviceFactory ?? BluetoothDevice.fromId,
       _adapterStates = adapterStates ?? (() => FlutterBluePlus.adapterState),
       _prepareBluetooth =
           prepareBluetooth ??
           (deviceFactory == null ? ensureBlePermissions : () async {});

  static const serviceUuid = '6ba1b218-15a8-461f-9fa8-5dcae273eafd';
  static const _readUuid = '2c55e69e-4993-11ed-b878-0242ac120002';
  static const _writeUuid = 'f75c76d2-129e-4dad-a1dd-7866124401e7';
  static const _notifyUuid = 'ed9da18c-a800-4f66-a670-aa7547e34453';

  final _available = StreamController<void>.broadcast();
  final _lost = StreamController<void>.broadcast();
  final BluetoothDevice Function(String deviceId) _createDevice;
  final Stream<BluetoothAdapterState> Function() _adapterStates;
  final Future<void> Function() _prepareBluetooth;
  BluetoothDevice? _device;
  BluetoothCharacteristic? _reader;
  BluetoothCharacteristic? _writer;
  StreamSubscription<List<int>>? _notifications;
  StreamSubscription<BluetoothConnectionState>? _connection;
  StreamSubscription<void>? _servicesReset;
  bool _closed = false;
  bool _cleanupComplete = false;
  bool _streamsClosed = false;
  Future<void>? _opening;
  Future<void>? _closing;
  PendingBleConnection? _pending;

  @override
  Stream<void> get dataAvailable => _available.stream;
  @override
  Stream<void> get disconnected => _lost.stream;

  @override
  Future<void> open(String deviceId, {bool persistent = false}) {
    final opening = _open(deviceId, persistent: persistent).whenComplete(() {
      _opening = null;
    });
    _opening = opening;
    return opening;
  }

  Future<void> _open(String deviceId, {required bool persistent}) async {
    _checkOpen();
    await _prepareBluetooth();
    _checkOpen();
    final device = _createDevice(deviceId);
    _device = device;
    if (persistent) {
      final pending = _pending = PendingBleConnection(
        device,
        adapterStates: _adapterStates(),
      );
      await pending.connect();
    } else {
      await device.connect(timeout: const Duration(seconds: 20), mtu: null);
    }
    _checkOpen();
    _connection = device.connectionState.listen((state) {
      if (!_closed && state == BluetoothConnectionState.disconnected) {
        _lost.add(null);
      }
    });
    _servicesReset = device.onServicesReset.listen((_) {
      if (!_closed) {
        _lost.addError(
          StateError(
            'Die Bluetooth-Dienste wurden geändert. Bitte neu verbinden.',
          ),
        );
      }
    });
    if (defaultTargetPlatform == TargetPlatform.android) {
      await device.requestMtu(512);
      _checkOpen();
    }
    final services = await device.discoverServices().timeout(
      const Duration(seconds: 15),
    );
    _checkOpen();
    final service = services
        .where((s) => s.uuid == Guid(serviceUuid))
        .firstOrNull;
    if (service == null) throw StateError('Meshtastic BLE-Dienst fehlt.');
    BluetoothCharacteristic find(String uuid) {
      final value = service.characteristics
          .where((c) => c.uuid == Guid(uuid))
          .firstOrNull;
      if (value == null) throw StateError('BLE-Charakteristik $uuid fehlt.');
      return value;
    }

    _reader = find(_readUuid);
    _writer = find(_writeUuid);
    final notifications = find(_notifyUuid);
    if (!_reader!.properties.read ||
        (!_writer!.properties.write &&
            !_writer!.properties.writeWithoutResponse)) {
      throw StateError(
        'Meshtastic BLE-Dienst unterstützt kein Lesen/Schreiben.',
      );
    }
    _notifications = notifications.onValueReceived.listen((_) {
      if (!_closed) _available.add(null);
    });
    await notifications
        .setNotifyValue(true)
        .timeout(const Duration(seconds: 10));
    _checkOpen();
  }

  @override
  Future<List<int>> read() {
    _checkOpen();
    final characteristic = _reader;
    if (characteristic == null) throw StateError('BLE ist noch nicht bereit.');
    return characteristic.read(timeout: 10);
  }

  @override
  Future<void> write(List<int> bytes) async {
    _checkOpen();
    final characteristic = _writer;
    final device = _device;
    if (characteristic == null || device == null) {
      throw StateError('BLE ist noch nicht bereit.');
    }
    if (bytes.length > 512) throw ArgumentError('BLE-Paket ist zu groß.');
    // A datagram must be one characteristic write. Splitting would corrupt it.
    final longWrite = bytes.length > device.mtuNow - 3;
    final withoutResponse = !characteristic.properties.write;
    if (longWrite && withoutResponse) {
      throw StateError('Bluetooth-MTU ist für diese Nachricht zu klein.');
    }
    await characteristic.write(
      bytes,
      withoutResponse: withoutResponse,
      allowLongWrite: longWrite,
      timeout: 15,
    );
    _checkOpen();
  }

  @override
  Future<void> close() {
    if (_cleanupComplete) return Future.value();
    if (_closing != null) return _closing!;
    _closed = true;
    _pending?.cancel();
    _reader = null;
    _writer = null;
    final closing = _finishClose().whenComplete(() {
      _closing = null;
    });
    _closing = closing;
    return closing;
  }

  Future<void> _finishClose() async {
    try {
      // Cancellation may race native connect. Interrupt it, then wait for the
      // attempt to settle before declaring that the final disconnect succeeded.
      final opening = _opening;
      if (opening != null) {
        try {
          await _device?.disconnect(queue: false);
        } catch (_) {
          // The final disconnect below remains authoritative and retryable.
        }
        await _pending?.registrationSettled;
        try {
          await opening;
        } catch (_) {
          // An interrupted open is expected here.
        }
      }
      await Future.wait<void>([
        if (_connection != null) _connection!.cancel(),
        if (_servicesReset != null) _servicesReset!.cancel(),
        if (_notifications != null) _notifications!.cancel(),
        if (_device != null) _device!.disconnect(queue: false),
      ]);
      _device = null;
      _pending = null;
      _connection = null;
      _servicesReset = null;
      _notifications = null;
      _cleanupComplete = true;
    } finally {
      if (!_streamsClosed) {
        _streamsClosed = true;
        await _available.close();
        await _lost.close();
      }
    }
  }

  void _checkOpen() {
    if (_closed) throw StateError('Bluetooth-Verbindung wurde beendet.');
  }
}
