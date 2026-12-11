import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'ble_connection_diagnostics.dart';
import 'radio_settings.dart';

enum MeshProtocol {
  meshtastic('Meshtastic', 'MT'),
  meshcore('MeshCore', 'MC');

  const MeshProtocol(this.label, this.shortName);
  final String label;
  final String shortName;
}

enum RadioStatus { disconnected, connecting, configuring, ready, error }

enum RadioChannelNameKind { custom, primary, fallback, saved }

/// A local assessment of the configured key, not proof of global secrecy.
/// Missing or malformed key metadata stays unknown and cannot enable a bridge.
enum RadioChannelPrivacy { unknown, public, private }

class RadioChannel {
  const RadioChannel({
    required this.index,
    required this.name,
    this.nameKind = RadioChannelNameKind.custom,
    this.privacy = RadioChannelPrivacy.unknown,
  });
  final int index;
  final String name;
  final RadioChannelNameKind nameKind;
  final RadioChannelPrivacy privacy;
  String get label => '$index · $name';
}

class RadioNode {
  const RadioNode({
    required this.id,
    required this.name,
    this.shortName,
    this.lastSeen,
    this.latitude,
    this.longitude,
    this.isSelf = false,
  });

  final String id;
  final String name;
  final String? shortName;
  final DateTime? lastSeen;
  final double? latitude;
  final double? longitude;
  final bool isSelf;
}

/// A decoded message within one BLE session. Radio IDs require source scoping.
class RadioMessage {
  const RadioMessage({
    required this.id,
    required this.sender,
    required this.channel,
    required this.text,
    required this.receivedAt,
    this.senderId,
    this.recipientId,
    this.isDirect = false,
    this.isSelf = false,
    this.isDeviceOriginated = false,
    this.viaMqtt = false,
    this.radioMessageId,
    this.replyId,
  });

  final String id;
  final String sender;
  final String? senderId;
  final String? recipientId;
  final int channel;
  final String text;
  final DateTime receivedAt;
  final bool isDirect;
  final bool isSelf;

  /// A self message composed on the radio, rather than an echo of an app send.
  final bool isDeviceOriginated;
  final bool viaMqtt;
  final int? radioMessageId;
  final int? replyId;
}

/// Local handoff only; this never promises remote delivery or a read receipt.
class SendReceipt {
  const SendReceipt(this.description, {this.messageId, this.radioMessageId});
  final String description;
  final String? messageId;
  final int? radioMessageId;
}

/// A radio-protocol acknowledgement of a previously submitted message.
/// [messageId] matches its [SendReceipt.messageId]; BLE acceptance alone is not
/// an acknowledgement. Adapters emit only acknowledgements for their current
/// connection's own sends, never generic routing or telemetry responses.
class RadioDeliveryAck {
  const RadioDeliveryAck({required this.messageId});
  final String messageId;
}

class RadioReceptionEvidence {
  const RadioReceptionEvidence({
    required this.messageId,
    required this.repeatCount,
  });

  final String messageId;
  final int repeatCount;
}

class RadioDeliveryTimeout {
  const RadioDeliveryTimeout({required this.messageId});

  final String messageId;
}

/// Each instance owns exactly one device and its protocol session.
abstract class RadioEndpoint extends ChangeNotifier {
  MeshProtocol get protocol;
  RadioStatus get status;
  String? get deviceId;
  String get displayName;
  String? get radioSummary;
  String? get lastError;
  BleConnectionDiagnostics? get connectionDiagnostics => null;
  List<RadioChannel> get channels;
  List<RadioNode> get nodes;
  Stream<RadioMessage> get messages;
  Stream<RadioDeliveryAck> get deliveryAcks => const Stream.empty();
  Stream<RadioReceptionEvidence> get receptionEvidence => const Stream.empty();
  Stream<RadioDeliveryTimeout> get deliveryTimeouts => const Stream.empty();
  int get maxTextBytes;

  int maxTextBytesFor({required int channel, String? destination}) =>
      maxTextBytes;

  bool get isReady => status == RadioStatus.ready;

  bool get supportsSettings => false;

  Object? get settingsSessionToken => null;

  bool get supportsContactPathReset => false;

  Future<void> resetContactPath(String publicKey) =>
      Future.error(UnsupportedError('Kontaktpfade werden nicht unterstützt.'));

  Future<RadioSettings> readSettings() =>
      Future.error(UnsupportedError('Geräteeinstellungen nicht unterstützt.'));

  Future<RadioSettingsDocument> readSettingsGroup(String groupId) =>
      Future.error(
        UnsupportedError('Diese Einstellungsgruppe ist nicht verfügbar.'),
      );

  Future<SettingsWriteResult> saveSettings(RadioSettingsChange change) =>
      Future.error(UnsupportedError('Geräteeinstellungen nicht unterstützt.'));

  Future<void> connect(String deviceId, {required String name});

  /// Automatic reconnect may keep a native connection request pending while a
  /// known device is out of range. Explicit disconnect must cancel that request.
  Future<void> reconnect(String deviceId, {required String name}) =>
      connect(deviceId, name: name);

  /// Suppress timer-based maintenance in the background, retaining BLE events.
  void setAppBackground(bool value) {}

  Future<void> disconnect();
  Future<SendReceipt> sendText({
    required int channel,
    required String text,
    String? destination,
  });

  /// Meshtastic supports a native packet reference. Other radios receive a
  /// short, interoperable plain-text quote followed by the unchanged answer.
  bool get supportsNativeReplies => false;

  int replyTextBytes({
    required String text,
    required String quotedSender,
    required String quotedText,
    int? replyId,
  }) => supportsNativeReplies && replyId != null
      ? utf8.encode(text).length +
            5 // fixed32 field tag and value
      : utf8.encode(quotedReplyText(quotedSender, quotedText, text)).length;

  Future<SendReceipt> sendReply({
    required int channel,
    required String text,
    required String quotedSender,
    required String quotedText,
    String? destination,
    int? replyId,
  }) => sendText(
    channel: channel,
    destination: destination,
    text: quotedReplyText(quotedSender, quotedText, text),
  );

  /// A bridge may lose its execution allowance while a radio write is queued.
  /// Concrete queued adapters recheck [isCurrent] at their actual write point.
  Future<SendReceipt> sendBridgedText({
    required int channel,
    required String text,
    required bool Function() isCurrent,
  }) async {
    if (!isCurrent()) throw StateError('Bridge-Weiterleitung abgebrochen.');
    return sendText(channel: channel, text: text);
  }
}

String quotedReplyText(String sender, String original, String answer) {
  String excerpt(String input, int limit) {
    // Reserved legacy bridge tags inside the quote are references, not a
    // forwarded envelope. Keep their words readable without making the new
    // answer look like an old relay to legacy loop guards.
    final text = input
        .replaceAllMapped(
          RegExp(r'\[MeshEver(?=[\s:\]])([^\]\r\n]*)\]', caseSensitive: false),
          (match) => '(MeshEver${match.group(1)})',
        )
        .replaceAll(
          RegExp(r'\[MeshEver(?=[\s:\]])', caseSensitive: false),
          '(MeshEver',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (utf8.encode(text).length <= limit) return text;
    final output = StringBuffer();
    var bytes = 0;
    for (final rune in text.runes) {
      final value = String.fromCharCode(rune);
      final length = utf8.encode(value).length;
      if (bytes + length > limit - 3) break;
      output.write(value);
      bytes += length;
    }
    return '$output…';
  }

  final label = sender.replaceAll('[', '(').replaceAll(']', ')');
  return '> ${excerpt(label, 24)}\n> ${excerpt(original, 48)}\n\n$answer';
}
