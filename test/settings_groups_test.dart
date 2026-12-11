import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:fixnum/fixnum.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/generated/meshtastic/admin.pb.dart' as pb;
import 'package:meshever/generated/meshtastic/config.pb.dart' as pb;
import 'package:meshever/generated/meshtastic/device_ui.pb.dart' as pb;
import 'package:meshever/generated/meshtastic/module_config.pb.dart' as pb;
import 'package:meshever/radio/meshcore_protocol.dart';
import 'package:meshever/radio/meshcore_radio.dart';
import 'package:meshever/radio/meshcore_settings_groups.dart';
import 'package:meshever/radio/meshtastic_admin.dart';
import 'package:meshever/radio/meshtastic_settings_groups.dart';
import 'package:meshever/radio/protobuf_settings_fields.dart';
import 'package:meshever/radio/radio_settings.dart';
import 'package:protobuf/protobuf.dart';

String _tag(GeneratedMessage message, String name) => message
    .info_
    .fieldInfo
    .values
    .firstWhere((field) => field.name == name)
    .tagNumber
    .toString();

T _unknown<T extends GeneratedMessage>(T message, int value) {
  message.mergeFromBuffer([0xa0, 0x06, value]);
  return message;
}

class _GroupAdmin extends Fake implements MeshtasticAdmin {
  final requests = <pb.AdminMessage>[];
  pb.AdminMessage response = pb.AdminMessage();

  @override
  Future<pb.AdminMessage?> request(
    pb.AdminMessage message, {
    bool Function(pb.AdminMessage)? responseMatches,
    bool mutation = false,
  }) async {
    requests.add(message.deepCopy());
    expect(responseMatches?.call(response), isTrue);
    return response.deepCopy();
  }
}

class _PinDevice extends BluetoothDevice {
  _PinDevice({this.applyPinChanges = true})
    : super(remoteId: const DeviceIdentifier('pin-radio'));
  final bool applyPinChanges;
  int storedPin = 654321;
  final notifications = StreamController<List<int>>.broadcast(sync: true);
  final connections = StreamController<BluetoothConnectionState>.broadcast(
    sync: true,
  );
  final writes = <List<int>>[];
  bool connected = false;
  @override
  int get mtuNow => 185;
  @override
  bool get isConnected => connected;
  @override
  bool get isDisconnected => !connected;
  @override
  Stream<BluetoothConnectionState> get connectionState => connections.stream;
  @override
  Stream<void> get onServicesReset => const Stream.empty();
  @override
  Future<void> connect({
    Duration timeout = const Duration(seconds: 35),
    int? mtu = 512,
    bool autoConnect = false,
  }) async {
    connected = true;
  }

  @override
  Future<void> disconnect({
    int timeout = 35,
    bool queue = true,
    int androidDelay = 2000,
  }) async {
    connected = false;
  }

  @override
  Future<List<BluetoothService>> discoverServices({
    bool subscribeToServicesChanged = true,
    int timeout = 15,
  }) async => [
    _PinService([
      _PinCharacteristic(this, MeshCoreProtocol.rxUuid),
      _PinCharacteristic(this, MeshCoreProtocol.txUuid),
    ]),
  ];

  Future<void> write(List<int> frame) async {
    writes.add(List.of(frame));
    final List<int> response;
    switch (frame[0]) {
      case 1:
        final result = Uint8List(61)..[0] = MeshCoreProtocol.selfInfo;
        result.fillRange(4, 36, 1);
        result.setRange(58, 61, utf8.encode('Pin'));
        final view = ByteData.sublistView(result)
          ..setUint32(48, 869525, Endian.little)
          ..setUint32(52, 250000, Endian.little);
        view.setUint8(56, 11);
        view.setUint8(57, 5);
        response = result;
      case 0x16:
        final result = Uint8List(82)
          ..[0] = MeshCoreProtocol.deviceInfo
          ..[1] = 9;
        ByteData.sublistView(result).setUint32(4, storedPin, Endian.little);
        response = result;
      case 4:
        response = [MeshCoreProtocol.contactsEnd, 0, 0, 0, 0];
      case 10:
        response = [MeshCoreProtocol.noMoreMessages];
      case 0x25:
        if (applyPinChanges) {
          storedPin = ByteData.sublistView(
            Uint8List.fromList(frame),
          ).getUint32(1, Endian.little);
        }
        response = [MeshCoreProtocol.ok];
      default:
        response = [MeshCoreProtocol.error, 1];
    }
    notifications.add(response);
  }
}

class _PinService extends Fake implements BluetoothService {
  _PinService(this.characteristics);
  @override
  final List<BluetoothCharacteristic> characteristics;
  @override
  Guid get uuid => Guid(MeshCoreProtocol.serviceUuid);
}

class _PinCharacteristic extends Fake implements BluetoothCharacteristic {
  _PinCharacteristic(this.peer, this.id);
  final _PinDevice peer;
  final String id;
  @override
  Guid get uuid => Guid(id);
  @override
  CharacteristicProperties get properties =>
      const CharacteristicProperties(write: true, notify: true);
  @override
  Stream<List<int>> get onValueReceived => peer.notifications.stream;
  @override
  Future<bool> setNotifyValue(
    bool notify, {
    int timeout = 15,
    bool forceIndications = false,
  }) async => true;
  @override
  Future<void> write(
    List<int> value, {
    bool withoutResponse = false,
    bool allowLongWrite = false,
    int timeout = 15,
  }) => peer.write(value);
}

void main() {
  test(
    'identity keys stay hidden or read-only while unrelated fields preserve them',
    () {
      final source = _unknown(
        pb.Config_SecurityConfig(
          publicKey: List.filled(32, 11),
          privateKey: List.filled(32, 12),
          adminKey: [List.filled(32, 13)],
          serialEnabled: true,
        ),
        17,
      );
      final fields = ProtobufSettingsFields.describe(source);
      expect(
        fields.any((field) => field.id == _tag(source, 'privateKey')),
        isFalse,
      );
      expect(
        fields
            .firstWhere((field) => field.id == _tag(source, 'publicKey'))
            .readOnly,
        isTrue,
      );
      expect(
        fields
            .firstWhere((field) => field.id == _tag(source, 'adminKey'))
            .readOnly,
        isTrue,
      );
      final updated =
          ProtobufSettingsFields.apply(source, {
                _tag(source, 'serialEnabled'): false,
              })
              as pb.Config_SecurityConfig;
      expect(updated.publicKey, source.publicKey);
      expect(updated.privateKey, source.privateKey);
      expect(updated.adminKey.single, source.adminKey.single);
      expect(updated.unknownFields.hasField(100), isTrue);
      expect(source.serialEnabled, isTrue);
      for (final name in ['publicKey', 'privateKey', 'adminKey']) {
        expect(
          () => ProtobufSettingsFields.apply(source, {
            _tag(source, name): base64Encode(List.filled(32, 1)),
          }),
          throwsArgumentError,
        );
      }
    },
  );

  test(
    'nested updates preserve network credentials and unknown fields at both levels',
    () {
      final address = _unknown(
        pb.Config_NetworkConfig_IpV4Config(ip: 17, dns: 19),
        23,
      );
      final source = _unknown(
        pb.Config_NetworkConfig(
          wifiPsk: 'fixture-password',
          ipv4Config: address,
        ),
        29,
      );
      final path = '${_tag(source, 'ipv4Config')}.${_tag(address, 'dns')}';
      final updated =
          ProtobufSettingsFields.apply(source, {path: '31'})
              as pb.Config_NetworkConfig;
      expect(updated.wifiPsk, 'fixture-password');
      expect(updated.ipv4Config.ip, 17);
      expect(updated.ipv4Config.dns, 31);
      expect(updated.unknownFields.hasField(100), isTrue);
      expect(updated.ipv4Config.unknownFields.hasField(100), isTrue);
      expect(source.ipv4Config.dns, 19);
    },
  );

  test('repeated nested leaf update keeps neighboring and hidden data', () {
    final first = _unknown(pb.RemoteHardwarePin(gpioPin: 2, name: 'First'), 11);
    final second = _unknown(
      pb.RemoteHardwarePin(gpioPin: 3, name: 'Second'),
      13,
    );
    final source = pb.ModuleConfig_RemoteHardwareConfig(
      availablePins: [first, second],
    );
    final path = '${_tag(source, 'availablePins')}.0.${_tag(first, 'gpioPin')}';
    final updated =
        ProtobufSettingsFields.apply(source, {path: '4'})
            as pb.ModuleConfig_RemoteHardwareConfig;
    expect(updated.availablePins.first.gpioPin, 4);
    expect(updated.availablePins.first.name, 'First');
    expect(updated.availablePins.first.unknownFields.hasField(100), isTrue);
    expect(updated.availablePins.last.writeToBuffer(), second.writeToBuffer());
  });

  test(
    'removing first repeated entry preserves the surviving original unknown fields',
    () {
      final first = _unknown(
        pb.RemoteHardwarePin(gpioPin: 2, name: 'First'),
        11,
      );
      final second = _unknown(
        pb.RemoteHardwarePin(gpioPin: 3, name: 'Second'),
        13,
      );
      final source = pb.ModuleConfig_RemoteHardwareConfig(
        availablePins: [first, second],
      );
      final updated =
          ProtobufSettingsFields.apply(source, {
                _tag(source, 'availablePins'): [
                  RadioSettingsListEntry(
                    originalIndex: 1,
                    values: {_tag(second, 'name'): 'Kept'},
                  ),
                ],
              })
              as pb.ModuleConfig_RemoteHardwareConfig;
      final expected = second.deepCopy()..name = 'Kept';
      expect(updated.availablePins, hasLength(1));
      expect(
        updated.availablePins.single.writeToBuffer(),
        expected.writeToBuffer(),
      );
    },
  );

  test('new repeated entry gets no hidden data from an existing entry', () {
    final pin = _unknown(pb.RemoteHardwarePin(gpioPin: 2), 11);
    final source = pb.ModuleConfig_RemoteHardwareConfig(availablePins: [pin]);
    final updated =
        ProtobufSettingsFields.apply(source, {
              _tag(source, 'availablePins'): [
                RadioSettingsListEntry(values: {_tag(pin, 'gpioPin'): '3'}),
              ],
            })
            as pb.ModuleConfig_RemoteHardwareConfig;
    expect(updated.availablePins.single.gpioPin, 3);
    expect(updated.availablePins.single.unknownFields.hasField(100), isFalse);
  });

  test(
    'integer bounds reject fractional negative unsigned and overflow inputs',
    () {
      final source = pb.Config_PowerConfig();
      final path = _tag(source, 'waitBluetoothSecs');
      for (final invalid in ['-1', '1.5', '4294967296', 'NaN']) {
        expect(
          () => ProtobufSettingsFields.apply(source, {path: invalid}),
          throwsArgumentError,
        );
      }
      final updated =
          ProtobufSettingsFields.apply(source, {path: '4294967295'})
              as pb.Config_PowerConfig;
      expect(updated.waitBluetoothSecs, 4294967295);
    },
  );

  test(
    'scalar protobuf lists accept typed values without changing unrelated fields',
    () {
      final source = pb.Config_LoRaConfig(ignoreIncoming: [1, 2], txPower: 17);
      final path = _tag(source, 'ignoreIncoming');
      final updated =
          ProtobufSettingsFields.apply(source, {
                path: ['3', '4'],
              })
              as pb.Config_LoRaConfig;
      expect(updated.ignoreIncoming, [3, 4]);
      expect(updated.txPower, 17);
      expect(source.ignoreIncoming, [1, 2]);
    },
  );

  test(
    'unsigned 64-bit fields display and accept the complete protobuf range',
    () {
      final source = pb.Config_PowerConfig(powermonEnables: Int64(-1));
      final path = _tag(source, 'powermonEnables');
      expect(
        ProtobufSettingsFields.describe(
          source,
        ).firstWhere((field) => field.id == path).value,
        '18446744073709551615',
      );
      final updated =
          ProtobufSettingsFields.apply(source, {path: '18446744073709551615'})
              as pb.Config_PowerConfig;
      expect(updated.powermonEnables, Int64(-1));
      expect(
        () => ProtobufSettingsFields.apply(source, {
          path: '18446744073709551616',
        }),
        throwsArgumentError,
      );
    },
  );

  test('float readback compares wire precision and rejects wire infinity', () {
    final source = pb.Config_PowerConfig();
    final path = _tag(source, 'adcMultiplierOverride');
    final intended = ProtobufSettingsFields.apply(source, {path: '4,2'});
    final actual = pb.Config_PowerConfig.fromBuffer(intended.writeToBuffer());
    expect(ProtobufSettingsFields.matches(actual, intended, [path]), isTrue);
    actual.adcMultiplierOverride = 4.3;
    expect(ProtobufSettingsFields.matches(actual, intended, [path]), isFalse);
    expect(
      () => ProtobufSettingsFields.apply(source, {path: '1e300'}),
      throwsArgumentError,
    );
  });

  test(
    'firmware filter hides unsupported absent fields but retains reported fields',
    () {
      final source = pb.Config_DeviceConfig();
      final path = _tag(source, 'buzzerMode');
      expect(
        ProtobufSettingsFields.describe(
          source,
          firmwareVersion: '2.6.0',
        ).any((field) => field.id == path),
        isFalse,
      );
      expect(
        ProtobufSettingsFields.describe(
          source,
          firmwareVersion: '2.7.0',
        ).any((field) => field.id == path),
        isTrue,
      );
      source.setField(int.parse(path), source.getField(int.parse(path)));
      expect(
        ProtobufSettingsFields.describe(
          source,
          firmwareVersion: '2.6.0',
        ).any((field) => field.id == path),
        isTrue,
      );
      expect(
        ProtobufSettingsFields.describe(
          pb.Config_DeviceConfig(),
        ).any((field) => field.id == path),
        isFalse,
      );
    },
  );

  test(
    'changed-field readback detects wrong target values independently of untouched fields',
    () {
      final target = pb.Config_NetworkConfig(
        wifiSsid: 'new',
        wifiPsk: 'source',
      );
      final actual = pb.Config_NetworkConfig(
        wifiSsid: 'new',
        wifiPsk: 'redacted',
      );
      final path = _tag(target, 'wifiSsid');
      expect(ProtobufSettingsFields.matches(actual, target, [path]), isTrue);
      actual.wifiSsid = 'old';
      expect(ProtobufSettingsFields.matches(actual, target, [path]), isFalse);
    },
  );

  test('group security mutation refuses incomplete device identity', () {
    final groups = MeshtasticSettingsGroups(_GroupAdmin());
    final source = pb.Config_SecurityConfig(serialEnabled: true);
    expect(
      () => groups.prepare(
        MeshtasticSettingsGroupSnapshot(
          id: 'config:7',
          payloadTag: 8,
          message: source,
        ),
        RadioSettingsGroupChange(
          sessionToken: Object(),
          groupId: 'config:7',
          values: {_tag(source, 'serialEnabled'): false},
        ),
      ),
      throwsStateError,
    );
  });

  test(
    'Meshtastic group read routes configuration and UI requests correctly',
    () async {
      final admin = _GroupAdmin();
      final groups = MeshtasticSettingsGroups(admin);
      admin.response = pb.AdminMessage(
        getConfigResponse: pb.Config(
          network: pb.Config_NetworkConfig(wifiSsid: 'fixture'),
        ),
      );
      final result = await groups.read('config:3');
      expect(
        admin.requests.last.getConfigRequest,
        pb.AdminMessage_ConfigType.NETWORK_CONFIG,
      );
      expect((result.message as pb.Config_NetworkConfig).wifiSsid, 'fixture');
      admin.response = pb.AdminMessage(
        getUiConfigResponse: pb.DeviceUIConfig(),
      );
      await groups.read('config:9');
      expect(admin.requests.last.getUiConfigRequest, isTrue);
    },
  );

  Uint8List selfFrame() {
    final frame = Uint8List(58)..[0] = MeshCoreProtocol.selfInfo;
    frame[44] = 4;
    frame[45] = 2;
    frame[46] = 0xc0 | 2 | (1 << 2) | (2 << 4);
    frame[47] = 0x81;
    return frame;
  }

  RadioSettingsDocument coreDocument(
    String id,
    List<int> frame, {
    int protocol = 12,
  }) => MeshCoreSettingsGroups.document(
    id: id,
    token: Object(),
    deviceId: 'fixture',
    info: MeshCoreDeviceInfo(
      protocolVersion: protocol,
      maxChannels: 1,
      repeatEnabled: false,
    ),
    frame: frame,
  );

  test(
    'other parameters preserve unedited location policy and telemetry bitmasks',
    () {
      final frame = selfFrame();
      final document = coreDocument('other', frame);
      expect(
        MeshCoreSettingsGroups.prepare(document, {
          'multiAcks': '5',
        }, frame).single,
        [0x26, 0x81, frame[46], 2, 5],
      );
      final changed = MeshCoreSettingsGroups.prepare(document, {
        'autoAdd': true,
        'telemetryLocation': 0,
      }, frame).single;
      expect(changed[1], 0x80);
      expect(changed[2], frame[46] & ~0x0c);
      expect(changed[3], 2);
    },
  );

  test('auto-add edits preserve reserved flags and unedited maximum hops', () {
    final frame = [0x19, 0xe2, 13];
    final document = coreDocument('autoAdd', frame);
    expect(
      MeshCoreSettingsGroups.prepare(document, {'sensor': true}, frame).single,
      [0x3a, 0xf2, 13],
    );
  });

  test(
    'tuning writes millisecond scaling and readback checks the requested values',
    () {
      final frame =
          (ByteData(9)
                ..setUint8(0, 0x17)
                ..setUint32(1, 2500, Endian.little)
                ..setUint32(5, 4000, Endian.little))
              .buffer
              .asUint8List();
      final document = coreDocument('tuning', frame);
      final command = MeshCoreSettingsGroups.prepare(document, {
        'rxDelay': '3,125',
      }, frame).single;
      expect(command[0], 0x15);
      expect(MeshCoreSettingsGroups.uint32(command, 1), 3125);
      expect(MeshCoreSettingsGroups.uint32(command, 5), 4000);
      expect(
        MeshCoreSettingsGroups.matches(document, {'rxDelay': '3,125'}),
        isFalse,
      );
    },
  );

  test(
    'scope updates preserve the hidden key and clearing has an empty command body',
    () {
      final frame = [
        0x1c,
        ...utf8.encode('Scope'),
        ...List.filled(26, 0),
        ...List.filled(16, 7),
      ];
      final document = coreDocument('scope', frame);
      final command = MeshCoreSettingsGroups.prepare(document, {
        'name': 'New',
      }, frame).single;
      expect(command, [
        0x3f,
        ...utf8.encode('New'),
        ...List.filled(28, 0),
        ...List.filled(16, 7),
      ]);
      expect(
        MeshCoreSettingsGroups.prepare(document, {
          'name': '',
          'key': '',
        }, frame),
        [
          [0x3f],
        ],
      );
      expect(
        () => MeshCoreSettingsGroups.prepare(document, {
          'key': base64Encode([1]),
        }, frame),
        throwsArgumentError,
      );
    },
  );

  test('custom option mutation sends only the requested device option', () {
    final frame = [
      MeshCoreProtocol.customVars,
      ...utf8.encode('gps:1,gps_interval:30,opaque:fixture'),
    ];
    final document = coreDocument('custom', frame);
    final writes = MeshCoreSettingsGroups.prepare(document, {
      'gps': false,
    }, frame);
    expect(writes, [
      [0x29, ...utf8.encode('gps:0')],
    ]);
    expect(
      () => MeshCoreSettingsGroups.prepare(document, {'missing': 'x'}, frame),
      throwsArgumentError,
    );
  });

  test(
    'Bluetooth PIN is verified from stored device state and stale sessions cannot write',
    () async {
      final peer = _PinDevice();
      final radio = MeshCoreRadio(deviceFactory: (_) => peer);
      try {
        await radio.connect(peer.remoteId.str, name: 'Fixture');
        final document = await radio.readSettingsGroup('pin');
        expect(document.fields.single.value, 654321);
        final change = RadioSettingsGroupChange(
          sessionToken: document.sessionToken,
          groupId: 'pin',
          values: {'pin': '123456'},
        );
        final result = await radio.saveSettings(change);
        expect(result.status, SettingsWriteStatus.verified);
        expect(result.document?.fields.single.value, 123456);
        final setter = peer.writes.singleWhere((frame) => frame[0] == 0x25);
        expect(MeshCoreSettingsGroups.uint32(setter, 1), 123456);
        await radio.disconnect();
        await radio.connect(peer.remoteId.str, name: 'Fixture');
        await expectLater(radio.saveSettings(change), throwsStateError);
        expect(peer.writes.where((frame) => frame[0] == 0x25), hasLength(1));
      } finally {
        await radio.disconnect();
        radio.dispose();
        await peer.notifications.close();
        await peer.connections.close();
      }
    },
  );

  test(
    'Bluetooth PIN local acceptance without matching readback fails',
    () async {
      final peer = _PinDevice(applyPinChanges: false);
      final radio = MeshCoreRadio(deviceFactory: (_) => peer);
      try {
        await radio.connect(peer.remoteId.str, name: 'Fixture');
        final document = await radio.readSettingsGroup('pin');
        await expectLater(
          radio.saveSettings(
            RadioSettingsGroupChange(
              sessionToken: document.sessionToken,
              groupId: 'pin',
              values: {'pin': '123456'},
            ),
          ),
          throwsStateError,
        );
        expect(peer.writes.where((frame) => frame[0] == 0x25), hasLength(1));
        expect(
          (await radio.readSettingsGroup('pin')).fields.single.value,
          654321,
        );
      } finally {
        await radio.disconnect();
        radio.dispose();
        await peer.notifications.close();
        await peer.connections.close();
      }
    },
  );
}
