import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/chat/chat_preferences.dart';
import 'package:meshever/l10n/l10n.dart';
import 'package:meshever/l10n/runtime_text.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:meshever/ui/mesh_ever_app.dart';

import 'app_controller_test.dart' show TestRadio, TestScanner, deviceA, deviceB;
import 'app_reconnect_test.dart' show ReconnectFixture;

class _DeliveryRadio extends TestRadio {
  _DeliveryRadio(super.protocol);

  final acks = StreamController<RadioDeliveryAck>.broadcast(sync: true);
  final evidence = StreamController<RadioReceptionEvidence>.broadcast(
    sync: true,
  );
  final timeouts = StreamController<RadioDeliveryTimeout>.broadcast(sync: true);

  @override
  Stream<RadioDeliveryAck> get deliveryAcks => acks.stream;
  @override
  Stream<RadioReceptionEvidence> get receptionEvidence => evidence.stream;
  @override
  Stream<RadioDeliveryTimeout> get deliveryTimeouts => timeouts.stream;

  @override
  void dispose() {
    unawaited(acks.close());
    unawaited(evidence.close());
    unawaited(timeouts.close());
    super.dispose();
  }
}

Finder _status(String label) => find.byWidgetPredicate(
  (widget) => widget is Text && (widget.data?.endsWith(' · $label') ?? false),
);

Future<AppController> _chat(
  WidgetTester tester, {
  MeshProtocol protocol = MeshProtocol.meshcore,
  ChatEntry? stored,
  bool direct = false,
}) async {
  tester.view.physicalSize = const Size(430, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final index = protocol == MeshProtocol.meshcore ? 1 : 0;
  final device = index == 1 ? deviceB : deviceA;
  final preferences = MemoryChatPreferences();
  if (stored != null) await preferences.save(protocol, device.id, [stored]);
  final controller = AppController(
    createRadio: _DeliveryRadio.new,
    scanner: TestScanner(),
    chatPreferences: preferences,
  );
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });
  await controller.connectDevice(index, device);
  await controller.flushPreferences();
  controller.selectSlot(index);
  if (direct) controller.selectPeer(controller.active.endpoint.nodes.single);
  await tester.pumpWidget(
    MeshEverApp(controller: controller, locale: const Locale('en')),
  );
  await tester.tap(find.text('Chat').last);
  await tester.pumpAndSettle();
  return controller;
}

Future<void> _send(AppController controller) async {
  final radio = controller.active.endpoint as _DeliveryRadio;
  radio.sendResult = Completer<SendReceipt>()
    ..complete(const SendReceipt('An Funkgerät übergeben', messageId: 'sent'));
  controller.setDraft('Test message');
  await controller.sendMessage();
}

void main() {
  testWidgets('a pending send shows Sending until handoff completes', (
    tester,
  ) async {
    final controller = await _chat(tester);
    final radio = controller.active.endpoint as _DeliveryRadio;
    final l10n = tester.element(find.byType(Scaffold)).l10n;
    radio.sendResult = Completer<SendReceipt>();
    controller.setDraft('Pending message');
    final sending = controller.sendMessage();
    await tester.pump();
    expect(_status(l10n.chatSending), findsOneWidget);
    expect(_status(l10n.chatUnconfirmed), findsNothing);
    radio.sendResult!.complete(const SendReceipt('An Funkgerät übergeben'));
    await sending;
    await tester.pumpAndSettle();
    expect(_status(l10n.chatSending), findsNothing);
    expect(_status(l10n.chatChannelSent), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed handoff shows its actual sanitized error in the bubble', (
    tester,
  ) async {
    final controller = await _chat(tester);
    final radio = controller.active.endpoint as _DeliveryRadio;
    final l10n = tester.element(find.byType(Scaffold)).l10n;
    radio.sendResult = Completer<SendReceipt>();
    controller.setDraft('Failed message');
    final sending = controller.sendMessage();
    await tester.pump();
    radio.sendResult!.completeError(
      StateError('FlutterBluePlusException write timeout'),
    );
    await sending;
    await tester.pumpAndSettle();
    expect(_status(l10n.runtimeHandoffUnconfirmed), findsOneWidget);
    expect(_status(l10n.chatUnconfirmed), findsNothing);
    expect(_status(l10n.chatChannelSent), findsNothing);
    expect(find.textContaining('FlutterBluePlusException'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'restored failed messages preserve their specific failure label',
    (tester) async {
      const status =
          'Übergabe fehlgeschlagen: Funkgerät ist noch nicht bereit.';
      await _chat(
        tester,
        stored: ChatEntry(
          id: 'local:failed',
          sender: 'Du',
          text: 'Saved failed message',
          at: DateTime(2026, 10, 10),
          outgoing: true,
          isDirect: false,
          channel: 0,
          status: status,
          failed: true,
        ),
      );
      final l10n = tester.element(find.byType(Scaffold)).l10n;
      expect(_status(localizeRuntimeError(status, l10n)), findsOneWidget);
      expect(_status(l10n.chatUnconfirmed), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'MeshCore channel handoff explains missing receipts and heard repeats',
    (tester) async {
      final controller = await _chat(tester);
      final radio = controller.active.endpoint as _DeliveryRadio;
      final l10n = tester.element(find.byType(Scaffold)).l10n;
      await _send(controller);
      await tester.pumpAndSettle();
      expect(_status(l10n.chatChannelSent), findsOneWidget);
      expect(_status(l10n.chatWaitingAck), findsNothing);
      expect(_status(l10n.chatConfirmed), findsNothing);
      radio.evidence.add(
        const RadioReceptionEvidence(messageId: 'sent', repeatCount: 2),
      );
      await tester.pumpAndSettle();
      expect(_status(l10n.chatHeardRepeats(2)), findsOneWidget);
      expect(_status(l10n.chatConfirmed), findsNothing);
      expect(
        controller.active.history.single.delivery,
        ChatDelivery.unconfirmed,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a direct ACK timeout is visible and a late ACK resolves it', (
    tester,
  ) async {
    final controller = await _chat(tester, direct: true);
    final radio = controller.active.endpoint as _DeliveryRadio;
    final l10n = tester.element(find.byType(Scaffold)).l10n;
    await _send(controller);
    await tester.pumpAndSettle();
    expect(_status(l10n.chatWaitingAck), findsOneWidget);
    radio.timeouts.add(const RadioDeliveryTimeout(messageId: 'sent'));
    await tester.pumpAndSettle();
    expect(_status(l10n.chatAckTimeout), findsOneWidget);
    expect(_status(l10n.chatWaitingAck), findsNothing);
    expect(controller.active.history.single.failed, isFalse);
    radio.acks.add(const RadioDeliveryAck(messageId: 'sent'));
    await tester.pumpAndSettle();
    expect(_status(l10n.chatConfirmed), findsOneWidget);
    expect(_status(l10n.chatAckTimeout), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'confirmed delivery takes precedence over stale timeout and repeats',
    (tester) async {
      await _chat(
        tester,
        direct: true,
        stored: ChatEntry(
          id: 'local:confirmed',
          sender: 'Du',
          text: 'Confirmed message',
          at: DateTime(2026, 10, 10),
          outgoing: true,
          isDirect: true,
          peerId: 'peer',
          channel: 0,
          status: 'An Funkgerät übergeben',
          delivery: ChatDelivery.confirmed,
          deliveryTimedOut: true,
          heardRepeats: 3,
        ),
      );
      final l10n = tester.element(find.byType(Scaffold)).l10n;
      expect(_status(l10n.chatConfirmed), findsOneWidget);
      expect(_status(l10n.chatAckTimeout), findsNothing);
      expect(_status(l10n.chatHeardRepeats(3)), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Meshtastic local handoff remains unconfirmed without an ACK', (
    tester,
  ) async {
    final controller = await _chat(tester, protocol: MeshProtocol.meshtastic);
    final l10n = tester.element(find.byType(Scaffold)).l10n;
    await _send(controller);
    await tester.pumpAndSettle();
    expect(_status(l10n.chatUnconfirmed), findsOneWidget);
    expect(_status(l10n.chatChannelSent), findsNothing);
    expect(_status(l10n.chatConfirmed), findsNothing);
  });

  for (final index in [0, 1]) {
    testWidgets(
      'slot $index exposes a cancel button during its first connection',
      (tester) async {
        tester.view.physicalSize = const Size(430, 1400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final fixture = ReconnectFixture();
        final controller = fixture.controller;
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox.shrink());
          controller.dispose();
        });
        fixture.radio(index).connection = Completer<void>();
        final connecting = controller.connectDevice(
          index,
          [deviceA, deviceB][index],
        );
        await tester.pumpWidget(
          MeshEverApp(controller: controller, locale: const Locale('en')),
        );
        await tester.pump();
        final cancel = find.byKey(ValueKey('cancel-connect-$index'));
        await tester.ensureVisible(cancel);
        await tester.pump();
        expect(cancel, findsOneWidget);
        expect(tester.widget<TextButton>(cancel).onPressed, isNotNull);
        expect(controller.slots[index].reconnectEnabled, isFalse);
        await tester.tap(cancel);
        await connecting;
        await tester.pumpAndSettle();
        expect(cancel, findsNothing);
        expect(controller.slots[index].busy, isFalse);
        expect(controller.slots[index].reconnectEnabled, isFalse);
        expect(fixture.radio(index).status, RadioStatus.disconnected);
        expect(fixture.radio(index).connections, hasLength(1));
        expect(controller.errorMessage, isNull);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
