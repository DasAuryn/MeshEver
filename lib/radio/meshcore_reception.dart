import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:pointycastle/api.dart';
import 'package:pointycastle/block/aes.dart';

abstract final class MeshCoreReception {
  static String expectedChannelHash({
    required List<int> command,
    required String nodeName,
    required List<int> key,
  }) => _hash(
    expectedChannelPayload(command: command, nodeName: nodeName, key: key),
  );

  static List<int> expectedChannelPayload({
    required List<int> command,
    required String nodeName,
    required List<int> key,
  }) {
    if (command.length < 8 ||
        command[0] != 3 ||
        command[1] != 0 ||
        key.length != 16 ||
        key.any((byte) => byte < 0 || byte > 255)) {
      throw const FormatException('Ungültige MeshCore-Kanalnachricht.');
    }
    final plain = [
      ...command.sublist(3, 7),
      0,
      ...utf8.encode('$nodeName: '),
      ...command.sublist(7),
    ];
    final padded = Uint8List((plain.length + 15) ~/ 16 * 16)
      ..setRange(0, plain.length, plain);
    final encrypted = Uint8List(padded.length);
    final aes = AESEngine()..init(true, KeyParameter(Uint8List.fromList(key)));
    for (var offset = 0; offset < padded.length; offset += 16) {
      aes.processBlock(padded, offset, encrypted, offset);
    }
    final mac = Hmac(sha256, [
      ...key,
      ...List.filled(16, 0),
    ]).convert(encrypted).bytes;
    return [sha256.convert(key).bytes.first, ...mac.take(2), ...encrypted];
  }

  static MeshCoreReceivedRepeat? parse(List<int> frame) {
    if (frame.length < 24 ||
        frame[0] != 0x88 ||
        frame.any((byte) => byte < 0 || byte > 255)) {
      return null;
    }
    final header = frame[3];
    final route = header & 3;
    if (header >> 6 != 0 || ((header >> 2) & 15) != 5) return null;
    if (route != 0 && route != 1) return null;
    final pathOffset = route == 0 ? 8 : 4;
    if (frame.length <= pathOffset) return null;
    final descriptor = frame[pathOffset];
    final count = descriptor & 63;
    final size = (descriptor >> 6) + 1;
    final pathBytes = count * size;
    if (count == 0 || size == 4 || pathBytes > 64) return null;
    final payloadOffset = pathOffset + 1 + pathBytes;
    final length = frame.length - payloadOffset;
    if (length < 19 || length > 184 || (length - 3) % 16 != 0) return null;
    return MeshCoreReceivedRepeat(
      packetHash: _hash(frame.sublist(payloadOffset)),
      path: [
        descriptor,
        ...frame.sublist(pathOffset + 1, payloadOffset),
      ].map((byte) => byte.toRadixString(16).padLeft(2, '0')).join(),
    );
  }

  static String _hash(List<int> payload) =>
      sha256.convert([5, ...payload]).toString();
}

class MeshCoreReceivedRepeat {
  const MeshCoreReceivedRepeat({required this.packetHash, required this.path});

  final String packetHash;
  final String path;
}
