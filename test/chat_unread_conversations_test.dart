import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/chat/chat_conversation.dart';
import 'package:meshever/chat/chat_preferences.dart';
import 'package:meshever/l10n/app_localizations.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:meshever/ui/chat_conversations_sheet.dart';

import 'app_controller_test.dart' show TestRadio, TestScanner, deviceA;

ChatEntry _entry(
  int id, {
  bool unread = false,
  bool outgoing = false,
  String? peer,
  int channel = 0,
}) => ChatEntry(
  id: '$id',
  sender: peer == null ? 'Channel sender' : 'Saved contact',
  text: 'Message $id',
  at: DateTime(2026, 9, 25, 12, id),
  outgoing: outgoing,
  isDirect: peer != null,
  channel: channel,
  peerId: peer,
  status: '',
  unread: unread,
);

void main() {
  test(
    'unread counts separate channels and direct peers from all-message counts',
    () {
      final conversations = chatConversations(
        history: [
          _entry(1),
          _entry(2, unread: true),
          _entry(3, outgoing: true, unread: true),
          _entry(4, unread: true, channel: 1),
          _entry(5, unread: true, peer: 'peer-a'),
          _entry(6, peer: 'peer-a'),
          _entry(7, unread: true, peer: 'peer-b'),
          _entry(8, unread: true, peer: 'peer-b'),
        ],
        channels: const [
          RadioChannel(index: 0, name: 'Main'),
          RadioChannel(index: 1, name: 'Other'),
        ],
        nodes: const [],
      );
      final main = conversations.singleWhere((c) => c.channel?.index == 0);
      expect(main.messages, hasLength(3));
      expect(main.unreadCount, 1);
      expect(
        conversations.singleWhere((c) => c.channel?.index == 1).unreadCount,
        1,
      );
      expect(
        conversations.singleWhere((c) => c.peer?.id == 'peer-a').unreadCount,
        1,
      );
      expect(
        conversations.singleWhere((c) => c.peer?.id == 'peer-b').unreadCount,
        2,
      );
      expect(
        ChatConversation(
          messages: [_entry(9, unread: true).withRead()],
        ).unreadCount,
        0,
      );
    },
  );

  for (final language in ['de', 'en', 'fr']) {
    testWidgets(
      '$language sheet shows unread separately and does not mark history read',
      (tester) async {
        tester.view.physicalSize = const Size(320, 852);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final history = MemoryChatPreferences();
        await history.save(MeshProtocol.meshtastic, deviceA.id, [
          _entry(1),
          _entry(2, unread: true),
          _entry(3),
          _entry(4, unread: true),
          _entry(5, peer: 'saved-peer', unread: true),
        ]);
        final controller = AppController(
          createRadio: TestRadio.new,
          scanner: TestScanner(),
          chatPreferences: history,
        );
        addTearDown(controller.dispose);
        await controller.connectDevice(0, deviceA);
        await controller.flushPreferences();
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(language),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: ChatConversationsSheet(
                controller: controller,
                slot: controller.active,
                slotLabel: 'Station West',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final l10n = AppLocalizations.of(
          tester.element(find.byType(ChatConversationsSheet)),
        );
        final unreadChannel = find.byKey(
          const ValueKey('conversation-unread-channel-0'),
        );
        final unreadPeer = find.byKey(
          const ValueKey('conversation-unread-saved-peer'),
        );
        expect(
          tester.widget<Semantics>(unreadChannel).properties.label,
          l10n.chatUnreadCount(2),
        );
        expect(
          tester.widget<Semantics>(unreadPeer).properties.label,
          l10n.chatUnreadCount(1),
        );
        expect(find.text(l10n.chatNewMessage), findsNWidgets(2));
        final total = find.byKey(
          const ValueKey('conversation-senders-channel-0'),
        );
        expect((tester.widget<ActionChip>(total).label as Text).data, '4');
        final tile = tester.widget<ListTile>(
          find.byKey(const ValueKey('conversation-channel-0')),
        );
        expect((tile.title as Text).style?.fontWeight, FontWeight.w700);
        expect(tile.tileColor, isNotNull);
        expect(controller.active.unreadCount, 3);
        await tester.ensureVisible(total);
        await tester.pumpAndSettle();
        await tester.tap(total);
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(controller.active.unreadCount, 3);
        final close = MaterialLocalizations.of(
          tester.element(find.byType(AlertDialog)),
        ).closeButtonLabel;
        await tester.tap(find.text(close));
        await tester.pumpAndSettle();
        expect(
          controller.active.history.where((entry) => entry.unread),
          hasLength(3),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
