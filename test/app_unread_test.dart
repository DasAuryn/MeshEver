import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/chat/chat_preferences.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:meshever/radio/radio_preferences.dart';
import 'package:meshever/services/chat_notifications.dart';

import 'app_controller_test.dart' show TestRadio, TestScanner, deviceA, deviceB;
import 'app_notifications_test.dart' show TestChatNotifications;

class _ChatStore extends MemoryChatPreferences {
  int writes = 0;
  Completer<List<ChatEntry>>? firstDeviceLoad;
  @override
  Future<List<ChatEntry>> load(MeshProtocol protocol, String deviceId) =>
      deviceId == deviceA.id && firstDeviceLoad != null
      ? firstDeviceLoad!.future
      : super.load(protocol, deviceId);

  @override
  Future<void> save(
    MeshProtocol protocol,
    String deviceId,
    List<ChatEntry> entries,
  ) {
    writes++;
    return super.save(protocol, deviceId, entries);
  }
}

ChatEntry _stored(String id, {bool unread = false}) => ChatEntry(
  id: jsonEncode([id, 'peer', 0, false, null]),
  sender: 'Peer',
  senderId: 'peer',
  text: id,
  at: DateTime(2026, 9, 24),
  outgoing: false,
  isDirect: false,
  channel: 0,
  status: 'Empfangen',
  unread: unread,
);

void main() {
  late AppController controller;
  late _ChatStore chats;
  late TestChatNotifications notifications;
  AppController create({RadioPreferences? devices}) {
    notifications = TestChatNotifications();
    return controller = AppController(
      createRadio: TestRadio.new,
      scanner: TestScanner(),
      chatPreferences: chats,
      preferences: devices,
      notifications: notifications,
    );
  }

  TestRadio radio(int index) => controller.slots[index].endpoint as TestRadio;
  Future<void> settle() => Future<void>.delayed(Duration.zero);
  void read(RadioSlot slot, Iterable<String> ids, {String? device}) =>
      controller.markMessagesRead(
        slot: slot,
        deviceId: device ?? slot.historyDeviceId!,
        messageIds: ids,
      );
  setUp(() {
    chats = _ChatStore();
    create();
  });
  tearDown(() => controller.dispose());

  test(
    'new unique incoming counts across channels, peers and both radios',
    () async {
      await controller.connectDevice(0, deviceA);
      await controller.connectDevice(1, deviceB);
      radio(0).receive('Channel', id: 'channel');
      radio(0).receive('Channel', id: 'channel');
      radio(0).receive('Direct', id: 'direct', direct: true);
      radio(1).receive('Second device', id: 'channel');
      radio(0).incoming.add(
        RadioMessage(
          id: 'self',
          sender: 'Me',
          channel: 0,
          text: 'Self',
          receivedAt: DateTime.now(),
          isSelf: true,
        ),
      );
      controller.setDraft('Outgoing');
      await controller.sendMessage();
      expect(controller.slots[0].unreadCount, 2);
      expect(controller.slots[1].unreadCount, 1);
      expect(controller.unreadCount, 3);
      expect(controller.slots[0].history.first.senderId, 'peer');
      expect(controller.slots[0].history.last.unread, isFalse);
    },
  );

  test(
    'reading exact IDs leaves other chats and subsequently arriving rows unread',
    () async {
      await controller.connectDevice(0, deviceA);
      final slot = controller.slots[0];
      radio(0).receive('Visible', id: 'visible');
      radio(0).receive('Other channel', id: 'other', channel: 2);
      final visibleId = slot.history.first.id;
      radio(0).receive('After viewport snapshot', id: 'later');
      read(slot, [visibleId, 'unknown']);
      expect(slot.unreadCount, 2);
      expect(slot.history.first.unread, isFalse);
      expect(slot.history.first.senderId, 'peer');
      await settle();
      final writes = chats.writes;
      var updates = 0;
      controller.addListener(() => updates++);
      read(slot, [visibleId, 'unknown']);
      read(slot, slot.history.map((e) => e.id), device: 'wrong-device');
      read(slot, slot.history.map((e) => e.id), device: ' ');
      controller.markMessagesRead(
        slot: RadioSlot(radio(0)),
        deviceId: deviceA.id,
        messageIds: slot.history.map((e) => e.id),
      );
      await settle();
      expect(slot.unreadCount, 2);
      expect(chats.writes, writes);
      expect(updates, 0);
    },
  );

  test(
    'unknown history identity cannot be marked through a device wildcard',
    () {
      radio(0).receive('No device identity yet');
      final slot = controller.slots[0];
      expect(slot.historyDeviceId, isNull);
      read(slot, slot.history.map((e) => e.id), device: '');
      read(slot, slot.history.map((e) => e.id), device: deviceA.id);
      expect(slot.unreadCount, 1);
    },
  );

  test(
    'navigation and notification opening alone never mark messages read',
    () async {
      await controller.initialize();
      await controller.connectDevice(0, deviceA);
      await controller.connectDevice(1, deviceB);
      radio(0).receive('Channel', id: 'channel');
      radio(0).receive('Direct', id: 'direct', direct: true);
      controller.selectSlot(1);
      controller.selectSlot(0);
      controller.selectChannel(0);
      controller.selectPeer(radio(0).nodes.single);
      notifications.opens.add(
        const NotificationChatTarget(
          protocol: MeshProtocol.meshtastic,
          deviceId: 'radio-a',
          channel: 0,
        ),
      );
      await settle();
      expect(controller.notificationOpenSequence, 1);
      expect(controller.unreadCount, 2);
    },
  );

  test(
    'restart restores per-device unread states and explicit reading',
    () async {
      await controller.connectDevice(0, deviceA);
      await controller.connectDevice(1, deviceB);
      radio(0).receive('Read', id: 'read');
      radio(0).receive('Unread A', id: 'unread-a');
      radio(1).receive('Unread B', id: 'unread-b');
      read(controller.slots[0], [controller.slots[0].history.first.id]);
      await controller.flushPreferences();
      controller.dispose();
      create(
        devices: MemoryRadioPreferences(const [
          SavedRadio(
            slotIndex: 0,
            protocol: MeshProtocol.meshtastic,
            deviceId: 'radio-a',
            name: 'A',
            autoReconnect: false,
          ),
          SavedRadio(
            slotIndex: 1,
            protocol: MeshProtocol.meshcore,
            deviceId: 'radio-b',
            name: 'B',
            autoReconnect: false,
          ),
        ]),
      );
      await controller.initialize();
      await controller.flushPreferences();
      expect(controller.slots[0].unreadCount, 1);
      expect(controller.slots[1].unreadCount, 1);
      expect(controller.unreadCount, 2);
      expect(controller.slots[0].history.first.unread, isFalse);
      expect(controller.slots[0].history.first.senderId, 'peer');
    },
  );

  test(
    'stored replay during disk loading does not become unread again',
    () async {
      chats.firstDeviceLoad = Completer<List<ChatEntry>>();
      await controller.connectDevice(0, deviceA);
      radio(0).receive('Read previously', id: 'saved');
      radio(0).receive('New', id: 'new');
      chats.firstDeviceLoad!.complete([_stored('saved')]);
      await settle();
      expect(controller.slots[0].history, hasLength(2));
      expect(controller.unreadCount, 1);
      radio(0).receive('Read previously', id: 'saved');
      expect(controller.unreadCount, 1);
    },
  );

  test('reading during disk load wins over older saved unread flags', () async {
    chats.firstDeviceLoad = Completer<List<ChatEntry>>();
    await controller.connectDevice(0, deviceA);
    radio(0).receive('Appeared before disk completed', id: 'same');
    final slot = controller.slots[0];
    read(slot, [slot.history.single.id]);
    chats.firstDeviceLoad!.complete([_stored('same', unread: true)]);
    await settle();
    expect(slot.history, hasLength(1));
    expect(slot.unreadCount, 0);
    chats.firstDeviceLoad = null;
    expect(
      (await chats.load(MeshProtocol.meshtastic, deviceA.id)).single.unread,
      isFalse,
    );
  });

  test(
    'stale viewport and old disk completion cannot clear a replacement device',
    () async {
      chats.firstDeviceLoad = Completer<List<ChatEntry>>();
      await controller.connectDevice(0, deviceA);
      radio(0).receive('Old radio', id: 'same');
      final slot = controller.slots[0];
      final oldIds = slot.history.map((e) => e.id).toList();
      await controller.disconnectSlot(0);
      await controller.connectDevice(
        0,
        const DiscoveredRadio(id: 'radio-c', name: 'C', rssi: -40),
      );
      radio(0).receive('Replacement radio', id: 'same');
      read(slot, oldIds, device: deviceA.id);
      chats.firstDeviceLoad!.complete([_stored('same')]);
      await settle();
      expect(slot.historyDeviceId, 'radio-c');
      expect(slot.history.single.text, 'Replacement radio');
      expect(slot.unreadCount, 1);
    },
  );

  test(
    'bridge outgoing and its echoed copy never double the unread total',
    () async {
      await controller.connectDevice(0, deviceA);
      await controller.connectDevice(1, deviceB);
      controller.bridge.configure(channelA: 0, channelB: 0);
      controller.bridge.setEnabled(true);
      radio(0).receive('Source', id: 'source');
      await settle();
      expect(radio(1).sends, hasLength(1));
      radio(1).receive(radio(1).sends.single.text, id: 'echo');
      await settle();
      expect(controller.slots[0].unreadCount, 1);
      expect(controller.slots[1].unreadCount, 0);
      expect(controller.unreadCount, 1);
    },
  );
}
