import 'dart:async';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';

/// Leaves discovery of a previously paired device to CoreBluetooth, without
/// holding FlutterBluePlus's global operation mutex while it is out of range.
/// The owner must still disconnect the native device after [cancel], and await
/// [registrationSettled] before its final disconnect to cover a late register.
class PendingBleConnection {
  PendingBleConnection(this.device, {this.adapterStates});

  final BluetoothDevice device;
  final Stream<BluetoothAdapterState>? adapterStates;
  final _connected = Completer<void>();
  final _adapterReady = Completer<void>();
  StreamSubscription<BluetoothConnectionState>? _states;
  StreamSubscription<BluetoothAdapterState>? _adapter;
  Future<void>? _job;
  Future<void> _registrationSettled = Future.value();
  bool _registered = false;
  bool _sawConnected = false;
  bool _cancelled = false;

  Future<void> get registrationSettled => _registrationSettled;

  Future<void> connect() => _job ??= _connect();

  Future<void> _connect() async {
    // Observe errors before subscribing or starting the native registration;
    // cancellation can arrive while the MethodChannel call is still pending.
    unawaited(_connected.future.then<void>((_) {}, onError: (Object _) {}));
    if (_cancelled) {
      throw StateError('Bluetooth-Verbindungsversuch abgebrochen.');
    }
    _states = device.connectionState.listen(
      (state) {
        _sawConnected = state == BluetoothConnectionState.connected;
        _completeIfConnected();
      },
      onError: (Object error, StackTrace stack) => _fail(error, stack),
      onDone: () =>
          _fail(StateError('Bluetooth-Verbindungsüberwachung beendet.')),
    );
    _registrationSettled = _register().then<void>((_) {
      _registered = true;
      _sawConnected = _sawConnected || device.isConnected;
      _completeIfConnected();
    }, onError: (Object error, StackTrace stack) => _fail(error, stack));
    try {
      await _connected.future;
    } finally {
      final states = _states;
      final adapter = _adapter;
      if (states != null) await states.cancel();
      if (adapter != null) await adapter.cancel();
      _states = null;
      _adapter = null;
    }
  }

  Future<void> _register() async {
    final adapterStates = this.adapterStates;
    if (adapterStates != null) {
      _adapter = adapterStates.listen(
        (state) {
          if (_adapterReady.isCompleted) return;
          if (state == BluetoothAdapterState.on) {
            _adapterReady.complete();
          } else if (state == BluetoothAdapterState.unauthorized ||
              state == BluetoothAdapterState.unavailable) {
            _adapterReady.completeError(
              StateError('Bluetooth ist nicht verfügbar oder nicht erlaubt.'),
            );
          }
        },
        onError: (Object error, StackTrace stack) {
          if (!_adapterReady.isCompleted) {
            _adapterReady.completeError(error, stack);
          }
        },
        onDone: () {
          if (!_adapterReady.isCompleted) {
            _adapterReady.completeError(
              StateError('Bluetooth-Adapterüberwachung beendet.'),
            );
          }
        },
      );
      await _adapterReady.future;
      await _adapter?.cancel();
      _adapter = null;
    }
    if (_cancelled) {
      throw StateError('Bluetooth-Verbindungsversuch abgebrochen.');
    }
    await device.connect(autoConnect: true, mtu: null);
  }

  void _completeIfConnected() {
    if (!_cancelled &&
        _registered &&
        _sawConnected &&
        !_connected.isCompleted) {
      _connected.complete();
    }
  }

  void _fail(Object error, [StackTrace? stack]) {
    if (!_connected.isCompleted) _connected.completeError(error, stack);
  }

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    if (!_adapterReady.isCompleted) _adapterReady.complete();
    // There is no listener yet if cancellation precedes connect().
    if (_job != null) {
      _fail(StateError('Bluetooth-Verbindungsversuch abgebrochen.'));
    }
  }
}
