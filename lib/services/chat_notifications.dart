import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../radio/radio_endpoint.dart';

/// A stable radio identity, not a slot number: slots can be reassigned later.
class NotificationChatTarget {
  const NotificationChatTarget({
    required this.protocol,
    required this.deviceId,
    required this.channel,
    this.peerId,
    this.peerName,
  });

  final MeshProtocol protocol;
  final String deviceId;
  final int channel;
  final String? peerId;
  final String? peerName;

  Map<String, Object> toMap() => {
    'protocol': protocol.name,
    'deviceId': deviceId,
    'channel': channel,
    'peerId': ?peerId,
    'peerName': ?peerName,
  };

  static NotificationChatTarget? fromMap(Object? value) {
    if (value is! Map) return null;
    final protocol = MeshProtocol.values
        .where((item) => item.name == value['protocol'])
        .firstOrNull;
    final deviceId = value['deviceId'];
    final channel = value['channel'];
    final peerId = value['peerId'];
    final peerName = value['peerName'];
    if (protocol == null ||
        deviceId is! String ||
        deviceId.trim().isEmpty ||
        channel is! int ||
        channel < 0 ||
        (peerId != null && (peerId is! String || peerId.isEmpty)) ||
        (peerName != null && peerName is! String)) {
      return null;
    }
    return NotificationChatTarget(
      protocol: protocol,
      deviceId: deviceId,
      channel: channel,
      peerId: peerId as String?,
      peerName: peerName as String?,
    );
  }
}

class ChatNotification {
  const ChatNotification({
    required this.id,
    required this.target,
    required this.sender,
    required this.radioName,
    required this.text,
  });
  final String id;
  final NotificationChatTarget target;
  final String sender;
  final String radioName;
  final String text;
}

/// Initialization starts the native first-foreground permission flow.
abstract class ChatNotifications extends ChangeNotifier {
  bool get enabled;
  bool get permissionDenied;
  Stream<NotificationChatTarget> get opened;
  Future<void> initialize();
  Future<void> refreshPermission();
  Future<void> setEnabled(bool enabled);
  Future<void> show(ChatNotification notification);
}

class NoopChatNotifications extends ChatNotifications {
  @override
  bool get enabled => false;
  @override
  bool get permissionDenied => false;
  @override
  Stream<NotificationChatTarget> get opened => const Stream.empty();
  @override
  Future<void> initialize() async {}
  @override
  Future<void> refreshPermission() async {}
  @override
  Future<void> setEnabled(bool enabled) async {}
  @override
  Future<void> show(ChatNotification notification) async {}
}

/// Native iOS local notifications. This does not establish a background receive
/// service: only messages delivered by the existing BLE connection can alert.
class MethodChannelChatNotifications extends ChatNotifications {
  MethodChannelChatNotifications({MethodChannel? channel})
    : _channel =
          channel ?? const MethodChannel('app.meshever/chat_notifications') {
    _channel.setMethodCallHandler(_handleNativeCall);
  }

  final MethodChannel _channel;
  final _opened = StreamController<NotificationChatTarget>.broadcast(
    sync: true,
  );
  bool _enabled = false;
  bool _permissionDenied = false;
  bool _disposed = false;
  Future<void>? _initialization;
  int _stateRevision = 0;
  bool _changingPreference = false;
  Object? _preferenceOperation;

  @override
  bool get enabled => _enabled;
  @override
  bool get permissionDenied => _permissionDenied;
  @override
  Stream<NotificationChatTarget> get opened => _opened.stream;

  @override
  Future<void> initialize() => _initialization ??= _initialize();

  Future<void> _initialize() async {
    final revision = _stateRevision;
    final state = await _channel.invokeMethod<Object?>('initialize');
    if (revision == _stateRevision && !_changingPreference) _readState(state);
    if (_disposed) return;
    // Native queues cold-launch taps until this handshake. The Dart handler and
    // controller listener have both been installed before pending taps drain.
    _emitOpen(await _channel.invokeMethod<Object?>('takePendingOpen'));
  }

  @override
  Future<void> refreshPermission() async {
    if (_disposed || _changingPreference) return;
    final revision = _stateRevision;
    final state = await _channel.invokeMethod<Object?>('getState');
    if (revision == _stateRevision && !_changingPreference) _readState(state);
  }

  @override
  Future<void> setEnabled(bool enabled) async {
    if (_disposed) return;
    final revision = ++_stateRevision;
    final operation = _preferenceOperation = Object();
    _changingPreference = true;
    try {
      final state = await _channel.invokeMethod<Object?>('setEnabled', enabled);
      if (revision == _stateRevision) _readState(state);
    } finally {
      if (identical(operation, _preferenceOperation)) {
        _changingPreference = false;
        _preferenceOperation = null;
      }
    }
  }

  void _readState(Object? state) {
    if (_disposed || state is! Map) return;
    _enabled = state['enabled'] == true;
    _permissionDenied = state['permissionDenied'] == true;
    notifyListeners();
  }

  @override
  Future<void> show(ChatNotification notification) async {
    if (_disposed || !_enabled) return;
    await _channel.invokeMethod<void>('show', {
      'id': notification.id,
      'target': notification.target.toMap(),
      'sender': notification.sender,
      'radioName': notification.radioName,
      'text': notification.text,
    });
  }

  Future<void> _handleNativeCall(MethodCall call) async {
    if (call.method == 'opened') _emitOpen(call.arguments);
    if (call.method == 'stateChanged') {
      // A deferred first-use dialog or a return from iOS Settings can finish
      // after an older getState/initialize response was already in flight.
      ++_stateRevision;
      _readState(call.arguments);
    }
  }

  void _emitOpen(Object? value) {
    if (_disposed) return;
    final target = NotificationChatTarget.fromMap(value);
    if (target != null) _opened.add(target);
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _channel.setMethodCallHandler(null);
    unawaited(_opened.close());
    super.dispose();
  }
}

class IosChatNotifications extends MethodChannelChatNotifications {
  IosChatNotifications({super.channel});
}

class AndroidChatNotifications extends MethodChannelChatNotifications {
  AndroidChatNotifications({super.channel});
}
