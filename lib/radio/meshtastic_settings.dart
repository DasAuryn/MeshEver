import 'dart:convert';

import '../generated/meshtastic/admin.pb.dart' as pb;
import '../generated/meshtastic/channel.pb.dart' as pb;
import '../generated/meshtastic/config.pb.dart' as pb;
import '../generated/meshtastic/mesh.pb.dart' as pb;
import 'meshtastic_admin.dart';
import 'meshtastic_settings_groups.dart';
import 'radio_settings.dart';

/// Private, connection-scoped protobuf originals. Unexposed fields and unknown
/// protobuf fields are retained, including identity material never sent to UI.
class MeshtasticSettingsSnapshot {
  MeshtasticSettingsSnapshot({
    required this.owner,
    required this.lora,
    required this.security,
    required this.position,
    required this.channels,
  });
  final pb.User owner;
  final pb.Config_LoRaConfig lora;
  final pb.Config_SecurityConfig security;
  final pb.Config_PositionConfig position;
  final List<pb.Channel> channels;

  RadioSettings toSettings(
    Object token,
    String deviceId, {
    pb.Position? localPosition,
  }) => RadioSettings(
    sessionToken: token,
    deviceId: deviceId,
    name: owner.longName,
    groups: MeshtasticSettingsGroups.catalog(),
    position: RadioPositionSettings(
      gpsEnabled:
          position.gpsMode == pb.Config_PositionConfig_GpsMode.NOT_PRESENT
          ? null
          : position.gpsMode == pb.Config_PositionConfig_GpsMode.ENABLED,
      fixedPosition: position.fixedPosition,
      latitude: localPosition?.hasLatitudeI() == true
          ? localPosition!.latitudeI / 1e7
          : null,
      longitude: localPosition?.hasLongitudeI() == true
          ? localPosition!.longitudeI / 1e7
          : null,
      altitudeMeters: localPosition?.hasAltitude() == true
          ? localPosition!.altitude
          : null,
      smartEnabled: position.positionBroadcastSmartEnabled,
      smartMinimumDistanceMeters: position.broadcastSmartMinimumDistance,
      smartMinimumIntervalSeconds: position.broadcastSmartMinimumIntervalSecs,
      broadcastIntervalSeconds: position.positionBroadcastSecs,
      gpsUpdateIntervalSeconds: position.gpsUpdateInterval,
    ),
    shortName: owner.shortName,
    publicKey: security.publicKey,
    adminKeys: security.adminKey.where((key) => key.isNotEmpty).toList(),
    channels: channels
        .map(
          (channel) => RadioChannelSettings(
            index: channel.index,
            name: channel.settings.name,
            key: channel.settings.psk,
            role: RadioChannelRole.values[channel.role.value],
          ),
        )
        .toList(),
    lora: RadioLoRaSettings(
      region: lora.region.value,
      regions: pb.Config_LoRaConfig_RegionCode.values
          .map(
            (value) => RadioSettingOption(
              value.value,
              value.name.replaceAll('_', ' '),
            ),
          )
          .toList(),
      usePreset: lora.usePreset,
      preset: lora.modemPreset.value,
      presets: pb.Config_LoRaConfig_ModemPreset.values
          .map(
            (value) => RadioSettingOption(
              value.value,
              value.name.replaceAll('_', ' '),
            ),
          )
          .toList(),
      bandwidthKhz: decodeBandwidth(lora.bandwidth),
      spreadingFactor: lora.spreadFactor,
      codingRate: lora.codingRate,
      frequencySlot: lora.channelNum,
      txPower: lora.txPower,
      hopLimit: lora.hopLimit,
      txEnabled: lora.txEnabled,
    ),
  );

  static double decodeBandwidth(int value) => switch (value) {
    31 => 31.25,
    62 => 62.5,
    200 => 203.125,
    400 => 406.25,
    800 => 812.5,
    1600 => 1625,
    _ => value.toDouble(),
  };

  static int encodeBandwidth(double value) => switch (value) {
    31.25 => 31,
    62.5 => 62,
    203.125 => 200,
    406.25 => 400,
    812.5 => 800,
    1625 => 1600,
    _ => value.truncate(),
  };
}

class MeshtasticSettings {
  MeshtasticSettings(this.admin);
  final MeshtasticAdmin admin;

  Future<MeshtasticSettingsSnapshot> read() async => MeshtasticSettingsSnapshot(
    owner: await readOwner(),
    lora: await readLora(),
    security: await readSecurity(),
    position: await readPosition(),
    channels: [
      for (var index = 0; index < 8; index++) await readChannel(index),
    ],
  );

  Future<pb.User> readOwner() async {
    final response = await admin.request(
      pb.AdminMessage(getOwnerRequest: true),
      responseMatches: (value) => value.hasGetOwnerResponse(),
    );
    return pb.User.fromBuffer(response!.getOwnerResponse.writeToBuffer());
  }

  Future<pb.Config_LoRaConfig> readLora() async {
    final response = await admin.request(
      pb.AdminMessage(getConfigRequest: pb.AdminMessage_ConfigType.LORA_CONFIG),
      responseMatches: (value) =>
          value.hasGetConfigResponse() && value.getConfigResponse.hasLora(),
    );
    return pb.Config_LoRaConfig.fromBuffer(
      response!.getConfigResponse.lora.writeToBuffer(),
    );
  }

  Future<pb.Config_SecurityConfig> readSecurity() async {
    final response = await admin.request(
      pb.AdminMessage(
        getConfigRequest: pb.AdminMessage_ConfigType.SECURITY_CONFIG,
      ),
      responseMatches: (value) =>
          value.hasGetConfigResponse() && value.getConfigResponse.hasSecurity(),
    );
    return pb.Config_SecurityConfig.fromBuffer(
      response!.getConfigResponse.security.writeToBuffer(),
    );
  }

  Future<pb.Config_PositionConfig> readPosition() async {
    final response = await admin.request(
      pb.AdminMessage(
        getConfigRequest: pb.AdminMessage_ConfigType.POSITION_CONFIG,
      ),
      responseMatches: (value) =>
          value.hasGetConfigResponse() && value.getConfigResponse.hasPosition(),
    );
    return pb.Config_PositionConfig.fromBuffer(
      response!.getConfigResponse.position.writeToBuffer(),
    );
  }

  List<pb.AdminMessage> preparePositionChanges(
    MeshtasticSettingsSnapshot before,
    RadioPositionSettings input,
    pb.Position? localPosition,
  ) {
    if (input.sharePosition != null) {
      throw ArgumentError(
        'Diese Positionsoption wird von Meshtastic nicht unterstützt.',
      );
    }
    if (input.gpsEnabled != null &&
        before.position.gpsMode ==
            pb.Config_PositionConfig_GpsMode.NOT_PRESENT) {
      throw ArgumentError('Dieses Funkgerät meldet kein verfügbares GPS.');
    }
    for (final value in [
      input.smartMinimumDistanceMeters,
      input.smartMinimumIntervalSeconds,
      input.broadcastIntervalSeconds,
      input.gpsUpdateIntervalSeconds,
    ]) {
      if (value != null && (value < 0 || value > 0xffffffff)) {
        throw ArgumentError(
          'Positionsintervalle und Mindestabstand müssen zwischen 0 und 4294967295 liegen.',
        );
      }
    }
    if (input.altitudeMeters != null &&
        (input.altitudeMeters! < -2147483648 ||
            input.altitudeMeters! > 2147483647)) {
      throw ArgumentError('Die Höhe liegt außerhalb des gültigen Bereichs.');
    }
    final config = pb.Config_PositionConfig.fromBuffer(
      before.position.writeToBuffer(),
    )..fixedPosition = input.fixedPosition;
    if (input.gpsEnabled != null) {
      config.gpsMode = input.gpsEnabled!
          ? pb.Config_PositionConfig_GpsMode.ENABLED
          : pb.Config_PositionConfig_GpsMode.DISABLED;
    }
    if (input.smartEnabled != null) {
      config.positionBroadcastSmartEnabled = input.smartEnabled!;
    }
    if (input.smartMinimumDistanceMeters != null) {
      config.broadcastSmartMinimumDistance = input.smartMinimumDistanceMeters!;
    }
    if (input.smartMinimumIntervalSeconds != null) {
      config.broadcastSmartMinimumIntervalSecs =
          input.smartMinimumIntervalSeconds!;
    }
    if (input.broadcastIntervalSeconds != null) {
      config.positionBroadcastSecs = input.broadcastIntervalSeconds!;
    }
    if (input.gpsUpdateIntervalSeconds != null) {
      config.gpsUpdateInterval = input.gpsUpdateIntervalSeconds!;
    }
    final commands = <pb.AdminMessage>[];
    if (input.fixedPosition) {
      final lat = input.latitude;
      final lon = input.longitude;
      if (lat == null ||
          lon == null ||
          !lat.isFinite ||
          !lon.isFinite ||
          lat.abs() > 90 ||
          lon.abs() > 180) {
        throw ArgumentError(
          'Für eine feste Position sind gültige Breiten- und Längengrade erforderlich.',
        );
      }
      final fixed = localPosition == null
          ? pb.Position()
          : pb.Position.fromBuffer(localPosition.writeToBuffer());
      fixed.latitudeI = (lat * 1e7).round();
      fixed.longitudeI = (lon * 1e7).round();
      fixed.locationSource = pb.Position_LocSource.LOC_MANUAL;
      if (input.altitudeMeters != null) fixed.altitude = input.altitudeMeters!;
      if (!before.position.fixedPosition ||
          !sameCoordinates(localPosition, fixed)) {
        commands.add(pb.AdminMessage(setFixedPosition: fixed));
      }
    } else if (before.position.fixedPosition) {
      commands.add(pb.AdminMessage(removeFixedPosition: true));
    }
    // The set/remove commands already change fixed_position. Only send a
    // Config mutation (which can reboot firmware) when other fields differ.
    final afterFixedCommand = pb.Config_PositionConfig.fromBuffer(
      before.position.writeToBuffer(),
    )..fixedPosition = input.fixedPosition;
    if (!_bytesEqual(
      afterFixedCommand.writeToBuffer(),
      config.writeToBuffer(),
    )) {
      commands.add(pb.AdminMessage(setConfig: pb.Config(position: config)));
    }
    return commands;
  }

  static bool sameCoordinates(pb.Position? actual, pb.Position expected) =>
      actual != null &&
      actual.hasLatitudeI() &&
      actual.hasLongitudeI() &&
      actual.latitudeI == expected.latitudeI &&
      actual.longitudeI == expected.longitudeI &&
      (!expected.hasAltitude() ||
          (actual.hasAltitude() && actual.altitude == expected.altitude));

  Future<pb.Channel> readChannel(int index) async {
    final response = await admin.request(
      pb.AdminMessage(getChannelRequest: index + 1),
      responseMatches: (value) =>
          value.hasGetChannelResponse() &&
          value.getChannelResponse.index == index,
    );
    return pb.Channel.fromBuffer(response!.getChannelResponse.writeToBuffer());
  }

  /// Downloaded protobufs are copied rather than recreated so hidden fields and
  /// identity secrets retain their device-provided value.
  pb.AdminMessage prepareChange(
    MeshtasticSettingsSnapshot before,
    RadioSettingsChange change,
  ) {
    switch (change) {
      case RadioSettingsGroupChange():
        throw StateError(
          'Diese Einstellungsgruppe benötigt eine eigene bestätigte Befehlsfolge.',
        );
      case RadioPositionChange():
        throw StateError(
          'Positionsänderungen benötigen eine bestätigte Befehlsfolge.',
        );
      case RadioNameChange():
        _checkName(change.name, 39, 'Name', allowEmpty: false);
        if (change.shortName != null) {
          _checkName(change.shortName!, 4, 'Kurzname', allowEmpty: false);
        }
        final owner = pb.User.fromBuffer(before.owner.writeToBuffer())
          ..longName = change.name;
        if (change.shortName != null) owner.shortName = change.shortName!;
        return pb.AdminMessage(setOwner: owner);
      case RadioChannelChange():
        final input = change.channel;
        if (input.index < 0 || input.index >= 8) {
          throw ArgumentError('Meshtastic hat Kanalplätze 0 bis 7.');
        }
        _checkName(input.name, 11, 'Kanalname');
        if (![0, 1, 16, 32].contains(input.key.length) ||
            input.key.any((byte) => byte < 0 || byte > 255)) {
          throw ArgumentError(
            'Der Kanalschlüssel muss 0, 1, 16 oder 32 Bytes haben.',
          );
        }
        final old = before.channels.firstWhere(
          (value) => value.index == input.index,
        );
        if (old.role == pb.Channel_Role.PRIMARY &&
            input.role != RadioChannelRole.primary) {
          throw ArgumentError(
            'Zuerst einen anderen Kanal als Primärkanal wählen.',
          );
        }
        final channel = pb.Channel.fromBuffer(old.writeToBuffer())
          ..role = pb.Channel_Role.valueOf(input.role.index)!;
        channel.settings =
            pb.ChannelSettings.fromBuffer(old.settings.writeToBuffer())
              ..name = input.name
              ..psk = input.key;
        return pb.AdminMessage(setChannel: channel);
      case RadioLoRaChange():
        final input = change.lora;
        final region = pb.Config_LoRaConfig_RegionCode.valueOf(
          input.region ?? -1,
        );
        final preset = pb.Config_LoRaConfig_ModemPreset.valueOf(
          input.preset ?? -1,
        );
        if (region == null || (input.usePreset && preset == null)) {
          throw ArgumentError('Ungültige Region oder ungültiges Modem-Preset.');
        }
        if (!input.usePreset &&
            ((input.bandwidthKhz !=
                        MeshtasticSettingsSnapshot.decodeBandwidth(
                          before.lora.bandwidth,
                        ) &&
                    !const [
                      20.0,
                      31.25,
                      62.5,
                      125.0,
                      203.125,
                      250.0,
                      406.25,
                      500.0,
                      812.5,
                      1625.0,
                    ].contains(input.bandwidthKhz)) ||
                input.spreadingFactor < 5 ||
                input.spreadingFactor > 12 ||
                input.codingRate < 5 ||
                input.codingRate > 8)) {
          throw ArgumentError(
            'Ungültige Bandbreite, Spreizfaktor oder Coderate.',
          );
        }
        if (input.frequencySlot != null &&
                (input.frequencySlot! < 0 || input.frequencySlot! > 65535) ||
            input.txPower != null &&
                input.txPower != before.lora.txPower &&
                (input.txPower! < 0 || input.txPower! > 30) ||
            input.hopLimit != null &&
                (input.hopLimit! < 0 || input.hopLimit! > 7)) {
          throw ArgumentError(
            'Frequenzplatz, Sendeleistung oder Hop-Limit ist ungültig.',
          );
        }
        final lora =
            pb.Config_LoRaConfig.fromBuffer(before.lora.writeToBuffer())
              ..region = region
              ..usePreset = input.usePreset;
        if (input.usePreset) {
          lora.modemPreset = preset!;
        } else {
          lora.bandwidth = MeshtasticSettingsSnapshot.encodeBandwidth(
            input.bandwidthKhz,
          );
          lora.spreadFactor = input.spreadingFactor;
          lora.codingRate = input.codingRate;
        }
        if (input.frequencySlot != null) lora.channelNum = input.frequencySlot!;
        if (input.txPower != null) lora.txPower = input.txPower!;
        if (input.hopLimit != null) lora.hopLimit = input.hopLimit!;
        if (input.txEnabled != null) lora.txEnabled = input.txEnabled!;
        return pb.AdminMessage(setConfig: pb.Config(lora: lora));
      case RadioAdminKeysChange():
        if (before.security.privateKey.length != 32) {
          throw StateError(
            'Das Gerät liefert seine bestehende Geräteidentität nicht vollständig. Admin-Schlüssel können deshalb nicht sicher geändert werden.',
          );
        }
        if (change.keys.length > 3 ||
            change.keys.any(
              (key) =>
                  key.length != 32 || key.any((byte) => byte < 0 || byte > 255),
            )) {
          throw ArgumentError(
            'Bis zu drei Admin-Schlüssel mit jeweils 32 Bytes sind erlaubt.',
          );
        }
        if (change.keys.map(base64Encode).toSet().length !=
            change.keys.length) {
          throw ArgumentError(
            'Admin-Schlüssel dürfen nicht doppelt vorkommen.',
          );
        }
        if (before.security.isManaged && change.keys.isEmpty) {
          throw ArgumentError(
            'Ein verwaltetes Gerät benötigt mindestens einen Admin-Schlüssel.',
          );
        }
        final security = pb.Config_SecurityConfig.fromBuffer(
          before.security.writeToBuffer(),
        );
        security.adminKey
          ..clear()
          ..addAll(change.keys);
        return pb.AdminMessage(setConfig: pb.Config(security: security));
    }
  }

  bool matches(MeshtasticSettingsSnapshot actual, pb.AdminMessage intended) {
    if (intended.hasSetOwner()) {
      return actual.owner.longName == intended.setOwner.longName &&
          actual.owner.shortName == intended.setOwner.shortName;
    }
    if (intended.hasSetChannel()) {
      final expected = intended.setChannel;
      final channel = actual.channels.firstWhere(
        (value) => value.index == expected.index,
      );
      return channel.role == expected.role &&
          channel.settings.name == expected.settings.name &&
          _bytesEqual(channel.settings.psk, expected.settings.psk);
    }
    if (intended.hasSetFixedPosition()) return actual.position.fixedPosition;
    if (intended.hasRemoveFixedPosition()) {
      return !actual.position.fixedPosition;
    }
    if (intended.setConfig.hasPosition()) {
      final expected = intended.setConfig.position;
      return actual.position.gpsMode == expected.gpsMode &&
          actual.position.fixedPosition == expected.fixedPosition &&
          actual.position.positionBroadcastSmartEnabled ==
              expected.positionBroadcastSmartEnabled &&
          actual.position.broadcastSmartMinimumDistance ==
              expected.broadcastSmartMinimumDistance &&
          actual.position.broadcastSmartMinimumIntervalSecs ==
              expected.broadcastSmartMinimumIntervalSecs &&
          actual.position.positionBroadcastSecs ==
              expected.positionBroadcastSecs &&
          actual.position.gpsUpdateInterval == expected.gpsUpdateInterval;
    }
    if (intended.setConfig.hasSecurity()) {
      final expected = intended.setConfig.security.adminKey;
      return expected.length == actual.security.adminKey.length &&
          List.generate(
            expected.length,
            (index) =>
                _bytesEqual(expected[index], actual.security.adminKey[index]),
          ).every((value) => value);
    }
    final expected = intended.setConfig.lora;
    final lora = actual.lora;
    return lora.region == expected.region &&
        lora.usePreset == expected.usePreset &&
        (lora.usePreset
            ? lora.modemPreset == expected.modemPreset
            : lora.bandwidth == expected.bandwidth &&
                  lora.spreadFactor == expected.spreadFactor &&
                  lora.codingRate == expected.codingRate) &&
        lora.channelNum == expected.channelNum &&
        lora.txPower == expected.txPower &&
        lora.hopLimit == expected.hopLimit &&
        lora.txEnabled == expected.txEnabled;
  }

  static bool _bytesEqual(List<int> a, List<int> b) =>
      a.length == b.length &&
      List.generate(
        a.length,
        (index) => a[index] == b[index],
      ).every((value) => value);

  static void _checkName(
    String value,
    int maximum,
    String label, {
    bool allowEmpty = true,
  }) {
    if ((!allowEmpty && value.trim().isEmpty) ||
        utf8.encode(value).length > maximum ||
        value.runes.any((value) => value < 32 || value == 127)) {
      throw ArgumentError(
        '$label muss ${allowEmpty ? "0" : "1"}–$maximum UTF-8-Bytes ohne Steuerzeichen haben.',
      );
    }
  }
}
