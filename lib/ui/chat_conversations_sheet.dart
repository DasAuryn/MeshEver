import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../app_controller.dart';
import '../chat/chat_conversation.dart';
import '../l10n/l10n.dart';
import '../radio/radio_endpoint.dart';
import 'app_theme.dart';

class ChatConversationSelection {
  const ChatConversationSelection({this.channel, this.peer});
  final int? channel;
  final RadioNode? peer;
}

class ChatConversationsSheet extends StatefulWidget {
  const ChatConversationsSheet({
    super.key,
    required this.controller,
    required this.slot,
    required this.slotLabel,
    this.directOnly = false,
  });
  final AppController controller;
  final RadioSlot slot;
  final String slotLabel;
  final bool directOnly;
  @override
  State<ChatConversationsSheet> createState() => _ChatConversationsSheetState();
}

class _ChatConversationsSheetState extends State<ChatConversationsSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: FractionallySizedBox(
      heightFactor: MediaQuery.viewInsetsOf(context).bottom > 0 ? 1 : 0.82,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
            child: Text(
              widget.directOnly
                  ? context.l10n.homeDirectMessage
                  : context.l10n.chatConversationRadio(widget.slotLabel),
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: TextField(
              onTapOutside: (_) =>
                  FocusManager.instance.primaryFocus?.unfocus(),
              key: const ValueKey('conversation-search'),
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: context.l10n.chatSearchConversations,
                prefixIcon: const Icon(Icons.search),
                isDense: true,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: AnimatedBuilder(
              animation: widget.controller,
              builder: (context, _) {
                final slot = widget.slot;
                final channels = {
                  for (final channel in slot.endpoint.channels)
                    channel.index: channel,
                };
                for (final entry in slot.history.where(
                  (entry) => !entry.isDirect,
                )) {
                  channels.putIfAbsent(
                    entry.channel,
                    () => RadioChannel(
                      index: entry.channel,
                      name: '',
                      nameKind: RadioChannelNameKind.saved,
                    ),
                  );
                }
                String title(ChatConversation conversation) =>
                    conversation.peer?.name ??
                    localizedChannelName(conversation.channel!, context.l10n);
                final conversations =
                    chatConversations(
                          history: slot.history,
                          channels: channels.values.toList(),
                          nodes: slot.endpoint.nodes,
                          directOnly: widget.directOnly,
                        )
                        .where(
                          (conversation) =>
                              _query.isEmpty ||
                              title(
                                conversation,
                              ).toLowerCase().contains(_query) ||
                              (conversation.peer?.id.toLowerCase().contains(
                                    _query,
                                  ) ??
                                  false) ||
                              conversation.messages.any(
                                (entry) =>
                                    entry.text.toLowerCase().contains(_query) ||
                                    entry.sender.toLowerCase().contains(_query),
                              ),
                        )
                        .toList();
                if (conversations.isEmpty) {
                  return Center(child: Text(context.l10n.chatNoSearchResults));
                }
                return ListView.separated(
                  itemCount: conversations.length,
                  separatorBuilder: (context, index) =>
                      const Divider(height: 1, indent: 24, endIndent: 24),
                  itemBuilder: (context, index) {
                    final conversation = conversations[index];
                    final latest = conversation.latest;
                    final unread = conversation.unreadCount;
                    final senders = <String, int>{};
                    for (final entry in conversation.messages) {
                      final name = entry.outgoing
                          ? (entry.id.startsWith('bridge:')
                                ? context.l10n.homeBridge
                                : context.l10n.homeYou)
                          : entry.sender;
                      senders[name] = (senders[name] ?? 0) + 1;
                    }
                    final counts = senders.entries.toList()
                      ..sort((a, b) => b.value.compareTo(a.value));
                    return ListTile(
                      key: ValueKey(
                        'conversation-${conversation.peer?.id ?? 'channel-${conversation.channel!.index}'}',
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 6,
                      ),
                      tileColor: unread > 0
                          ? MeshColors.accent.withValues(alpha: 0.08)
                          : null,
                      leading: Icon(
                        conversation.peer == null
                            ? Icons.tag_rounded
                            : Icons.person_outline,
                        color: MeshColors.accent,
                      ),
                      title: Text(
                        title(conversation),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: unread > 0
                            ? const TextStyle(fontWeight: FontWeight.w700)
                            : null,
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            conversation.peer == null
                                ? context.l10n.homeChannel
                                : context.l10n.homeDirectMessage,
                            style: const TextStyle(fontSize: 11),
                          ),
                          if (unread > 0)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 5),
                              child: Semantics(
                                key: ValueKey(
                                  'conversation-unread-${conversation.peer?.id ?? 'channel-${conversation.channel!.index}'}',
                                ),
                                label: context.l10n.chatUnreadCount(unread),
                                child: ExcludeSemantics(
                                  child: Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        context.l10n.chatNewMessage,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: MeshColors.accent,
                                        ),
                                      ),
                                      Badge(
                                        backgroundColor: MeshColors.accent,
                                        textColor: MeshColors.background,
                                        label: Text('$unread'),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          if (latest != null) ...[
                            Text(
                              '${latest.outgoing ? (latest.id.startsWith('bridge:') ? context.l10n.homeBridge : context.l10n.homeYou) : latest.sender}: ${latest.text}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              counts
                                  .map(
                                    (entry) => context.l10n.chatSenderCount(
                                      entry.key,
                                      entry.value,
                                    ),
                                  )
                                  .join(' · '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11),
                            ),
                            Text(
                              DateFormat.Md(
                                context.l10n.localeName,
                              ).add_jm().format(latest.at.toLocal()),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10,
                                color: MeshColors.muted,
                              ),
                            ),
                          ] else
                            Text(context.l10n.chatNewConversation),
                        ],
                      ),
                      trailing: Semantics(
                        label: context.l10n.chatMessagesCount(
                          conversation.messages.length,
                        ),
                        child: ActionChip(
                          key: ValueKey(
                            'conversation-senders-${conversation.peer?.id ?? 'channel-${conversation.channel!.index}'}',
                          ),
                          tooltip: context.l10n.chatSenderCounts,
                          label: Text('${conversation.messages.length}'),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          onPressed: counts.isEmpty
                              ? null
                              : () {
                                  FocusScope.of(context).unfocus();
                                  showDialog<void>(
                                    context: context,
                                    builder: (context) => AlertDialog(
                                      title: Text(title(conversation)),
                                      content: SizedBox(
                                        width: double.maxFinite,
                                        child: ListView(
                                          key: const ValueKey(
                                            'conversation-sender-counts',
                                          ),
                                          shrinkWrap: true,
                                          children: [
                                            for (final entry in counts)
                                              ListTile(
                                                contentPadding: EdgeInsets.zero,
                                                title: Text(entry.key),
                                                trailing: Text(
                                                  '${entry.value}',
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(context),
                                          child: Text(
                                            MaterialLocalizations.of(
                                              context,
                                            ).closeButtonLabel,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                        ),
                      ),
                      onTap: () => Navigator.pop(
                        context,
                        ChatConversationSelection(
                          channel: conversation.channel?.index,
                          peer: conversation.peer,
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}
