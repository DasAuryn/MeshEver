import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:meshever/radio/radio_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Preferences extends Fake implements SharedPreferencesAsync {
  final values = <String, Object>{};
  final failures = <String, Object?>{};

  set readError(Object? error) => failures['read'] = error;
  set writeError(Object? error) => failures['write'] = error;

  @override
  Future<String?> getString(String key) async {
    final error = failures['read'];
    if (error != null) throw error;
    return values[key] as String?;
  }

  @override
  Future<void> setString(String key, String value) async {
    final error = failures['write'];
    if (error != null) throw error;
    values[key] = value;
  }
}

const _first = SavedRadio(
  slotIndex: 0,
  protocol: MeshProtocol.meshtastic,
  deviceId: 'AABB-0011',
  name: 'Meshtastic Gerät',
  autoReconnect: true,
);
const _second = SavedRadio(
  slotIndex: 1,
  protocol: MeshProtocol.meshcore,
  deviceId: 'CCDD-2233',
  name: 'MeshCore Gerät',
  autoReconnect: false,
);

Map<String, Object> _row({
  Object slot = 0,
  Object protocol = 'meshtastic',
  Object id = 'AABB-0011',
  Object name = 'Radio',
  Object autoReconnect = true,
}) => {
  'slotIndex': slot,
  'protocol': protocol,
  'deviceId': id,
  'name': name,
  'autoReconnect': autoReconnect,
};

void main() {
  late _Preferences storage;
  late SharedRadioPreferences preferences;

  setUp(() {
    storage = _Preferences();
    preferences = SharedRadioPreferences(preferences: storage);
  });

  void setRows(List<Object?> rows) {
    storage.values[SharedRadioPreferences.storageKey] = jsonEncode({
      'version': 1,
      'devices': rows,
    });
  }

  test(
    'both slots and protocols survive a fresh preferences instance',
    () async {
      await preferences.save([_first, _second]);
      final restored = await SharedRadioPreferences(
        preferences: storage,
      ).load();

      expect(restored.map((device) => device.slotIndex), [0, 1]);
      expect(restored.map((device) => device.protocol), [
        MeshProtocol.meshtastic,
        MeshProtocol.meshcore,
      ]);
      expect(restored.map((device) => device.deviceId), [
        'AABB-0011',
        'CCDD-2233',
      ]);
      expect(restored.map((device) => device.name), [
        'Meshtastic Gerät',
        'MeshCore Gerät',
      ]);
      expect(restored.map((device) => device.autoReconnect), [true, false]);
      expect(() => restored.clear(), throwsUnsupportedError);

      expect(storage.values.keys, [SharedRadioPreferences.storageKey]);
      final document =
          jsonDecode(storage.values.values.single as String) as Map;
      expect(document.keys.toSet(), {'version', 'devices'});
      expect(document['version'], 1);
      for (final row in document['devices'] as List) {
        expect((row as Map).keys.toSet(), {
          'slotIndex',
          'protocol',
          'deviceId',
          'name',
          'autoReconnect',
        });
      }
    },
  );

  test(
    'saving an empty selection clears old radios without other keys',
    () async {
      storage.values['unrelated'] = 'preserved';
      await preferences.save([_first, _second]);
      await preferences.save([]);
      expect(await preferences.load(), isEmpty);
      expect(storage.values['unrelated'], 'preserved');
    },
  );

  test('missing or corrupt configuration loads without any device', () async {
    expect(await preferences.load(), isEmpty);
    for (final corrupt in <Object>[
      42,
      '',
      '{broken',
      'null',
      '[]',
      '{}',
      '{"version":2,"devices":[]}',
      '{"version":1.0,"devices":[]}',
      '{"version":"1","devices":[]}',
      '{"version":1,"devices":{}}',
    ]) {
      storage.values[SharedRadioPreferences.storageKey] = corrupt;
      expect(await preferences.load(), isEmpty, reason: '$corrupt');
    }
  });

  test('malformed rows do not hide the next valid radio', () async {
    setRows([
      null,
      [],
      'radio',
      {},
      _row(slot: -1),
      _row(slot: 3),
      _row(slot: 0.0),
      _row(slot: '0'),
      _row(protocol: 'MeshCore'),
      _row(protocol: 'unknown'),
      _row(protocol: 0),
      _row(id: ''),
      _row(id: '  '),
      _row(id: 123),
      _row(name: false),
      _row(autoReconnect: 'true'),
      _row(autoReconnect: 1),
      _row(slot: 1, protocol: 'meshcore', id: 'valid'),
    ]);
    final restored = await preferences.load();
    expect(restored, hasLength(1));
    expect(restored.single.slotIndex, 1);
    expect(restored.single.protocol, MeshProtocol.meshcore);
    expect(restored.single.deviceId, 'valid');
  });

  test('the first valid slot and device ID win over duplicates', () async {
    setRows([
      _row(name: 'first'),
      _row(slot: 1, id: 'aabb-0011', protocol: 'meshcore'),
      _row(id: 'different'),
      _row(slot: 1, id: 'CCDD-2233', protocol: 'meshcore', name: 'second'),
      _row(slot: 1, id: 'extra'),
    ]);
    final restored = await preferences.load();
    expect(restored.map((device) => device.name), ['first', 'second']);
    expect(restored.map((device) => device.deviceId), [
      'AABB-0011',
      'CCDD-2233',
    ]);
  });

  test('read failure is reported without overwriting stored data', () async {
    await preferences.save([_first]);
    final original = Map.of(storage.values);
    final error = PlatformException(code: 'unavailable');
    storage.readError = error;
    await expectLater(preferences.load(), throwsA(same(error)));
    expect(storage.values, original);
  });

  test('write failure is reported and a later write can succeed', () async {
    await preferences.save([_first]);
    final error = PlatformException(code: 'write_failed');
    storage.writeError = error;
    await expectLater(preferences.save([_second]), throwsA(same(error)));
    expect((await preferences.load()).single.deviceId, _first.deviceId);
    storage.writeError = null;
    await preferences.save([_second]);
    expect((await preferences.load()).single.deviceId, _second.deviceId);
  });

  test('invalid writes cannot replace a saved selection', () async {
    await preferences.save([_first]);
    for (final invalid in [
      [_first, _first],
      [
        _first,
        const SavedRadio(
          slotIndex: 1,
          protocol: MeshProtocol.meshcore,
          deviceId: 'aabb-0011',
          name: 'Same device',
          autoReconnect: true,
        ),
      ],
      [
        const SavedRadio(
          slotIndex: 3,
          protocol: MeshProtocol.meshcore,
          deviceId: 'radio',
          name: 'Invalid slot',
          autoReconnect: true,
        ),
      ],
      [
        const SavedRadio(
          slotIndex: 0,
          protocol: MeshProtocol.meshcore,
          deviceId: ' ',
          name: 'Empty ID',
          autoReconnect: true,
        ),
      ],
    ]) {
      await expectLater(preferences.save(invalid), throwsArgumentError);
      expect((await preferences.load()).single.deviceId, _first.deviceId);
    }
  });

  test('memory preferences take immutable snapshots', () async {
    final initial = [_first];
    final memory = MemoryRadioPreferences(initial);
    initial.clear();
    expect((await memory.load()).single, same(_first));
    final changed = [_second];
    await memory.save(changed);
    changed.clear();
    final restored = await memory.load();
    expect(restored.single, same(_second));
    expect(() => restored.clear(), throwsUnsupportedError);
  });
}
