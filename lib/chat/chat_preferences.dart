import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../radio/radio_endpoint.dart';
import 'chat_entry.dart';

abstract interface class ChatPreferences {
  Future<List<ChatEntry>> load(MeshProtocol protocol, String deviceId);
  Future<void> save(
    MeshProtocol protocol,
    String deviceId,
    List<ChatEntry> entries,
  );
}

class MemoryChatPreferences implements ChatPreferences {
  final Map<String, List<ChatEntry>> _histories = {};

  @override
  Future<List<ChatEntry>> load(MeshProtocol protocol, String deviceId) async =>
      List.unmodifiable([
        for (final entry
            in _histories[SharedChatPreferences.storageKey(
                  protocol,
                  deviceId,
                )] ??
                const <ChatEntry>[])
          _restoredEntry(entry),
      ]);

  @override
  Future<void> save(
    MeshProtocol protocol,
    String deviceId,
    List<ChatEntry> entries,
  ) async {
    _histories[SharedChatPreferences.storageKey(protocol, deviceId)] =
        _latestEntries(entries);
  }
}

/// Device-scoped chat history in iOS UserDefaults. A write for one radio cannot
/// replace another radio's history, even when the two radios use one protocol.
class SharedChatPreferences implements ChatPreferences {
  SharedChatPreferences({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const maxEntries = 1000;
  static const _keyPrefix = 'meshEver.chats.v1';
  final SharedPreferencesAsync _preferences;

  static String storageKey(MeshProtocol protocol, String deviceId) {
    final identity = deviceId.trim().toLowerCase();
    if (identity.isEmpty) {
      throw ArgumentError.value(deviceId, 'deviceId', 'Must not be empty');
    }
    final encodedId = base64Url.encode(utf8.encode(identity));
    return '$_keyPrefix.${protocol.name}.$encodedId';
  }

  @override
  Future<List<ChatEntry>> load(MeshProtocol protocol, String deviceId) async {
    final key = storageKey(protocol, deviceId);
    final String? encoded;
    try {
      encoded = await _preferences.getString(key);
    } on TypeError {
      return const [];
    }
    if (encoded == null) return const [];

    final Object? document;
    try {
      document = jsonDecode(encoded);
    } on FormatException {
      return const [];
    }
    if (document is! Map<String, dynamic> ||
        document['version'] is! int ||
        document['version'] != 1 ||
        document['entries'] is! List) {
      return const [];
    }

    final entries = <ChatEntry>[];
    final rows = document['entries'] as List;
    for (var i = rows.length - 1; i >= 0 && entries.length < maxEntries; i--) {
      final entry = _decodeEntry(rows[i]);
      if (entry != null) entries.add(_restoredEntry(entry));
    }
    return List.unmodifiable(entries.reversed);
  }

  @override
  Future<void> save(
    MeshProtocol protocol,
    String deviceId,
    List<ChatEntry> entries,
  ) async {
    final key = storageKey(protocol, deviceId);
    final encoded = jsonEncode({
      'version': 1,
      'entries': [
        for (final entry in _latestEntries(entries))
          {
            'id': entry.id,
            'sender': entry.sender,
            if (entry.senderId != null) 'senderId': entry.senderId,
            'text': entry.text,
            'at': entry.at.toUtc().toIso8601String(),
            if (entry.seenAt != null)
              'seenAt': entry.seenAt!.toUtc().toIso8601String(),
            'outgoing': entry.outgoing,
            'isDirect': entry.isDirect,
            'channel': entry.channel,
            'peerId': entry.peerId,
            'status': entry.status,
            'failed': entry.failed,
            'pending': entry.pending,
            'delivery': entry.delivery.name,
            'heardRepeats': entry.heardRepeats,
            'deliveryTimedOut': entry.deliveryTimedOut,
            'unread': entry.unread,
            'radioMessageId': entry.radioMessageId,
            'sendAttempts': entry.sendAttempts,
            'previousRadioMessageIds': entry.previousRadioMessageIds,
            if (entry.reply case final reply?)
              'reply': {
                'entryId': reply.entryId,
                'sender': reply.sender,
                'text': reply.text,
                'radioMessageId': reply.radioMessageId,
                'outgoing': reply.outgoing,
              },
          },
      ],
    });
    await _preferences.setString(key, encoded);
  }
}

List<ChatEntry> _latestEntries(List<ChatEntry> entries) => List.unmodifiable(
  entries.skip(
    (entries.length - SharedChatPreferences.maxEntries).clamp(
      0,
      entries.length,
    ),
  ),
);

ChatEntry _restoredEntry(ChatEntry entry) => entry.outgoing && entry.pending
    ? entry.withStatus(
        'Übergabe vor App-Neustart nicht bestätigt',
        failed: true,
      )
    : entry;

ChatEntry? _decodeEntry(Object? value) {
  if (value is! Map<String, dynamic>) return null;
  final id = value['id'];
  final sender = value['sender'];
  final text = value['text'];
  final at = value['at'];
  final outgoing = value['outgoing'];
  final isDirect = value['isDirect'];
  final channel = value['channel'];
  final peerId = value['peerId'];
  final status = value['status'];
  final failed = value['failed'];
  final pending = value['pending'];
  if (id is! String ||
      id.isEmpty ||
      sender is! String ||
      text is! String ||
      at is! String ||
      outgoing is! bool ||
      isDirect is! bool ||
      channel is! int ||
      channel < 0 ||
      (peerId != null && peerId is! String) ||
      status is! String ||
      failed is! bool ||
      pending is! bool) {
    return null;
  }
  final timestamp = DateTime.tryParse(at);
  if (timestamp == null) return null;
  return ChatEntry(
    id: id,
    sender: sender,
    senderId: value['senderId'] is String ? value['senderId'] as String : null,
    text: text,
    at: timestamp.toUtc(),
    seenAt: value['seenAt'] is String
        ? DateTime.tryParse(value['seenAt'] as String)?.toUtc()
        : null,
    outgoing: outgoing,
    isDirect: isDirect,
    channel: channel,
    peerId: peerId as String?,
    status: status,
    failed: failed,
    pending: pending,
    unread: value['unread'] == true,
    deliveryTimedOut:
        outgoing &&
        isDirect &&
        value['deliveryTimedOut'] == true &&
        value['delivery'] != ChatDelivery.confirmed.name,
    heardRepeats:
        outgoing &&
            !isDirect &&
            value['heardRepeats'] is int &&
            (value['heardRepeats'] as int) > 0
        ? (value['heardRepeats'] as int).clamp(0, 1000)
        : 0,
    radioMessageId: _packetId(value['radioMessageId']),
    previousRadioMessageIds: _packetIds(value['previousRadioMessageIds']),
    sendAttempts:
        value['sendAttempts'] is int && (value['sendAttempts'] as int) > 0
        ? value['sendAttempts'] as int
        : 1,
    reply: _decodeReply(value['reply']),
    // Older handoff descriptions are never promoted into radio confirmation.
    delivery: outgoing && value['delivery'] == ChatDelivery.confirmed.name
        ? ChatDelivery.confirmed
        : ChatDelivery.unconfirmed,
  );
}

int? _packetId(Object? value) =>
    value is int && value > 0 && value <= 0xffffffff ? value : null;

List<int> _packetIds(Object? value) {
  if (value is! List) return const [];
  final ids = value.map(_packetId).whereType<int>().toSet().toList();
  return List.unmodifiable(ids.skip((ids.length - 16).clamp(0, ids.length)));
}

ChatReply? _decodeReply(Object? value) {
  if (value is! Map<String, dynamic> ||
      value['entryId'] is! String ||
      value['sender'] is! String ||
      value['text'] is! String) {
    return null;
  }
  return ChatReply(
    entryId: value['entryId'] as String,
    sender: value['sender'] as String,
    text: value['text'] as String,
    radioMessageId: _packetId(value['radioMessageId']),
    outgoing: value['outgoing'] == true,
  );
}
