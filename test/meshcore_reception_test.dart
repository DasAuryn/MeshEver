import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/radio/meshcore_protocol.dart';
import 'package:meshever/radio/meshcore_reception.dart';

void main() {
  final key = List.filled(16, 1);
  final command = MeshCoreProtocol.sendChannelText(
    channel: 0,
    text: 'Hello',
    timestamp: DateTime.fromMillisecondsSinceEpoch(1234567890000, isUtc: true),
    nodeName: 'Companion',
  );
  final payload =
      'cc41944b8c4e9fbd3e8731cfbf40608dd19e54e8b40fb91130e31f5a65bae2854a988f';
  final bytes = List.generate(
    payload.length ~/ 2,
    (index) =>
        int.parse(payload.substring(index * 2, index * 2 + 2), radix: 16),
  );
  final hash =
      '65c438d4729edb384ea6c59ea1a10652ea0c05e9979927caa4ee11bdefdf17a1';

  test(
    'encrypted channel fingerprint matches independently generated vector',
    () {
      expect(
        MeshCoreReception.expectedChannelPayload(
          command: command,
          nodeName: 'Companion',
          key: key,
        ),
        bytes,
      );
      expect(
        MeshCoreReception.expectedChannelHash(
          command: command,
          nodeName: 'Companion',
          key: key,
        ),
        hash,
      );
    },
  );

  test('channel echo identity ignores route, signal and path hash size', () {
    for (final frame in <List<int>>[
      [0x88, 0xec, 0x90, 0x15, 1, 0xab, ...bytes],
      [0x88, 0x0c, 0x80, 0x14, 1, 2, 3, 4, 0x41, 0xab, 0xcd, ...bytes],
      [0x88, 0, 0, 0x15, 0x81, 0xab, 0xcd, 0xef, ...bytes],
    ]) {
      expect(MeshCoreReception.parse(frame)?.packetHash, hash);
    }
    expect(
      MeshCoreReception.parse([
        0x88,
        0,
        0,
        0x15,
        0x41,
        0xab,
        0xcd,
        ...bytes,
      ])?.path,
      '41abcd',
    );
  });

  test('raw RF logs reject corrupt packets and non-repeat traffic', () {
    for (final frame in <List<int>>[
      [],
      [0x88],
      [0x88, 0, 0, 0x15, 0, ...bytes],
      [0x88, 0, 0, 0x55, 1, 0xab, ...bytes],
      [0x88, 0, 0, 0x09, 1, 0xab, ...bytes],
      [0x88, 0, 0, 0x16, 1, 0xab, ...bytes],
      [0x88, 0, 0, 0x15, 0xc1, 0xab, ...bytes],
      [0x88, 0, 0, 0x15, 0x61, ...List.filled(66, 0), ...bytes],
      [0x88, 0, 0, 0x15, 1, 0xab, ...bytes.sublist(0, bytes.length - 1)],
      [0x88, 0, 0, 0x15, 1, 0xab, ...List.filled(195, 0)],
      [0x88, 0, 0, 0x15, 1, 0xab, -1, ...bytes.sublist(1)],
      [0x88, 0, 0, 0x14, 0, 0, 0, 0],
    ]) {
      expect(MeshCoreReception.parse(frame), isNull, reason: '$frame');
    }
  });

  test('another name, key, body or timestamp does not match the send', () {
    final changed = Uint8List.fromList(command)..[3] ^= 1;
    for (final fingerprint in [
      MeshCoreReception.expectedChannelHash(
        command: command,
        nodeName: 'Another',
        key: key,
      ),
      MeshCoreReception.expectedChannelHash(
        command: command,
        nodeName: 'Companion',
        key: List.filled(16, 2),
      ),
      MeshCoreReception.expectedChannelHash(
        command: [...command, 65],
        nodeName: 'Companion',
        key: key,
      ),
      MeshCoreReception.expectedChannelHash(
        command: changed,
        nodeName: 'Companion',
        key: key,
      ),
    ]) {
      expect(fingerprint, isNot(hash));
    }
  });
}
