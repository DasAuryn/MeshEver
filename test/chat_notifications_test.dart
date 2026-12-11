import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:meshever/services/chat_notifications.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('test.meshever/notifications');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const target = NotificationChatTarget(
    protocol: MeshProtocol.meshcore,
    deviceId: 'RADIO-B',
    channel: 2,
    peerId: 'abcd',
    peerName: 'Empfangen',
  );
  late IosChatNotifications notifications;
  late List<MethodCall> calls;
  var enabled = false;
  var denied = false;
  Object? pendingOpen;

  setUp(() {
    calls = [];
    enabled = false;
    denied = false;
    pendingOpen = null;
    notifications = IosChatNotifications(channel: channel);
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'initialize':
        case 'getState':
          return {'enabled': enabled, 'permissionDenied': denied};
        case 'takePendingOpen':
          return pendingOpen;
        case 'setEnabled':
          enabled = call.arguments == true && !denied;
          return {'enabled': enabled, 'permissionDenied': denied};
        case 'show':
          return null;
      }
      throw StateError('Unexpected native call ${call.method}');
    });
  });
  tearDown(() {
    notifications.dispose();
    messenger.setMockMethodCallHandler(channel, null);
  });

  Future<void> nativeCall(String method, Object? arguments) async {
    final replied = Completer<void>();
    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(MethodCall(method, arguments)),
      (_) => replied.complete(),
    );
    await replied.future;
  }

  Future<void> nativeOpen(Object? arguments) => nativeCall('opened', arguments);

  test(
    'startup starts the native first-foreground flow once and restores its pending tap',
    () async {
      enabled = true;
      pendingOpen = target.toMap();
      final opened = <NotificationChatTarget>[];
      final subscription = notifications.opened.listen(opened.add);
      await notifications.initialize();
      await notifications.initialize();
      expect(calls.map((call) => call.method), [
        'initialize',
        'takePendingOpen',
      ]);
      expect(notifications.enabled, isTrue);
      expect(opened.single.deviceId, 'RADIO-B');
      expect(opened.single.peerName, 'Empfangen');
      await subscription.cancel();
    },
  );

  test(
    'compatibility setter cannot claim enabled after native permission denial',
    () async {
      await notifications.initialize();
      denied = true;
      await notifications.setEnabled(true);
      expect(notifications.enabled, isFalse);
      expect(notifications.permissionDenied, isTrue);
      expect(
        calls.where((call) => call.method == 'setEnabled').single.arguments,
        isTrue,
      );
      await notifications.setEnabled(false);
      expect(calls.last.arguments, isFalse);
    },
  );

  test(
    'background startup accepts a later foreground permission grant',
    () async {
      await notifications.initialize();
      expect(notifications.enabled, isFalse);
      var changes = 0;
      notifications.addListener(() => changes++);
      await nativeCall('stateChanged', {
        'enabled': true,
        'permissionDenied': false,
      });
      expect(notifications.enabled, isTrue);
      expect(notifications.permissionDenied, isFalse);
      expect(changes, 1);
      expect(calls.where((call) => call.method == 'setEnabled'), isEmpty);
    },
  );

  test(
    'native denial survives repeated initialization without another request',
    () async {
      denied = true;
      await notifications.initialize();
      await notifications.initialize();
      await nativeCall('stateChanged', {
        'enabled': false,
        'permissionDenied': true,
      });
      await notifications.refreshPermission();
      expect(notifications.enabled, isFalse);
      expect(notifications.permissionDenied, isTrue);
      expect(calls.where((call) => call.method == 'initialize'), hasLength(1));
      expect(calls.where((call) => call.method == 'setEnabled'), isEmpty);
    },
  );

  test(
    'foreground grant cannot be overwritten by an older initialization response',
    () async {
      final initial = Completer<Object?>();
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'initialize') return initial.future;
        if (call.method == 'takePendingOpen') return target.toMap();
        throw StateError('Unexpected call');
      });
      final opened = <NotificationChatTarget>[];
      final subscription = notifications.opened.listen(opened.add);
      final starting = notifications.initialize();
      await nativeCall('stateChanged', {
        'enabled': true,
        'permissionDenied': false,
      });
      initial.complete({'enabled': false, 'permissionDenied': false});
      await starting;
      expect(notifications.enabled, isTrue);
      expect(opened.single.deviceId, target.deviceId);
      await subscription.cancel();
    },
  );

  test(
    'activation updates outrank stale refresh replies and enable local scheduling',
    () async {
      final stale = Completer<Object?>();
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        if (call.method == 'getState') return stale.future;
        return null;
      });
      final refreshing = notifications.refreshPermission();
      await nativeCall('stateChanged', {
        'enabled': true,
        'permissionDenied': false,
      });
      stale.complete({'enabled': false, 'permissionDenied': true});
      await refreshing;
      await notifications.show(
        const ChatNotification(
          id: 'new',
          target: target,
          sender: 'Sender',
          radioName: 'Radio',
          text: 'Message',
        ),
      );
      expect(notifications.enabled, isTrue);
      expect(notifications.permissionDenied, isFalse);
      expect(calls.last.method, 'show');
    },
  );

  test(
    'native update during compatibility setter does not leave refresh locked',
    () async {
      final mutation = Completer<Object?>();
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        if (call.method == 'setEnabled') return mutation.future;
        return {'enabled': false, 'permissionDenied': true};
      });
      final enabling = notifications.setEnabled(true);
      await nativeCall('stateChanged', {
        'enabled': true,
        'permissionDenied': false,
      });
      mutation.complete({'enabled': false, 'permissionDenied': false});
      await enabling;
      expect(notifications.enabled, isTrue);
      await notifications.refreshPermission();
      expect(calls.last.method, 'getState');
      expect(notifications.permissionDenied, isTrue);
    },
  );

  test(
    'show preserves body and identity, and disabled skips native scheduling',
    () async {
      const item = ChatNotification(
        id: 'stable-message',
        target: target,
        sender: 'Empfangen',
        radioName: 'Bad state: My radio',
        text: 'Ungültige MeshCore-Pfadkennung.',
      );
      await notifications.show(item);
      expect(calls, isEmpty);
      await notifications.setEnabled(true);
      await notifications.show(item);
      final arguments = calls.last.arguments as Map;
      expect(calls.last.method, 'show');
      expect(arguments['text'], item.text);
      expect(arguments['sender'], item.sender);
      expect(arguments['target'], target.toMap());
      await notifications.setEnabled(false);
      final length = calls.length;
      await notifications.show(item);
      expect(calls.length, length);
    },
  );

  test(
    'late permission refresh cannot overwrite explicit toggle result',
    () async {
      final stale = Completer<Object?>();
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getState') return stale.future;
        return {'enabled': true, 'permissionDenied': false};
      });
      final refreshing = notifications.refreshPermission();
      await Future<void>.delayed(Duration.zero);
      await notifications.setEnabled(true);
      stale.complete({'enabled': false, 'permissionDenied': true});
      await refreshing;
      expect(notifications.enabled, isTrue);
      expect(notifications.permissionDenied, isFalse);
    },
  );

  test('refresh during permission prompt cannot overwrite mutation', () async {
    final mutation = Completer<Object?>();
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'setEnabled') return mutation.future;
      return {'enabled': false, 'permissionDenied': true};
    });
    final enabling = notifications.setEnabled(true);
    await notifications.refreshPermission();
    mutation.complete({'enabled': true, 'permissionDenied': false});
    await enabling;
    expect(calls.map((call) => call.method), ['setEnabled']);
    expect(notifications.enabled, isTrue);
  });

  test(
    'tap accepts only complete typed radio targets; names remain verbatim',
    () async {
      final opened = <NotificationChatTarget>[];
      final subscription = notifications.opened.listen(opened.add);
      await nativeOpen({
        'protocol': 'unknown',
        'deviceId': 'radio-b',
        'channel': 2,
      });
      await nativeOpen({'protocol': 'meshcore', 'deviceId': '', 'channel': 2});
      await nativeOpen({
        'protocol': 'meshcore',
        'deviceId': 'b',
        'channel': '2',
      });
      await nativeOpen({...target.toMap(), 'peerId': ''});
      expect(opened, isEmpty);
      await nativeOpen(target.toMap());
      expect(opened.single.peerName, 'Empfangen');
      await subscription.cancel();
    },
  );

  test(
    'dispose during native result prevents updates and late opens',
    () async {
      final response = Completer<Object?>();
      messenger.setMockMethodCallHandler(channel, (_) => response.future);
      final refresh = notifications.refreshPermission();
      notifications.dispose();
      response.complete({'enabled': true, 'permissionDenied': false});
      await refresh;
      expect(notifications.enabled, isFalse);
      await expectLater(notifications.opened, emitsDone);
    },
  );
}
