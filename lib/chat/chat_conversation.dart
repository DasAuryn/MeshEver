import '../radio/radio_endpoint.dart';
import 'chat_entry.dart';

class ChatConversation {
  const ChatConversation({required this.messages, this.channel, this.peer});
  final RadioChannel? channel;
  final RadioNode? peer;
  final List<ChatEntry> messages;
  ChatEntry? get latest => messages.lastOrNull;
  int get unreadCount =>
      messages.where((entry) => entry.unread && !entry.outgoing).length;
}

/// History-only contacts stay separate from the radio's currently reachable
/// contacts. They remain readable without enabling an unsupported send.
List<ChatConversation> chatConversations({
  required List<ChatEntry> history,
  required List<RadioChannel> channels,
  required List<RadioNode> nodes,
  bool directOnly = false,
}) {
  final channelMessages = <int, List<ChatEntry>>{};
  final directMessages = <String, List<ChatEntry>>{};
  final names = <String, String>{};
  for (final entry in history) {
    if (entry.isDirect) {
      final id = entry.peerId;
      if (id == null || id.isEmpty) continue;
      (directMessages[id] ??= []).add(entry);
      if (!entry.outgoing && entry.sender.trim().isNotEmpty) {
        names[id] = entry.sender;
      }
    } else {
      (channelMessages[entry.channel] ??= []).add(entry);
    }
  }
  final peers = {
    for (final node in nodes.where((node) => !node.isSelf)) node.id: node,
  };
  final selfIds = nodes
      .where((node) => node.isSelf)
      .map((node) => node.id)
      .toSet();
  for (final id in directMessages.keys.where((id) => !selfIds.contains(id))) {
    peers.putIfAbsent(id, () => RadioNode(id: id, name: names[id] ?? id));
  }
  final result = <ChatConversation>[
    if (!directOnly)
      for (final channel in channels)
        ChatConversation(
          channel: channel,
          messages: channelMessages[channel.index] ?? [],
        ),
    for (final peer in peers.values)
      if (directOnly || directMessages.containsKey(peer.id))
        ChatConversation(peer: peer, messages: directMessages[peer.id] ?? []),
  ];
  result.sort((a, b) {
    final recent = (b.latest?.at ?? DateTime(1970)).compareTo(
      a.latest?.at ?? DateTime(1970),
    );
    if (recent != 0) return recent;
    return (a.peer?.name ?? a.channel!.name).compareTo(
      b.peer?.name ?? b.channel!.name,
    );
  });
  return result;
}
