import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:meshever/ui/mesh_ever_app.dart';

import 'app_controller_test.dart' show TestRadio, TestScanner, deviceA;

void main() {
  late AppController controller;
  late TestRadio radio;

  setUp(() async {
    controller = AppController(
      createRadio: TestRadio.new,
      scanner: TestScanner(),
    );
    await controller.connectDevice(0, deviceA);
    radio = controller.active.endpoint as TestRadio;
  });
  tearDown(() => controller.dispose());

  Future<void> openChat(WidgetTester tester) async {
    await tester.pumpWidget(
      MeshEverApp(controller: controller, locale: const Locale('de')),
    );
    await tester.tap(find.text('Chat').last);
    await tester.pumpAndSettle();
  }

  Future<void> action(WidgetTester tester, String id, String label) async {
    await tester.ensureVisible(find.byKey(ValueKey('message-actions-$id')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('message-actions-$id')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('touch outside composer and search dismisses the keyboard', (
    tester,
  ) async {
    await openChat(tester);
    await tester.tap(find.byKey(const ValueKey('message-input')));
    await tester.showKeyboard(find.byKey(const ValueKey('message-input')));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.tap(find.text('MeshEver'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);

    await tester.tap(find.byKey(const ValueKey('chat-search-toggle')));
    await tester.pumpAndSettle();
    await tester.showKeyboard(find.byKey(const ValueKey('chat-search')));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.tap(find.text('MeshEver'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('message menu replies, replies to replies and cancels quotes', (
    tester,
  ) async {
    radio.receive('Original message');
    await openChat(tester);
    final original = controller.active.history.single;
    await action(tester, original.id, 'Antworten');
    expect(find.byKey(const ValueKey('chat-reply-preview')), findsOneWidget);
    expect(controller.active.replyTarget?.id, original.id);
    await tester.enterText(
      find.byKey(const ValueKey('message-input')),
      'Reply',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('send-message')));
    await tester.pumpAndSettle();
    final reply = controller.active.history.last;
    expect(reply.reply?.text, 'Original message');
    expect(find.byKey(ValueKey('message-quote-${reply.id}')), findsOneWidget);
    expect(find.byKey(const ValueKey('chat-reply-preview')), findsNothing);

    await action(tester, reply.id, 'Antworten');
    await tester.enterText(
      find.byKey(const ValueKey('message-input')),
      'Again',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('send-message')));
    await tester.pumpAndSettle();
    final nested = controller.active.history.last;
    expect(nested.reply?.text, 'Reply');
    expect(nested.reply?.entryId, reply.id);

    await action(tester, nested.id, 'Antworten');
    await tester.tap(find.byKey(const ValueKey('chat-cancel-reply')));
    await tester.pumpAndSettle();
    expect(controller.active.replyTarget, isNull);
    expect(find.byKey(const ValueKey('chat-reply-preview')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('retry action resends a failed message in the existing bubble', (
    tester,
  ) async {
    await openChat(tester);
    final result = radio.sendResult = Completer<SendReceipt>();
    await tester.enterText(
      find.byKey(const ValueKey('message-input')),
      'Try me',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('send-message')));
    await tester.pump();
    result.completeError(StateError('FlutterBluePlusException write timeout'));
    await tester.pumpAndSettle();
    final failed = controller.active.history.single;
    expect(failed.failed, isTrue);
    expect(find.textContaining('FlutterBluePlusException'), findsNothing);
    radio.sendResult = null;
    await action(tester, failed.id, 'Erneut senden');
    expect(radio.sends, hasLength(2));
    expect(controller.active.history, hasLength(1));
    expect(controller.active.history.single.id, failed.id);
    expect(controller.active.history.single.failed, isFalse);
    expect(controller.active.history.single.sendAttempts, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reply preview fits a small phone with keyboard and large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    radio.receive('A longer original message to quote on a small screen');
    await openChat(tester);
    await action(tester, controller.active.history.single.id, 'Antworten');
    tester.view.viewInsets = const FakeViewPadding(bottom: 290);
    await tester.enterText(
      find.byKey(const ValueKey('message-input')),
      'Reply',
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('chat-reply-preview')), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(find.byKey(const ValueKey('send-message')))
          .onPressed,
      isNotNull,
    );
  });
}
