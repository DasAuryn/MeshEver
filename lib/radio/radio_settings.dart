/// Settings live only in memory and belong to one connected radio session.
/// Channel secrets and admin keys must never be written to app preferences.
class RadioSettings {
  RadioSettings({
    required this.sessionToken,
    required this.deviceId,
    required this.name,
    this.shortName,
    required List<RadioChannelSettings> channels,
    required this.lora,
    this.position,
    List<int> publicKey = const [],
    List<List<int>>? adminKeys,
    this.groups = const [],
  }) : channels = List.unmodifiable(channels),
       publicKey = List.unmodifiable(publicKey),
       adminKeys = adminKeys == null
           ? null
           : List.unmodifiable(
               adminKeys.map((key) => List<int>.unmodifiable(key)),
             );

  final Object sessionToken;
  final String deviceId;
  final String name;
  final String? shortName;
  final List<RadioChannelSettings> channels;
  final RadioLoRaSettings lora;
  final RadioPositionSettings? position;
  final List<int> publicKey;

  /// Null means this protocol/firmware does not expose admin public keys.
  final List<List<int>>? adminKeys;
  final List<RadioSettingsGroup> groups;
}

enum RadioChannelRole { disabled, primary, secondary }

class RadioChannelSettings {
  RadioChannelSettings({
    required this.index,
    required this.name,
    required List<int> key,
    this.role = RadioChannelRole.primary,
  }) : key = List.unmodifiable(key);

  final int index;
  final String name;
  final List<int> key;
  final RadioChannelRole role;
}

class RadioSettingOption {
  const RadioSettingOption(this.value, this.label);
  final int value;
  final String label;
}

/// Null optional fields are unsupported or unavailable on this radio.
/// Coordinates are radio settings; reading them never requests phone location.
class RadioPositionSettings {
  const RadioPositionSettings({
    this.gpsEnabled,
    required this.fixedPosition,
    this.latitude,
    this.longitude,
    this.altitudeMeters,
    this.smartEnabled,
    this.smartMinimumDistanceMeters,
    this.smartMinimumIntervalSeconds,
    this.broadcastIntervalSeconds,
    this.gpsUpdateIntervalSeconds,
    this.sharePosition,
  });

  /// Null means hardware GPS is unavailable or the firmware cannot report it.
  final bool? gpsEnabled;
  final bool fixedPosition;
  final double? latitude;
  final double? longitude;
  final int? altitudeMeters;
  final bool? smartEnabled;
  final int? smartMinimumDistanceMeters;
  final int? smartMinimumIntervalSeconds;
  final int? broadcastIntervalSeconds;
  final int? gpsUpdateIntervalSeconds;

  /// MeshCore advertisement location policy; null on Meshtastic.
  final bool? sharePosition;
}

class RadioLoRaSettings {
  const RadioLoRaSettings({
    this.region,
    this.regions = const [],
    this.usePreset = false,
    this.preset,
    this.presets = const [],
    required this.bandwidthKhz,
    required this.spreadingFactor,
    required this.codingRate,
    this.frequencyMhz,
    this.frequencySlot,
    this.txPower,
    this.maxTxPower,
    this.hopLimit,
    this.txEnabled,
    this.pathHashSize,
  });

  final int? region;
  final List<RadioSettingOption> regions;
  final bool usePreset;
  final int? preset;
  final List<RadioSettingOption> presets;
  final double bandwidthKhz;
  final int spreadingFactor;

  /// Denominator: 5 means 4/5.
  final int codingRate;
  final double? frequencyMhz;
  final int? frequencySlot;
  final int? txPower;
  final int? maxTxPower;
  final int? hopLimit;
  final bool? txEnabled;

  /// MeshCore flood path hash size in bytes (1..3), when reported by firmware.
  final int? pathHashSize;
}

sealed class RadioSettingsChange {
  const RadioSettingsChange({required this.sessionToken});
  final Object sessionToken;
}

class RadioNameChange extends RadioSettingsChange {
  const RadioNameChange({
    required super.sessionToken,
    required this.name,
    this.shortName,
  });
  final String name;
  final String? shortName;
}

class RadioChannelChange extends RadioSettingsChange {
  const RadioChannelChange({
    required super.sessionToken,
    required this.channel,
  });
  final RadioChannelSettings channel;
}

class RadioLoRaChange extends RadioSettingsChange {
  const RadioLoRaChange({required super.sessionToken, required this.lora});
  final RadioLoRaSettings lora;
}

class RadioPositionChange extends RadioSettingsChange {
  const RadioPositionChange({
    required super.sessionToken,
    required this.position,
  });
  final RadioPositionSettings position;
}

class RadioAdminKeysChange extends RadioSettingsChange {
  RadioAdminKeysChange({
    required super.sessionToken,
    required List<List<int>> keys,
  }) : keys = List.unmodifiable(keys.map((key) => List<int>.unmodifiable(key)));
  final List<List<int>> keys;
}

class RadioSettingsGroup {
  const RadioSettingsGroup(this.id, this.label, {this.module = false});
  final String id;
  final String label;
  final bool module;
}

enum RadioSettingsFieldKind {
  boolean,
  integer,
  decimal,
  text,
  bytes,
  choice,
  group,
}

class RadioSettingsField {
  const RadioSettingsField({
    required this.id,
    required this.label,
    required this.kind,
    this.value,
    this.description,
    this.unit,
    this.minimum,
    this.maximum,
    this.maximumBytes,
    this.sensitive = false,
    this.readOnly = false,
    this.repeated = false,
    this.options = const [],
    this.children = const [],
    this.element,
  });
  final String id;
  final String label;
  final RadioSettingsFieldKind kind;
  final Object? value;
  final String? description;
  final String? unit;
  final num? minimum;
  final num? maximum;
  final int? maximumBytes;
  final bool sensitive;
  final bool readOnly;
  final bool repeated;
  final List<RadioSettingOption> options;
  final List<RadioSettingsField> children;
  final RadioSettingsField? element;
}

class RadioSettingsDocument {
  RadioSettingsDocument({
    required this.sessionToken,
    required this.deviceId,
    required this.groupId,
    required List<RadioSettingsField> fields,
    this.firmwareVersion,
  }) : fields = List.unmodifiable(fields);
  final Object sessionToken;
  final String deviceId;
  final String groupId;
  final List<RadioSettingsField> fields;
  final String? firmwareVersion;
}

class RadioSettingsGroupChange extends RadioSettingsChange {
  RadioSettingsGroupChange({
    required super.sessionToken,
    required this.groupId,
    required Map<String, Object?> values,
  }) : values = Map.unmodifiable(values);
  final String groupId;
  final Map<String, Object?> values;
}

class RadioSettingsListEntry {
  RadioSettingsListEntry({
    this.originalIndex,
    required Map<String, Object?> values,
  }) : values = Map.unmodifiable(values);
  final int? originalIndex;
  final Map<String, Object?> values;
}

enum SettingsWriteStatus { verified, pendingReconnect }

class SettingsWriteResult {
  const SettingsWriteResult({
    required this.status,
    required this.description,
    this.settings,
    this.document,
  });
  final SettingsWriteStatus status;
  final String description;

  /// Only populated with settings actually read back from the device.
  final RadioSettings? settings;
  final RadioSettingsDocument? document;
}
