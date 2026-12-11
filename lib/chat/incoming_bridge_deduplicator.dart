import 'dart:convert';

import '../bridge/bridge_text.dart';
import '../radio/radio_endpoint.dart';
import 'chat_entry.dart';

/// Collapses nearby copies relayed by different phones into the same radio.
///
/// Only explicitly tagged channel messages participate. With only an origin
/// tag and text on the wire, identical intentional messages inside [window]
/// cannot be distinguished from duplicate relays. The first copy wins; copies
/// do not extend its lifetime. Remote message timestamps are never used here.
class IncomingBridgeDeduplicator {
  IncomingBridgeDeduplicator({
    this.window = const Duration(seconds: 30),
    this.capacity = 1000,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now {
    if (window <= Duration.zero || capacity < 1) {
      throw ArgumentError(
        'The duplicate window and capacity must be positive.',
      );
    }
  }

  final Duration window;
  final int capacity;
  final DateTime Function() _now;
  final _seen = <String, ({String id, DateTime at})>{};

  DateTime get now => _now();
  int get trackedCount => _seen.length;

  String? _key(
    MeshProtocol protocol,
    String deviceId,
    ChatEntry entry, {
    bool includeHandoff = false,
  }) {
    if (entry.isDirect || entry.seenAt == null) {
      return null;
    }
    if (entry.outgoing &&
        (!includeHandoff ||
            !entry.id.startsWith('bridge:') ||
            entry.failed ||
            entry.pending)) {
      return null;
    }
    final parsed = parseBridgeText(entry.text);
    final device = deviceId.trim().toLowerCase();
    if (parsed == null || device.isEmpty) return null;
    return jsonEncode([
      protocol.name,
      device,
      entry.channel,
      bridgeBodyFingerprint(parsed.sourceProtocol, parsed.body),
    ]);
  }

  void _prune(DateTime at) {
    _seen.removeWhere((_, entry) {
      final age = at.difference(entry.at);
      // A local wall-clock adjustment must not suppress messages indefinitely.
      return age.isNegative || age >= window;
    });
  }

  void _remember(String key, ChatEntry entry) {
    _seen[key] = (id: entry.id, at: entry.seenAt!);
    while (_seen.length > capacity) {
      _seen.remove(_seen.keys.first);
    }
  }

  bool accept(MeshProtocol protocol, String deviceId, ChatEntry entry) {
    _prune(now);
    final key = _key(protocol, deviceId, entry);
    if (key == null) return true;
    if (_seen.containsKey(key)) return false;
    _remember(key, entry);
    return true;
  }

  /// A confirmed local handoff also represents the first visible copy. Pending
  /// or failed sends cannot hide a real message heard from another bridge.
  bool handedOff(MeshProtocol protocol, String deviceId, ChatEntry entry) {
    _prune(now);
    final key = _key(protocol, deviceId, entry, includeHandoff: true);
    if (key == null) return true;
    final first = _seen[key];
    if (first != null && first.id != entry.id) return false;
    _remember(key, entry);
    return true;
  }

  /// Older histories without local arrival times cannot safely seed the window.
  /// A saved first copy supersedes a later live copy received during disk I/O.
  void restore(
    MeshProtocol protocol,
    String deviceId,
    Iterable<ChatEntry> entries,
  ) {
    final at = now;
    _prune(at);
    for (final entry in entries) {
      final key = _key(protocol, deviceId, entry, includeHandoff: true);
      if (key == null) continue;
      final age = at.difference(entry.seenAt!);
      if (age.isNegative || age >= window) continue;
      final first = _seen[key];
      if (first == null || entry.seenAt!.isBefore(first.at)) {
        _remember(key, entry);
      }
    }
  }

  /// Compare recorded arrival times directly, even if disk I/O or suspension
  /// took longer than the live cache window. Saved entries win timestamp ties.
  Set<String> suppressedByHistory(
    MeshProtocol protocol,
    String deviceId,
    Iterable<ChatEntry> saved,
    Iterable<ChatEntry> live,
  ) {
    final previous = <String, List<ChatEntry>>{};
    for (final entry in saved) {
      final key = _key(protocol, deviceId, entry, includeHandoff: true);
      if (key != null) (previous[key] ??= []).add(entry);
    }
    final suppressed = <String>{};
    for (final entry in live) {
      final key = _key(protocol, deviceId, entry, includeHandoff: true);
      if (key == null) continue;
      for (final earlier in previous[key] ?? const <ChatEntry>[]) {
        final elapsed = entry.seenAt!.difference(earlier.seenAt!);
        if (entry.id != earlier.id && !elapsed.isNegative && elapsed < window) {
          suppressed.add(entry.id);
          break;
        }
      }
    }
    return suppressed;
  }

  bool isSuppressed(MeshProtocol protocol, String deviceId, ChatEntry entry) {
    final key = _key(protocol, deviceId, entry);
    if (key == null) return false;
    final first = _seen[key];
    return first != null &&
        first.id != entry.id &&
        entry.seenAt!.difference(first.at) >= Duration.zero &&
        entry.seenAt!.difference(first.at) < window;
  }
}
