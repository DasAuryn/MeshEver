import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/radio/radio_endpoint.dart';

import 'app_controller_test.dart' show TestRadio, TestScanner, deviceA, deviceB;
import 'app_reconnect_test.dart' show ReconnectFixture;

void main() {
  for (final index in [0, 1]) {
    test('the initial connection in slot $index can be cancelled', () {
      fakeAsync((time) {
        final fixture = ReconnectFixture();
        final controller = fixture.controller;
        try {
          final radio = fixture.radio(index);
          radio.connection = Completer<void>();
          unawaited(controller.connectDevice(index, [deviceA, deviceB][index]));
          unawaited(
            controller.connectDevice(1 - index, [deviceA, deviceB][1 - index]),
          );
          time.flushMicrotasks();
          expect(radio.status, RadioStatus.connecting);
          expect(controller.slots[index].canCancelConnection, isTrue);
          expect(controller.slots[index].reconnectEnabled, isFalse);
          unawaited(controller.disconnectSlot(index));
          expect(controller.slots[index].canCancelConnection, isFalse);
          time.flushMicrotasks();
          expect(radio.status, RadioStatus.disconnected);
          expect(controller.slots[index].busy, isFalse);
          expect(controller.slots[index].reconnectEnabled, isFalse);
          expect(controller.errorMessage, isNull);
          controller.resumeConnections();
          time.elapse(const Duration(minutes: 5));
          expect(radio.connections, hasLength(1));
          expect(fixture.radio(1 - index).isReady, isTrue);
        } finally {
          controller.dispose();
        }
      });
    });
  }

  test(
    'a native connect finishing after cancellation is disconnected again',
    () async {
      final radios = <TestRadio>[];
      final controller = AppController(
        createRadio: (protocol) {
          final radio = TestRadio(protocol);
          radios.add(radio);
          return radio;
        },
        scanner: TestScanner(),
      );
      addTearDown(controller.dispose);
      radios[0].connection = Completer<void>();
      final connecting = controller.connectDevice(0, deviceA);
      await Future<void>.delayed(Duration.zero);
      expect(controller.slots[0].canCancelConnection, isTrue);
      final disconnecting = controller.disconnectSlot(0);
      expect(controller.slots[0].canCancelConnection, isFalse);
      await Future<void>.delayed(Duration.zero);
      expect(radios[0].status, RadioStatus.disconnected);
      radios[0].connection!.complete();
      await connecting;
      await disconnecting;
      expect(radios[0].status, RadioStatus.disconnected);
      expect(radios[0].deviceId, isNull);
      expect(radios[0].disconnectCalls, 2);
      expect(controller.slots[0].busy, isFalse);
      expect(controller.slots[0].reconnectEnabled, isFalse);
      expect(controller.errorMessage, isNull);
    },
  );
}
