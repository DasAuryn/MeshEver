import 'dart:convert';
import 'dart:typed_data';

import 'meshcore_protocol.dart';
import 'radio_settings.dart';

abstract final class MeshCoreSettingsGroups {
  static List<RadioSettingsGroup> catalog(MeshCoreDeviceInfo info) => [
    const RadioSettingsGroup('other', 'Other parameters'),
    const RadioSettingsGroup('tuning', 'Radio timing'),
    const RadioSettingsGroup('autoAdd', 'Automatic contacts'),
    const RadioSettingsGroup('custom', 'Device and sensor options'),
    if (info.repeatEnabled != null)
      const RadioSettingsGroup('repeater', 'Repeater mode'),
    if (info.protocolVersion >= 12)
      const RadioSettingsGroup('scope', 'Flood scope'),
    if (info.blePin != null) const RadioSettingsGroup('pin', 'Bluetooth PIN'),
  ];

  static RadioSettingsDocument document({
    required String id,
    required Object token,
    required String deviceId,
    required MeshCoreDeviceInfo info,
    required List<int> frame,
  }) {
    final fields = <RadioSettingsField>[];
    RadioSettingsField number(
      String id,
      String label,
      num value,
      num min,
      num max,
    ) => RadioSettingsField(
      id: id,
      label: label,
      kind: RadioSettingsFieldKind.decimal,
      value: value,
      minimum: min,
      maximum: max,
    );
    RadioSettingsField choice(String id, String label, int value) =>
        RadioSettingsField(
          id: id,
          label: label,
          kind: RadioSettingsFieldKind.choice,
          value: value,
          options: const [
            RadioSettingOption(0, 'Deny'),
            RadioSettingOption(1, 'Selected contacts'),
            RadioSettingOption(2, 'Everyone'),
          ],
        );
    switch (id) {
      case 'other':
        final self = MeshCoreProtocol.parseSelfInfo(frame);
        fields.addAll([
          RadioSettingsField(
            id: 'autoAdd',
            label: 'Automatically add contacts',
            kind: RadioSettingsFieldKind.boolean,
            value: self.manualAddContacts & 1 == 0,
          ),
          RadioSettingsField(
            id: 'sharePosition',
            label: 'Share advertisement position',
            kind: RadioSettingsFieldKind.boolean,
            value: self.advertLocationPolicy != 0,
          ),
          if (info.protocolVersion >= 5) ...[
            choice(
              'telemetryBase',
              'Battery telemetry requests',
              self.telemetryModes & 3,
            ),
            choice(
              'telemetryLocation',
              'Location telemetry requests',
              (self.telemetryModes >> 2) & 3,
            ),
            choice(
              'telemetryEnvironment',
              'Environment telemetry requests',
              (self.telemetryModes >> 4) & 3,
            ),
          ],
          if (info.protocolVersion >= 7)
            RadioSettingsField(
              id: 'multiAcks',
              label: 'Additional acknowledgements',
              kind: RadioSettingsFieldKind.integer,
              value: self.multiAcks,
              minimum: 0,
              maximum: 255,
            ),
        ]);
      case 'tuning':
        require(frame, 0x17, 9);
        fields.addAll([
          number('rxDelay', 'RX delay base', uint32(frame, 1) / 1000, 0, 20),
          number(
            'airtimeFactor',
            'Airtime factor',
            uint32(frame, 5) / 1000,
            0,
            9,
          ),
        ]);
      case 'autoAdd':
        require(frame, 0x19, 2);
        final flags = frame[1];
        fields.addAll([
          for (final (id, label, bit) in const [
            ('overwrite', 'Overwrite oldest contact when full', 1),
            ('chat', 'Companions', 2),
            ('repeater', 'Repeaters', 4),
            ('room', 'Room servers', 8),
            ('sensor', 'Sensors', 16),
          ])
            RadioSettingsField(
              id: id,
              label: label,
              kind: RadioSettingsFieldKind.boolean,
              value: flags & bit != 0,
            ),
          if (frame.length >= 3)
            RadioSettingsField(
              id: 'maxHops',
              label: 'Maximum advertisement hops',
              kind: RadioSettingsFieldKind.integer,
              value: frame[2],
              minimum: 0,
              maximum: 64,
            ),
        ]);
      case 'custom':
        final values = customVariables(frame);
        fields.addAll([
          for (final entry in values.entries)
            RadioSettingsField(
              id: entry.key,
              label: entry.key,
              value: entry.value,
              kind: entry.key == 'gps'
                  ? RadioSettingsFieldKind.boolean
                  : num.tryParse(entry.value) == null
                  ? RadioSettingsFieldKind.text
                  : RadioSettingsFieldKind.decimal,
              minimum: entry.key == 'gps_interval' ? 0 : null,
              maximum: entry.key == 'gps_interval' ? 86400 : null,
            ),
        ]);
        fields.replaceRange(0, fields.length, [
          for (final field in fields)
            if (field.id == 'gps' && const ['0', '1'].contains(field.value))
              RadioSettingsField(
                id: field.id,
                label: 'GPS enabled',
                kind: RadioSettingsFieldKind.boolean,
                value: field.value == '1',
              )
            else if (field.id == 'gps')
              RadioSettingsField(
                id: field.id,
                label: field.label,
                kind: RadioSettingsFieldKind.text,
                value: field.value,
                readOnly: true,
              )
            else
              field,
        ]);
      case 'repeater':
        if (info.repeatEnabled == null) {
          throw UnsupportedError('Die Firmware meldet keinen Repeater-Modus.');
        }
        fields.add(
          RadioSettingsField(
            id: 'enabled',
            label: 'Repeat mesh traffic',
            kind: RadioSettingsFieldKind.boolean,
            value: info.repeatEnabled,
          ),
        );
      case 'scope':
        require(frame, 0x1c, 1);
        if (frame.length != 1 && frame.length != 48) {
          throw const FormatException('Ungültige Flood-Scope-Antwort.');
        }
        fields.addAll([
          RadioSettingsField(
            id: 'name',
            label: 'Scope name',
            kind: RadioSettingsFieldKind.text,
            value: frame.length == 1 ? '' : string(frame.sublist(1, 32)),
            maximumBytes: 30,
          ),
          RadioSettingsField(
            id: 'key',
            label: 'Scope key (Base64)',
            kind: RadioSettingsFieldKind.bytes,
            value: frame.length == 1 ? '' : base64Encode(frame.sublist(32, 48)),
            sensitive: true,
          ),
        ]);
      case 'pin':
        fields.add(
          RadioSettingsField(
            id: 'pin',
            label: 'Bluetooth PIN',
            kind: RadioSettingsFieldKind.integer,
            value: info.blePin,
            minimum: 0,
            maximum: 999999,
            sensitive: true,
          ),
        );
      default:
        throw ArgumentError('Unbekannte MeshCore-Einstellungsgruppe.');
    }
    return RadioSettingsDocument(
      sessionToken: token,
      deviceId: deviceId,
      groupId: id,
      fields: fields,
      firmwareVersion: info.firmwareVersion,
    );
  }

  static Map<String, String> customVariables(List<int> frame) {
    require(frame, MeshCoreProtocol.customVars, 1);
    final output = <String, String>{};
    final text = string(frame.sublist(1));
    for (final item in text.split(',')) {
      if (item.isEmpty) continue;
      final separator = item.indexOf(':');
      if (separator <= 0) {
        throw const FormatException('Ungültige Geräteoptionen.');
      }
      final name = item.substring(0, separator);
      if (output.containsKey(name)) {
        throw const FormatException('Doppelte Geräteoption.');
      }
      output[name] = item.substring(separator + 1);
    }
    return output;
  }

  static List<List<int>> prepare(
    RadioSettingsDocument before,
    Map<String, Object?> changes,
    List<int> sourceFrame,
  ) {
    final available = {for (final field in before.fields) field.id: field};
    final values = {for (final field in before.fields) field.id: field.value};
    for (final entry in changes.entries) {
      final field = available[entry.key];
      if (field == null || field.readOnly) {
        throw ArgumentError('Diese Einstellung ist nicht verfügbar.');
      }
      if (field.kind == RadioSettingsFieldKind.boolean) {
        if (entry.value is! bool) {
          throw ArgumentError('Ungültiger Schalterwert.');
        }
      } else if (field.kind == RadioSettingsFieldKind.integer ||
          field.kind == RadioSettingsFieldKind.choice) {
        final number = int.tryParse('${entry.value}');
        if (number == null ||
            field.minimum != null && number < field.minimum! ||
            field.maximum != null && number > field.maximum! ||
            field.options.isNotEmpty &&
                !field.options.any((option) => option.value == number)) {
          throw ArgumentError('Ungültiger Zahlenwert.');
        }
        values[entry.key] = number;
        continue;
      } else if (field.kind == RadioSettingsFieldKind.decimal) {
        final number = double.tryParse('${entry.value}'.replaceAll(',', '.'));
        if (number == null ||
            !number.isFinite ||
            field.minimum != null && number < field.minimum! ||
            field.maximum != null && number > field.maximum!) {
          throw ArgumentError('Ungültiger Zahlenwert.');
        }
        values[entry.key] = number;
        continue;
      } else if (entry.value is! String ||
          (entry.value! as String).contains('\u0000')) {
        throw ArgumentError('Ungültiger Textwert.');
      }
      values[entry.key] = entry.value;
    }
    if (changes.isEmpty) return [];
    switch (before.groupId) {
      case 'other':
        final self = MeshCoreProtocol.parseSelfInfo(sourceFrame);
        final manual =
            (self.manualAddContacts & 0xfe) |
            (values['autoAdd'] == true ? 0 : 1);
        final telemetry =
            (self.telemetryModes & 0xc0) |
            ((values['telemetryBase'] as int?) ?? (self.telemetryModes & 3)) |
            (((values['telemetryLocation'] as int?) ??
                    ((self.telemetryModes >> 2) & 3)) <<
                2) |
            (((values['telemetryEnvironment'] as int?) ??
                    ((self.telemetryModes >> 4) & 3)) <<
                4);
        return [
          [
            0x26,
            manual,
            telemetry,
            changes.containsKey('sharePosition')
                ? values['sharePosition'] == true
                      ? 1
                      : 0
                : self.advertLocationPolicy,
            (values['multiAcks'] as int?) ?? self.multiAcks,
          ],
        ];
      case 'tuning':
        return [
          [
            0x15,
            ...encodeUint32(((values['rxDelay'] as num) * 1000).round()),
            ...encodeUint32(((values['airtimeFactor'] as num) * 1000).round()),
          ],
        ];
      case 'autoAdd':
        var flags = sourceFrame[1] & 0xe0;
        for (final (name, bit) in const [
          ('overwrite', 1),
          ('chat', 2),
          ('repeater', 4),
          ('room', 8),
          ('sensor', 16),
        ]) {
          if (values[name] == true) flags |= bit;
        }
        return [
          [
            0x3a,
            flags,
            if (values['maxHops'] != null) values['maxHops']! as int,
          ],
        ];
      case 'custom':
        return [
          for (final entry in changes.entries)
            [
              0x29,
              ...utf8.encode(
                '${entry.key}:${values[entry.key] is bool
                    ? values[entry.key] == true
                          ? 1
                          : 0
                    : values[entry.key]}',
              ),
            ],
        ];
      case 'scope':
        final name = values['name'] as String;
        final key = base64Decode(values['key'] as String);
        if (name.isEmpty && key.isEmpty) {
          return [
            [0x3f],
          ];
        }
        if (name.isEmpty || utf8.encode(name).length > 30 || key.length != 16) {
          throw ArgumentError(
            'Flood-Scope benötigt einen Namen bis 30 UTF-8-Bytes und einen 16-Byte-Schlüssel.',
          );
        }
        final bytes = utf8.encode(name);
        return [
          [0x3f, ...bytes, ...List.filled(31 - bytes.length, 0), ...key],
        ];
      case 'pin':
        final pin = values['pin'] as int;
        if (pin != 0 && (pin < 100000 || pin > 999999)) {
          throw ArgumentError(
            'Der PIN muss 0 oder eine sechsstellige Zahl sein.',
          );
        }
        return [
          [0x25, ...encodeUint32(pin)],
        ];
      case 'repeater':
        return [];
      default:
        throw ArgumentError('Unbekannte MeshCore-Einstellungsgruppe.');
    }
  }

  static bool matches(
    RadioSettingsDocument actual,
    Map<String, Object?> changes,
  ) => changes.entries.every((entry) {
    final field = actual.fields
        .where((field) => field.id == entry.key)
        .firstOrNull;
    if (field == null) return false;
    if (field.kind == RadioSettingsFieldKind.decimal) {
      final target = double.tryParse('${entry.value}'.replaceAll(',', '.'));
      final got = double.tryParse('${field.value}');
      return target != null && got != null && (target - got).abs() <= 0.0011;
    }
    if (field.kind == RadioSettingsFieldKind.integer ||
        field.kind == RadioSettingsFieldKind.choice) {
      return int.tryParse('${entry.value}') == field.value;
    }
    return field.value == entry.value;
  });

  static String string(List<int> value) => utf8.decode(
    value.takeWhile((byte) => byte != 0).toList(),
    allowMalformed: false,
  );
  static int uint32(List<int> frame, int offset) => ByteData.sublistView(
    Uint8List.fromList(frame),
  ).getUint32(offset, Endian.little);
  static List<int> encodeUint32(int value) =>
      (ByteData(4)..setUint32(0, value, Endian.little)).buffer.asUint8List();
  static void require(List<int> frame, int type, int minimum) {
    if (frame.length < minimum || frame[0] != type) {
      throw const FormatException('Ungültige MeshCore-Einstellungsantwort.');
    }
  }
}
