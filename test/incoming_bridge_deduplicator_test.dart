import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/chat/chat_entry.dart';
import 'package:meshever/chat/chat_preferences.dart';
import 'package:meshever/chat/incoming_bridge_deduplicator.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Preferences extends Fake implements SharedPreferencesAsync {
  final values = <String, String>{};
  @override
  Future<String?> getString(String key) async => values[key];
  @override
  Future<void> setString(String key, String value) async => values[key] = value;
}

ChatEntry _entry(
  String id,
  DateTime? seen, {
  String text = '[MC] Hallo',
  int channel = 0,
  bool direct = false,
  bool outgoing = false,
}) => ChatEntry(
  id: id,
  sender: id,
  text: text,
  at: DateTime.utc(2099),
  seenAt: seen,
  outgoing: outgoing,
  isDirect: direct,
  channel: channel,
  status: 'Empfangen',
);

void main() {
  const mt = MeshProtocol.meshtastic;
  late DateTime now;
  late IncomingBridgeDeduplicator dedup;
  setUp(() {
    now = DateTime.utc(2026, 9, 24, 12);
    dedup = IncomingBridgeDeduplicator(now: () => now);
  });

  test(
    'tagged copies ignore transmitter identity and keep first local arrival',
    () {
      final first = _entry('sender-a', now);
      expect(dedup.accept(mt, ' Radio-A ', first), isTrue);
      now = now.add(const Duration(seconds: 20));
      expect(
        dedup.accept(
          mt,
          'radio-a',
          _entry('sender-b', now, text: 'Other radio: [MC] Hallo'),
        ),
        isFalse,
      );
      expect(
        dedup.accept(
          mt,
          'radio-a',
          _entry('legacy', now, text: '[MeshEver MC:third] Hallo'),
        ),
        isFalse,
      );
      for (final name in ['Anna', 'Different sender']) {
        expect(
          dedup.accept(
            mt,
            'radio-a',
            _entry('named-$name', now, text: '[MC:$name] Hallo'),
          ),
          isFalse,
        );
      }
      now = now.add(const Duration(seconds: 10));
      expect(dedup.accept(mt, 'radio-a', _entry('sender-c', now)), isTrue);
    },
  );

  test(
    'scope separates physical device protocol channel origin and exact body',
    () {
      expect(dedup.accept(mt, 'a', _entry('one', now)), isTrue);
      expect(dedup.accept(mt, 'b', _entry('two', now)), isTrue);
      expect(
        dedup.accept(MeshProtocol.meshcore, 'a', _entry('three', now)),
        isTrue,
      );
      expect(dedup.accept(mt, 'a', _entry('four', now, channel: 1)), isTrue);
      expect(
        dedup.accept(mt, 'a', _entry('five', now, text: '[MT] Hallo')),
        isTrue,
      );
      expect(
        dedup.accept(mt, 'a', _entry('six', now, text: '[MC] Hallo ')),
        isTrue,
      );
    },
  );

  test(
    'ordinary identical chat direct messages and outgoing entries are never collapsed',
    () {
      for (var i = 0; i < 3; i++) {
        expect(dedup.accept(mt, 'a', _entry('$i', now, text: 'Hallo')), isTrue);
        expect(dedup.accept(mt, 'a', _entry('$i', now, direct: true)), isTrue);
        expect(
          dedup.accept(mt, 'a', _entry('$i', now, outgoing: true)),
          isTrue,
        );
        expect(dedup.accept(mt, 'a', _entry('$i', null)), isTrue);
      }
      expect(dedup.trackedCount, 0);
    },
  );

  test(
    'restored first copy suppresses a live arrival during history loading',
    () {
      final live = _entry('live', now);
      expect(dedup.accept(mt, 'a', live), isTrue);
      final saved = _entry('saved', now.subtract(const Duration(seconds: 15)));
      dedup.restore(mt, 'a', [saved]);
      expect(dedup.isSuppressed(mt, 'a', live), isTrue);
      expect(dedup.isSuppressed(mt, 'a', saved), isFalse);
      now = now.add(const Duration(seconds: 15));
      expect(dedup.accept(mt, 'a', _entry('later', now)), isTrue);
    },
  );

  test(
    'old unknown and future local times cannot extend suppression on restore',
    () {
      dedup.restore(mt, 'a', [
        _entry('old', now.subtract(const Duration(seconds: 31))),
        _entry('legacy', null),
        _entry('future', now.add(const Duration(days: 10))),
      ]);
      expect(dedup.accept(mt, 'a', _entry('new', now)), isTrue);
      now = now.subtract(const Duration(minutes: 1));
      expect(dedup.accept(mt, 'a', _entry('clock-adjusted', now)), isTrue);
    },
  );

  test(
    'cache is bounded across devices and expires without extending on repeats',
    () {
      dedup = IncomingBridgeDeduplicator(capacity: 2, now: () => now);
      for (var i = 0; i < 3; i++) {
        expect(
          dedup.accept(mt, 'a', _entry('$i', now, text: '[MC] $i')),
          isTrue,
        );
      }
      expect(dedup.trackedCount, 2);
      expect(
        dedup.accept(mt, 'a', _entry('again', now, text: '[MC] 0')),
        isTrue,
      );
      now = now.add(const Duration(seconds: 31));
      dedup.accept(mt, 'a', _entry('ordinary', now, text: 'Hello'));
      expect(dedup.trackedCount, 0);
    },
  );

  test(
    'local seen time survives status copies and persistent history, legacy remains unknown',
    () async {
      final storage = _Preferences();
      final preferences = SharedChatPreferences(preferences: storage);
      final original = _entry('one', now).withStatus('Empfangen via MQTT');
      await preferences.save(mt, 'a', [original]);
      final loaded = (await preferences.load(mt, 'a')).single;
      expect(loaded.seenAt, now);
      expect(loaded.at, DateTime.utc(2099));
      final key = SharedChatPreferences.storageKey(mt, 'a');
      final json = jsonDecode(storage.values[key]!) as Map<String, dynamic>;
      (json['entries'] as List).first.remove('seenAt');
      storage.values[key] = jsonEncode(json);
      expect((await preferences.load(mt, 'a')).single.seenAt, isNull);
    },
  );

  test(
    'history race uses arrival times even after slow disk I/O and resolves timestamp ties',
    () {
      final saved = _entry('saved', now);
      final live = _entry('live', now);
      now = now.add(const Duration(minutes: 3));
      expect(dedup.suppressedByHistory(mt, 'a', [saved], [live]), {'live'});
      expect(
        dedup.suppressedByHistory(mt, 'a', [saved], [_entry('later', now)]),
        isEmpty,
      );
    },
  );

  test(
    'only confirmed bridge handoffs seed duplicate suppression after history restoration',
    () {
      ChatEntry sent(String id, {bool pending = false, bool failed = false}) =>
          ChatEntry(
            id: id,
            sender: 'Bridge',
            text: '[MC] Hallo',
            at: now,
            seenAt: now,
            outgoing: true,
            isDirect: false,
            channel: 0,
            status: 'Status',
            pending: pending,
            failed: failed,
          );
      dedup.restore(mt, 'a', [
        sent('bridge:pending', pending: true),
        sent('bridge:failed', failed: true),
        sent('manual'),
      ]);
      expect(dedup.accept(mt, 'a', _entry('live', now)), isTrue);
      dedup = IncomingBridgeDeduplicator(now: () => now);
      dedup.restore(mt, 'a', [sent('bridge:confirmed')]);
      expect(dedup.accept(mt, 'a', _entry('copy', now)), isFalse);
    },
  );
}
