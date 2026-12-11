import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/l10n/app_localizations.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:meshever/ui/chat_conversations_sheet.dart';
import 'package:meshever/ui/mesh_ever_app.dart';

import 'app_controller_test.dart' show TestRadio, TestScanner, deviceA, deviceB;

void main() {
  testWidgets('composer fits a small iPhone with large text and keyboard', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final controller = AppController(
      createRadio: TestRadio.new,
      scanner: TestScanner(),
    );
    addTearDown(controller.dispose);
    await controller.connectDevice(0, deviceA);
    await tester.pumpWidget(
      MeshEverApp(controller: controller, locale: const Locale('de')),
    );
    await tester.tap(find.text('Chat').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('message-input')));
    tester.view.viewInsets = const FakeViewPadding(bottom: 290);
    await tester.enterText(
      find.byKey(const ValueKey('message-input')),
      'Lange Nachricht, die mehrere Zeilen braucht.',
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester
          .widget<IconButton>(find.byKey(const ValueKey('send-message')))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('message count opens a scrollable complete sender breakdown', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 852);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final controller = AppController(
      createRadio: TestRadio.new,
      scanner: TestScanner(),
    );
    addTearDown(controller.dispose);
    await controller.connectDevice(0, deviceA);
    final radio = controller.active.endpoint as TestRadio;
    for (var i = 0; i < 21; i++) {
      radio.incoming.add(
        RadioMessage(
          id: '$i',
          sender: 'Sender ${i == 20 ? 0 : i}',
          senderId: 'peer-${i == 20 ? 0 : i}',
          channel: 0,
          text: 'Message $i',
          receivedAt: DateTime(2026, 9, 24, 12, i),
        ),
      );
    }
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ChatConversationsSheet(
            controller: controller,
            slot: controller.active,
            slotLabel: 'A',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('conversation-senders-channel-0')),
    );
    await tester.pumpAndSettle();
    final dialog = find.byType(AlertDialog);
    expect(dialog, findsOneWidget);
    expect(
      find.descendant(of: dialog, matching: find.text('Public')),
      findsOneWidget,
    );
    final rows = find.byKey(const ValueKey('conversation-sender-counts'));
    expect(
      tester.widget<ListView>(rows).childrenDelegate.estimatedChildCount,
      20,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('Sender 0')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('2')),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text('Sender 19'),
      150,
      scrollable: find.descendant(of: rows, matching: find.byType(Scrollable)),
    );
    expect(find.text('Sender 19'), findsOneWidget);
    final close = MaterialLocalizations.of(
      tester.element(dialog),
    ).closeButtonLabel;
    await tester.tap(find.text(close));
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
    expect(find.byType(ChatConversationsSheet), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'chat message search fits a small iPhone with large text and keyboard',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final controller = AppController(
        createRadio: TestRadio.new,
        scanner: TestScanner(),
      );
      addTearDown(controller.dispose);
      await controller.connectDevice(0, deviceA);
      (controller.active.endpoint as TestRadio).receive('Searchable content');
      await tester.pumpWidget(
        MeshEverApp(controller: controller, locale: const Locale('de')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chat').last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('chat-search-toggle')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('chat-search')));
      tester.view.viewInsets = const FakeViewPadding(bottom: 290);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.enterText(
        find.byKey(const ValueKey('chat-search')),
        'Searchable',
      );
      await tester.pumpAndSettle();
      expect(find.text('Searchable content'), findsOneWidget);
    },
  );

  for (final (height, hasHistory) in [
    (568.0, true),
    (852.0, true),
    (568.0, false),
  ]) {
    testWidgets(
      'conversation picker fits 320x$height with large text, keyboard and history=$hasHistory',
      (tester) async {
        tester.view.physicalSize = Size(320, height);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewInsets);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final controller = AppController(
          createRadio: TestRadio.new,
          scanner: TestScanner(),
        );
        addTearDown(controller.dispose);
        await controller.connectDevice(0, deviceA);
        if (hasHistory) {
          (controller.active.endpoint as TestRadio).receive('Hello world');
        }
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('de'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    builder: (_) => ChatConversationsSheet(
                      controller: controller,
                      slot: controller.active,
                      slotLabel: 'A',
                    ),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const ValueKey('conversation-search')));
        tester.view.viewInsets = const FakeViewPadding(bottom: 290);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey('conversation-channel-0')),
          findsOneWidget,
        );
      },
    );
  }

  testWidgets(
    'chat counts and saved direct picker stay scoped to the selected radio',
    (tester) async {
      final controller = AppController(
        createRadio: TestRadio.new,
        scanner: TestScanner(),
      );
      addTearDown(controller.dispose);
      await controller.connectDevice(0, deviceA);
      await controller.connectDevice(1, deviceB);
      (controller.slots[0].endpoint as TestRadio).receive(
        'A only',
        direct: true,
      );
      (controller.slots[1].endpoint as TestRadio).receive(
        'B only',
        direct: true,
      );
      (controller.slots[1].endpoint as TestRadio).receive(
        'B twice',
        id: '43',
        direct: true,
      );
      controller.selectSlot(0);
      await tester.pumpWidget(
        MeshEverApp(controller: controller, locale: const Locale('de')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chat').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('chat-conversations')));
      await tester.pumpAndSettle();
      expect(find.textContaining('A only'), findsOneWidget);
      expect(find.textContaining('B twice'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('conversation-peer')));
      await tester.pumpAndSettle();
      expect(controller.active.selectedPeer?.id, 'peer');
      expect(controller.visibleMessages, hasLength(1));
      await tester.tap(find.byKey(const ValueKey('select-slot-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('chat-conversations')));
      await tester.pumpAndSettle();
      expect(find.textContaining('B twice'), findsOneWidget);
      expect(find.textContaining('A only'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('conversation-peer')));
      await tester.pumpAndSettle();
      expect(controller.visibleMessages, hasLength(2));
      expect(tester.takeException(), isNull);
    },
  );
}
