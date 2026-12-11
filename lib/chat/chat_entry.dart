enum ChatDelivery { unconfirmed, confirmed }

/// A snapshot keeps replies readable after the original leaves local history.
class ChatReply {
  const ChatReply({
    required this.entryId,
    required this.sender,
    required this.text,
    this.radioMessageId,
    this.outgoing = false,
  });

  factory ChatReply.to(ChatEntry entry, {int? radioMessageId}) => ChatReply(
    entryId: entry.id,
    sender: entry.sender,
    text: entry.text,
    radioMessageId: radioMessageId ?? entry.radioMessageId,
    outgoing: entry.outgoing,
  );

  final String entryId;
  final String sender;
  final String text;
  final int? radioMessageId;
  final bool outgoing;
}

class ChatEntry {
  const ChatEntry({
    required this.id,
    required this.sender,
    required this.text,
    required this.at,
    required this.outgoing,
    required this.isDirect,
    required this.channel,
    required this.status,
    this.peerId,
    this.senderId,
    this.failed = false,
    this.pending = false,
    this.seenAt,
    this.delivery = ChatDelivery.unconfirmed,
    this.heardRepeats = 0,
    this.deliveryTimedOut = false,
    this.reply,
    this.radioMessageId,
    this.sendAttempts = 1,
    this.previousRadioMessageIds = const [],
    bool unread = false,
  }) : unread = !outgoing && unread;

  final String id;
  final String sender;
  final String? senderId;
  final String text;
  final DateTime at;

  /// Local reception or confirmed bridge handoff time. [at] may use a radio clock.
  final DateTime? seenAt;
  final bool outgoing;
  final bool isDirect;
  final int channel;
  final String? peerId;
  final String status;
  final bool failed;
  final bool pending;
  final ChatDelivery delivery;
  final int heardRepeats;
  final bool deliveryTimedOut;
  final bool unread;
  final ChatReply? reply;
  final int? radioMessageId;
  final int sendAttempts;
  final List<int> previousRadioMessageIds;

  bool referencesRadioMessage(int id) =>
      radioMessageId == id || previousRadioMessageIds.contains(id);

  List<int> _previousIds({int? nextId, bool clear = false}) {
    final old = radioMessageId;
    if (old == null || (!clear && (nextId == null || nextId == old))) {
      return previousRadioMessageIds;
    }
    final ids = previousRadioMessageIds.where((id) => id != old).toList()
      ..add(old);
    return List.unmodifiable(ids.skip((ids.length - 16).clamp(0, ids.length)));
  }

  ChatEntry withStatus(
    String status, {
    bool failed = false,
    bool pending = false,
    DateTime? seenAt,
    ChatDelivery? delivery,
    int? heardRepeats,
    bool? deliveryTimedOut,
    int? radioMessageId,
    int? sendAttempts,
    bool clearRadioMessageId = false,
    ChatReply? reply,
  }) => ChatEntry(
    id: id,
    sender: sender,
    senderId: senderId,
    text: text,
    at: at,
    outgoing: outgoing,
    isDirect: isDirect,
    channel: channel,
    peerId: peerId,
    status: status,
    failed: failed,
    pending: pending,
    seenAt: seenAt ?? this.seenAt,
    delivery: delivery ?? this.delivery,
    heardRepeats: heardRepeats ?? this.heardRepeats,
    deliveryTimedOut: deliveryTimedOut ?? this.deliveryTimedOut,
    unread: unread,
    reply: reply ?? this.reply,
    radioMessageId: clearRadioMessageId
        ? null
        : radioMessageId ?? this.radioMessageId,
    sendAttempts: sendAttempts ?? this.sendAttempts,
    previousRadioMessageIds: _previousIds(
      nextId: radioMessageId,
      clear: clearRadioMessageId,
    ),
  );

  ChatEntry withRead() => !unread
      ? this
      : ChatEntry(
          id: id,
          sender: sender,
          senderId: senderId,
          text: text,
          at: at,
          outgoing: outgoing,
          isDirect: isDirect,
          channel: channel,
          status: status,
          peerId: peerId,
          failed: failed,
          pending: pending,
          seenAt: seenAt,
          delivery: delivery,
          heardRepeats: heardRepeats,
          deliveryTimedOut: deliveryTimedOut,
          reply: reply,
          radioMessageId: radioMessageId,
          sendAttempts: sendAttempts,
          previousRadioMessageIds: previousRadioMessageIds,
        );
}
