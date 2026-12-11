import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/bridge/bridge_preferences.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:meshever/radio/radio_preferences.dart';

import 'app_controller_test.dart' show TestScanner, deviceA, deviceB;
import 'app_reconnect_test.dart' show ReconnectTestRadio;

const deviceC = DiscoveredRadio(id: 'radio-c', name: 'Charlie', rssi: -55);
const _devices = [deviceA, deviceB, deviceC];

class _Fixture {
  _Fixture(FakeAsync time, {List<SavedRadio> saved = const []})
    : preferences = MemoryRadioPreferences(saved) {
    controller = AppController(
      createRadio: ReconnectTestRadio.new,
      scanner: TestScanner(),
      preferences: preferences,
      bridgePreferences: bridgePreferences[0],
      additionalBridgePreferences: bridgePreferences.sublist(1),
      bridgeContentionDelay: () => Duration.zero,
      bridgeClock: time.getClock(DateTime(2026)).now,
      reconnectDelays: const [Duration(seconds: 1)],
    );
  }

  final MemoryRadioPreferences preferences;
  final bridgePreferences = List.generate(3, (_) => MemoryBridgePreferences());
  late final AppController controller;
  ReconnectTestRadio radio(int index) =>
      controller.slots[index].endpoint as ReconnectTestRadio;
  BridgeLink link(int first, int second) => controller.bridges.singleWhere(
    (route) => route.first == first && route.second == second,
  );
  void enable(int first, int second) {
    final bridge = link(first, second).bridge;
    bridge.configure(channelA: 0, channelB: 0);
    bridge.setEnabled(true);
  }

  void connect(FakeAsync time) {
    for (var index = 0; index < _devices.length; index++) {
      unawaited(controller.connectDevice(index, _devices[index]));
    }
    time.flushMicrotasks();
  }

  void initialize(FakeAsync time) {
    unawaited(controller.initialize());
    time.flushMicrotasks();
    time.elapse(Duration.zero);
  }
}

List<SavedRadio> _savedThree() => [
  for (var index = 0; index < 3; index++)
    SavedRadio(
      slotIndex: index,
      protocol: index == 0 ? MeshProtocol.meshtastic : MeshProtocol.meshcore,
      deviceId: _devices[index].id,
      name: _devices[index].name,
      autoReconnect: true,
    ),
];

void main() {
  test(
    'three independently connected identities persist with their reconnect preferences',
    () {
      fakeAsync((time) {
        final fixture = _Fixture(time);
        try {
          fixture.connect(time);
          expect(
            fixture.controller.slots.every((slot) => slot.endpoint.isReady),
            isTrue,
          );
          var flushed = false;
          unawaited(
            fixture.controller.flushPreferences().then((_) => flushed = true),
          );
          time.flushMicrotasks();
          expect(flushed, isTrue);
          List<SavedRadio>? saved;
          unawaited(fixture.preferences.load().then((value) => saved = value));
          time.flushMicrotasks();
          expect(saved!.map((item) => item.slotIndex), [0, 1, 2]);
          expect(
            saved!.map((item) => item.deviceId),
            _devices.map((device) => device.id),
          );
          expect(saved!.every((item) => item.autoReconnect), isTrue);
          expect(
            fixture.controller.bridges.map((link) => (link.first, link.second)),
            [(0, 1), (0, 2), (1, 2)],
          );
        } finally {
          fixture.controller.dispose();
        }
      });
    },
  );

  test(
    'startup restores and reconnects all three saved radios independently',
    () {
      fakeAsync((time) {
        final fixture = _Fixture(time, saved: _savedThree());
        try {
          fixture.initialize(time);
          for (var index = 0; index < 3; index++) {
            expect(fixture.radio(index).isReady, isTrue);
            expect(fixture.radio(index).reconnectCalls, 1);
            expect(fixture.radio(index).deviceId, _devices[index].id);
          }
          expect(fixture.radio(2).protocol, MeshProtocol.meshcore);
          fixture.radio(0).loseConnection();
          fixture.radio(2).loseConnection();
          time.elapse(const Duration(seconds: 1));
          expect(fixture.radio(0).reconnectCalls, 2);
          expect(fixture.radio(1).reconnectCalls, 1);
          expect(fixture.radio(2).reconnectCalls, 2);
        } finally {
          fixture.controller.dispose();
        }
      });
    },
  );

  test('a previously disconnected third radio can be reconnected manually', () {
    fakeAsync((time) {
      final saved = SavedRadio(
        slotIndex: 2,
        protocol: MeshProtocol.meshcore,
        deviceId: deviceC.id,
        name: deviceC.name,
        autoReconnect: false,
      );
      final fixture = _Fixture(time, saved: [saved]);
      try {
        fixture.initialize(time);
        expect(fixture.radio(2).reconnectCalls, 0);
        expect(fixture.controller.slots[2].savedRadio?.deviceId, deviceC.id);
        unawaited(fixture.controller.reconnectSlot(2));
        time.flushMicrotasks();
        expect(fixture.radio(2).deviceId, deviceC.id);
        expect(fixture.radio(2).isReady, isTrue);
      } finally {
        fixture.controller.dispose();
      }
    });
  });

  test(
    'one selected route sends once and leaves the third radio untouched',
    () {
      fakeAsync((time) {
        final fixture = _Fixture(time);
        try {
          fixture.connect(time);
          fixture.enable(0, 1);
          fixture.radio(0).receive('Only first route', id: 'single');
          time.flushMicrotasks();
          expect(fixture.radio(1).sends, hasLength(1));
          expect(fixture.radio(2).sends, isEmpty);
          expect(fixture.radio(0).sends, isEmpty);
        } finally {
          fixture.controller.dispose();
        }
      });
    },
  );

  test('two selected destination routes each receive the source once', () {
    fakeAsync((time) {
      final fixture = _Fixture(time);
      try {
        fixture.connect(time);
        fixture.enable(0, 1);
        fixture.enable(0, 2);
        fixture.radio(0).receive('Both destinations', id: 'fanout');
        time.flushMicrotasks();
        expect(fixture.radio(1).sends, hasLength(1));
        expect(fixture.radio(2).sends, hasLength(1));
        expect(fixture.radio(0).sends, isEmpty);
        expect(
          fixture.radio(1).sends.single.text,
          contains('Both destinations'),
        );
        expect(
          fixture.radio(2).sends.single.text,
          contains('Both destinations'),
        );
      } finally {
        fixture.controller.dispose();
      }
    });
  });

  test('stopping one route preserves another route from the same source', () {
    fakeAsync((time) {
      final fixture = _Fixture(time);
      try {
        fixture.connect(time);
        fixture.enable(0, 1);
        fixture.enable(0, 2);
        fixture.controller.stopBridge(link: fixture.link(0, 1));
        expect(fixture.link(0, 1).bridge.enabled, isFalse);
        expect(fixture.link(0, 2).bridge.enabled, isTrue);
        fixture.radio(0).receive('Remaining route', id: 'remaining');
        time.flushMicrotasks();
        expect(fixture.radio(1).sends, isEmpty);
        expect(fixture.radio(2).sends.single.text, contains('Remaining route'));
      } finally {
        fixture.controller.dispose();
      }
    });
  });

  test(
    'disconnecting or replacing the third radio preserves the unrelated first route',
    () {
      fakeAsync((time) {
        final fixture = _Fixture(time);
        try {
          fixture.connect(time);
          for (final link in fixture.controller.bridges) {
            fixture.enable(link.first, link.second);
          }
          unawaited(fixture.controller.disconnectSlot(2));
          time.flushMicrotasks();
          expect(fixture.link(0, 1).bridge.enabled, isTrue);
          expect(fixture.link(0, 2).bridge.enabled, isFalse);
          expect(fixture.link(1, 2).bridge.enabled, isFalse);
          unawaited(fixture.controller.setProtocol(2, MeshProtocol.meshcore));
          time.flushMicrotasks();
          expect(fixture.link(0, 1).bridge.enabled, isTrue);
          fixture.radio(0).receive('Still working', id: 'unrelated');
          time.flushMicrotasks();
          expect(fixture.radio(1).sends.single.text, contains('Still working'));
          expect(fixture.radio(2).sends, isEmpty);
        } finally {
          fixture.controller.dispose();
        }
      });
    },
  );

  test(
    'two source routes retain distinct outgoing chat rows on their shared destination',
    () {
      fakeAsync((time) {
        final fixture = _Fixture(time);
        try {
          fixture.connect(time);
          fixture.enable(0, 2);
          fixture.enable(1, 2);
          fixture.radio(0).receive('First source', id: 'first-source');
          fixture.radio(1).receive('Second source', id: 'second-source');
          time.flushMicrotasks();
          time.elapse(const Duration(seconds: 3));
          expect(fixture.radio(2).sends, hasLength(2));
          final outgoing = fixture.controller.slots[2].history
              .where((entry) => entry.outgoing)
              .toList();
          expect(outgoing, hasLength(2));
          expect(outgoing.map((entry) => entry.id).toSet(), hasLength(2));
          expect(
            outgoing.where((entry) => entry.text.contains('First source')),
            hasLength(1),
          );
          expect(
            outgoing.where((entry) => entry.text.contains('Second source')),
            hasLength(1),
          );
          expect(
            outgoing.every((entry) => !entry.pending && !entry.failed),
            isTrue,
          );
        } finally {
          fixture.controller.dispose();
        }
      });
    },
  );
}
