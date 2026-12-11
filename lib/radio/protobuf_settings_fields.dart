import 'dart:convert';
import 'dart:typed_data';

import 'package:fixnum/fixnum.dart';
import 'package:protobuf/protobuf.dart';

import 'meshtastic_field_metadata.dart';
import 'radio_settings.dart';

abstract final class ProtobufSettingsFields {
  static List<RadioSettingsField> describe(
    GeneratedMessage message, {
    String prefix = '',
    String? firmwareVersion,
  }) => [
    for (final field in message.info_.fieldInfo.values)
      if (_visible(message, field, firmwareVersion))
        _describe(message, field, prefix, firmwareVersion),
  ];

  static bool _visible(
    GeneratedMessage message,
    FieldInfo field,
    String? firmwareVersion,
  ) {
    if (field.name == 'privateKey' || field.name == 'sessionPasskey') {
      return false;
    }
    final metadata = _metadata(message, field);
    if (metadata['deprecated'] == true) return false;
    final since = metadata['sinceFirmware'] as String?;
    if (since == null || message.hasField(field.tagNumber)) return true;
    if (firmwareVersion == null) return false;
    return supportsVersion(firmwareVersion, since);
  }

  static bool supportsVersion(String actual, String minimum) {
    List<int>? parse(String value) {
      final match = RegExp(r'(\d+)\.(\d+)\.(\d+)').firstMatch(value);
      return match == null
          ? null
          : [for (var index = 1; index <= 3; index++) int.parse(match[index]!)];
    }

    final current = parse(actual);
    final required = parse(minimum);
    if (current == null || required == null) return false;
    for (var index = 0; index < 3; index++) {
      if (current[index] != required[index]) {
        return current[index] > required[index];
      }
    }
    return true;
  }

  static Map<String, Object> _metadata(
    GeneratedMessage message,
    FieldInfo field,
  ) => meshtasticFieldMetadata['${_name(message)}.${field.name}'] ?? const {};

  static String _name(GeneratedMessage message) =>
      message.info_.qualifiedMessageName.replaceFirst('meshtastic.', '');

  static RadioSettingsField _describe(
    GeneratedMessage message,
    FieldInfo field,
    String prefix,
    String? firmwareVersion,
  ) {
    final id = prefix.isEmpty
        ? '${field.tagNumber}'
        : '$prefix.${field.tagNumber}';
    final metadata = _metadata(message, field);
    final repeated = PbFieldType.isRepeated(field.type);
    final value = message.getField(field.tagNumber);
    final label = metadata['label'] as String? ?? humanize(field.name);
    final readOnly =
        const {
              'publicKey',
              'adminKey',
              'macaddr',
              'hwModel',
              'id',
              'role',
            }.contains(field.name) &&
            _name(message) == 'User' ||
        const {'publicKey', 'adminKey'}.contains(field.name) &&
            _name(message) == 'Config.SecurityConfig' ||
        field.name == 'fixedPosition' &&
            _name(message) == 'Config.PositionConfig' ||
        field.name == 'index' && _name(message) == 'Channel';
    final sensitive =
        field.name.toLowerCase().contains('password') ||
        field.name.toLowerCase().contains('psk') ||
        field.name.toLowerCase().contains('key') ||
        const {'fixedpin', 'pincode', 'pin'}.contains(field.name.toLowerCase());
    if (PbFieldType.isGroupOrMessage(field.type)) {
      final element = field.subBuilder!();
      return RadioSettingsField(
        id: id,
        label: label,
        kind: RadioSettingsFieldKind.group,
        description: metadata['description'] as String?,
        readOnly: readOnly,
        repeated: repeated,
        children: repeated
            ? [
                for (var index = 0; index < (value as List).length; index++)
                  RadioSettingsField(
                    id: '$id.$index',
                    label: '${index + 1}',
                    kind: RadioSettingsFieldKind.group,
                    children: describe(
                      value[index] as GeneratedMessage,
                      prefix: '$id.$index',
                      firmwareVersion: firmwareVersion,
                    ),
                  ),
              ]
            : describe(
                value as GeneratedMessage,
                prefix: id,
                firmwareVersion: firmwareVersion,
              ),
        element: repeated
            ? RadioSettingsField(
                id: id,
                label: label,
                kind: RadioSettingsFieldKind.group,
                children: describe(element, firmwareVersion: firmwareVersion),
              )
            : null,
      );
    }
    final base = PbFieldType.baseType(field.type);
    final kind = switch (base) {
      PbFieldType.BOOL_BIT => RadioSettingsFieldKind.boolean,
      PbFieldType.ENUM_BIT => RadioSettingsFieldKind.choice,
      PbFieldType.BYTES_BIT => RadioSettingsFieldKind.bytes,
      PbFieldType.STRING_BIT => RadioSettingsFieldKind.text,
      PbFieldType.FLOAT_BIT ||
      PbFieldType.DOUBLE_BIT => RadioSettingsFieldKind.decimal,
      _ => RadioSettingsFieldKind.integer,
    };
    final (minimum, maximum) = _numericLimits(base);
    return RadioSettingsField(
      id: id,
      label: label,
      kind: kind,
      value: repeated
          ? [for (final item in value as List) _presentField(field, item)]
          : _presentField(field, value),
      description: metadata['description'] as String?,
      unit: metadata['unit'] as String?,
      minimum: metadata['minimum'] as num? ?? minimum,
      maximum: metadata['maximum'] as num? ?? maximum,
      readOnly: readOnly,
      sensitive: sensitive,
      repeated: repeated,
      options: [
        for (final option in field.enumValues ?? <ProtobufEnum>[])
          RadioSettingOption(option.value, humanize(option.name)),
      ],
    );
  }

  static Object _present(Object value) => switch (value) {
    ProtobufEnum() => value.value,
    Int64() => value.toString(),
    GeneratedMessage() => {
      for (final field in value.info_.fieldInfo.values)
        '${field.tagNumber}': PbFieldType.isRepeated(field.type)
            ? [
                for (final item in value.getField(field.tagNumber) as List)
                  _presentField(field, item),
              ]
            : _presentField(field, value.getField(field.tagNumber)),
    },
    List<int>() => base64Encode(value),
    _ => value,
  };

  static Object _presentField(FieldInfo field, Object value) {
    if (value is Int64 &&
        const {
          PbFieldType.UINT64_BIT,
          PbFieldType.FIXED64_BIT,
        }.contains(PbFieldType.baseType(field.type))) {
      final signed = BigInt.parse(value.toString());
      return (signed.isNegative ? signed + (BigInt.one << 64) : signed)
          .toString();
    }
    return _present(value);
  }

  static (num?, num?) _numericLimits(int type) => switch (type) {
    PbFieldType.UINT32_BIT || PbFieldType.FIXED32_BIT => (0, 0xffffffff),
    PbFieldType.INT32_BIT ||
    PbFieldType.SINT32_BIT ||
    PbFieldType.SFIXED32_BIT => (-2147483648, 2147483647),
    _ => (null, null),
  };

  static String humanize(String value) => value
      .replaceAll('_', ' ')
      .replaceAllMapped(
        RegExp(r'([a-z0-9])([A-Z])'),
        (match) => '${match[1]} ${match[2]}',
      )
      .replaceAllMapped(RegExp(r'^[a-z]'), (match) => match[0]!.toUpperCase());

  static GeneratedMessage apply(
    GeneratedMessage before,
    Map<String, Object?> changes, {
    String? firmwareVersion,
  }) {
    final copy = before.deepCopy();
    final available = <String, RadioSettingsField>{};
    void collect(List<RadioSettingsField> fields, {bool readOnly = false}) {
      for (final field in fields) {
        if (!readOnly && !field.readOnly) available[field.id] = field;
        collect(field.children, readOnly: readOnly || field.readOnly);
      }
    }

    collect(describe(before, firmwareVersion: firmwareVersion));
    for (final entry in changes.entries) {
      final field = available[entry.key];
      if (field == null || field.readOnly) {
        throw ArgumentError(
          'Diese Einstellung ist nicht verfügbar oder schreibgeschützt.',
        );
      }
      final (parent, info, index) = _locate(copy, entry.key);
      if (index != null) {
        throw ArgumentError(
          'Einzelne Listeneinträge müssen über ihre Felder bearbeitet werden.',
        );
      }
      if (PbFieldType.isRepeated(info.type)) {
        final input = entry.value;
        if (input is! List) {
          throw ArgumentError(
            'Für diese Einstellung ist eine Liste erforderlich.',
          );
        }
        final list = parent.getField(info.tagNumber) as List;
        final values = [
          for (var i = 0; i < input.length; i++)
            _convert(
              info,
              input[i],
              field,
              original: input[i] is RadioSettingsListEntry
                  ? (input[i] as RadioSettingsListEntry).originalIndex == null
                        ? null
                        : list[(input[i] as RadioSettingsListEntry)
                              .originalIndex!]
                  : i < list.length
                  ? list[i]
                  : null,
            ),
        ];
        list.clear();
        for (final value in values) {
          list.add(value);
        }
      } else {
        parent.setField(
          info.tagNumber,
          _convert(
            info,
            entry.value,
            field,
            original: parent.getField(info.tagNumber),
          ),
        );
      }
    }
    return copy;
  }

  static (GeneratedMessage, FieldInfo, int?) _locate(
    GeneratedMessage root,
    String path,
  ) {
    final parts = path.split('.').map(int.parse).toList();
    var current = root;
    for (var i = 0; i < parts.length; i++) {
      final info = current.info_.fieldInfo[parts[i]];
      if (info == null) throw ArgumentError('Unbekannte Einstellung.');
      if (i == parts.length - 1) return (current, info, null);
      if (!PbFieldType.isGroupOrMessage(info.type)) {
        throw ArgumentError('Ungültiger Einstellungspfad.');
      }
      if (PbFieldType.isRepeated(info.type)) {
        final values = current.getField(info.tagNumber) as List;
        final index = parts[++i];
        if (index < 0 || index >= values.length) {
          throw ArgumentError('Ungültiger Listeneintrag.');
        }
        if (i == parts.length - 1) return (current, info, index);
        current = values[index] as GeneratedMessage;
      } else {
        if (!current.hasField(info.tagNumber)) {
          current.setField(info.tagNumber, info.subBuilder!());
        }
        current = current.getField(info.tagNumber) as GeneratedMessage;
      }
    }
    throw ArgumentError('Ungültiger Einstellungspfad.');
  }

  static Object _convert(
    FieldInfo info,
    Object? input,
    RadioSettingsField field, {
    Object? original,
  }) {
    if (PbFieldType.isGroupOrMessage(info.type)) {
      if (input is RadioSettingsListEntry) input = input.values;
      if (input is! Map) throw ArgumentError('Ungültiger Listeneintrag.');
      final message = original is GeneratedMessage
          ? original.deepCopy()
          : info.subBuilder!();
      final fields = describe(message);
      for (final entry in input.entries) {
        final tag = int.tryParse(entry.key.toString());
        final childInfo = message.info_.fieldInfo[tag];
        final child = fields.where((field) => field.id == '$tag').firstOrNull;
        if (tag == null ||
            childInfo == null ||
            child == null ||
            child.readOnly) {
          throw ArgumentError('Ungültige oder schreibgeschützte Einstellung.');
        }
        message.setField(
          tag,
          _convert(
            childInfo,
            entry.value,
            child,
            original: message.getField(tag),
          ),
        );
      }
      return message;
    }
    final base = PbFieldType.baseType(info.type);
    if (base == PbFieldType.BOOL_BIT) {
      if (input is! bool) {
        throw ArgumentError('Diese Einstellung benötigt einen Schalterwert.');
      }
      return input;
    }
    if (base == PbFieldType.ENUM_BIT) {
      final value = input is int ? input : int.tryParse('$input');
      final option = value == null ? null : info.valueOf!(value);
      if (option == null) throw ArgumentError('Ungültige Auswahl.');
      return option;
    }
    if (base == PbFieldType.BYTES_BIT) {
      if (input is! String) {
        throw ArgumentError('Schlüssel müssen als Base64 eingegeben werden.');
      }
      try {
        return base64Decode(input.trim());
      } on FormatException {
        throw ArgumentError('Ungültiger Base64-Wert.');
      }
    }
    if (base == PbFieldType.STRING_BIT) {
      if (input is! String || input.contains('\u0000')) {
        throw ArgumentError('Ungültiger Textwert.');
      }
      if (field.maximumBytes != null &&
          utf8.encode(input).length > field.maximumBytes!) {
        throw ArgumentError('Der Text überschreitet die zulässige Länge.');
      }
      return input;
    }
    if (base == PbFieldType.FLOAT_BIT || base == PbFieldType.DOUBLE_BIT) {
      final number = input is num
          ? input.toDouble()
          : double.tryParse('$input'.replaceAll(',', '.'));
      if (number == null ||
          !number.isFinite ||
          field.minimum != null && number < field.minimum! ||
          field.maximum != null && number > field.maximum!) {
        throw ArgumentError('Ungültiger Zahlenwert.');
      }
      if (base == PbFieldType.FLOAT_BIT &&
          !(ByteData(4)..setFloat32(0, number)).getFloat32(0).isFinite) {
        throw ArgumentError(
          'Der Zahlenwert überschreitet den Float32-Bereich.',
        );
      }
      return number;
    }
    final number = BigInt.tryParse('$input');
    final unsigned = const {
      PbFieldType.UINT64_BIT,
      PbFieldType.FIXED64_BIT,
    }.contains(base);
    final wide =
        unsigned ||
        const {
          PbFieldType.INT64_BIT,
          PbFieldType.SINT64_BIT,
          PbFieldType.SFIXED64_BIT,
        }.contains(base);
    final minimum = field.minimum != null
        ? BigInt.from(field.minimum!)
        : wide
        ? unsigned
              ? BigInt.zero
              : -(BigInt.one << 63)
        : BigInt.from(-2147483648);
    final maximum = field.maximum != null
        ? BigInt.from(field.maximum!)
        : wide
        ? (BigInt.one << (unsigned ? 64 : 63)) - BigInt.one
        : BigInt.from(2147483647);
    if (number == null || number < minimum || number > maximum) {
      throw ArgumentError('Der Wert liegt außerhalb des gültigen Bereichs.');
    }
    return wide ? Int64.parseInt(number.toString()) : number.toInt();
  }

  static bool matches(
    GeneratedMessage actual,
    GeneratedMessage intended,
    Iterable<String> paths,
  ) {
    Object valueAt(GeneratedMessage root, String path) {
      final (parent, field, index) = _locate(root.deepCopy(), path);
      final value = parent.getField(field.tagNumber);
      if (index != null) return _present((value as List)[index]);
      if (PbFieldType.isRepeated(field.type)) {
        return [for (final item in value as List) _present(item)];
      }
      return _present(value);
    }

    final actualWire = actual.createEmptyInstance()
      ..mergeFromBuffer(actual.writeToBuffer());
    final intendedWire = intended.createEmptyInstance()
      ..mergeFromBuffer(intended.writeToBuffer());
    return paths.every(
      (path) =>
          jsonEncode(valueAt(actualWire, path)) ==
          jsonEncode(valueAt(intendedWire, path)),
    );
  }
}
