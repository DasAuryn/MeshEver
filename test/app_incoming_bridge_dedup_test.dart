import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/chat/chat_preferences.dart';
import 'package:meshever/chat/incoming_bridge_deduplicator.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:meshever/services/chat_notifications.dart';

import 'app_controller_test.dart' show TestRadio, TestScanner, deviceA, deviceB;

class _Notifications extends NoopChatNotifications {
  final shown = <ChatNotification>[];
  @override
  bool get enabled => true;
  @override
  Future<void> show(ChatNotification notification) async =>
      shown.add(notification);
}

class _SlowPreferences extends MemoryChatPreferences {
  final loaded = Completer<List<ChatEntry>>();
  @override
  Future<List<ChatEntry>> load(MeshProtocol protocol, String deviceId) =>
      loaded.future;
}

class _QueuedRadio extends TestRadio {
  _QueuedRadio(super.protocol);
  Completer<void>? beforeWrite;
  @override
  Future<SendReceipt> sendBridgedText({
    required int channel,
    required String text,
    required bool Function() isCurrent,
  }) async {
    await beforeWrite?.future;
    if (!isCurrent()) throw StateError('Cancelled before writing');
    return sendText(channel: channel, text: text);
  }
}

void _receive(
  TestRadio radio,
  String id, {
  String text = '[MC] Hallo',
  String sender = 'First bridge',
  int channel = 0,
  bool direct = false,
}) {
  radio.incoming.add(
    RadioMessage(
      id: id,
      sender: sender,
      senderId: id,
      channel: channel,
      text: text,
      receivedAt: id == 'first' ? DateTime.utc(2099) : DateTime.utc(1900),
      isDirect: direct,
    ),
  );
}

void main() {
  late DateTime now;
  late _Notifications notifications;
  late AppController controller;
  AppController create({ChatPreferences? preferences}) => AppController(
    createRadio: _QueuedRadio.new,
    scanner: TestScanner(),
    chatPreferences: preferences,
    notifications: notifications,
    bridgeChatDeduplicator: IncomingBridgeDeduplicator(now: () => now),
  );
  setUp(() {
    now = DateTime.utc(2026, 9, 24, 12);
    notifications = _Notifications();
  });
  tearDown(() => controller.dispose());

  test(
    'two relay senders produce one incoming chat and notification despite remote clock skew',
    () async {
      controller = create();
      await controller.connectDevice(0, deviceA);
      await controller.flushPreferences();
      final radio = controller.slots[0].endpoint as TestRadio;
      _receive(radio, 'first');
      _receive(radio, 'second', sender: 'Second bridge');
      await controller.flushPreferences();
      await Future<void>.delayed(Duration.zero);
      expect(controller.slots[0].history, hasLength(1));
      expect(controller.slots[0].history.single.sender, 'First bridge');
      expect(controller.slots[0].history.single.seenAt, now);
      expect(notifications.shown, hasLength(1));
      now = now.add(const Duration(seconds: 30));
      _receive(radio, 'later');
      await Future<void>.delayed(Duration.zero);
      expect(controller.slots[0].history, hasLength(2));
      expect(notifications.shown, hasLength(2));
    },
  );

  test(
    'normal repetitions direct text channels and other receiving radios stay separate',
    () async {
      controller = create();
      await controller.connectDevice(0, deviceA);
      await controller.connectDevice(1, deviceB);
      await controller.flushPreferences();
      final a = controller.slots[0].endpoint as TestRadio;
      final b = controller.slots[1].endpoint as TestRadio;
      _receive(a, 'a');
      _receive(b, 'b');
      _receive(a, 'channel', channel: 1);
      _receive(a, 'direct-one', direct: true);
      _receive(a, 'direct-two', direct: true);
      _receive(a, 'plain-one', text: 'Hallo');
      _receive(a, 'plain-two', text: 'Hallo');
      await Future<void>.delayed(Duration.zero);
      expect(controller.slots[0].history, hasLength(6));
      expect(controller.slots[1].history, hasLength(1));
      expect(notifications.shown, hasLength(7));
    },
  );

  test(
    'recent restored history wins over a different relay received before disk load finishes',
    () async {
      final preferences = _SlowPreferences();
      controller = create(preferences: preferences);
      await controller.connectDevice(0, deviceA);
      final radio = controller.slots[0].endpoint as TestRadio;
      _receive(radio, 'live-copy');
      expect(notifications.shown, isEmpty);
      preferences.loaded.complete([
        ChatEntry(
          id: 'saved-original',
          sender: 'Original',
          text: '[MC] Hallo',
          at: DateTime.utc(2050),
          seenAt: now.subtract(const Duration(seconds: 10)),
          outgoing: false,
          isDirect: false,
          channel: 0,
          status: 'Empfangen',
        ),
      ]);
      await controller.flushPreferences();
      await Future<void>.delayed(Duration.zero);
      expect(controller.slots[0].history.single.id, 'saved-original');
      expect(notifications.shown, isEmpty);
      _receive(radio, 'another-copy');
      expect(controller.slots[0].history, hasLength(1));
      now = now.add(const Duration(seconds: 20));
      _receive(radio, 'later');
      await Future<void>.delayed(Duration.zero);
      expect(controller.slots[0].history, hasLength(2));
      expect(notifications.shown, hasLength(1));
    },
  );

  Future<(_QueuedRadio, _QueuedRadio)> enableBridge() async {
    controller = create();
    await controller.connectDevice(0, deviceA);
    await controller.connectDevice(1, deviceB);
    await controller.flushPreferences();
    controller.bridge.configure(channelA: 0, channelB: 0);
    controller.bridge.setEnabled(true);
    return (
      controller.slots[0].endpoint as _QueuedRadio,
      controller.slots[1].endpoint as _QueuedRadio,
    );
  }

  test(
    'successful local bridge handoff hides a second radio copy and its notification',
    () async {
      final (target, source) = await enableBridge();
      _receive(source, 'original', text: 'Hallo');
      await Future<void>.delayed(Duration.zero);
      expect(target.sends, hasLength(1));
      expect(controller.slots[0].history.single.pending, isFalse);
      expect(controller.slots[0].history.single.seenAt, now);
      _receive(target, 'copy', sender: 'Other bridge');
      await Future<void>.delayed(Duration.zero);
      expect(controller.slots[0].history, hasLength(1));
      expect(controller.slots[0].history.single.outgoing, isTrue);
      expect(
        notifications.shown.where(
          (notice) => notice.target.deviceId == deviceA.id,
        ),
        isEmpty,
      );
    },
  );

  test(
    'overheard copy cancels a queued write and replaces only its pending chat placeholder',
    () async {
      final (target, source) = await enableBridge();
      target.beforeWrite = Completer<void>();
      _receive(source, 'original', text: 'Hallo');
      await Future<void>.delayed(Duration.zero);
      expect(controller.slots[0].history.single.pending, isTrue);
      _receive(target, 'copy', sender: 'Other bridge');
      await Future<void>.delayed(Duration.zero);
      expect(controller.slots[0].history, hasLength(1));
      expect(controller.slots[0].history.single.outgoing, isFalse);
      expect(controller.slots[0].history.single.failed, isFalse);
      expect(controller.slots[0].history.single.sender, 'Other bridge');
      expect(
        notifications.shown.where(
          (notice) => notice.target.deviceId == deviceA.id,
        ),
        hasLength(1),
      );
      target.beforeWrite!.complete();
      await Future<void>.delayed(Duration.zero);
      expect(target.sends, isEmpty);
      expect(controller.slots[0].history, hasLength(1));
    },
  );

  test('a failed local handoff cannot hide a received copy', () async {
    final (target, source) = await enableBridge();
    target.sendResult = Completer<SendReceipt>();
    _receive(source, 'original', text: 'Hallo');
    await Future<void>.delayed(Duration.zero);
    target.sendResult!.completeError(StateError('Radio failed'));
    await Future<void>.delayed(Duration.zero);
    expect(controller.slots[0].history.single.failed, isTrue);
    _receive(target, 'copy', sender: 'Other bridge');
    await Future<void>.delayed(Duration.zero);
    expect(
      controller.slots[0].history.where((entry) => !entry.outgoing),
      hasLength(1),
    );
    expect(
      notifications.shown.where(
        (notice) => notice.target.deviceId == deviceA.id,
      ),
      hasLength(1),
    );
  });

  test(
    'received copy remains first when an already authorized own handoff later succeeds',
    () async {
      final (target, source) = await enableBridge();
      target.sendResult = Completer<SendReceipt>();
      _receive(source, 'original', text: 'Hallo');
      await Future<void>.delayed(Duration.zero);
      expect(target.sends, hasLength(1));
      _receive(target, 'copy', sender: 'Other bridge');
      await Future<void>.delayed(Duration.zero);
      target.sendResult!.complete(const SendReceipt('OK'));
      await Future<void>.delayed(Duration.zero);
      expect(controller.slots[0].history, hasLength(1));
      expect(controller.slots[0].history.single.sender, 'Other bridge');
      expect(controller.slots[0].history.single.outgoing, isFalse);
      expect(
        notifications.shown.where(
          (notice) => notice.target.deviceId == deviceA.id,
        ),
        hasLength(1),
      );
    },
  );
}
