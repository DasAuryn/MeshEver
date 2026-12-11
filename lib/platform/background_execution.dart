import 'dart:async';

import 'package:flutter/services.dart';

/// A finite execution allowance for finishing work across iOS suspension.
///
/// This is not a background service or timer. Core Bluetooth supplies the wake
/// event; the allowance only protects the resulting transfer while it finishes.
abstract interface class BackgroundExecution {
  Future<bool> begin();
  Future<void> end();
  Stream<void> get expired;
}

class NoopBackgroundExecution implements BackgroundExecution {
  const NoopBackgroundExecution();

  @override
  Future<bool> begin() async => true;

  @override
  Future<void> end() async {}

  @override
  Stream<void> get expired => const Stream<void>.empty();
}

/// One shared native allowance covering all currently pending bridge work.
///
/// Callers serialize begin/end and end as soon as both forwarding queues drain.
class MethodChannelBackgroundExecution implements BackgroundExecution {
  MethodChannelBackgroundExecution({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('app.meshever/background') {
    _channel.setMethodCallHandler(_handleNativeCall);
  }

  final MethodChannel _channel;
  final StreamController<void> _expirationEvents =
      StreamController<void>.broadcast(sync: true);
  bool _disposed = false;

  @override
  Stream<void> get expired => _expirationEvents.stream;

  Future<void> _handleNativeCall(MethodCall call) async {
    if (!_disposed && call.method == 'expired') {
      _expirationEvents.add(null);
    }
  }

  @override
  Future<bool> begin() async {
    if (_disposed) return false;
    // Keep a missing native integration distinguishable from UIKit denying an
    // additional assertion. BLE wake handling itself needs neither to succeed.
    return await _channel.invokeMethod<bool>('begin') ?? false;
  }

  @override
  Future<void> end() async {
    try {
      await _channel.invokeMethod<void>('end');
    } on MissingPluginException {
      // No native allowance exists if the platform service is unavailable.
    } on PlatformException {
      // Native expiration still ends any allowance independently of Dart.
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _channel.setMethodCallHandler(null);
    await end();
    await _expirationEvents.close();
  }
}

class IosBackgroundExecution extends MethodChannelBackgroundExecution {
  IosBackgroundExecution({super.channel});
}

class AndroidBackgroundExecution extends MethodChannelBackgroundExecution {
  AndroidBackgroundExecution({
    super.channel,
    MethodChannel serviceChannel = const MethodChannel(
      'app.meshever/radio_service',
    ),
  }) : _serviceChannel = serviceChannel;

  final MethodChannel _serviceChannel;
  bool _serviceDisposed = false;

  Future<bool> setRadiosActive(bool active) async {
    if (_serviceDisposed) return false;
    return await _serviceChannel.invokeMethod<bool>('setActive', active) ??
        false;
  }

  @override
  Future<void> dispose() async {
    if (_serviceDisposed) return;
    await setRadiosActive(false);
    _serviceDisposed = true;
    await super.dispose();
  }
}
