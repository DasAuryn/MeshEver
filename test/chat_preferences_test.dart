import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/chat/chat_entry.dart';
import 'package:meshever/chat/chat_preferences.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Preferences extends Fake implements SharedPreferencesAsync {
  final values = <String, Object>{};
  final failures = <String, Object?>{};

  set readError(Object? error) => failures['read'] = error;
  set writeError(Object? error) => failures['write'] = error;

  @override
  Future<String?> getString(String key) async {
    if (failures['read'] case final error?) throw error;
    return values[key] as String?;
  }

  @override
  Future<void> setString(String key, String value) async {
    if (failures['write'] case final error?) throw error;
    values[key] = value;
  }
}

ChatEntry _entry({
  String id = 'received:1',
  bool outgoing = false,
  bool isDirect = false,
  bool failed = false,
  bool pending = false,
  ChatDelivery delivery = ChatDelivery.unconfirmed,
  bool unread = false,
  String? senderId,
}) => ChatEntry(
  id: id,
  sender: outgoing ? 'Du' : 'Über山 📻',
  senderId: senderId,
  text: 'Grüße 🌍\nZweite Zeile',
  at: DateTime.parse('2026-09-24T17:42:30.123456+02:00'),
  outgoing: outgoing,
  isDirect: isDirect,
  channel: 3,
  peerId: isDirect ? '!AABBCCDD' : null,
  status: pending
      ? 'Wird an Funkgerät übergeben …'
      : failed
      ? 'Übergabe nicht bestätigt'
      : outgoing
      ? 'An Funkgerät übergeben'
      : 'Empfangen via MQTT',
  failed: failed,
  pending: pending,
  delivery: delivery,
  unread: unread,
);

Map<String, Object?> _row() => {
  'id': 'received:1',
  'sender': 'Radio',
  'text': 'Text',
  'at': '2026-09-24T15:42:30.000Z',
  'outgoing': false,
  'isDirect': false,
  'channel': 3,
  'peerId': null,
  'status': 'Empfangen',
  'failed': false,
  'pending': false,
};

void _expectEntry(ChatEntry actual, ChatEntry expected) {
  expect(actual.id, expected.id);
  expect(actual.sender, expected.sender);
  expect(actual.senderId, expected.senderId);
  expect(actual.text, expected.text);
  expect(actual.at.isAtSameMomentAs(expected.at), isTrue);
  expect(actual.outgoing, expected.outgoing);
  expect(actual.isDirect, expected.isDirect);
  expect(actual.channel, expected.channel);
  expect(actual.peerId, expected.peerId);
  expect(actual.status, expected.status);
  expect(actual.failed, expected.failed);
  expect(actual.pending, expected.pending);
  expect(actual.delivery, expected.delivery);
  expect(actual.heardRepeats, expected.heardRepeats);
  expect(actual.unread, expected.unread);
}

void main() {
  const protocol = MeshProtocol.meshtastic;
  const deviceId = 'AABB-0011';
  late _Preferences storage;
  late SharedChatPreferences preferences;
  final storageKey = SharedChatPreferences.storageKey(protocol, deviceId);

  setUp(() {
    storage = _Preferences();
    preferences = SharedChatPreferences(preferences: storage);
  });

  void setRows(List<Object?> rows) {
    storage.values[storageKey] = jsonEncode({'version': 1, 'entries': rows});
  }

  test(
    'channel repeats survive persistence and never imply recipient delivery',
    () async {
      final entry = _entry(outgoing: true).withStatus('Sent', heardRepeats: 3);
      await preferences.save(MeshProtocol.meshcore, deviceId, [entry]);
      final restored = (await preferences.load(
        MeshProtocol.meshcore,
        deviceId,
      )).single.withRead();
      expect(restored.heardRepeats, 3);
      expect(restored.delivery, ChatDelivery.unconfirmed);
    },
  );

  test(
    'a missing DM ACK survives storage without becoming a failed send',
    () async {
      final entry = _entry(
        outgoing: true,
        isDirect: true,
      ).withStatus('Accepted', deliveryTimedOut: true);
      await preferences.save(MeshProtocol.meshcore, deviceId, [entry]);
      final restored = (await preferences.load(
        MeshProtocol.meshcore,
        deviceId,
      )).single.withRead();
      expect(restored.deliveryTimedOut, isTrue);
      expect(restored.failed, isFalse);
      expect(restored.delivery, ChatDelivery.unconfirmed);
    },
  );

  test(
    'invalid repeat counts and non-channel rows do not create evidence',
    () async {
      for (final values in [
        {'outgoing': true, 'heardRepeats': -1},
        {'outgoing': true, 'heardRepeats': '2'},
        {'outgoing': false, 'heardRepeats': 2},
        {
          'outgoing': true,
          'isDirect': true,
          'peerId': 'peer',
          'heardRepeats': 2,
        },
      ]) {
        setRows([
          {..._row(), ...values},
        ]);
        expect(
          (await preferences.load(protocol, deviceId)).single.heardRepeats,
          0,
        );
      }
    },
  );

  test(
    'reply snapshot and retry packet aliases survive storage and read copies',
    () async {
      final original = _entry().withStatus('Received', radioMessageId: 11);
      final answer =
          ChatEntry(
                id: 'local:answer',
                sender: 'Du',
                text: 'Response',
                at: DateTime.now(),
                outgoing: true,
                isDirect: true,
                channel: 0,
                peerId: '!aabbccdd',
                status: 'Sent',
                radioMessageId: 22,
                reply: ChatReply.to(original),
              )
              .withStatus(
                'Retrying',
                pending: true,
                sendAttempts: 2,
                clearRadioMessageId: true,
              )
              .withStatus('Sent', radioMessageId: 33);
      await preferences.save(protocol, deviceId, [answer]);
      final restored = (await preferences.load(
        protocol,
        deviceId,
      )).single.withRead();
      expect(restored.radioMessageId, 33);
      expect(restored.previousRadioMessageIds, [22]);
      expect(restored.referencesRadioMessage(22), isTrue);
      expect(restored.sendAttempts, 2);
      expect(restored.reply!.entryId, original.id);
      expect(restored.reply!.text, original.text);
      expect(restored.reply!.radioMessageId, 11);
      expect(restored.reply!.outgoing, isFalse);
    },
  );

  test(
    'unread and sender identity survive persistence and status copies',
    () async {
      final entry = _entry(unread: true, senderId: '!1234abcd');
      await preferences.save(protocol, deviceId, [entry.withStatus('Updated')]);
      final restored = (await preferences.load(protocol, deviceId)).single;
      expect(restored.unread, isTrue);
      expect(restored.senderId, '!1234abcd');
      expect(restored.withRead().unread, isFalse);
      expect(restored.withRead().senderId, '!1234abcd');
      expect(restored.withRead().status, 'Updated');
      expect(restored.withRead().delivery, restored.delivery);
      expect(restored.unread, isTrue, reason: 'Snapshots remain immutable');
    },
  );

  test(
    'legacy histories are read; outgoing rows can never be unread',
    () async {
      setRows([
        {..._row(), 'id': 'legacy'},
        {..._row(), 'id': 'outgoing', 'outgoing': true, 'unread': true},
        {..._row(), 'id': 'malformed', 'unread': 'true', 'senderId': 42},
      ]);
      final restored = await preferences.load(protocol, deviceId);
      expect(restored, hasLength(3));
      expect(restored.every((entry) => !entry.unread), isTrue);
      expect(restored.every((entry) => entry.senderId == null), isTrue);
      expect(_entry(outgoing: true, unread: true).unread, isFalse);
    },
  );

  test(
    'RF confirmation persists independently from local handoff text',
    () async {
      final confirmed = _entry(
        outgoing: true,
        delivery: ChatDelivery.confirmed,
      );
      await preferences.save(protocol, deviceId, [confirmed]);
      final restored = await preferences.load(protocol, deviceId);
      _expectEntry(restored.single, confirmed);
      expect(restored.single.delivery, ChatDelivery.confirmed);
      final json = jsonDecode(storage.values[storageKey] as String) as Map;
      expect((json['entries'] as List).single['delivery'], 'confirmed');
    },
  );

  test(
    'legacy or unknown status text never creates an RF confirmation',
    () async {
      setRows([
        {..._row(), 'id': 'legacy', 'outgoing': true, 'status': 'Bestätigt'},
        {..._row(), 'id': 'future', 'outgoing': true, 'delivery': 'delivered'},
        {..._row(), 'id': 'incoming', 'delivery': 'confirmed'},
      ]);
      final restored = await preferences.load(protocol, deviceId);
      expect(restored, hasLength(3));
      expect(
        restored.every((entry) => entry.delivery == ChatDelivery.unconfirmed),
        isTrue,
      );
    },
  );

  test(
    'roundtrips channel and direct histories with UTC and Unicode',
    () async {
      final entries = [
        _entry(),
        _entry(id: 'received:2', isDirect: true),
        _entry(id: 'sent:1', outgoing: true),
        _entry(id: 'sent:2', outgoing: true, isDirect: true),
        _entry(id: 'failed:1', outgoing: true, failed: true),
      ];
      await preferences.save(protocol, deviceId, entries);
      final restored = await SharedChatPreferences(
        preferences: storage,
      ).load(protocol, deviceId);
      expect(restored, hasLength(entries.length));
      for (var i = 0; i < entries.length; i++) {
        _expectEntry(restored[i], entries[i]);
        expect(restored[i].at.isUtc, isTrue);
      }
      expect(() => restored.clear(), throwsUnsupportedError);
      final encoded = jsonDecode(storage.values[storageKey] as String) as Map;
      expect(encoded['version'], 1);
      expect((encoded['entries'] as List).first['at'], endsWith('Z'));
      expect(storage.values.keys, [storageKey]);
    },
  );

  for (final useMemory in [false, true]) {
    test(
      'pending outgoing restores unconfirmed (${useMemory ? 'memory' : 'shared'})',
      () async {
        final ChatPreferences store = useMemory
            ? MemoryChatPreferences()
            : preferences;
        final pending = _entry(id: 'inflight', outgoing: true, pending: true);
        await store.save(protocol, deviceId, [pending, _entry()]);
        final restored = await store.load(protocol, deviceId);
        expect(restored.first.pending, isFalse);
        expect(restored.first.failed, isTrue);
        expect(
          restored.first.status,
          'Übergabe vor App-Neustart nicht bestätigt',
        );
        expect(restored.first.text, pending.text);
        expect(restored.first.outgoing, isTrue);
        expect(restored.last.failed, isFalse);
        expect(
          pending.pending,
          isTrue,
          reason: 'Original snapshot stays immutable',
        );
      },
    );

    test(
      'device and protocol histories stay isolated (${useMemory ? 'memory' : 'shared'})',
      () async {
        final ChatPreferences store = useMemory
            ? MemoryChatPreferences()
            : preferences;
        await store.save(protocol, deviceId, [_entry(id: 'A')]);
        await store.save(protocol, 'CCDD-2233', [_entry(id: 'B')]);
        await store.save(MeshProtocol.meshcore, deviceId, [_entry(id: 'C')]);
        expect((await store.load(protocol, ' aabb-0011 ')).single.id, 'A');
        expect((await store.load(protocol, 'CCDD-2233')).single.id, 'B');
        expect(
          (await store.load(MeshProtocol.meshcore, deviceId)).single.id,
          'C',
        );
        expect(await store.load(protocol, 'unknown'), isEmpty);
        await store.save(protocol, deviceId, []);
        expect(await store.load(protocol, deviceId), isEmpty);
        expect((await store.load(protocol, 'CCDD-2233')).single.id, 'B');
      },
    );

    test(
      'latest 1000 entries survive immutable snapshots (${useMemory ? 'memory' : 'shared'})',
      () async {
        final ChatPreferences store = useMemory
            ? MemoryChatPreferences()
            : preferences;
        final entries = List.generate(1005, (i) => _entry(id: '$i'));
        await store.save(protocol, deviceId, entries);
        entries.clear();
        final restored = await store.load(protocol, deviceId);
        expect(restored, hasLength(1000));
        expect(restored.first.id, '5');
        expect(restored.last.id, '1004');
        expect(() => restored.removeLast(), throwsUnsupportedError);
      },
    );
  }

  test('missing and malformed documents safely load empty', () async {
    expect(await preferences.load(protocol, deviceId), isEmpty);
    for (final malformed in <Object>[
      7,
      '',
      '{broken',
      'null',
      '[]',
      '{}',
      '{"version":2,"entries":[]}',
      '{"version":1.0,"entries":[]}',
      '{"version":"1","entries":[]}',
      '{"version":1,"entries":{}}',
    ]) {
      storage.values[storageKey] = malformed;
      expect(
        await preferences.load(protocol, deviceId),
        isEmpty,
        reason: '$malformed',
      );
    }
  });

  test('invalid rows do not hide valid neighboring messages', () async {
    final invalidValues = <String, List<Object?>>{
      'id': [null, '', 12],
      'sender': [null, 3],
      'text': [null, false],
      'at': [null, 42, 'not a date'],
      'outgoing': [null, 0, 'false'],
      'isDirect': [null, 0, 'false'],
      'channel': [null, -1, 1.0, '1'],
      'peerId': [4, false],
      'status': [null, false],
      'failed': [null, 0, 'false'],
      'pending': [null, 0, 'false'],
    };
    setRows([
      {..._row(), 'id': 'first'},
      null,
      7,
      [],
      'message',
      {},
      for (final item in invalidValues.entries)
        for (final value in item.value) {..._row(), item.key: value},
      {..._row(), 'id': 'last'},
    ]);
    expect((await preferences.load(protocol, deviceId)).map((e) => e.id), [
      'first',
      'last',
    ]);
  });

  test('oversized document loads only the latest 1000 valid rows', () async {
    setRows([
      for (var i = 0; i < 1005; i++) {..._row(), 'id': '$i'},
      null,
      {'id': 'invalid last row'},
    ]);
    final restored = await preferences.load(protocol, deviceId);
    expect(restored, hasLength(1000));
    expect(restored.first.id, '5');
    expect(restored.last.id, '1004');
  });

  test(
    'native read and write failures propagate without losing data',
    () async {
      await preferences.save(protocol, deviceId, [_entry(id: 'old')]);
      final original = Map.of(storage.values);
      final readError = PlatformException(code: 'read_failed');
      storage.readError = readError;
      await expectLater(
        preferences.load(protocol, deviceId),
        throwsA(same(readError)),
      );
      storage.readError = null;
      final writeError = PlatformException(code: 'write_failed');
      storage.writeError = writeError;
      await expectLater(
        preferences.save(protocol, deviceId, [_entry(id: 'new')]),
        throwsA(same(writeError)),
      );
      expect(storage.values, original);
      storage.writeError = null;
      await preferences.save(protocol, deviceId, [_entry(id: 'new')]);
      expect((await preferences.load(protocol, deviceId)).single.id, 'new');
    },
  );

  test(
    'status updates finish pending messages without changing their target',
    () {
      final original = _entry(outgoing: true, isDirect: true, pending: true);
      final updated = original.withStatus('An Funkgerät übergeben');
      expect(updated.pending, isFalse);
      expect(updated.failed, isFalse);
      expect(updated.id, original.id);
      expect(updated.peerId, original.peerId);
      expect(updated.channel, original.channel);
      expect(updated.isDirect, isTrue);
    },
  );

  test('empty device IDs cannot share one accidental history', () async {
    await expectLater(preferences.load(protocol, ' '), throwsArgumentError);
    await expectLater(
      preferences.save(protocol, '', [_entry()]),
      throwsArgumentError,
    );
    expect(storage.values, isEmpty);
  });
}
