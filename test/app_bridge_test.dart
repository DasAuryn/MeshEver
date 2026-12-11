import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/bridge/bridge_preferences.dart';
import 'package:meshever/chat/chat_preferences.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:meshever/radio/radio_preferences.dart';

import 'app_controller_test.dart' show TestScanner, deviceA, deviceB;
import 'app_reconnect_test.dart' show ReconnectTestRadio;

class BridgeTestRadio extends ReconnectTestRadio {
  BridgeTestRadio(super.protocol) {
    channels = const [
      RadioChannel(
        privacy: RadioChannelPrivacy.private,
        index: 1,
        name: 'First mesh',
      ),
      RadioChannel(
        privacy: RadioChannelPrivacy.private,
        index: 2,
        name: 'Second mesh',
      ),
    ];
  }

  // Keep the transport stream alive after endpoint disposal so tests can
  // deliver late events and verify that old subscriptions were detached.
  final transportMessages = StreamController<RadioMessage>.broadcast(
    sync: true,
  );

  @override
  Stream<RadioMessage> get messages => transportMessages.stream;

  @override
  void receive(
    String text, {
    String id = '42',
    bool direct = false,
    int channel = 0,
  }) {
    transportMessages.add(
      RadioMessage(
        id: id,
        sender: 'Peer',
        senderId: 'peer',
        channel: channel,
        text: text,
        receivedAt: DateTime.utc(2026, 9, 24),
        isDirect: direct,
      ),
    );
  }
}

class BridgeFixture {
  BridgeFixture({
    RadioPreferences? preferences,
    ChatPreferences? chatPreferences,
    BridgePreferences? bridgePreferences,
    void Function(BridgeTestRadio radio)? onCreate,
  }) {
    controller = AppController(
      createRadio: (protocol) {
        final radio = BridgeTestRadio(protocol);
        onCreate?.call(radio);
        created.add(radio);
        return radio;
      },
      scanner: TestScanner(),
      preferences: preferences ?? MemoryRadioPreferences(),
      chatPreferences: chatPreferences,
      bridgePreferences: bridgePreferences,
      reconnectDelays: const [Duration(seconds: 1)],
    );
  }

  final created = <BridgeTestRadio>[];
  late final AppController controller;
  BridgeTestRadio get first => controller.slots[0].endpoint as BridgeTestRadio;
  BridgeTestRadio get second => controller.slots[1].endpoint as BridgeTestRadio;

  Future<void> connectBoth() async {
    await Future.wait([
      controller.connectDevice(0, deviceA),
      controller.connectDevice(1, deviceB),
    ]);
  }

  void enable() {
    controller.bridge.configure(channelA: 1, channelB: 2);
    controller.bridge.setEnabled(true);
  }

  void dispose() {
    controller.dispose();
    for (final radio in created) {
      unawaited(radio.transportMessages.close());
    }
  }
}

void main() {
  test(
    'controller bridge forwards both ways through configured radio channels',
    () {
      fakeAsync((time) {
        final fixture = BridgeFixture();
        try {
          unawaited(fixture.connectBoth());
          time.flushMicrotasks();
          fixture.enable();
          fixture.first.receive('From Meshtastic', id: 'mt', channel: 1);
          fixture.second.receive('From MeshCore', id: 'mc', channel: 2);
          time.flushMicrotasks();

          expect(fixture.second.sends.single.channel, 2);
          expect(fixture.second.sends.single.text, contains('From Meshtastic'));
          expect(fixture.second.sends.single.destination, isNull);
          expect(fixture.first.sends.single.channel, 1);
          expect(fixture.first.sends.single.text, contains('From MeshCore'));
          expect(fixture.first.sends.single.destination, isNull);
          expect(fixture.controller.bridge.forwardedAtoB, 1);
          expect(fixture.controller.bridge.forwardedBtoA, 1);
          expect(
            fixture.controller.slots[0].history
                .where((entry) => !entry.outgoing)
                .single
                .text,
            'From Meshtastic',
          );
          expect(
            fixture.controller.slots[1].history
                .where((entry) => !entry.outgoing)
                .single
                .text,
            'From MeshCore',
          );
          for (final slot in fixture.controller.slots.take(2)) {
            final forwarded = slot.history
                .where((entry) => entry.outgoing)
                .single;
            expect(forwarded.sender, 'Bridge');
            expect(forwarded.text, matches(r'^\[(MC|MT):Peer\] '));
            expect(forwarded.status, 'An Zielgerät übergeben.');
            expect(forwarded.pending, isFalse);
            expect(forwarded.failed, isFalse);
          }
        } finally {
          fixture.dispose();
        }
      });
    },
  );

  for (final lostSlot in [0, 1]) {
    test(
      'slot $lostSlot auto reconnect preserves enabled bridge to same device',
      () {
        fakeAsync((time) {
          final fixture = BridgeFixture();
          try {
            unawaited(fixture.connectBoth());
            time.flushMicrotasks();
            fixture.enable();
            final lost = lostSlot == 0 ? fixture.first : fixture.second;
            final deviceId = lost.deviceId;
            lost.loseConnection();
            expect(fixture.controller.bridge.enabled, isTrue);
            expect(fixture.controller.bridge.ready, isFalse);
            fixture.first.receive('During loss A', id: 'lost-a', channel: 1);
            fixture.second.receive('During loss B', id: 'lost-b', channel: 2);
            expect(fixture.first.sends, isEmpty);
            expect(fixture.second.sends, isEmpty);

            time.elapse(const Duration(seconds: 1));
            expect(lost.deviceId, deviceId);
            expect(lost.isReady, isTrue);
            expect(fixture.controller.bridge.enabled, isTrue);
            expect(fixture.controller.bridge.ready, isTrue);
            fixture.first.receive('After recovery A', id: 'new-a', channel: 1);
            fixture.second.receive('After recovery B', id: 'new-b', channel: 2);
            time.flushMicrotasks();
            expect(
              fixture.first.sends.single.text,
              contains('After recovery B'),
            );
            expect(
              fixture.second.sends.single.text,
              contains('After recovery A'),
            );
          } finally {
            fixture.dispose();
          }
        });
      },
    );

    test(
      'manual disconnect of slot $lostSlot stops bridge until enabled again',
      () {
        fakeAsync((time) {
          final fixture = BridgeFixture();
          try {
            unawaited(fixture.connectBoth());
            time.flushMicrotasks();
            fixture.enable();
            unawaited(fixture.controller.disconnectSlot(lostSlot));
            time.flushMicrotasks();
            expect(fixture.controller.bridge.enabled, isFalse);

            unawaited(fixture.controller.reconnectSlot(lostSlot));
            time.flushMicrotasks();
            expect(fixture.controller.bridge.ready, isTrue);
            expect(fixture.controller.bridge.enabled, isFalse);
            fixture.first.receive('Stopped A', id: 'stop-a', channel: 1);
            fixture.second.receive('Stopped B', id: 'stop-b', channel: 2);
            time.flushMicrotasks();
            expect(fixture.first.sends, isEmpty);
            expect(fixture.second.sends, isEmpty);

            fixture.enable();
            fixture.first.receive('Enabled again', id: 'enabled', channel: 1);
            time.flushMicrotasks();
            expect(fixture.second.sends.single.text, contains('Enabled again'));
          } finally {
            fixture.dispose();
          }
        });
      },
    );
  }

  test('background lifecycle keeps both bridge directions active', () {
    fakeAsync((time) {
      final fixture = BridgeFixture();
      try {
        unawaited(fixture.connectBoth());
        time.flushMicrotasks();
        fixture.enable();
        fixture.controller.setAppBackground(true);
        fixture.first.receive('Background A', id: 'background-a', channel: 1);
        fixture.second.receive('Background B', id: 'background-b', channel: 2);
        time.flushMicrotasks();
        expect(fixture.controller.bridge.enabled, isTrue);
        expect(fixture.first.sends.single.text, contains('Background B'));
        expect(fixture.second.sends.single.text, contains('Background A'));

        fixture.controller.resumeConnections();
        time.flushMicrotasks();
        expect(fixture.first.sends, hasLength(1));
        expect(fixture.second.sends, hasLength(1));
        expect(fixture.controller.bridge.enabled, isTrue);
        expect(fixture.controller.bridge.ready, isTrue);
      } finally {
        fixture.dispose();
      }
    });
  });

  test(
    'protocol replacement stops the bridge and detaches old radio streams',
    () async {
      final fixture = BridgeFixture();
      try {
        await fixture.connectBoth();
        fixture.enable();
        final old = fixture.first;
        old.loseConnection();
        await fixture.controller.setProtocol(0, MeshProtocol.meshcore);
        expect(fixture.controller.bridge.enabled, isFalse);
        expect(fixture.first, isNot(same(old)));
        expect(fixture.first.protocol, MeshProtocol.meshcore);
        expect(old.transportMessages.hasListener, isFalse);
        await fixture.controller.connectDevice(0, deviceA);
        fixture.first.receive('Before enabling', id: 'stopped', channel: 1);
        expect(fixture.second.sends, isEmpty);

        fixture.enable();
        old.receive('Late old endpoint', id: 'late', channel: 1);
        expect(fixture.second.sends, isEmpty);
        expect(
          fixture.controller.slots[0].history.map((entry) => entry.text),
          isNot(contains('Late old endpoint')),
        );
        fixture.first.receive('New endpoint', id: 'new', channel: 1);
        fixture.second.receive(
          'Return to new endpoint',
          id: 'reply',
          channel: 2,
        );
        await Future<void>.delayed(Duration.zero);
        expect(fixture.second.sends.single.text, contains('New endpoint'));
        expect(
          fixture.first.sends.single.text,
          contains('Return to new endpoint'),
        );
        expect(old.sends, isEmpty);
      } finally {
        fixture.dispose();
      }
    },
  );

  test('physical device replacement disables the former bridge route', () {
    fakeAsync((time) {
      final fixture = BridgeFixture();
      try {
        unawaited(fixture.connectBoth());
        time.flushMicrotasks();
        fixture.enable();
        fixture.first.loseConnection();
        unawaited(
          fixture.controller.connectDevice(
            0,
            const DiscoveredRadio(id: 'radio-c', name: 'Gamma', rssi: -42),
          ),
        );
        time.flushMicrotasks();
        expect(fixture.first.deviceId, 'radio-c');
        expect(fixture.controller.bridge.enabled, isFalse);
        fixture.first.receive(
          'New unapproved route',
          id: 'stopped',
          channel: 1,
        );
        fixture.second.receive(
          'Old route stopped',
          id: 'stopped-b',
          channel: 2,
        );
        expect(fixture.first.sends, isEmpty);
        expect(fixture.second.sends, isEmpty);

        fixture.enable();
        fixture.first.receive('New radio approved', id: 'approved', channel: 1);
        fixture.second.receive('Reply to new radio', id: 'reply', channel: 2);
        time.flushMicrotasks();
        expect(
          fixture.second.sends.single.text,
          contains('New radio approved'),
        );
        expect(fixture.first.sends.single.text, contains('Reply to new radio'));
      } finally {
        fixture.dispose();
      }
    });
  });

  test('saved-device restoration attaches bridge to replacement endpoints', () {
    fakeAsync((time) {
      final fixture = BridgeFixture(
        preferences: MemoryRadioPreferences([
          SavedRadio(
            slotIndex: 0,
            protocol: MeshProtocol.meshcore,
            deviceId: deviceA.id,
            name: deviceA.name,
            autoReconnect: true,
          ),
          SavedRadio(
            slotIndex: 1,
            protocol: MeshProtocol.meshtastic,
            deviceId: deviceB.id,
            name: deviceB.name,
            autoReconnect: true,
          ),
        ]),
      );
      final originalFirst = fixture.first;
      final originalSecond = fixture.second;
      try {
        unawaited(fixture.controller.initialize());
        time.flushMicrotasks();
        time.elapse(Duration.zero);
        expect(fixture.first, isNot(same(originalFirst)));
        expect(fixture.second, isNot(same(originalSecond)));
        expect(originalFirst.transportMessages.hasListener, isFalse);
        expect(originalSecond.transportMessages.hasListener, isFalse);
        expect(fixture.first.protocol, MeshProtocol.meshcore);
        expect(fixture.second.protocol, MeshProtocol.meshtastic);
        expect(fixture.controller.bridge.enabled, isFalse);

        fixture.enable();
        originalFirst.receive('Stale first', id: 'stale-a', channel: 1);
        originalSecond.receive('Stale second', id: 'stale-b', channel: 2);
        expect(fixture.first.sends, isEmpty);
        expect(fixture.second.sends, isEmpty);
        fixture.first.receive('Restored first', id: 'restored-a', channel: 1);
        fixture.second.receive('Restored second', id: 'restored-b', channel: 2);
        time.flushMicrotasks();
        expect(fixture.first.sends.single.text, contains('Restored second'));
        expect(fixture.second.sends.single.text, contains('Restored first'));
        expect(originalFirst.sends, isEmpty);
        expect(originalSecond.sends, isEmpty);
      } finally {
        fixture.dispose();
      }
    });
  });

  test('saved bridge buffers device-originated self messages until ready', () {
    fakeAsync((time) {
      final targetConnection = Completer<void>();
      final fixture = BridgeFixture(
        preferences: MemoryRadioPreferences([
          SavedRadio(
            slotIndex: 0,
            protocol: MeshProtocol.meshtastic,
            deviceId: deviceA.id,
            name: deviceA.name,
            autoReconnect: true,
          ),
          SavedRadio(
            slotIndex: 1,
            protocol: MeshProtocol.meshcore,
            deviceId: deviceB.id,
            name: deviceB.name,
            autoReconnect: true,
          ),
        ]),
        bridgePreferences: MemoryBridgePreferences(
          SavedBridge(
            deviceA: deviceA.id,
            protocolA: MeshProtocol.meshtastic,
            channelA: 1,
            deviceB: deviceB.id,
            protocolB: MeshProtocol.meshcore,
            channelB: 2,
          ),
        ),
        onCreate: (radio) {
          if (radio.protocol == MeshProtocol.meshcore) {
            radio.connection = targetConnection;
          }
        },
      );
      try {
        unawaited(fixture.controller.initialize());
        time.flushMicrotasks();
        time.elapse(Duration.zero);
        expect(fixture.first.isReady, isTrue);
        expect(fixture.second.isReady, isFalse);
        expect(fixture.controller.restoringBridge, isTrue);
        final deviceMessage = RadioMessage(
          id: 'device-keyboard',
          sender: 'Alpha',
          senderId: '!0000002a',
          channel: 1,
          text: 'Typed on the radio',
          receivedAt: DateTime.utc(2026, 10, 15),
          isSelf: true,
          isDeviceOriginated: true,
        );
        fixture.first.transportMessages.add(
          RadioMessage(
            id: 'app-echo',
            sender: 'Alpha',
            channel: 1,
            text: 'App echo',
            receivedAt: DateTime.utc(2026, 10, 15),
            isSelf: true,
          ),
        );
        fixture.first.transportMessages.add(deviceMessage);
        fixture.first.transportMessages.add(deviceMessage);
        time.flushMicrotasks();
        expect(fixture.second.sends, isEmpty);
        expect(fixture.controller.slots[0].history, isEmpty);

        targetConnection.complete();
        time.flushMicrotasks();
        expect(fixture.controller.bridge.enabled, isTrue);
        expect(fixture.controller.restoringBridge, isFalse);
        expect(fixture.second.sends.single.text, contains(deviceMessage.text));
        expect(fixture.second.sends.single.channel, 2);
        expect(fixture.controller.slots[0].history, isEmpty);
        expect(fixture.controller.slots[1].history.single.outgoing, isTrue);

        fixture.first.transportMessages.add(deviceMessage);
        time.flushMicrotasks();
        time.elapse(const Duration(seconds: 3));
        expect(fixture.second.sends, hasLength(1));
      } finally {
        fixture.dispose();
      }
    });
  });

  for (final blockedPrivacy in [
    RadioChannelPrivacy.public,
    RadioChannelPrivacy.unknown,
  ]) {
    test('saved bridge cannot restore a $blockedPrivacy source channel', () {
      fakeAsync((time) {
        final savedBridge = MemoryBridgePreferences(
          SavedBridge(
            deviceA: deviceA.id,
            protocolA: MeshProtocol.meshtastic,
            channelA: 1,
            deviceB: deviceB.id,
            protocolB: MeshProtocol.meshcore,
            channelB: 2,
          ),
        );
        final fixture = BridgeFixture(
          preferences: MemoryRadioPreferences([
            SavedRadio(
              slotIndex: 0,
              protocol: MeshProtocol.meshtastic,
              deviceId: deviceA.id,
              name: deviceA.name,
              autoReconnect: true,
            ),
            SavedRadio(
              slotIndex: 1,
              protocol: MeshProtocol.meshcore,
              deviceId: deviceB.id,
              name: deviceB.name,
              autoReconnect: true,
            ),
          ]),
          bridgePreferences: savedBridge,
          onCreate: (radio) {
            if (radio.protocol == MeshProtocol.meshtastic) {
              radio.channels = [
                RadioChannel(
                  index: 1,
                  name: 'Custom-looking name',
                  privacy: blockedPrivacy,
                ),
              ];
            }
          },
        );
        try {
          unawaited(fixture.controller.initialize());
          time.flushMicrotasks();
          time.elapse(Duration.zero);
          time.flushMicrotasks();
          expect(fixture.first.isReady, isTrue);
          expect(fixture.second.isReady, isTrue);
          expect(fixture.controller.bridge.enabled, isFalse);
          expect(fixture.controller.restoringBridge, isFalse);
          expect(
            fixture.controller.errorMessage,
            contains('privat verschlüsselt'),
          );
          expect(savedBridge.value, isNull);
          fixture.first.receive('Must not leave this mesh', channel: 1);
          time.flushMicrotasks();
          expect(fixture.second.sends, isEmpty);
        } finally {
          fixture.dispose();
        }
      });
    });
  }

  test('forwarded target chat entry updates instead of duplicating status', () {
    fakeAsync((time) {
      final fixture = BridgeFixture();
      try {
        unawaited(fixture.connectBoth());
        time.flushMicrotasks();
        fixture.enable();
        final pending = fixture.second.sendResult = Completer<SendReceipt>();
        fixture.first.receive(
          'Visible on target',
          id: 'target-chat',
          channel: 1,
        );
        time.flushMicrotasks();
        fixture.controller.selectSlot(1);
        fixture.controller.selectChannel(2);
        final before = fixture.controller.visibleMessages.single;
        expect(before.sender, 'Bridge');
        expect(before.outgoing, isTrue);
        expect(before.pending, isTrue);
        expect(before.text, fixture.second.sends.single.text);
        expect(fixture.controller.slots[0].history.single.outgoing, isFalse);
        pending.complete(const SendReceipt('Native accepted'));
        time.flushMicrotasks();
        final after = fixture.controller.visibleMessages.single;
        expect(after.id, before.id);
        expect(after.pending, isFalse);
        expect(after.failed, isFalse);
        expect(after.status, 'An Zielgerät übergeben.');
      } finally {
        fixture.dispose();
      }
    });
  });

  test(
    'stopped pending bridge send stays failed after late native success',
    () {
      fakeAsync((time) {
        final fixture = BridgeFixture();
        try {
          unawaited(fixture.connectBoth());
          time.flushMicrotasks();
          fixture.enable();
          final pending = fixture.second.sendResult = Completer<SendReceipt>();
          fixture.first.receive('Uncertain handoff', id: 'late', channel: 1);
          time.flushMicrotasks();
          fixture.controller.stopBridge();
          time.flushMicrotasks();
          final before = fixture.controller.slots[1].history.single;
          expect(before.pending, isFalse);
          expect(before.failed, isTrue);
          expect(before.status, contains('nicht bestätigt'));
          pending.complete(const SendReceipt('Late accepted'));
          time.flushMicrotasks();
          final after = fixture.controller.slots[1].history.single;
          expect(after.id, before.id);
          expect(after.failed, isTrue);
          expect(after.status, before.status);
          expect(fixture.second.sends, hasLength(1));
        } finally {
          fixture.dispose();
        }
      });
    },
  );
}
