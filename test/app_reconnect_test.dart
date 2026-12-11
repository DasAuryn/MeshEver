import 'dart:async';
import 'dart:collection';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:meshever/radio/radio_preferences.dart';

import 'app_controller_test.dart' show TestRadio, TestScanner, deviceA, deviceB;

class ReconnectTestRadio extends TestRadio {
  ReconnectTestRadio(super.protocol);

  final List<({String id, String name})> connections = [];
  final Queue<Object> connectionFailures = Queue();
  int _generation = 0;
  Completer<void>? _activeHandshake;
  int reconnectCalls = 0;
  final List<bool> backgroundStates = [];

  @override
  Future<void> reconnect(String deviceId, {required String name}) {
    reconnectCalls++;
    return connect(deviceId, name: name);
  }

  @override
  void setAppBackground(bool value) => backgroundStates.add(value);

  @override
  Future<void> connect(String deviceId, {required String name}) async {
    final generation = ++_generation;
    connections.add((id: deviceId, name: name));
    this.deviceId = deviceId;
    displayName = name;
    status = RadioStatus.connecting;
    notifyListeners();
    final handshake = connection;
    _activeHandshake = handshake;
    try {
      await handshake?.future;
    } finally {
      if (identical(_activeHandshake, handshake)) _activeHandshake = null;
    }
    if (generation != _generation) {
      throw StateError('Connection cancelled');
    }
    if (connectionFailures.isNotEmpty) {
      final error = connectionFailures.removeFirst();
      lastError = error.toString();
      status = RadioStatus.error;
      notifyListeners();
      throw error;
    }
    status = RadioStatus.ready;
    notifyListeners();
  }

  void loseConnection() {
    deviceId = null;
    status = RadioStatus.disconnected;
    notifyListeners();
  }

  @override
  Future<void> disconnect() async {
    _generation++;
    final pending = _activeHandshake;
    if (pending != null && !pending.isCompleted) {
      pending.completeError(StateError('Connection cancelled'));
    }
    await super.disconnect();
  }
}

class ReconnectTestScanner extends TestScanner {
  int stopCalls = 0;

  @override
  Future<void> stop() async {
    stopCalls++;
    await super.stop();
  }
}

class _DelayedStopScanner extends ReconnectTestScanner {
  Completer<void>? delayedStop;

  @override
  Future<void> stop() async {
    await delayedStop?.future;
    await super.stop();
  }
}

class ReconnectFixture {
  ReconnectFixture({
    RadioPreferences? preferences,
    ReconnectTestScanner? scanner,
  }) : scanner = scanner ?? ReconnectTestScanner() {
    controller = AppController(
      createRadio: (protocol) => ReconnectTestRadio(protocol),
      scanner: this.scanner,
      preferences: preferences ?? MemoryRadioPreferences(),
      reconnectDelays: const [
        Duration(seconds: 1),
        Duration(seconds: 2),
        Duration(seconds: 4),
      ],
    );
  }

  final ReconnectTestScanner scanner;
  late final AppController controller;
  ReconnectTestRadio radio(int index) =>
      controller.slots[index].endpoint as ReconnectTestRadio;

  void connectBoth(FakeAsync time) {
    unawaited(controller.connectDevice(0, deviceA));
    unawaited(controller.connectDevice(1, deviceB));
    time.flushMicrotasks();
    expect(radio(0).isReady, isTrue);
    expect(radio(1).isReady, isTrue);
  }
}

List<SavedRadio> _disabledSavedDevices(List<MeshProtocol> protocols) => [
  for (var index = 0; index < protocols.length; index++)
    SavedRadio(
      slotIndex: index,
      protocol: protocols[index],
      deviceId: [deviceA, deviceB][index].id,
      name: [deviceA, deviceB][index].name,
      autoReconnect: false,
    ),
];

void main() {
  for (final protocols in [
    [MeshProtocol.meshtastic, MeshProtocol.meshtastic],
    [MeshProtocol.meshcore, MeshProtocol.meshcore],
    [MeshProtocol.meshtastic, MeshProtocol.meshcore],
    [MeshProtocol.meshcore, MeshProtocol.meshtastic],
  ]) {
    test('${protocols[0].name}/${protocols[1].name} reconnect independently '
        'and after simultaneous loss', () {
      fakeAsync((time) {
        final fixture = ReconnectFixture(
          preferences: MemoryRadioPreferences(_disabledSavedDevices(protocols)),
        );
        final controller = fixture.controller;
        try {
          unawaited(controller.initialize());
          time.flushMicrotasks();
          expect(fixture.radio(0).protocol, protocols[0]);
          expect(fixture.radio(1).protocol, protocols[1]);
          fixture.connectBoth(time);
          final first = fixture.radio(0);
          final second = fixture.radio(1);

          first.loseConnection();
          time.elapse(const Duration(milliseconds: 999));
          expect(first.connections, hasLength(1));
          expect(second.isReady, isTrue);
          time.elapse(const Duration(milliseconds: 1));
          expect(first.isReady, isTrue);
          expect(first.connections, hasLength(2));
          expect(second.connections, hasLength(1));

          first.loseConnection();
          second.loseConnection();
          time.elapse(const Duration(seconds: 1));
          expect(first.isReady, isTrue);
          expect(second.isReady, isTrue);
          expect(first.connections.map((call) => call.id), [
            deviceA.id,
            deviceA.id,
            deviceA.id,
          ]);
          expect(second.connections.map((call) => call.id), [
            deviceB.id,
            deviceB.id,
          ]);
        } finally {
          controller.dispose();
        }
      });
    });
  }

  test('retry delay increases, caps, and resets after recovery', () {
    fakeAsync((time) {
      final fixture = ReconnectFixture();
      final controller = fixture.controller;
      try {
        fixture.connectBoth(time);
        final first = fixture.radio(0);
        final second = fixture.radio(1);
        first.connectionFailures.addAll([
          StateError('Out of range 1'),
          StateError('Out of range 2'),
          StateError('Out of range 3'),
        ]);
        first.loseConnection();
        second.loseConnection();

        time.elapse(const Duration(seconds: 1));
        expect(first.connections, hasLength(2));
        expect(first.isReady, isFalse);
        expect(second.isReady, isTrue);
        expect(second.connections, hasLength(2));

        time.elapse(const Duration(milliseconds: 1999));
        expect(first.connections, hasLength(2));
        time.elapse(const Duration(milliseconds: 1));
        expect(first.connections, hasLength(3));
        time.elapse(const Duration(milliseconds: 3999));
        expect(first.connections, hasLength(3));
        time.elapse(const Duration(milliseconds: 1));
        expect(first.connections, hasLength(4));
        time.elapse(const Duration(seconds: 4));
        expect(first.connections, hasLength(5));
        expect(first.isReady, isTrue);
        expect(second.connections, hasLength(2));

        first.loseConnection();
        time.elapse(const Duration(seconds: 1));
        expect(first.connections, hasLength(6));
        expect(first.isReady, isTrue);
      } finally {
        controller.dispose();
      }
    });
  });

  test('app launch restores both saved protocols and physical devices', () {
    fakeAsync((time) {
      final preferences = MemoryRadioPreferences(
        _disabledSavedDevices([MeshProtocol.meshcore, MeshProtocol.meshtastic]),
      );
      final original = ReconnectFixture(preferences: preferences);
      unawaited(original.controller.initialize());
      time.flushMicrotasks();
      original.connectBoth(time);
      unawaited(original.controller.flushPreferences());
      time.flushMicrotasks();
      original.controller.dispose();

      final restored = ReconnectFixture(preferences: preferences);
      try {
        unawaited(restored.controller.initialize());
        time.flushMicrotasks();
        time.elapse(Duration.zero);
        expect(restored.radio(0).protocol, MeshProtocol.meshcore);
        expect(restored.radio(1).protocol, MeshProtocol.meshtastic);
        expect(restored.radio(0).isReady, isTrue);
        expect(restored.radio(1).isReady, isTrue);
        expect(restored.radio(0).connections.single, (
          id: deviceA.id,
          name: deviceA.name,
        ));
        expect(restored.radio(1).connections.single, (
          id: deviceB.id,
          name: deviceB.name,
        ));
      } finally {
        restored.controller.dispose();
      }
    });
  });

  test(
    'manual disconnect cancels retry and remains disabled after restart',
    () {
      fakeAsync((time) {
        final preferences = MemoryRadioPreferences();
        final fixture = ReconnectFixture(preferences: preferences);
        final controller = fixture.controller;
        fixture.connectBoth(time);
        final first = fixture.radio(0);
        first.loseConnection();
        unawaited(controller.disconnectSlot(0));
        time.flushMicrotasks();
        controller.resumeConnections();
        time.elapse(const Duration(minutes: 5));
        expect(first.connections, hasLength(1));
        expect(controller.slots[0].reconnectEnabled, isFalse);
        unawaited(controller.flushPreferences());
        time.flushMicrotasks();
        controller.dispose();

        final restored = ReconnectFixture(preferences: preferences);
        try {
          unawaited(restored.controller.initialize());
          time.flushMicrotasks();
          time.elapse(const Duration(minutes: 5));
          expect(restored.radio(0).connections, isEmpty);
          expect(restored.controller.slots[0].reconnectEnabled, isFalse);
          expect(restored.radio(1).connections.single.id, deviceB.id);
          expect(restored.radio(1).isReady, isTrue);
        } finally {
          restored.controller.dispose();
        }
      });
    },
  );

  test(
    'explicit reconnect enables a saved but manually disconnected radio',
    () {
      fakeAsync((time) {
        final preferences = MemoryRadioPreferences([
          SavedRadio(
            slotIndex: 0,
            protocol: MeshProtocol.meshcore,
            deviceId: deviceA.id,
            name: deviceA.name,
            autoReconnect: false,
          ),
        ]);
        final fixture = ReconnectFixture(preferences: preferences);
        final controller = fixture.controller;
        try {
          unawaited(controller.initialize());
          time.flushMicrotasks();
          time.elapse(const Duration(minutes: 1));
          expect(fixture.radio(0).connections, isEmpty);

          unawaited(controller.reconnectSlot(0));
          time.flushMicrotasks();
          time.elapse(Duration.zero);
          expect(fixture.radio(0).isReady, isTrue);
          expect(fixture.radio(0).connections.single.id, deviceA.id);
          expect(controller.slots[0].reconnectEnabled, isTrue);
          fixture.radio(0).loseConnection();
          time.elapse(const Duration(seconds: 1));
          expect(fixture.radio(0).connections, hasLength(2));
        } finally {
          controller.dispose();
        }
      });
    },
  );

  test('unavailable saved device does not block the other restored slot', () {
    fakeAsync((time) {
      final preferences = MemoryRadioPreferences([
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
      ]);
      final fixture = ReconnectFixture(preferences: preferences);
      final controller = fixture.controller;
      try {
        unawaited(controller.initialize());
        time.flushMicrotasks();
        fixture
            .radio(0)
            .connectionFailures
            .add(StateError('Radio powered off'));
        time.elapse(Duration.zero);
        expect(fixture.radio(0).isReady, isFalse);
        expect(fixture.radio(1).isReady, isTrue);
        time.elapse(const Duration(seconds: 1));
        expect(fixture.radio(0).isReady, isTrue);
        expect(fixture.radio(0).connections, hasLength(2));
        expect(fixture.radio(1).connections, hasLength(1));
      } finally {
        controller.dispose();
      }
    });
  });

  test('manual disconnect cancels an in-flight automatic handshake', () {
    fakeAsync((time) {
      final fixture = ReconnectFixture();
      final controller = fixture.controller;
      try {
        fixture.connectBoth(time);
        final first = fixture.radio(0);
        first.connection = Completer<void>();
        first.loseConnection();
        time.elapse(const Duration(seconds: 1));
        expect(first.status, RadioStatus.connecting);
        expect(controller.slots[0].busy, isTrue);

        unawaited(controller.disconnectSlot(0));
        time.flushMicrotasks();
        expect(first.status, RadioStatus.disconnected);
        expect(controller.slots[0].busy, isFalse);
        expect(controller.slots[0].reconnectEnabled, isFalse);
        controller.resumeConnections();
        time.elapse(const Duration(minutes: 5));
        expect(first.connections, hasLength(2));
        expect(fixture.radio(1).isReady, isTrue);
      } finally {
        controller.dispose();
      }
    });
  });

  test(
    'failed initial pairing does not opt into endless automatic retries',
    () {
      fakeAsync((time) {
        final fixture = ReconnectFixture();
        final controller = fixture.controller;
        try {
          fixture
              .radio(0)
              .connectionFailures
              .add(StateError('Pairing rejected'));
          unawaited(controller.connectDevice(0, deviceA));
          time.flushMicrotasks();
          time.elapse(const Duration(minutes: 5));
          expect(fixture.radio(0).connections, hasLength(1));
          expect(controller.slots[0].reconnectEnabled, isFalse);
          expect(controller.errorMessage, contains('Pairing rejected'));
        } finally {
          controller.dispose();
        }
      });
    },
  );

  test(
    'background loss reconnects both radios without waiting for a Dart timer',
    () {
      fakeAsync((time) {
        final fixture = ReconnectFixture();
        final controller = fixture.controller;
        try {
          fixture.connectBoth(time);
          controller.setAppBackground(true);
          fixture.radio(0).loseConnection();
          fixture.radio(1).loseConnection();
          time.flushMicrotasks();
          for (final index in [0, 1]) {
            expect(fixture.radio(index).isReady, isTrue);
            expect(fixture.radio(index).connections, hasLength(2));
            expect(fixture.radio(index).reconnectCalls, 1);
            expect(fixture.radio(index).backgroundStates.last, isTrue);
          }

          controller.resumeConnections();
          time.flushMicrotasks();
          expect(fixture.radio(0).isReady, isTrue);
          expect(fixture.radio(1).isReady, isTrue);
          expect(fixture.radio(0).connections, hasLength(2));
          expect(fixture.radio(1).connections, hasLength(2));
        } finally {
          controller.dispose();
        }
      });
    },
  );

  test(
    'background failure waits for a native recovery event without polling',
    () {
      fakeAsync((time) {
        final fixture = ReconnectFixture();
        final controller = fixture.controller;
        try {
          fixture.connectBoth(time);
          controller.setAppBackground(true);
          final radio = fixture.radio(0);
          radio.connectionFailures.add(StateError('Bluetooth unavailable'));
          radio.loseConnection();
          time.flushMicrotasks();
          expect(radio.reconnectCalls, 1);
          expect(radio.isReady, isFalse);
          time.elapse(const Duration(minutes: 5));
          expect(radio.reconnectCalls, 1);
          expect(controller.slots[0].nextReconnectAt, isNull);
          controller.retryConnections();
          time.flushMicrotasks();
          expect(radio.reconnectCalls, 2);
          expect(radio.isReady, isTrue);
          expect(fixture.radio(1).connections, hasLength(1));
        } finally {
          controller.dispose();
        }
      });
    },
  );

  test('background pending connection remains cancellable independently', () {
    fakeAsync((time) {
      final fixture = ReconnectFixture();
      final controller = fixture.controller;
      try {
        fixture.connectBoth(time);
        controller.setAppBackground(true);
        fixture.radio(0).connection = Completer<void>();
        fixture.radio(0).loseConnection();
        fixture.radio(1).loseConnection();
        time.flushMicrotasks();
        expect(fixture.radio(0).status, RadioStatus.connecting);
        expect(fixture.radio(1).isReady, isTrue);
        unawaited(controller.disconnectSlot(0));
        time.flushMicrotasks();
        controller.retryConnections();
        time.flushMicrotasks();
        expect(fixture.radio(0).status, RadioStatus.disconnected);
        expect(fixture.radio(0).reconnectCalls, 1);
        expect(controller.slots[0].reconnectEnabled, isFalse);
        expect(fixture.radio(1).isReady, isTrue);
      } finally {
        controller.dispose();
      }
    });
  });

  test('automatic retry waits for a user scan without stopping it', () {
    fakeAsync((time) {
      final fixture = ReconnectFixture();
      final controller = fixture.controller;
      try {
        fixture.connectBoth(time);
        final stopCallsBeforeScan = fixture.scanner.stopCalls;
        unawaited(controller.startScan());
        time.flushMicrotasks();
        fixture.radio(0).loseConnection();
        fixture.radio(1).loseConnection();
        time.elapse(const Duration(minutes: 1));
        expect(controller.isScanning, isTrue);
        expect(fixture.scanner.stopCalls, stopCallsBeforeScan);
        expect(fixture.radio(0).connections, hasLength(1));
        expect(fixture.radio(1).connections, hasLength(1));

        unawaited(controller.stopScan());
        time.flushMicrotasks();
        time.elapse(const Duration(seconds: 1));
        expect(fixture.radio(0).isReady, isTrue);
        expect(fixture.radio(1).isReady, isTrue);
      } finally {
        controller.dispose();
      }
    });
  });

  test('pending automatic target cannot be claimed by the other slot', () {
    fakeAsync((time) {
      final fixture = ReconnectFixture();
      final controller = fixture.controller;
      try {
        unawaited(controller.connectDevice(0, deviceA));
        time.flushMicrotasks();
        fixture.radio(0).loseConnection();
        unawaited(
          controller.connectDevice(
            1,
            const DiscoveredRadio(
              id: ' RADIO-A ',
              name: 'Same radio',
              rssi: -50,
            ),
          ),
        );
        time.flushMicrotasks();
        expect(fixture.radio(1).connections, isEmpty);
        expect(controller.errorMessage, contains('anderen Platz'));
        time.elapse(const Duration(seconds: 1));
        expect(fixture.radio(0).isReady, isTrue);
        expect(fixture.radio(0).connections.last.id, deviceA.id);
      } finally {
        controller.dispose();
      }
    });
  });

  test('selecting another device replaces the pending reconnect target', () {
    fakeAsync((time) {
      final fixture = ReconnectFixture();
      final controller = fixture.controller;
      try {
        unawaited(controller.connectDevice(0, deviceA));
        time.flushMicrotasks();
        final radio = fixture.radio(0);
        radio.receive('Old device history');
        controller.setDraft('Old device draft');
        radio.loseConnection();
        unawaited(controller.connectDevice(0, deviceB));
        time.flushMicrotasks();
        expect(controller.active.history, isEmpty);
        expect(controller.active.draft, isEmpty);

        radio.loseConnection();
        time.elapse(const Duration(minutes: 1));
        expect(radio.connections.map((call) => call.id), [
          deviceA.id,
          deviceB.id,
          deviceB.id,
        ]);
        expect(radio.isReady, isTrue);
      } finally {
        controller.dispose();
      }
    });
  });

  test(
    'reconnect preserves chat and draft without retrying uncertain send',
    () {
      fakeAsync((time) {
        final fixture = ReconnectFixture();
        final controller = fixture.controller;
        try {
          fixture.connectBoth(time);
          final first = fixture.radio(0);
          first.receive('Received before loss');
          first.sendResult = Completer<SendReceipt>();
          controller.setDraft('Keep pending text');
          unawaited(controller.sendMessage());
          first.sendResult!.completeError(TimeoutException('Unknown handoff'));
          time.flushMicrotasks();
          expect(first.sends, hasLength(1));
          expect(controller.active.history.last.failed, isTrue);

          first.loseConnection();
          time.elapse(const Duration(seconds: 1));
          expect(first.isReady, isTrue);
          expect(controller.active.draft, 'Keep pending text');
          expect(controller.active.history.map((entry) => entry.text), [
            'Received before loss',
            'Keep pending text',
          ]);
          expect(controller.active.history.last.failed, isTrue);
          expect(first.sends, hasLength(1));
          first.receive('Received before loss');
          expect(controller.active.history, hasLength(2));
        } finally {
          controller.dispose();
        }
      });
    },
  );

  test('loss during an outstanding send still reconnects after send fails', () {
    fakeAsync((time) {
      final fixture = ReconnectFixture();
      final controller = fixture.controller;
      try {
        fixture.connectBoth(time);
        final first = fixture.radio(0);
        first.sendResult = Completer<SendReceipt>();
        controller.setDraft('Unconfirmed text');
        unawaited(controller.sendMessage());
        first.loseConnection();
        time.elapse(const Duration(seconds: 5));
        first.sendResult!.completeError(TimeoutException('Link lost'));
        time.flushMicrotasks();
        time.elapse(const Duration(seconds: 5));
        expect(first.isReady, isTrue);
        expect(first.connections, hasLength(2));
        expect(first.sends, hasLength(1));
        expect(controller.active.draft, 'Unconfirmed text');
        expect(controller.active.history.single.failed, isTrue);
      } finally {
        controller.dispose();
      }
    });
  });

  test('disposing controller cancels both outstanding retry timers', () {
    fakeAsync((time) {
      final fixture = ReconnectFixture();
      fixture.connectBoth(time);
      final first = fixture.radio(0);
      final second = fixture.radio(1);
      first.loseConnection();
      second.loseConnection();
      fixture.controller.dispose();
      time.elapse(const Duration(minutes: 5));
      expect(first.connections, hasLength(1));
      expect(second.connections, hasLength(1));
    });
  });

  test('late scan stop does not consume the pending background reconnect', () {
    fakeAsync((time) {
      final scanner = _DelayedStopScanner();
      final fixture = ReconnectFixture(scanner: scanner);
      final controller = fixture.controller;
      try {
        fixture.connectBoth(time);
        unawaited(controller.startScan());
        time.flushMicrotasks();
        expect(controller.isScanning, isTrue);
        fixture.radio(0).loseConnection();
        final stopped = scanner.delayedStop = Completer<void>();
        controller.setAppBackground(true);
        time.flushMicrotasks();
        expect(controller.isScanning, isTrue);
        expect(fixture.radio(0).connections, hasLength(1));
        expect(fixture.radio(0).reconnectCalls, 0);

        stopped.complete();
        time.flushMicrotasks();
        expect(controller.isScanning, isFalse);
        expect(fixture.radio(0).reconnectCalls, 1);
        expect(fixture.radio(0).isReady, isTrue);
        expect(fixture.radio(1).connections, hasLength(1));
        expect(controller.slots[0].nextReconnectAt, isNull);
      } finally {
        controller.dispose();
      }
    });
  });
}
