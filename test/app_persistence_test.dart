import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/bridge/bridge_preferences.dart';
import 'package:meshever/chat/chat_entry.dart';
import 'package:meshever/chat/chat_preferences.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:meshever/radio/radio_preferences.dart';
import 'package:meshever/radio/radio_scanner.dart';

import 'app_bridge_test.dart' show BridgeFixture;
import 'app_controller_test.dart' show deviceA, deviceB;

const _deviceC = DiscoveredRadio(id: 'radio-c', name: 'Gamma', rssi: -45);

class _DelayedChats extends MemoryChatPreferences {
  Completer<List<ChatEntry>>? nextLoad;

  @override
  Future<List<ChatEntry>> load(MeshProtocol protocol, String deviceId) async {
    final pending = nextLoad;
    nextLoad = null;
    return pending == null
        ? await super.load(protocol, deviceId)
        : await pending.future;
  }
}

class _RecordingBridgePreferences extends MemoryBridgePreferences {
  _RecordingBridgePreferences(super.initial);

  final writes = <SavedBridge?>[];
  Object? loadError;

  @override
  Future<SavedBridge?> load() async {
    if (loadError case final error?) throw error;
    return await super.load();
  }

  @override
  Future<void> save(SavedBridge? bridge) async {
    writes.add(bridge);
    await super.save(bridge);
  }
}

ChatEntry _savedEntry(String text) => ChatEntry(
  id: text,
  sender: 'Peer',
  text: text,
  at: DateTime.utc(2026, 9, 24),
  outgoing: false,
  isDirect: false,
  channel: 1,
  status: 'Empfangen',
);

MemoryRadioPreferences _savedRadios({bool reconnect = true}) =>
    MemoryRadioPreferences([
      SavedRadio(
        slotIndex: 0,
        protocol: MeshProtocol.meshtastic,
        deviceId: deviceA.id,
        name: deviceA.name,
        autoReconnect: reconnect,
      ),
      SavedRadio(
        slotIndex: 1,
        protocol: MeshProtocol.meshcore,
        deviceId: deviceB.id,
        name: deviceB.name,
        autoReconnect: reconnect,
      ),
    ]);

SavedBridge _savedBridge({String? firstId, int channelB = 2}) => SavedBridge(
  deviceA: firstId ?? deviceA.id,
  protocolA: MeshProtocol.meshtastic,
  channelA: 1,
  deviceB: deviceB.id,
  protocolB: MeshProtocol.meshcore,
  channelB: channelB,
);

void main() {
  test(
    'restart restores both chats and bridge without replaying stored text',
    () {
      fakeAsync((time) {
        final devices = MemoryRadioPreferences();
        final chats = MemoryChatPreferences();
        final bridge = MemoryBridgePreferences();
        final original = BridgeFixture(
          preferences: devices,
          chatPreferences: chats,
          bridgePreferences: bridge,
        );
        unawaited(original.connectBoth());
        time.flushMicrotasks();
        original.enable();
        original.first.receive('Source A', id: 'same-id', channel: 1);
        original.second.receive('Source B', id: 'same-id', channel: 2);
        time.flushMicrotasks();
        original.controller.setDraft('Manual outgoing');
        unawaited(original.controller.sendMessage());
        time.flushMicrotasks();
        unawaited(original.controller.flushPreferences());
        time.flushMicrotasks();
        final beforeA = original.controller.slots[0].history;
        final beforeB = original.controller.slots[1].history;
        expect(beforeA, hasLength(3));
        expect(beforeB, hasLength(2));
        original.dispose();

        final restored = BridgeFixture(
          preferences: devices,
          chatPreferences: chats,
          bridgePreferences: bridge,
        );
        try {
          unawaited(restored.controller.initialize());
          time.flushMicrotasks();
          time.elapse(Duration.zero);
          expect(restored.controller.bridge.enabled, isTrue);
          expect(restored.controller.bridge.channelA, 1);
          expect(restored.controller.bridge.channelB, 2);
          expect(
            restored.controller.slots[0].history.map((entry) => entry.text),
            beforeA.map((entry) => entry.text),
          );
          expect(
            restored.controller.slots[1].history.map((entry) => entry.text),
            beforeB.map((entry) => entry.text),
          );
          expect(restored.first.sends, isEmpty);
          expect(restored.second.sends, isEmpty);
          restored.controller.selectSlot(1);
          restored.controller.selectChannel(2);
          final forwarded = restored.controller.visibleMessages
              .where((entry) => entry.outgoing)
              .single;
          expect(forwarded.sender, 'Bridge');
          expect(forwarded.text, contains('Source A'));
          expect(forwarded.failed, isFalse);
        } finally {
          restored.dispose();
        }
      });
    },
  );

  test('unconfirmed send is restored as failed without an automatic retry', () {
    fakeAsync((time) {
      final devices = MemoryRadioPreferences();
      final chats = MemoryChatPreferences();
      final original = BridgeFixture(
        preferences: devices,
        chatPreferences: chats,
      );
      unawaited(original.connectBoth());
      time.flushMicrotasks();
      final send = original.first.sendResult = Completer<SendReceipt>();
      original.controller.setDraft('Delivery unknown');
      unawaited(original.controller.sendMessage());
      time.flushMicrotasks();
      expect(original.controller.active.history.single.pending, isTrue);
      unawaited(original.controller.flushPreferences());
      time.flushMicrotasks();
      original.dispose();

      final restored = BridgeFixture(
        preferences: devices,
        chatPreferences: chats,
      );
      try {
        unawaited(restored.controller.initialize());
        time.flushMicrotasks();
        time.elapse(Duration.zero);
        final entry = restored.controller.active.history.single;
        expect(entry.text, 'Delivery unknown');
        expect(entry.pending, isFalse);
        expect(entry.failed, isTrue);
        expect(entry.status, contains('Neustart nicht bestätigt'));
        expect(restored.first.sends, isEmpty);
        send.complete(const SendReceipt('Late old process result'));
        time.flushMicrotasks();
        expect(restored.controller.active.history.single.failed, isTrue);
      } finally {
        restored.dispose();
      }
    });
  });

  test(
    'switching physical radios restores only the selected device history',
    () {
      fakeAsync((time) {
        final chats = MemoryChatPreferences();
        final fixture = BridgeFixture(chatPreferences: chats);
        try {
          unawaited(fixture.controller.connectDevice(0, deviceA));
          time.flushMicrotasks();
          fixture.first.receive('History A', channel: 1);
          unawaited(fixture.controller.disconnectSlot(0));
          time.flushMicrotasks();
          unawaited(fixture.controller.connectDevice(0, _deviceC));
          time.flushMicrotasks();
          expect(fixture.controller.active.history, isEmpty);
          fixture.first.receive('History C', channel: 1);
          unawaited(fixture.controller.disconnectSlot(0));
          time.flushMicrotasks();
          unawaited(fixture.controller.connectDevice(0, deviceA));
          time.flushMicrotasks();
          expect(fixture.controller.active.history.single.text, 'History A');
          expect(fixture.controller.active.history.single.outgoing, isFalse);
        } finally {
          fixture.dispose();
        }
      });
    },
  );

  test(
    'two same-protocol radios keep persisted packet IDs independent',
    () async {
      final devices = MemoryRadioPreferences();
      final chats = MemoryChatPreferences();
      final original = BridgeFixture(
        preferences: devices,
        chatPreferences: chats,
      );
      await original.controller.setProtocol(1, MeshProtocol.meshtastic);
      expect(
        original.second.protocol,
        MeshProtocol.meshtastic,
        reason: original.controller.errorMessage,
      );
      await original.connectBoth();
      original.first.receive('Same protocol A', id: '42', channel: 1);
      original.second.receive('Same protocol B', id: '42', channel: 1);
      await original.controller.flushPreferences();
      original.dispose();
      final restored = BridgeFixture(
        preferences: devices,
        chatPreferences: chats,
      );
      try {
        await restored.controller.initialize();
        await Future<void>.delayed(Duration.zero);
        expect(restored.first.protocol, MeshProtocol.meshtastic);
        expect(restored.second.protocol, MeshProtocol.meshtastic);
        expect(
          restored.controller.slots[0].history.single.text,
          'Same protocol A',
        );
        expect(
          restored.controller.slots[1].history.single.text,
          'Same protocol B',
        );
        restored.first.receive('Same protocol A', id: '42', channel: 1);
        expect(restored.controller.slots[0].history, hasLength(1));
      } finally {
        restored.dispose();
      }
    },
  );

  test('a message received during history loading is merged and persisted', () {
    fakeAsync((time) {
      final chats = _DelayedChats();
      final load = chats.nextLoad = Completer<List<ChatEntry>>();
      final fixture = BridgeFixture(chatPreferences: chats);
      try {
        unawaited(fixture.controller.connectDevice(0, deviceA));
        time.flushMicrotasks();
        fixture.first.receive('Arrived while loading', id: 'new', channel: 1);
        load.complete([_savedEntry('Older saved message')]);
        time.flushMicrotasks();
        expect(fixture.controller.active.history.map((entry) => entry.text), [
          'Older saved message',
          'Arrived while loading',
        ]);
        unawaited(fixture.controller.flushPreferences());
        time.flushMicrotasks();
        List<ChatEntry>? stored;
        unawaited(
          chats.load(MeshProtocol.meshtastic, deviceA.id).then((value) {
            stored = value;
          }),
        );
        time.flushMicrotasks();
        expect(stored!.map((entry) => entry.text), [
          'Older saved message',
          'Arrived while loading',
        ]);
      } finally {
        fixture.dispose();
      }
    });
  });

  test('late loading result cannot leak into another physical device chat', () {
    fakeAsync((time) {
      final chats = _DelayedChats();
      final load = chats.nextLoad = Completer<List<ChatEntry>>();
      final fixture = BridgeFixture(chatPreferences: chats);
      try {
        unawaited(fixture.controller.connectDevice(0, deviceA));
        time.flushMicrotasks();
        unawaited(fixture.controller.disconnectSlot(0));
        time.flushMicrotasks();
        unawaited(fixture.controller.connectDevice(0, _deviceC));
        time.flushMicrotasks();
        fixture.first.receive('New radio C', channel: 1);
        load.complete([_savedEntry('Old radio A')]);
        time.flushMicrotasks();
        expect(fixture.first.deviceId, _deviceC.id);
        expect(fixture.controller.active.history.single.text, 'New radio C');
      } finally {
        fixture.dispose();
      }
    });
  });

  for (final stopBeforeReady in [false, true]) {
    test(
      'background restore ${stopBeforeReady ? 'can be cancelled' : 'waits for both radios and forwards wake packet'}',
      () {
        fakeAsync((time) {
          final handshake = Completer<void>();
          final bridge = MemoryBridgePreferences(_savedBridge());
          final fixture = BridgeFixture(
            preferences: _savedRadios(),
            bridgePreferences: bridge,
            onCreate: (radio) {
              if (radio.protocol == MeshProtocol.meshcore) {
                radio.connection = handshake;
              }
            },
          );
          try {
            fixture.controller.setAppBackground(true);
            unawaited(fixture.controller.initialize());
            time.flushMicrotasks();
            expect(fixture.first.isReady, isTrue);
            expect(fixture.second.status, RadioStatus.connecting);
            expect(fixture.controller.restoringBridge, isTrue);
            expect(fixture.controller.bridge.enabled, isFalse);
            fixture.first.receive('First wake packet', id: 'wake', channel: 1);
            expect(fixture.second.sends, isEmpty);
            if (stopBeforeReady) fixture.controller.stopBridge();
            handshake.complete();
            time.flushMicrotasks();
            expect(fixture.controller.restoringBridge, isFalse);
            expect(fixture.controller.bridge.enabled, !stopBeforeReady);
            if (stopBeforeReady) {
              expect(fixture.second.sends, isEmpty);
              expect(bridge.value, isNull);
            } else {
              expect(
                fixture.second.sends.single.text,
                contains('First wake packet'),
              );
              expect(
                fixture.controller.slots[1].history.single.outgoing,
                isTrue,
              );
              expect(bridge.value?.deviceA, deviceA.id);
            }
          } finally {
            fixture.dispose();
          }
        });
      },
    );
  }

  for (final mismatch in ['device', 'channel', 'disabled reconnect']) {
    test('saved bridge with $mismatch mismatch never enables itself', () {
      fakeAsync((time) {
        final bridge = MemoryBridgePreferences(
          _savedBridge(
            firstId: mismatch == 'device' ? 'different-radio' : null,
            channelB: mismatch == 'channel' ? 99 : 2,
          ),
        );
        final fixture = BridgeFixture(
          preferences: _savedRadios(
            reconnect: mismatch != 'disabled reconnect',
          ),
          bridgePreferences: bridge,
        );
        try {
          unawaited(fixture.controller.initialize());
          time.flushMicrotasks();
          time.elapse(Duration.zero);
          expect(fixture.controller.bridge.enabled, isFalse);
          expect(fixture.controller.restoringBridge, isFalse);
          expect(bridge.value, isNull);
          expect(fixture.first.sends, isEmpty);
          expect(fixture.second.sends, isEmpty);
        } finally {
          fixture.dispose();
        }
      });
    });
  }

  test(
    'active bridge restoration never writes a transient disabled intent',
    () {
      fakeAsync((time) {
        final bridge = _RecordingBridgePreferences(_savedBridge());
        final fixture = BridgeFixture(
          preferences: _savedRadios(),
          bridgePreferences: bridge,
        );
        try {
          unawaited(fixture.controller.initialize());
          time.flushMicrotasks();
          time.elapse(Duration.zero);
          unawaited(fixture.controller.flushPreferences());
          time.flushMicrotasks();
          expect(fixture.controller.bridge.enabled, isTrue);
          expect(bridge.writes, isNot(contains(null)));
          expect(bridge.value?.deviceA, deviceA.id);
          expect(bridge.value?.deviceB, deviceB.id);
        } finally {
          fixture.dispose();
        }
      });
    },
  );

  test('failed bridge preference read cannot overwrite saved user intent', () {
    fakeAsync((time) {
      final bridge = _RecordingBridgePreferences(_savedBridge())
        ..loadError = StateError('Storage temporarily unavailable');
      final fixture = BridgeFixture(
        preferences: _savedRadios(),
        bridgePreferences: bridge,
      );
      try {
        unawaited(fixture.controller.initialize());
        time.flushMicrotasks();
        time.elapse(Duration.zero);
        unawaited(fixture.controller.flushPreferences());
        time.flushMicrotasks();
        expect(fixture.controller.bridge.enabled, isFalse);
        expect(
          fixture.controller.errorMessage,
          contains('Storage temporarily'),
        );
        expect(bridge.writes, isEmpty);
        fixture.first.loseConnection();
        time.elapse(const Duration(seconds: 1));
        unawaited(fixture.controller.flushPreferences());
        time.flushMicrotasks();
        expect(bridge.writes, isEmpty);
        expect(bridge.value?.deviceA, deviceA.id);
        fixture.enable();
        unawaited(fixture.controller.flushPreferences());
        time.flushMicrotasks();
        expect(bridge.writes, isNotEmpty);
        expect(bridge.writes.last?.deviceA, deviceA.id);
      } finally {
        fixture.dispose();
      }
    });
  });
}
