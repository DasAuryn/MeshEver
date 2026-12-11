import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/chat/chat_entry.dart';
import 'package:meshever/ui/read_aware_message_list.dart';

ChatEntry _entry(int id) => ChatEntry(
  id: '$id',
  sender: 'Peer',
  text: 'Message $id',
  at: DateTime(2026, 10, 10),
  outgoing: false,
  isDirect: false,
  channel: 0,
  status: 'Empfangen',
  unread: true,
);

void main() {
  testWidgets(
    'messages become read during a continuous drag without stopping',
    (tester) async {
      final routes = RouteObserver<ModalRoute<dynamic>>();
      final messages = ValueNotifier([for (var i = 0; i < 30; i++) _entry(i)]);
      addTearDown(messages.dispose);
      final readBatches = <List<String>>[];
      await tester.pumpWidget(
        MaterialApp(
          navigatorObservers: [routes],
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 350,
                height: 300,
                child: ValueListenableBuilder(
                  valueListenable: messages,
                  builder: (context, entries, _) => ReadAwareMessageList(
                    messages: entries,
                    routes: routes,
                    onRead: (ids) {
                      readBatches.add(ids);
                      messages.value = [
                        for (final entry in entries)
                          if (ids.contains(entry.id))
                            entry.withRead()
                          else
                            entry,
                      ];
                    },
                    itemBuilder: (context, entry, highlighted) =>
                        SizedBox(height: 100, child: Text(entry.text)),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(messages.value.last.unread, isFalse);
      expect(messages.value[25].unread, isTrue);
      expect(messages.value.first.unread, isTrue);
      final initialRead = readBatches.expand((batch) => batch).toSet();
      final list = find.byKey(const ValueKey('chat-message-list'));
      final gesture = await tester.startGesture(tester.getCenter(list));
      await gesture.moveBy(const Offset(0, 120));
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.moveBy(const Offset(0, 120));
      await tester.pump(const Duration(milliseconds: 16));
      final controller = tester.widget<ListView>(list).controller!;
      expect(controller.position.isScrollingNotifier.value, isTrue);
      expect(
        readBatches.expand((batch) => batch).toSet().difference(initialRead),
        isNotEmpty,
      );
      expect(messages.value[25].unread, isFalse);
      expect(messages.value.first.unread, isTrue);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
