import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../radio/radio_endpoint.dart';

class SavedBridge {
  const SavedBridge({
    required this.deviceA,
    required this.protocolA,
    required this.channelA,
    required this.deviceB,
    required this.protocolB,
    required this.channelB,
  });

  final String deviceA;
  final MeshProtocol protocolA;
  final int channelA;
  final String deviceB;
  final MeshProtocol protocolB;
  final int channelB;

  Map<String, Object> toJson() => {
    'version': 1,
    'deviceA': deviceA.trim().toLowerCase(),
    'protocolA': protocolA.name,
    'channelA': channelA,
    'deviceB': deviceB.trim().toLowerCase(),
    'protocolB': protocolB.name,
    'channelB': channelB,
  };

  bool matches(RadioEndpoint first, RadioEndpoint second) =>
      first.deviceId?.trim().toLowerCase() == deviceA.trim().toLowerCase() &&
      second.deviceId?.trim().toLowerCase() == deviceB.trim().toLowerCase() &&
      first.protocol == protocolA &&
      second.protocol == protocolB;
}

abstract interface class BridgePreferences {
  Future<SavedBridge?> load();
  Future<void> save(SavedBridge? bridge);
}

class MemoryBridgePreferences implements BridgePreferences {
  MemoryBridgePreferences([this.value]);
  SavedBridge? value;

  @override
  Future<SavedBridge?> load() async => value;

  @override
  Future<void> save(SavedBridge? bridge) async => value = bridge;
}

class SharedBridgePreferences implements BridgePreferences {
  SharedBridgePreferences({SharedPreferencesAsync? preferences, String? key})
    : _preferences = preferences ?? SharedPreferencesAsync(),
      _key = key ?? storageKey;

  static const storageKey = 'meshEver.bridge.v1';
  final SharedPreferencesAsync _preferences;
  final String _key;

  @override
  Future<SavedBridge?> load() async {
    try {
      final encoded = await _preferences.getString(_key);
      if (encoded == null) return null;
      final value = jsonDecode(encoded);
      if (value is! Map<String, dynamic> ||
          value['version'] is! int ||
          value['version'] != 1) {
        return null;
      }
      final a = value['deviceA'];
      final b = value['deviceB'];
      final channelA = value['channelA'];
      final channelB = value['channelB'];
      if (a is! String ||
          b is! String ||
          a.trim().isEmpty ||
          b.trim().isEmpty ||
          a.trim().toLowerCase() == b.trim().toLowerCase() ||
          channelA is! int ||
          channelA < 0 ||
          channelB is! int ||
          channelB < 0) {
        return null;
      }
      final protocolA = MeshProtocol.values
          .where((p) => p.name == value['protocolA'])
          .firstOrNull;
      final protocolB = MeshProtocol.values
          .where((p) => p.name == value['protocolB'])
          .firstOrNull;
      if (protocolA == null || protocolB == null) return null;
      return SavedBridge(
        deviceA: a,
        protocolA: protocolA,
        channelA: channelA,
        deviceB: b,
        protocolB: protocolB,
        channelB: channelB,
      );
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  @override
  Future<void> save(SavedBridge? bridge) => bridge == null
      ? _preferences.remove(_key)
      : _preferences.setString(_key, jsonEncode(bridge.toJson()));
}
