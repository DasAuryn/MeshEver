import 'dart:convert';

import '../radio/radio_endpoint.dart';

/// The tag describes the original protocol, not the transmitting radio.
class ParsedBridgeText {
  const ParsedBridgeText({
    required this.sourceProtocol,
    required this.body,
    required this.legacy,
    this.sender,
  });

  final MeshProtocol sourceProtocol;
  final String body;
  final bool legacy;
  final String? sender;
}

/// Only the display name is sanitized and bounded; the body is never altered.
String formatBridgeText(
  MeshProtocol sourceProtocol,
  String body, {
  String? sender,
}) {
  final name = _senderLabel(sender);
  final suffix = name.isEmpty ? '' : ':$name';
  return '[${sourceProtocol.shortName}$suffix] $body';
}

String _senderLabel(String? sender) {
  final clean = (sender ?? '')
      .replaceAll('[', '(')
      .replaceAll(']', ')')
      .replaceAll(_nameWhitespace, ' ')
      .trim();
  final label = StringBuffer();
  var bytes = 0;
  for (final rune in clean.runes) {
    final character = String.fromCharCode(rune);
    final size = utf8.encode(character).length;
    if (bytes + size > 32) break;
    label.write(character);
    bytes += size;
  }
  return label.toString().trimRight();
}

final _nameWhitespace = RegExp(
  r'[\x00-\x20\x7f-\x9f\s\u200e\u200f\u2028-\u202e\u2066-\u2069]+',
);

// A MeshCore radio may add its name before the payload. Only a leading marker
// (optionally after that one name) identifies a copy for content deduplication.
final _tag = RegExp(
  r'^(?:[^\r\n\[\]]{1,96}: )?\[(?:(MeshEver)\s+)?(MC|MT)(?::([^\[\]\r\n]*))?\](?: )?',
  caseSensitive: false,
);

ParsedBridgeText? parseBridgeText(String text) {
  final match = _tag.firstMatch(text);
  if (match == null) return null;
  return ParsedBridgeText(
    sourceProtocol: match.group(2)!.toUpperCase() == 'MC'
        ? MeshProtocol.meshcore
        : MeshProtocol.meshtastic,
    body: text.substring(match.end),
    legacy: match.group(1) != null,
    sender: match.group(3)?.isNotEmpty == true ? match.group(3) : null,
  );
}

// Retain the broad legacy loop guard for older apps, including wrapped text.
final _legacyMarker = RegExp(r'\[MeshEver(?:\s|:|\])', caseSensitive: false);

bool containsBridgeMarker(String text) =>
    parseBridgeText(text) != null || _legacyMarker.hasMatch(text);

/// Collision-free, process-independent identity. Whitespace and punctuation
/// belong to the user's message and are deliberately not normalized.
String bridgeBodyFingerprint(MeshProtocol sourceProtocol, String body) =>
    jsonEncode([sourceProtocol.name, body]);
