import 'dart:convert';

import 'package:protobuf/protobuf.dart';

import '../generated/meshtastic/admin.pb.dart' as pb;
import '../generated/meshtastic/channel.pb.dart' as pb;
import '../generated/meshtastic/config.pb.dart' as pb;
import '../generated/meshtastic/mesh.pb.dart' as pb;
import '../generated/meshtastic/module_config.pb.dart' as pb;
import 'meshtastic_admin.dart';
import 'protobuf_settings_fields.dart';
import 'radio_settings.dart';

class MeshtasticSettingsGroups {
  MeshtasticSettingsGroups(this.admin, {this.firmwareVersion});
  final MeshtasticAdmin admin;
  final String? firmwareVersion;

  static List<RadioSettingsGroup> catalog() => [
    const RadioSettingsGroup('owner', 'User'),
    for (final entry in pb.AdminMessage_ConfigType.values)
      if (entry != pb.AdminMessage_ConfigType.SESSIONKEY_CONFIG)
        RadioSettingsGroup('config:${entry.value}', entry.name),
    for (final entry in pb.AdminMessage_ModuleConfigType.values)
      RadioSettingsGroup('module:${entry.value}', entry.name, module: true),
    const RadioSettingsGroup('cannedMessages', 'Canned messages', module: true),
    const RadioSettingsGroup('ringtone', 'Ringtone', module: true),
    for (var index = 0; index < 8; index++)
      RadioSettingsGroup('channel:$index', 'Channel $index'),
  ];

  Future<MeshtasticSettingsGroupSnapshot> read(String id) async {
    if (!catalog().any((group) => group.id == id)) {
      throw ArgumentError('Unbekannte Meshtastic-Einstellungsgruppe.');
    }
    if (id == 'cannedMessages' || id == 'ringtone') {
      final canned = id == 'cannedMessages';
      final response = await admin.request(
        canned
            ? pb.AdminMessage(getCannedMessageModuleMessagesRequest: true)
            : pb.AdminMessage(getRingtoneRequest: true),
        responseMatches: (value) => canned
            ? value.hasGetCannedMessageModuleMessagesResponse()
            : value.hasGetRingtoneResponse(),
      );
      return MeshtasticSettingsGroupSnapshot(
        id: id,
        text: canned
            ? response!.getCannedMessageModuleMessagesResponse
            : response!.getRingtoneResponse,
      );
    }
    if (id == 'owner') {
      final response = await admin.request(
        pb.AdminMessage(getOwnerRequest: true),
        responseMatches: (value) => value.hasGetOwnerResponse(),
      );
      return MeshtasticSettingsGroupSnapshot(
        id: id,
        message: response!.getOwnerResponse.deepCopy(),
      );
    }
    if (id.startsWith('channel:')) {
      final index = int.parse(id.split(':')[1]);
      final response = await admin.request(
        pb.AdminMessage(getChannelRequest: index + 1),
        responseMatches: (value) =>
            value.hasGetChannelResponse() &&
            value.getChannelResponse.index == index,
      );
      return MeshtasticSettingsGroupSnapshot(
        id: id,
        message: response!.getChannelResponse.deepCopy(),
      );
    }
    final module = id.startsWith('module:');
    final type = int.parse(id.split(':')[1]);
    final tag = type + 1;
    if (!module && type == 9) {
      final response = await admin.request(
        pb.AdminMessage(getUiConfigRequest: true),
        responseMatches: (value) => value.hasGetUiConfigResponse(),
      );
      return MeshtasticSettingsGroupSnapshot(
        id: id,
        message: response!.getUiConfigResponse.deepCopy(),
        payloadTag: tag,
      );
    }
    final response = await admin.request(
      module
          ? pb.AdminMessage(
              getModuleConfigRequest: pb.AdminMessage_ModuleConfigType.valueOf(
                type,
              )!,
            )
          : pb.AdminMessage(
              getConfigRequest: pb.AdminMessage_ConfigType.valueOf(type)!,
            ),
      responseMatches: (value) => module
          ? value.hasGetModuleConfigResponse() &&
                value.getModuleConfigResponse.hasField(tag)
          : value.hasGetConfigResponse() &&
                value.getConfigResponse.hasField(tag),
    );
    final container = module
        ? response!.getModuleConfigResponse
        : response!.getConfigResponse;
    return MeshtasticSettingsGroupSnapshot(
      id: id,
      message: (container.getField(tag) as GeneratedMessage).deepCopy(),
      payloadTag: tag,
    );
  }

  pb.AdminMessage prepare(
    MeshtasticSettingsGroupSnapshot before,
    RadioSettingsGroupChange change,
  ) {
    if (before.id != change.groupId) {
      throw ArgumentError('Die Einstellungsgruppe hat sich geändert.');
    }
    if (before.text != null) {
      if (change.values.keys.any((key) => key != 'value') ||
          change.values['value'] is! String) {
        throw ArgumentError('Ungültiger Textwert.');
      }
      final text = change.values['value']! as String;
      if (text.contains('\u0000') || utf8.encode(text).length > 200) {
        throw ArgumentError('Der Text darf höchstens 200 UTF-8-Bytes haben.');
      }
      return before.id == 'cannedMessages'
          ? pb.AdminMessage(setCannedMessageModuleMessages: text)
          : pb.AdminMessage(setRingtoneMessage: text);
    }
    if (before.message is pb.Config_SecurityConfig &&
        (before.message! as pb.Config_SecurityConfig).privateKey.length != 32) {
      throw StateError(
        'Die bestehende Geräteidentität wird nicht vollständig gemeldet; Sicherheitseinstellungen können nicht sicher geändert werden.',
      );
    }
    final updated = ProtobufSettingsFields.apply(
      before.message!,
      change.values,
      firmwareVersion: firmwareVersion,
    );
    if (before.id == 'owner') {
      final owner = updated as pb.User;
      if (utf8.encode(owner.longName).length > 39 ||
          utf8.encode(owner.shortName).length > 4) {
        throw ArgumentError(
          'Gerätenamen überschreiten die zulässige UTF-8-Länge.',
        );
      }
      return pb.AdminMessage(setOwner: owner);
    }
    if (before.id.startsWith('channel:')) {
      final channel = updated as pb.Channel;
      if (channel.index != (before.message! as pb.Channel).index ||
          !const [0, 1, 16, 32].contains(channel.settings.psk.length) ||
          utf8.encode(channel.settings.name).length > 11) {
        throw ArgumentError('Ungültige Kanaleinstellungen.');
      }
      if ((before.message! as pb.Channel).role == pb.Channel_Role.PRIMARY &&
          channel.role != pb.Channel_Role.PRIMARY) {
        throw ArgumentError(
          'Zuerst einen anderen Kanal als Primärkanal wählen.',
        );
      }
      return pb.AdminMessage(setChannel: channel);
    }
    if (updated is pb.Config_SecurityConfig &&
        updated.isManaged &&
        updated.adminKey.isEmpty) {
      throw ArgumentError(
        'Ein verwaltetes Gerät benötigt mindestens einen Admin-Schlüssel.',
      );
    }
    if (before.id.startsWith('module:')) {
      return pb.AdminMessage(
        setModuleConfig: pb.ModuleConfig()
          ..setField(before.payloadTag!, updated),
      );
    }
    if (before.id == 'config:9') {
      return pb.AdminMessage()..setField(46, updated);
    }
    return pb.AdminMessage(
      setConfig: pb.Config()..setField(before.payloadTag!, updated),
    );
  }

  bool matches(
    MeshtasticSettingsGroupSnapshot actual,
    pb.AdminMessage intended,
    Iterable<String> changed,
  ) {
    if (actual.text != null) {
      return actual.text ==
          (actual.id == 'cannedMessages'
              ? intended.setCannedMessageModuleMessages
              : intended.setRingtoneMessage);
    }
    final GeneratedMessage expected;
    if (actual.id == 'owner') {
      expected = intended.setOwner;
    } else if (actual.id.startsWith('channel:')) {
      expected = intended.setChannel;
    } else {
      if (actual.id == 'config:9') {
        return ProtobufSettingsFields.matches(
          actual.message!,
          intended.storeUiConfig,
          changed,
        );
      }
      expected =
          (actual.id.startsWith('module:')
                      ? intended.setModuleConfig
                      : intended.setConfig)
                  .getField(actual.payloadTag!)
              as GeneratedMessage;
    }
    return ProtobufSettingsFields.matches(actual.message!, expected, changed);
  }
}

class MeshtasticSettingsGroupSnapshot {
  const MeshtasticSettingsGroupSnapshot({
    required this.id,
    this.message,
    this.payloadTag,
    this.text,
  });
  final String id;
  final GeneratedMessage? message;
  final int? payloadTag;
  final String? text;

  RadioSettingsDocument document(
    Object token,
    String deviceId, {
    String? firmwareVersion,
  }) => RadioSettingsDocument(
    sessionToken: token,
    deviceId: deviceId,
    groupId: id,
    firmwareVersion: firmwareVersion,
    fields: message == null
        ? [
            RadioSettingsField(
              id: 'value',
              label: id == 'cannedMessages' ? 'Messages' : 'RTTTL',
              kind: RadioSettingsFieldKind.text,
              value: text,
              maximumBytes: 200,
            ),
          ]
        : ProtobufSettingsFields.describe(
            message!,
            firmwareVersion: firmwareVersion,
          ),
  );
}
