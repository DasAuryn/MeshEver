import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/radio/meshcore_protocol.dart';

void main() {
  final timestamp = DateTime.fromMillisecondsSinceEpoch(
    1234567890000,
    isUtc: true,
  );

  test(
    'SENT suggested ACK deadline uses milliseconds and requires the full frame',
    () {
      final sent =
          (ByteData(10)
                ..setUint8(0, MeshCoreProtocol.messageSent)
                ..setUint32(2, 0x12345678, Endian.little)
                ..setUint32(6, 3210, Endian.little))
              .buffer
              .asUint8List();
      expect(MeshCoreProtocol.expectedAck(sent), 0x12345678);
      expect(
        MeshCoreProtocol.suggestedAckTimeout(sent),
        const Duration(milliseconds: 3210),
      );
      expect(MeshCoreProtocol.suggestedAckTimeout(sent.sublist(0, 9)), isNull);
      expect(
        MeshCoreProtocol.suggestedAckTimeout([0, ...sent.sublist(1)]),
        isNull,
      );
    },
  );

  test(
    'channel send uses the documented wire layout and UTF-8 byte budget',
    () {
      expect(
        MeshCoreProtocol.sendChannelText(
          channel: 2,
          text: 'Hi',
          timestamp: timestamp,
          nodeName: 'Radio',
        ),
        [3, 0, 2, 0xd2, 0x02, 0x96, 0x49, 0x48, 0x69],
      );
      expect(MeshCoreProtocol.channelTextLimit('Fünk'), 153);
      final fits = List.filled(77, 'ä').join();
      expect(
        MeshCoreProtocol.sendChannelText(
          channel: 0,
          text: fits,
          timestamp: timestamp,
          nodeName: 'Mesh',
        ).length,
        161,
      );
      expect(
        () => MeshCoreProtocol.sendChannelText(
          channel: 0,
          text: '$fitsä',
          timestamp: timestamp,
          nodeName: 'Mesh',
        ),
        throwsFormatException,
      );
    },
  );

  test(
    'direct messages carry six key bytes and reject invalid/full-length keys',
    () {
      final key = '001122334455${List.filled(26, 'aa').join()}';
      expect(
        MeshCoreProtocol.sendDirectText(
          publicKey: key,
          text: 'Hi',
          timestamp: timestamp,
        ),
        [
          2,
          0,
          0,
          0xd2,
          0x02,
          0x96,
          0x49,
          0,
          0x11,
          0x22,
          0x33,
          0x44,
          0x55,
          0x48,
          0x69,
        ],
      );
      expect(
        () => MeshCoreProtocol.sendDirectText(
          publicKey: '001122334455',
          text: 'Hi',
          timestamp: timestamp,
        ),
        throwsFormatException,
      );
      expect(
        () => MeshCoreProtocol.sendDirectText(
          publicKey: key,
          text: List.filled(161, 'a').join(),
          timestamp: timestamp,
        ),
        throwsFormatException,
      );
    },
  );

  test(
    'empty and NUL-containing text is rejected before firmware can truncate it',
    () {
      for (final body in ['  ', 'hello\u0000world']) {
        expect(
          () => MeshCoreProtocol.sendChannelText(
            channel: 0,
            text: body,
            timestamp: timestamp,
            nodeName: 'Radio',
          ),
          throwsFormatException,
        );
      }
    },
  );

  test('V2 and V3 channel messages preserve the same chat identity', () {
    final old = MeshCoreProtocol.parseMessage([
      0x08,
      2,
      0xff,
      0,
      0xd2,
      0x02,
      0x96,
      0x49,
      ...utf8.encode('Alice: Grüße'),
    ])!;
    final current = MeshCoreProtocol.parseMessage([
      0x11,
      0xec,
      0xaa,
      0xbb,
      2,
      3,
      0,
      0xd2,
      0x02,
      0x96,
      0x49,
      ...utf8.encode('Alice: Grüße'),
    ])!;
    expect(old.channel, 2);
    expect(old.text, 'Alice: Grüße');
    expect(old.timestamp, timestamp);
    expect(old.snr, isNull);
    expect(current.channel, old.channel);
    expect(current.timestamp, old.timestamp);
    expect(current.text, old.text);
    expect(current.snr, -5);
    expect(current.senderPrefix, isNull);
  });

  test('direct V2, V3 and signed room messages use their own text offsets', () {
    const plain = [
      0x07,
      0,
      0x11,
      0x22,
      0x33,
      0x44,
      0x55,
      0xff,
      0,
      0xd2,
      0x02,
      0x96,
      0x49,
      0x48,
      0x69,
    ];
    const v3 = [
      0x10,
      12,
      0,
      0,
      0,
      0x11,
      0x22,
      0x33,
      0x44,
      0x55,
      2,
      0,
      0xd2,
      0x02,
      0x96,
      0x49,
      0x48,
      0x69,
    ];
    const signed = [
      0x10,
      12,
      0,
      0,
      0,
      0x11,
      0x22,
      0x33,
      0x44,
      0x55,
      2,
      2,
      0xd2,
      0x02,
      0x96,
      0x49,
      0xaa,
      0xbb,
      0xcc,
      0xdd,
      0x48,
      0x69,
    ];
    for (final frame in [plain, v3, signed]) {
      final decoded = MeshCoreProtocol.parseMessage(frame)!;
      expect(decoded.channel, isNull);
      expect(decoded.senderPrefix, '001122334455');
      expect(decoded.text, 'Hi');
      expect(decoded.timestamp, timestamp);
    }
  });

  test(
    'non-chat data is ignored and truncated message frames are rejected',
    () {
      expect(MeshCoreProtocol.parseMessage([0x1b, 0, 0]), isNull);
      expect(
        MeshCoreProtocol.parseMessage([
          0x07,
          0,
          1,
          2,
          3,
          4,
          5,
          0,
          1,
          0,
          0,
          0,
          0,
          0x48,
        ]),
        isNull,
      );
      for (final frame in <List<int>>[
        [],
        [0x11, 1, 2, 3],
        [0x08, 0, 0, 0, 0, 0, 0],
        [0x10, 0, 0, 0, 0, 1, 2, 3, 4, 5, 0, 2, 0, 0, 0, 0, 0xaa],
      ]) {
        expect(
          () => MeshCoreProtocol.parseMessage(frame),
          throwsFormatException,
        );
      }
    },
  );

  test(
    'received chat replaces a truncated UTF-8 sequence without losing metadata',
    () {
      final message = MeshCoreProtocol.parseMessage([
        MeshCoreProtocol.channelMessage,
        2,
        0xff,
        0,
        0xd2,
        0x02,
        0x96,
        0x49,
        ...utf8.encode('Grüße 😀 '),
        0xc3,
      ])!;
      expect(message.text, 'Grüße 😀 \ufffd');
      expect(message.channel, 2);
      expect(message.timestamp, timestamp);
      expect(message.senderPrefix, isNull);
    },
  );

  test(
    'contacts decode fixed 64-byte path/name offsets and signed location',
    () {
      final frame = Uint8List(148);
      frame[0] = 3;
      frame.setRange(1, 33, List.generate(32, (i) => i));
      frame[33] = 1;
      frame.setRange(100, 106, utf8.encode('Node A'));
      final data = ByteData.sublistView(frame);
      data.setUint32(132, 1234567890, Endian.little);
      data.setInt32(136, -33865000, Endian.little);
      data.setInt32(140, 151209000, Endian.little);
      final contact = MeshCoreProtocol.parseContact(frame);
      expect(
        contact.publicKey,
        '000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f',
      );
      expect(contact.name, 'Node A');
      expect(contact.lastSeen, timestamp);
      expect(contact.latitude, -33.865);
      expect(contact.longitude, 151.209);
      expect(
        () => MeshCoreProtocol.parseContact(frame.sublist(0, 147)),
        throwsFormatException,
      );
    },
  );

  for (final (description, nameBytes, expectedName)
      in <(String, List<int>, String)>[
        (
          'a multibyte character cut off at the 32-byte name boundary',
          [...utf8.encode('A' * 30), 0xf0, 0x9f],
          '${'A' * 30}\ufffd',
        ),
        (
          'an unfinished character before NUL at offset 23',
          [...utf8.encode('N' * 22), 0xc3, 0, ...utf8.encode('ignored')],
          '${'N' * 22}\ufffd',
        ),
        (
          'an invalid continuation byte',
          [...utf8.encode('Peer '), 0xc3, 0x28, ...utf8.encode(' Radio')],
          'Peer \ufffd( Radio',
        ),
        (
          'valid umlauts and emoji',
          utf8.encode('Fünkgerät 😀'),
          'Fünkgerät 😀',
        ),
      ]) {
    test('contact names tolerate $description and preserve binary fields', () {
      final frame = Uint8List(148)..[0] = MeshCoreProtocol.contact;
      frame.setRange(1, 33, List.generate(32, (index) => index + 0x80));
      frame[33] = 2;
      frame[35] = 3;
      frame.setRange(36, 100, List.generate(64, (index) => 0xc0 + index));
      frame.setRange(100, 100 + nameBytes.length, nameBytes);
      final data = ByteData.sublistView(frame);
      data.setUint32(132, 1234567890, Endian.little);
      data.setInt32(136, -33865000, Endian.little);
      data.setInt32(140, 151209000, Endian.little);
      data.setUint32(144, 1234567891, Endian.little);
      final original = List.of(frame);
      final contact = MeshCoreProtocol.parseContact(frame);
      expect(contact.name, expectedName);
      expect(
        contact.publicKey,
        '808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9f',
      );
      expect(contact.type, 2);
      expect(contact.outPathLength, 3);
      expect(contact.lastSeen, timestamp);
      expect(contact.latitude, -33.865);
      expect(contact.longitude, 151.209);
      expect(frame, original);
      expect(
        () => MeshCoreProtocol.parseContact(frame.sublist(0, 147)),
        throwsFormatException,
      );
    });
  }

  test(
    'self name tolerates clipped UTF-8 without decoding the binary identity as text',
    () {
      final name = [...utf8.encode('Fünkgerät '), 0xc3, 0];
      final frame = Uint8List(58 + name.length)
        ..[0] = MeshCoreProtocol.selfInfo;
      frame.setRange(4, 36, List.filled(32, 0xff));
      frame.setRange(58, frame.length, name);
      final self = MeshCoreProtocol.parseSelfInfo(frame);
      expect(self.name, 'Fünkgerät \ufffd');
      expect(self.publicKey, 'ff' * 32);
    },
  );

  test(
    'channel names remain strict because their bytes determine channel privacy',
    () {
      final frame = Uint8List(50)
        ..[0] = MeshCoreProtocol.channelInfo
        ..[1] = 2;
      frame.setRange(
        2,
        2 + utf8.encode('Team Ä').length,
        utf8.encode('Team Ä'),
      );
      frame.fillRange(34, 50, 2);
      final valid = MeshCoreProtocol.parseChannel(frame);
      expect(valid.name, 'Team Ä');
      expect(valid.index, 2);
      expect(MeshCoreProtocol.parseChannelKey(frame), List.filled(16, 2));
      frame.fillRange(2, 34, 0);
      frame.setRange(2, 5, [0x41, 0xc3, 0x28]);
      expect(() => MeshCoreProtocol.parseChannel(frame), throwsFormatException);
      expect(MeshCoreProtocol.parseChannelKey(frame), List.filled(16, 2));
    },
  );

  test('channel slots with key material are populated even when unnamed', () {
    final frame = List.filled(50, 0);
    frame[0] = 0x12;
    frame[1] = 3;
    expect(MeshCoreProtocol.parseChannel(frame).isConfigured, isFalse);
    frame[34] = 1;
    final channel = MeshCoreProtocol.parseChannel(frame);
    expect(channel.index, 3);
    expect(channel.isConfigured, isTrue);
    expect(channel.name, isEmpty);
  });

  test(
    'device info supplies the full slot count, not a fixed eight channels',
    () {
      final frame = List.filled(82, 0);
      frame[0] = 0x0d;
      frame[1] = 10;
      frame[3] = 40;
      frame.setRange(60, 66, utf8.encode('1.14.0'));
      final info = MeshCoreProtocol.parseDeviceInfo(frame);
      expect(info.maxChannels, 40);
      expect(info.firmwareVersion, '1.14.0');
      expect(
        () => MeshCoreProtocol.parseDeviceInfo([0x0d, 10, 0, 40]),
        throwsFormatException,
      );
    },
  );
}
