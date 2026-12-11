import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:meshever/services/chat_notifications.dart';

import 'app_controller_test.dart' show TestRadio, TestScanner, deviceA, deviceB;
import 'app_notifications_test.dart' show TestChatNotifications;

const _peerA = RadioNode(id: 'peer-a', name: 'Anna');
const _peerB = RadioNode(id: 'peer-b', name: 'Ben');
const _deviceC = DiscoveredRadio(id: 'radio-c', name: 'Radio C', rssi: -60);

void main() {
  late AppController controller;
  late List<TestRadio> radios;
  late TestChatNotifications notifications;

  setUp(() async {
    radios = [];
    notifications = TestChatNotifications();
    controller = AppController(
      notifications: notifications,
      createRadio: (protocol) {
        final radio = TestRadio(protocol)
          ..channels = const [
            RadioChannel(index: 0, name: 'General'),
            RadioChannel(index: 2, name: 'Operations'),
          ]
          ..nodes = const [_peerA, _peerB];
        radios.add(radio);
        return radio;
      },
      scanner: TestScanner(),
    );
    await controller.initialize();
    await controller.connectDevice(0, deviceA);
    await controller.connectDevice(1, deviceB);
    await controller.flushPreferences();
  });
  tearDown(() => controller.dispose());

  test('channels keep independent drafts when switched repeatedly', () {
    controller.setDraft('General draft');
    controller.selectChannel(2);
    expect(controller.active.draft, isEmpty);
    controller.setDraft('Operations draft');
    controller.selectChannel(0);
    expect(controller.active.draft, 'General draft');
    controller.selectChannel(2);
    expect(controller.active.draft, 'Operations draft');
  });

  test('direct recipients and the selected channel keep separate drafts', () {
    controller.setDraft('Channel draft');
    controller.selectPeer(_peerA);
    expect(controller.active.draft, isEmpty);
    controller.setDraft('Private for Anna');
    controller.selectPeer(_peerB);
    expect(controller.active.draft, isEmpty);
    controller.setDraft('Private for Ben');
    controller.selectPeer(_peerA);
    expect(controller.active.draft, 'Private for Anna');
    controller.showChannels();
    expect(controller.active.draft, 'Channel draft');
    controller.selectPeer(_peerB);
    expect(controller.active.draft, 'Private for Ben');
  });

  test('the same recipient on different radios never shares a draft', () {
    controller.selectPeer(_peerA);
    controller.setDraft('Anna via A');
    controller.selectSlot(1);
    controller.selectPeer(_peerA);
    expect(controller.active.draft, isEmpty);
    controller.setDraft('Anna via B');
    controller.selectSlot(0);
    expect(controller.active.draft, 'Anna via A');
    controller.selectSlot(1);
    expect(controller.active.draft, 'Anna via B');
  });

  test(
    'replacement devices cannot inherit the previous device draft',
    () async {
      controller.selectPeer(_peerA);
      controller.setDraft('Anna via original device');
      await controller.disconnectSlot(0);
      await controller.connectDevice(0, _deviceC);
      await controller.flushPreferences();
      expect(controller.active.draft, isEmpty);
      controller.selectPeer(_peerA);
      expect(controller.active.draft, isEmpty);
      controller.setDraft('Anna via replacement device');
      await controller.disconnectSlot(0);
      await controller.connectDevice(0, deviceA);
      await controller.flushPreferences();
      controller.selectPeer(_peerA);
      expect(controller.active.draft, 'Anna via original device');
      await controller.disconnectSlot(0);
      await controller.connectDevice(0, _deviceC);
      await controller.flushPreferences();
      controller.selectPeer(_peerA);
      expect(controller.active.draft, 'Anna via replacement device');
    },
  );

  test('reconnecting the same device preserves its current draft', () async {
    controller.selectPeer(_peerA);
    controller.setDraft('Still for Anna');
    await controller.disconnectSlot(0);
    await controller.reconnectSlot(0);
    expect(controller.active.draft, 'Still for Anna');
  });

  test(
    'successful sending clears the stored draft for that conversation',
    () async {
      controller.setDraft('Sent once');
      await controller.sendMessage();
      expect(controller.active.draft, isEmpty);
      controller.selectPeer(_peerA);
      controller.showChannels();
      expect(controller.active.draft, isEmpty);
      expect(radios[0].sends, hasLength(1));
    },
  );

  test(
    'late success preserves the same text drafted for another recipient',
    () async {
      controller.setDraft('Same text');
      radios[0].sendResult = Completer<SendReceipt>();
      final send = controller.sendMessage();
      controller.selectPeer(_peerA);
      controller.setDraft('Same text');
      radios[0].sendResult!.complete(
        const SendReceipt('An Funkgerät übergeben'),
      );
      await send;
      expect(controller.active.draft, 'Same text');
      controller.showChannels();
      expect(controller.active.draft, isEmpty);
      controller.selectPeer(_peerA);
      expect(controller.active.draft, 'Same text');
    },
  );

  test(
    'late success preserves a revised draft in its original conversation',
    () async {
      controller.setDraft('Original text');
      radios[0].sendResult = Completer<SendReceipt>();
      final send = controller.sendMessage();
      controller.setDraft('Revised text');
      radios[0].sendResult!.complete(
        const SendReceipt('An Funkgerät übergeben'),
      );
      await send;
      expect(controller.active.draft, 'Revised text');
      controller.selectPeer(_peerA);
      controller.showChannels();
      expect(controller.active.draft, 'Revised text');
    },
  );

  test(
    'failed sends preserve the draft after switching conversations',
    () async {
      controller.setDraft('Not confirmed');
      radios[0].sendResult = Completer<SendReceipt>();
      final send = controller.sendMessage();
      controller.selectPeer(_peerA);
      controller.setDraft('Other draft');
      radios[0].sendResult!.completeError(StateError('Connection lost'));
      await send;
      expect(controller.active.draft, 'Other draft');
      controller.showChannels();
      expect(controller.active.draft, 'Not confirmed');
      expect(radios[0].sends, hasLength(1));
    },
  );

  test(
    'notification navigation restores the target conversation draft',
    () async {
      controller.selectPeer(_peerA);
      controller.setDraft('For Anna');
      controller.selectPeer(_peerB);
      controller.setDraft('For Ben');
      notifications.opens.add(
        const NotificationChatTarget(
          protocol: MeshProtocol.meshtastic,
          deviceId: 'radio-a',
          channel: 0,
          peerId: 'peer-a',
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(controller.active.selectedPeer?.id, 'peer-a');
      expect(controller.active.draft, 'For Anna');
      controller.selectPeer(_peerB);
      expect(controller.active.draft, 'For Ben');
    },
  );
}
