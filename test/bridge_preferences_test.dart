import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/bridge/bridge_preferences.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Storage extends Fake implements SharedPreferencesAsync {
  final values = <String, String>{};
  String? get value => values['stored'];
  set value(String? newValue) {
    if (newValue == null) {
      values.clear();
    } else {
      values['stored'] = newValue;
    }
  }

  @override
  Future<String?> getString(String key) async => value;
  @override
  Future<void> setString(String key, String value) async {
    this.value = value;
  }

  @override
  Future<void> remove(String key) async {
    value = null;
  }
}

void main() {
  const route = SavedBridge(
    deviceA: ' RADIO-A ',
    protocolA: MeshProtocol.meshtastic,
    channelA: 3,
    deviceB: 'Radio-B',
    protocolB: MeshProtocol.meshcore,
    channelB: 2,
  );

  test(
    'exact protocol/device/channel route survives fresh store and stop',
    () async {
      final storage = _Storage();
      await SharedBridgePreferences(preferences: storage).save(route);
      final reloaded = SharedBridgePreferences(preferences: storage);
      expect((await reloaded.load())!.toJson(), route.toJson());
      await reloaded.save(null);
      expect(await reloaded.load(), isNull);
    },
  );

  test(
    'corrupted or unrecognized saved routes cannot activate a bridge',
    () async {
      final storage = _Storage();
      final preferences = SharedBridgePreferences(preferences: storage);
      for (final value in [
        null,
        '{broken',
        '[]',
        '{}',
        jsonEncode({...route.toJson(), 'version': 1.0}),
        jsonEncode({...route.toJson(), 'deviceB': 'radio-a'}),
        jsonEncode({...route.toJson(), 'protocolA': 'other'}),
        jsonEncode({...route.toJson(), 'channelB': -1}),
      ]) {
        storage.value = value;
        expect(await preferences.load(), isNull, reason: '$value');
      }
    },
  );
}
