import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/chat/chat_preferences.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:meshever/radio/radio_preferences.dart';
import 'package:meshever/services/chat_notifications.dart';

import 'app_controller_test.dart' show TestRadio, TestScanner, deviceA, deviceB;

class TestChatNotifications extends ChatNotifications {
  @override
  bool enabled = true;
  @override
  bool permissionDenied = false;
  final opens = StreamController<NotificationChatTarget>.broadcast(sync: true);
  final shown = <ChatNotification>[];
  int permissionRequests = 0;
  NotificationChatTarget? launchTarget;
  @override
  Stream<NotificationChatTarget> get opened => opens.stream;
  @override
  Future<void> initialize() async {
    if (launchTarget case final target?) opens.add(target);
  }

  @override
  Future<void> refreshPermission() async {}
  @override
  Future<void> setEnabled(bool value) async {
    permissionRequests++;
    enabled = value && !permissionDenied;
    notifyListeners();
  }

  @override
  Future<void> show(ChatNotification notification) async {
    if (enabled) shown.add(notification);
  }

  @override
  void dispose() {
    unawaited(opens.close());
    super.dispose();
  }
}

class DelayedRadioPreferences extends MemoryRadioPreferences {
  final result = Completer<List<SavedRadio>>();
  @override
  Future<List<SavedRadio>> load() => result.future;
}

class DelayedChatPreferences extends MemoryChatPreferences {
  final loaded = Completer<List<ChatEntry>>();
  @override
  Future<List<ChatEntry>> load(MeshProtocol protocol, String deviceId) =>
      loaded.future;
}

void main() {
  late AppController controller;
  late TestChatNotifications notifications;
  AppController create({
    RadioPreferences? preferences,
    ChatPreferences? chats,
  }) {
    notifications = TestChatNotifications();
    return controller = AppController(
      createRadio: TestRadio.new,
      scanner: TestScanner(),
      notifications: notifications,
      preferences: preferences,
      chatPreferences: chats,
    );
  }

  TestRadio radio(int index) => controller.slots[index].endpoint as TestRadio;
  Future<void> settle() => Future<void>.delayed(Duration.zero);
  tearDown(() => controller.dispose());

  test(
    'incoming only, deduplicated, including skewed clock and foreign bridge',
    () async {
      create();
      await controller.initialize();
      await controller.connectDevice(0, deviceA);
      expect(notifications.permissionRequests, 0);
      radio(0).receive('Old sender clock is valid', id: 'fresh');
      radio(0).receive('Old sender clock is valid', id: 'fresh');
      radio(
        0,
      ).receive('[MeshEver MC:Peer] Forward from another phone', id: 'foreign');
      radio(0).incoming.add(
        RadioMessage(
          id: 'self',
          sender: 'Me',
          channel: 0,
          text: 'Self echo',
          receivedAt: DateTime.now(),
          isSelf: true,
        ),
      );
      controller.setDraft('My outgoing text');
      await controller.sendMessage();
      await settle();
      expect(notifications.shown.map((item) => item.text), [
        'Old sender clock is valid',
        '[MeshEver MC:Peer] Forward from another phone',
      ]);
      expect(notifications.shown.first.target.deviceId, deviceA.id);
      expect(
        notifications.shown.first.target.protocol,
        MeshProtocol.meshtastic,
      );
      expect(notifications.shown.first.target.peerId, isNull);
    },
  );

  test(
    'direct message opens sender on correct radio, channel tap clears peer',
    () async {
      create();
      await controller.initialize();
      await controller.connectDevice(0, deviceA);
      await controller.connectDevice(1, deviceB);
      radio(1).receive('Private', id: 'dm', direct: true);
      await settle();
      final target = notifications.shown.single.target;
      expect(target.peerId, 'peer');
      notifications.opens.add(target);
      await settle();
      expect(controller.activeSlotIndex, 1);
      expect(controller.active.selectedPeer?.id, 'peer');
      expect(controller.notificationOpenSequence, 1);
      notifications.opens.add(
        NotificationChatTarget(
          protocol: MeshProtocol.meshtastic,
          deviceId: deviceA.id,
          channel: 0,
        ),
      );
      await settle();
      expect(controller.activeSlotIndex, 0);
      expect(controller.active.selectedPeer, isNull);
      expect(controller.notificationOpenSequence, 2);
      notifications.opens.add(
        const NotificationChatTarget(
          protocol: MeshProtocol.meshtastic,
          deviceId: 'replaced-device',
          channel: 0,
        ),
      );
      await settle();
      expect(controller.notificationOpenSequence, 2);
    },
  );

  test(
    'cold launch tap waits for radio identity and chat restoration',
    () async {
      final preferences = DelayedRadioPreferences();
      final chats = DelayedChatPreferences();
      create(preferences: preferences, chats: chats);
      notifications.launchTarget = const NotificationChatTarget(
        protocol: MeshProtocol.meshcore,
        deviceId: 'RADIO-B',
        channel: 3,
        peerId: 'unloaded-peer',
        peerName: 'Empfangen',
      );
      final startup = controller.initialize();
      await settle();
      expect(controller.notificationOpenSequence, 0);
      preferences.result.complete(const [
        SavedRadio(
          slotIndex: 1,
          protocol: MeshProtocol.meshcore,
          deviceId: 'radio-b',
          name: 'Beta',
          autoReconnect: false,
        ),
      ]);
      await settle();
      expect(controller.notificationOpenSequence, 0);
      chats.loaded.complete([]);
      await startup;
      expect(controller.activeSlotIndex, 1);
      expect(controller.active.selectedPeer?.name, 'Empfangen');
      expect(controller.notificationOpenSequence, 1);
    },
  );

  test(
    'stored history and retransmitted stored ID do not create an alert',
    () async {
      final chats = MemoryChatPreferences();
      await chats.save(MeshProtocol.meshtastic, deviceA.id, [
        ChatEntry(
          id: jsonEncode(['saved', 'peer', 0, false, null]),
          sender: 'Peer',
          text: 'Previously received',
          at: DateTime.now(),
          outgoing: false,
          isDirect: false,
          channel: 0,
          status: 'Empfangen',
        ),
      ]);
      create(chats: chats);
      await controller.connectDevice(0, deviceA);
      await settle();
      expect(notifications.shown, isEmpty);
      radio(0).receive('Previously received', id: 'saved');
      radio(0).receive('New after history load', id: 'new');
      await settle();
      expect(notifications.shown.single.text, 'New after history load');
    },
  );

  test(
    'incoming while history is loading waits for persisted-ID deduplication',
    () async {
      final chats = DelayedChatPreferences();
      create(chats: chats);
      await controller.connectDevice(0, deviceA);
      radio(0).receive('Previously received', id: 'disk-race');
      radio(0).receive('Actually new', id: 'new-race');
      await settle();
      expect(notifications.shown, isEmpty);
      chats.loaded.complete([
        ChatEntry(
          id: jsonEncode(['disk-race', 'peer', 0, false, null]),
          sender: 'Peer',
          text: 'Previously received',
          at: DateTime.now(),
          outgoing: false,
          isDirect: false,
          channel: 0,
          status: 'Empfangen',
        ),
      ]);
      await settle();
      expect(notifications.shown.single.text, 'Actually new');
    },
  );

  test(
    'own bridge handoff and matching echo do not duplicate source alert',
    () async {
      create();
      await controller.connectDevice(0, deviceA);
      await controller.connectDevice(1, deviceB);
      controller.bridge.configure(channelA: 0, channelB: 0);
      controller.bridge.setEnabled(true);
      radio(0).receive('New from source', id: 'source');
      await settle();
      final forwarded = radio(1).sends.single.text;
      radio(1).receive(forwarded, id: 'forward-echo');
      await settle();
      expect(notifications.shown.single.text, 'New from source');
    },
  );

  test(
    'disabled preference never schedules and initialization never opts in',
    () async {
      create();
      notifications.enabled = false;
      await controller.initialize();
      await controller.connectDevice(0, deviceA);
      radio(0).receive('Disabled');
      await settle();
      expect(notifications.shown, isEmpty);
      expect(notifications.permissionRequests, 0);
      notifications.permissionDenied = true;
      await controller.setNotificationsEnabled(true);
      expect(controller.notificationPermissionDenied, isTrue);
      expect(controller.notificationsEnabled, isFalse);
    },
  );
}
