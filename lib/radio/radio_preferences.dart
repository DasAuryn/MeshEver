import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'radio_endpoint.dart';

/// Only the device selection and reconnect preference survive app restarts.
@immutable
class SavedRadio {
  const SavedRadio({
    required this.slotIndex,
    required this.protocol,
    required this.deviceId,
    required this.name,
    required this.autoReconnect,
  });

  final int slotIndex;
  final MeshProtocol protocol;
  final String deviceId;
  final String name;
  final bool autoReconnect;
}

abstract interface class RadioPreferences {
  Future<List<SavedRadio>> load();
  Future<void> save(List<SavedRadio> devices);
}

class MemoryRadioPreferences implements RadioPreferences {
  MemoryRadioPreferences([List<SavedRadio> initial = const []])
    : _devices = _validatedDevices(initial);

  List<SavedRadio> _devices;

  @override
  Future<List<SavedRadio>> load() async => _devices;

  @override
  Future<void> save(List<SavedRadio> devices) async {
    _devices = _validatedDevices(devices);
  }
}

/// Uses UserDefaults on iOS, without persisting PINs, keys, nodes or messages.
class SharedRadioPreferences implements RadioPreferences {
  SharedRadioPreferences({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const storageKey = 'meshEver.radios.v1';
  final SharedPreferencesAsync _preferences;

  @override
  Future<List<SavedRadio>> load() async {
    final String? encoded;
    try {
      encoded = await _preferences.getString(storageKey);
    } on TypeError {
      // A value of another storage type is malformed configuration as well.
      return const [];
    }
    if (encoded == null) return const [];

    final Object? document;
    try {
      document = jsonDecode(encoded);
    } on FormatException {
      return const [];
    }
    if (document is! Map<String, dynamic> ||
        document['version'] is! int ||
        document['version'] != 1 ||
        document['devices'] is! List) {
      return const [];
    }

    final devices = <SavedRadio>[];
    final slots = <int>{};
    final ids = <String>{};
    for (final value in document['devices'] as List) {
      final device = _decodeRadio(value);
      if (device == null ||
          slots.contains(device.slotIndex) ||
          ids.contains(_identity(device.deviceId))) {
        continue;
      }
      slots.add(device.slotIndex);
      ids.add(_identity(device.deviceId));
      devices.add(device);
      if (devices.length == 3) break;
    }
    return List.unmodifiable(devices);
  }

  @override
  Future<void> save(List<SavedRadio> devices) async {
    final validated = _validatedDevices(devices);
    final encoded = jsonEncode({
      'version': 1,
      'devices': [
        for (final device in validated)
          {
            'slotIndex': device.slotIndex,
            'protocol': device.protocol.name,
            'deviceId': device.deviceId,
            'name': device.name,
            'autoReconnect': device.autoReconnect,
          },
      ],
    });
    await _preferences.setString(storageKey, encoded);
  }
}

SavedRadio? _decodeRadio(Object? value) {
  if (value is! Map<String, dynamic>) return null;
  final slot = value['slotIndex'];
  final id = value['deviceId'];
  final name = value['name'];
  final autoReconnect = value['autoReconnect'];
  if (slot is! int ||
      slot < 0 ||
      slot > 2 ||
      id is! String ||
      id.trim().isEmpty ||
      name is! String ||
      autoReconnect is! bool) {
    return null;
  }
  final protocol = switch (value['protocol']) {
    'meshtastic' => MeshProtocol.meshtastic,
    'meshcore' => MeshProtocol.meshcore,
    _ => null,
  };
  if (protocol == null) return null;
  return SavedRadio(
    slotIndex: slot,
    protocol: protocol,
    deviceId: id,
    name: name,
    autoReconnect: autoReconnect,
  );
}

String _identity(String deviceId) => deviceId.trim().toLowerCase();

List<SavedRadio> _validatedDevices(List<SavedRadio> devices) {
  final slots = <int>{};
  final ids = <String>{};
  for (final device in devices) {
    if (device.slotIndex < 0 || device.slotIndex > 2) {
      throw ArgumentError.value(
        device.slotIndex,
        'slotIndex',
        'Must be 0, 1 or 2',
      );
    }
    if (device.deviceId.trim().isEmpty) {
      throw ArgumentError.value(
        device.deviceId,
        'deviceId',
        'Must not be empty',
      );
    }
    if (!slots.add(device.slotIndex)) {
      throw ArgumentError('A radio slot can only be saved once.');
    }
    if (!ids.add(_identity(device.deviceId))) {
      throw ArgumentError('A device can only be saved in one radio slot.');
    }
  }
  return List.unmodifiable(devices);
}
