import 'dart:convert';
import 'dart:typed_data';

import 'channel_privacy.dart';
import 'radio_endpoint.dart';

/// Companion wire format, independently implemented from the public protocol.
/// Firmware is authoritative where the draft docs differ (channel send = OK):
/// https://github.com/meshcore-dev/MeshCore/blob/e94125987ed87497e706a0b54d1e80c709343980/examples/companion_radio/MyMesh.cpp
abstract final class MeshCoreProtocol {
  static const serviceUuid = '6e400001-b5a3-f393-e0a9-e50e24dcca9e';
  static const rxUuid = '6e400002-b5a3-f393-e0a9-e50e24dcca9e';
  static const txUuid = '6e400003-b5a3-f393-e0a9-e50e24dcca9e';

  static const ok = 0x00;
  static const error = 0x01;
  static const contactsStart = 0x02;
  static const contact = 0x03;
  static const contactsEnd = 0x04;
  static const selfInfo = 0x05;
  static const messageSent = 0x06;
  static const contactMessage = 0x07;
  static const channelMessage = 0x08;
  static const noMoreMessages = 0x0a;
  static const deviceInfo = 0x0d;
  static const contactMessageV3 = 0x10;
  static const channelMessageV3 = 0x11;
  static const channelInfo = 0x12;
  static const customVars = 0x15;
  static const channelData = 0x1b;
  static const advert = 0x80;
  static const sendConfirmed = 0x82;
  static const messageWaiting = 0x83;
  static const newAdvert = 0x8a;
  static const contactDeleted = 0x8f;
  static const contactsFull = 0x90;

  static const syncResponseTypes = {
    contactMessage,
    channelMessage,
    contactMessageV3,
    channelMessageV3,
    channelData,
    noMoreMessages,
  };

  static List<int> appStart() => [
    1,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    ...utf8.encode('MeshEver'),
  ];
  static List<int> queryDevice() => [0x16, 3];
  static List<int> getContacts() => [4];
  static List<int> getContact(String publicKey) => [
    0x1e,
    ..._publicKey(publicKey),
  ];
  static List<int> resetPath(String publicKey) => [
    0x0d,
    ..._publicKey(publicKey),
  ];
  static List<int> getCustomVariables() => [0x28];

  static List<int> _publicKey(String publicKey) {
    if (!RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(publicKey)) {
      throw const FormatException(
        'MeshCore benötigt einen vollständigen öffentlichen Schlüssel.',
      );
    }
    return List.generate(
      32,
      (index) =>
          int.parse(publicKey.substring(index * 2, index * 2 + 2), radix: 16),
    );
  }

  /// Firmware uses a four-byte ACK hash and a four-byte elapsed time (9 bytes).
  /// RESP_SENT carries the expected hash at offset 2; it is only local handoff.
  static int? expectedAck(List<int> frame) =>
      frame.length >= 10 && frame[0] == messageSent ? _uint32(frame, 2) : null;

  static int? confirmedAck(List<int> frame) =>
      frame.length >= 9 && frame[0] == sendConfirmed ? _uint32(frame, 1) : null;

  static Duration? suggestedAckTimeout(List<int> frame) =>
      frame.length >= 10 && frame[0] == messageSent
      ? Duration(milliseconds: _uint32(frame, 6))
      : null;

  static List<int> setGpsEnabled(bool enabled) => [
    0x29,
    ...utf8.encode('gps:${enabled ? 1 : 0}'),
  ];

  static List<int> setAdvertPosition({
    required double latitude,
    required double longitude,
  }) {
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        latitude.abs() > 90 ||
        longitude.abs() > 180) {
      throw const FormatException('Ungültige MeshCore-Positionskoordinaten.');
    }
    final bytes = ByteData(8)
      ..setInt32(0, (latitude * 1000000).round(), Endian.little)
      ..setInt32(4, (longitude * 1000000).round(), Endian.little);
    return [0x0e, ...bytes.buffer.asUint8List()];
  }

  /// SET_OTHER_PARAMS includes other configuration which must be retained.
  static List<int> setAdvertLocationPolicy({
    required MeshCoreSelfInfo current,
    required bool sharePosition,
  }) => [
    0x26,
    current.manualAddContacts,
    current.telemetryModes,
    sharePosition ? 1 : 0,
    current.multiAcks,
  ];

  /// Only a reported 0/1 proves this firmware exposes a usable GPS toggle.
  static bool? parseGpsEnabled(List<int> frame) {
    _require(frame, customVars, 1);
    bool? result;
    var found = false;
    for (final entry in _string(frame.sublist(1)).split(',')) {
      final separator = entry.indexOf(':');
      if (separator < 0 || entry.substring(0, separator) != 'gps') continue;
      if (found) return null;
      found = true;
      result = switch (entry.substring(separator + 1)) {
        '0' => false,
        '1' => true,
        _ => null,
      };
    }
    return result;
  }

  static List<int> getChannel(int index) {
    _checkByte(index, 'channel');
    return [0x1f, index];
  }

  static List<int> setName(String name) => [
    0x08,
    ..._encodeName(name, allowEmpty: false),
  ];

  static List<int> setRadioParameters({
    required double frequency,
    required double bandwidth,
    required int spreadingFactor,
    required int codingRate,
    bool? repeatEnabled,
  }) {
    if (!frequency.isFinite ||
        frequency < 150 ||
        frequency > 2500 ||
        !bandwidth.isFinite ||
        bandwidth < 7 ||
        bandwidth > 500 ||
        spreadingFactor < 5 ||
        spreadingFactor > 12 ||
        codingRate < 5 ||
        codingRate > 8) {
      throw const FormatException('Ungültige MeshCore-LoRa-Einstellungen.');
    }
    return [
      0x0b,
      ..._littleUint32((frequency * 1000).round()),
      ..._littleUint32((bandwidth * 1000).round()),
      spreadingFactor,
      codingRate,
      // Omitting this field on v9+ would silently disable client repeat.
      if (repeatEnabled != null) repeatEnabled ? 1 : 0,
    ];
  }

  static List<int> setTxPower(int power, {required int maximum}) {
    if (power < -9 || power > maximum || power > 127) {
      throw FormatException(
        'Sendeleistung muss zwischen -9 und $maximum dBm liegen.',
      );
    }
    return [0x0c, power & 0xff];
  }

  static List<int> setPathHashSize(int bytes) {
    if (bytes < 1 || bytes > 3) {
      throw const FormatException('Ungültige MeshCore-Pfadkennung.');
    }
    return [0x3d, 0, bytes - 1];
  }

  static List<int> setChannel({
    required int index,
    required String name,
    required List<int> key,
  }) {
    _checkByte(index, 'channel');
    final encoded = _encodeName(name, allowEmpty: true);
    if (key.length != 16 || key.any((byte) => byte < 0 || byte > 255)) {
      throw const FormatException(
        'MeshCore-Kanalschlüssel müssen 16 Bytes lang sein.',
      );
    }
    return [
      0x20,
      index,
      ...encoded,
      ...List.filled(32 - encoded.length, 0),
      ...key,
    ];
  }

  static List<int> syncNextMessage() => [0x0a];

  /// Firmware adds the node's UTF-8 name and ": " and truncates at 160 bytes.
  /// Reject longer text in the caller instead of allowing silent truncation.
  static int channelTextLimit(String nodeName) =>
      160 - utf8.encode(nodeName).length - 2;

  static List<int> sendChannelText({
    required int channel,
    required String text,
    required DateTime timestamp,
    required String nodeName,
  }) {
    _checkByte(channel, 'channel');
    final encoded = _encodeText(text, channelTextLimit(nodeName));
    return [3, 0, channel, ..._timestamp(timestamp), ...encoded];
  }

  static List<int> sendDirectText({
    required String publicKey,
    required String text,
    required DateTime timestamp,
  }) {
    if (!RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(publicKey)) {
      throw const FormatException(
        'MeshCore benötigt einen vollständigen öffentlichen Schlüssel.',
      );
    }
    final prefix = List.generate(
      6,
      (index) =>
          int.parse(publicKey.substring(index * 2, index * 2 + 2), radix: 16),
    );
    return [
      2,
      0,
      0,
      ..._timestamp(timestamp),
      ...prefix,
      ..._encodeText(text, 160),
    ];
  }

  static MeshCoreSelfInfo parseSelfInfo(List<int> frame) {
    _require(frame, selfInfo, 58);
    final name = _string(frame.sublist(58), allowMalformed: true);
    return MeshCoreSelfInfo(
      publicKey: _hex(frame.sublist(4, 36)),
      name: name,
      frequency: _uint32(frame, 48) / 1000,
      bandwidth: _uint32(frame, 52) / 1000,
      spreadingFactor: frame[56],
      codingRate: frame[57],
      txPower: frame[2].toSigned(8),
      maxTxPower: frame[3].toSigned(8),
      latitude: _int32(frame, 36) / 1000000,
      longitude: _int32(frame, 40) / 1000000,
      multiAcks: frame[44],
      advertLocationPolicy: frame[45],
      telemetryModes: frame[46],
      manualAddContacts: frame[47],
    );
  }

  static MeshCoreDeviceInfo parseDeviceInfo(List<int> frame) {
    _require(frame, deviceInfo, 2);
    if (frame[1] < 3) {
      return MeshCoreDeviceInfo(protocolVersion: frame[1], maxChannels: 8);
    }
    _require(frame, deviceInfo, 80);
    return MeshCoreDeviceInfo(
      protocolVersion: frame[1],
      maxChannels: frame[3],
      blePin: _uint32(frame, 4),
      firmwareVersion: _string(frame.sublist(60, 80)),
      repeatEnabled: frame[1] >= 9 && frame.length >= 81
          ? frame[80] != 0
          : null,
      pathHashSize: frame[1] >= 10 && frame.length >= 82 && frame[81] < 3
          ? frame[81] + 1
          : null,
    );
  }

  static MeshCoreChannel parseChannel(List<int> frame) {
    _require(frame, channelInfo, 50);
    final name = _string(frame.sublist(2, 34));
    final key = frame.sublist(34, 50);
    return MeshCoreChannel(
      index: frame[1],
      name: name,
      hasKey: key.any((byte) => byte != 0),
      privacy: ChannelPrivacy.meshcore(name: name, key: key),
    );
  }

  static List<int> parseChannelKey(List<int> frame) {
    _require(frame, channelInfo, 50);
    return List.unmodifiable(frame.sublist(34, 50));
  }

  static MeshCoreContact parseContact(List<int> frame) {
    if (frame.isEmpty || (frame[0] != contact && frame[0] != newAdvert)) {
      throw const FormatException('Ungültige MeshCore-Kontaktantwort.');
    }
    _require(frame, frame[0], 148);
    final latitude = _int32(frame, 136) / 1000000;
    final longitude = _int32(frame, 140) / 1000000;
    final hasPosition =
        (latitude != 0 || longitude != 0) &&
        latitude.abs() <= 90 &&
        longitude.abs() <= 180;
    return MeshCoreContact(
      publicKey: _hex(frame.sublist(1, 33)),
      type: frame[33],
      outPathLength: frame[35],
      name: _string(frame.sublist(100, 132), allowMalformed: true),
      lastSeen: _date(_uint32(frame, 132)),
      latitude: hasPosition ? latitude : null,
      longitude: hasPosition ? longitude : null,
    );
  }

  /// CLI data and opaque data datagrams are deliberately not presented as chat.
  static MeshCoreIncoming? parseMessage(List<int> frame) {
    if (frame.isEmpty) throw const FormatException('Leere MeshCore-Antwort.');
    final isChannel =
        frame[0] == channelMessage || frame[0] == channelMessageV3;
    final isContact =
        frame[0] == contactMessage || frame[0] == contactMessageV3;
    if (!isChannel && !isContact) return null;
    final v3 = frame[0] == channelMessageV3 || frame[0] == contactMessageV3;
    final offset = v3 ? 4 : 1;
    final typeOffset = offset + (isChannel ? 2 : 7);
    _require(frame, frame[0], typeOffset + 5);
    final type = frame[typeOffset];
    if (type != 0 && !(isContact && type == 2)) return null;
    final textOffset = typeOffset + 5 + (type == 2 ? 4 : 0);
    _require(frame, frame[0], textOffset);
    return MeshCoreIncoming(
      channel: isChannel ? frame[offset] : null,
      senderPrefix: isContact ? _hex(frame.sublist(offset, offset + 6)) : null,
      timestamp: _date(_uint32(frame, typeOffset + 1)),
      text: _string(frame.sublist(textOffset), allowMalformed: true),
      snr: v3 ? frame[1].toSigned(8) / 4 : null,
    );
  }

  static void _require(List<int> frame, int type, int length) {
    if (frame.length < length || frame[0] != type) {
      throw const FormatException(
        'Unvollständige oder unerwartete MeshCore-Antwort.',
      );
    }
  }

  static List<int> _encodeText(String text, int limit) {
    final encoded = utf8.encode(text);
    if (text.trim().isEmpty || text.contains('\u0000')) {
      throw const FormatException(
        'Nachricht darf nicht leer sein oder Nullzeichen enthalten.',
      );
    }
    if (encoded.length > limit) {
      throw FormatException(
        'MeshCore erlaubt hier maximal $limit UTF-8-Bytes.',
      );
    }
    return encoded;
  }

  static List<int> _encodeName(String name, {required bool allowEmpty}) {
    final bytes = utf8.encode(name);
    if ((!allowEmpty && name.trim().isEmpty) ||
        name.contains('\u0000') ||
        bytes.length > 31) {
      throw const FormatException(
        'MeshCore-Namen dürfen höchstens 31 UTF-8-Bytes und keine Nullzeichen enthalten.',
      );
    }
    return bytes;
  }

  static List<int> _littleUint32(int value) =>
      (ByteData(4)..setUint32(0, value, Endian.little)).buffer.asUint8List();

  static void _checkByte(int value, String field) {
    if (value < 0 || value > 255) throw RangeError.range(value, 0, 255, field);
  }

  static List<int> _timestamp(DateTime timestamp) {
    final seconds = timestamp.millisecondsSinceEpoch ~/ 1000;
    if (seconds < 0 || seconds > 0xffffffff) {
      throw const FormatException(
        'Zeitstempel liegt außerhalb des Protokollbereichs.',
      );
    }
    return (ByteData(
      4,
    )..setUint32(0, seconds, Endian.little)).buffer.asUint8List();
  }

  static int _uint32(List<int> bytes, int offset) => ByteData.sublistView(
    Uint8List.fromList(bytes),
  ).getUint32(offset, Endian.little);
  static int _int32(List<int> bytes, int offset) => ByteData.sublistView(
    Uint8List.fromList(bytes),
  ).getInt32(offset, Endian.little);
  static DateTime _date(int seconds) =>
      DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);
  static String _hex(List<int> bytes) =>
      bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  static String _string(List<int> bytes, {bool allowMalformed = false}) {
    final end = bytes.indexOf(0);
    return utf8.decode(
      end < 0 ? bytes : bytes.sublist(0, end),
      allowMalformed: allowMalformed,
    );
  }
}

class MeshCoreSelfInfo {
  const MeshCoreSelfInfo({
    required this.publicKey,
    required this.name,
    required this.frequency,
    required this.bandwidth,
    required this.spreadingFactor,
    required this.codingRate,
    required this.txPower,
    required this.maxTxPower,
    required this.latitude,
    required this.longitude,
    required this.multiAcks,
    required this.advertLocationPolicy,
    required this.telemetryModes,
    required this.manualAddContacts,
  });
  final String publicKey;
  final String name;
  final double frequency;
  final double bandwidth;
  final int spreadingFactor;
  final int codingRate;
  final int txPower;
  final int maxTxPower;
  final double latitude;
  final double longitude;
  final int multiAcks;
  final int advertLocationPolicy;
  final int telemetryModes;
  final int manualAddContacts;
}

class MeshCoreDeviceInfo {
  const MeshCoreDeviceInfo({
    required this.protocolVersion,
    required this.maxChannels,
    this.firmwareVersion,
    this.repeatEnabled,
    this.pathHashSize,
    this.blePin,
  });
  final int protocolVersion;
  final int maxChannels;
  final String? firmwareVersion;
  final bool? repeatEnabled;
  final int? pathHashSize;
  final int? blePin;
}

class MeshCoreChannel {
  const MeshCoreChannel({
    required this.index,
    required this.name,
    required this.hasKey,
    this.privacy = RadioChannelPrivacy.unknown,
  });
  final int index;
  final String name;
  final bool hasKey;
  final RadioChannelPrivacy privacy;
  bool get isConfigured => name.isNotEmpty || hasKey;
}

class MeshCoreContact {
  const MeshCoreContact({
    required this.publicKey,
    required this.type,
    required this.name,
    required this.lastSeen,
    this.outPathLength = 0xff,
    this.latitude,
    this.longitude,
  });
  final String publicKey;
  final int type;
  final int outPathLength;
  final String name;
  final DateTime lastSeen;
  final double? latitude;
  final double? longitude;
}

class MeshCoreIncoming {
  const MeshCoreIncoming({
    this.channel,
    this.senderPrefix,
    required this.timestamp,
    required this.text,
    this.snr,
  });
  final int? channel;
  final String? senderPrefix;
  final DateTime timestamp;
  final String text;
  final double? snr;
}
