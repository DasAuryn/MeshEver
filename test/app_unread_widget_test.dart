import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:meshever/ui/mesh_ever_app.dart';

import 'app_controller_test.dart' show TestRadio, TestScanner, deviceA, deviceB;

class _UnreadHarness {
  _UnreadHarness() {
    controller = AppController(
      createRadio: (protocol) {
        final radio = TestRadio(protocol)
          ..channels = const [
            RadioChannel(index: 0, name: 'General'),
            RadioChannel(index: 2, name: 'Operations'),
          ];
        radios.add(radio);
        return radio;
      },
      scanner: TestScanner(),
    );
  }
  late final AppController controller;
  final radios = <TestRadio>[];

  Future<void> mount(WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await controller.connectDevice(0, deviceA);
    await controller.connectDevice(1, deviceB);
    await tester.pumpWidget(
      MeshEverApp(controller: controller, locale: const Locale('en')),
    );
    await tester.pumpAndSettle();
    addTearDown(() async {
      _resume(tester);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    });
  }

  void receive(int slot, String text, {int channel = 0, bool direct = false}) =>
      radios[slot].receive(text, id: text, channel: channel, direct: direct);

  ChatEntry entry(int slot, String text) =>
      controller.slots[slot].history.singleWhere((entry) => entry.text == text);

  Future<void> openChat(WidgetTester tester) async {
    await tester.tap(find.text('Chat').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
  }
}

void _expectBadge(WidgetTester tester, String key, int count) {
  final finder = find.byKey(ValueKey(key));
  if (count == 0 && finder.evaluate().isEmpty) return;
  expect(finder, findsOneWidget);
  final badge = tester.widget<Badge>(finder);
  expect(badge.isLabelVisible, count != 0);
  if (count > 0) {
    expect(
      find.descendant(of: finder, matching: find.text('$count')),
      findsOneWidget,
    );
  }
}

void _resume(WidgetTester tester) {
  if (tester.binding.lifecycleState == AppLifecycleState.paused) {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
  }
  if (tester.binding.lifecycleState == AppLifecycleState.hidden) {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  }
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
}

void main() {
  testWidgets(
    'inactive chat counts incoming messages per radio, excludes sent messages',
    (tester) async {
      final app = _UnreadHarness();
      await app.mount(tester);
      app.receive(0, 'A one');
      app.receive(0, 'A two', channel: 2);
      app.receive(1, 'B one', direct: true);
      app.controller.setDraft('My outgoing message');
      await app.controller.sendMessage();
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(app.controller.unreadCount, 3);
      expect(app.controller.slots.map((slot) => slot.unreadCount), [2, 1, 0]);
      expect(app.entry(0, 'My outgoing message').unread, isFalse);
      _expectBadge(tester, 'chat-unread-badge', 3);
      await app.openChat(tester);
      _expectBadge(tester, 'slot-unread-badge-0', 1);
      _expectBadge(tester, 'slot-unread-badge-1', 1);
      expect(app.controller.unreadCount, 2);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'visible current conversation is read immediately; highlight lasts for visit',
    (tester) async {
      final app = _UnreadHarness();
      await app.mount(tester);
      app.receive(0, 'Visible General');
      app.receive(0, 'Hidden Operations', channel: 2);
      app.receive(0, 'Hidden direct', direct: true);
      app.receive(1, 'Other radio');
      await tester.pump();
      await app.openChat(tester);
      final highlighted = find.byKey(
        ValueKey('unread-message-${app.entry(0, 'Visible General').id}'),
      );
      expect(highlighted, findsOneWidget);
      expect(app.entry(0, 'Visible General').unread, isFalse);
      expect(app.entry(0, 'Hidden Operations').unread, isTrue);
      expect(app.entry(0, 'Hidden direct').unread, isTrue);
      expect(app.entry(1, 'Other radio').unread, isTrue);
      expect(highlighted, findsOneWidget);
      _expectBadge(tester, 'chat-unread-badge', 3);
      _expectBadge(tester, 'slot-unread-badge-0', 2);
      _expectBadge(tester, 'slot-unread-badge-1', 1);
      app.controller.selectChannel(2);
      await tester.pump();
      app.controller.selectChannel(0);
      await tester.pump();
      expect(highlighted, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'switching radio reads the newly displayed conversation immediately',
    (tester) async {
      final app = _UnreadHarness();
      await app.mount(tester);
      app.receive(0, 'Visible A');
      app.receive(1, 'Visible B');
      await tester.pump();
      await app.openChat(tester);
      expect(app.entry(0, 'Visible A').unread, isFalse);
      expect(app.entry(1, 'Visible B').unread, isTrue);
      app.controller.selectSlot(1);
      await tester.pump();
      await tester.pump();
      expect(app.entry(0, 'Visible A').unread, isFalse);
      expect(app.entry(1, 'Visible B').unread, isFalse);
      _expectBadge(tester, 'slot-unread-badge-0', 0);
      _expectBadge(tester, 'slot-unread-badge-1', 0);
      expect(app.controller.unreadCount, 0);
    },
  );

  testWidgets('background arrivals are read immediately after returning', (
    tester,
  ) async {
    final app = _UnreadHarness();
    await app.mount(tester);
    await app.openChat(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    app.receive(0, 'Read after resume');
    await tester.pump(const Duration(seconds: 3));
    expect(app.entry(0, 'Read after resume').unread, isTrue);
    _resume(tester);
    await tester.pump();
    await tester.pump();
    expect(app.entry(0, 'Read after resume').unread, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('arrivals under a modal stay unread until it is closed', (
    tester,
  ) async {
    final app = _UnreadHarness();
    await app.mount(tester);
    await app.openChat(tester);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('app-settings-sheet')), findsOneWidget);
    app.receive(0, 'Under modal');
    await tester.pump(const Duration(seconds: 2));
    expect(app.entry(0, 'Under modal').unread, isTrue);
    app.receive(0, 'Arrived under modal');
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(app.entry(0, 'Arrived under modal').unread, isTrue);
    Navigator.of(
      tester.element(find.byKey(const ValueKey('app-settings-sheet'))),
    ).pop();
    await tester.pumpAndSettle();
    expect(app.controller.unreadCount, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'search-hidden messages stay unread while actual search results are read',
    (tester) async {
      final app = _UnreadHarness();
      await app.mount(tester);
      await app.openChat(tester);
      await tester.tap(find.byTooltip('Search'));
      await tester.pump();
      await tester.enterText(
        find.byKey(const ValueKey('chat-search')),
        'Visible result',
      );
      await tester.pump();
      app.receive(0, 'Hidden by search');
      app.receive(0, 'Visible result');
      await tester.pump();
      expect(find.text('Hidden by search'), findsNothing);
      await tester.pump();
      expect(app.entry(0, 'Visible result').unread, isFalse);
      expect(app.entry(0, 'Hidden by search').unread, isTrue);
      expect(app.controller.unreadCount, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('new arrivals in the active conversation are read immediately', (
    tester,
  ) async {
    final app = _UnreadHarness();
    await app.mount(tester);
    app.receive(0, 'First arrival');
    await tester.pump();
    await app.openChat(tester);
    expect(app.entry(0, 'First arrival').unread, isFalse);
    app.receive(0, 'Later arrival');
    app.receive(0, 'Different conversation', channel: 2);
    await tester.pump();
    await tester.pump();
    expect(app.entry(0, 'Later arrival').unread, isFalse);
    expect(app.entry(0, 'Different conversation').unread, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('offscreen history is not read until scrolled into the viewport', (
    tester,
  ) async {
    final app = _UnreadHarness();
    await app.mount(tester);
    final texts = [
      for (var i = 0; i < 35; i++)
        'Message $i: ${'A longer message fills several lines in the chat. ' * 4}',
    ];
    for (final text in texts) {
      app.receive(0, text);
    }
    await tester.pump();
    await app.openChat(tester);
    expect(find.text(texts.first), findsNothing);
    await tester.pump();
    expect(app.entry(0, texts.last).unread, isFalse);
    expect(app.entry(0, texts.first).unread, isTrue);
    expect(app.controller.unreadCount, greaterThan(0));
    expect(app.controller.unreadCount, lessThan(texts.length));
    final list = find.byKey(const ValueKey('chat-message-list'));
    final scroll = tester.widget<ListView>(list).controller!;
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pump();
    await tester.pump();
    expect(app.entry(0, texts.first).unread, isFalse);
    expect(app.entry(0, texts[texts.length ~/ 2]).unread, isTrue);
    expect(tester.takeException(), isNull);
  });
}
