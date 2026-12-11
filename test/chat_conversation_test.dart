import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/chat/chat_conversation.dart';
import 'package:meshever/chat/chat_entry.dart';
import 'package:meshever/radio/radio_endpoint.dart';

ChatEntry entry(
  String id, {
  String? peer,
  String sender = 'Anna',
  bool outgoing = false,
  int channel = 0,
}) => ChatEntry(
  id: id,
  sender: sender,
  text: id,
  at: DateTime(2026, 9, 24, int.parse(id)),
  outgoing: outgoing,
  isDirect: peer != null,
  peerId: peer,
  channel: channel,
  status: '',
);

void main() {
  test(
    'counts split channels and peers; outgoing messages do not replace contact names',
    () {
      final conversations = chatConversations(
        history: [
          entry('1', peer: 'a'),
          entry('2', peer: 'a', sender: 'Du', outgoing: true),
          entry('3', channel: 1),
          entry('4', peer: 'b', outgoing: true),
          entry('5'),
        ],
        channels: const [
          RadioChannel(index: 0, name: 'Main'),
          RadioChannel(index: 1, name: 'Side'),
        ],
        nodes: const [],
      );
      expect(conversations.map((c) => c.latest?.id), ['5', '4', '3', '2']);
      final anna = conversations.singleWhere((c) => c.peer?.id == 'a');
      expect(anna.messages.length, 2);
      expect(anna.peer?.name, 'Anna');
      expect(
        conversations.singleWhere((c) => c.peer?.id == 'b').peer?.name,
        'b',
      );
      expect(
        conversations.singleWhere((c) => c.channel?.index == 0).messages.length,
        1,
      );
    },
  );

  test(
    'direct picker includes live contacts and offline histories but excludes self',
    () {
      final conversations = chatConversations(
        history: [
          entry('1', peer: 'old'),
          entry('2', peer: 'self'),
        ],
        channels: const [],
        nodes: const [
          RadioNode(id: 'self', name: 'Me', isSelf: true),
          RadioNode(id: 'new', name: 'New'),
        ],
        directOnly: true,
      );
      expect(conversations.map((c) => c.peer?.id), ['old', 'new']);
      expect(conversations.last.messages, isEmpty);
    },
  );
}
