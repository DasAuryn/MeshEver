import 'dart:async';
import 'dart:collection';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/generated/meshtastic/admin.pb.dart' as pb;
import 'package:meshever/generated/meshtastic/channel.pb.dart' as pb;
import 'package:meshever/generated/meshtastic/config.pb.dart' as pb;
import 'package:meshever/generated/meshtastic/mesh.pb.dart' as pb;
import 'package:meshever/generated/meshtastic/portnums.pbenum.dart' as pb;
import 'package:meshever/radio/meshtastic_radio.dart';
import 'package:meshever/radio/meshtastic_transport.dart';
import 'package:meshever/radio/radio_settings.dart';
import 'package:meshever/radio/radio_endpoint.dart';

void main() {
  Future<(MeshtasticRadio, _SettingsTransport)> connected() async {
    final transport = _SettingsTransport();
    final radio = MeshtasticRadio(transportFactory: () => transport);
    addTearDown(radio.dispose);
    await radio.connect('radio-a', name: 'A');
    return (radio, transport);
  }

  test('timed-out setter is cancelled before a delayed queued GATT write', () {
    fakeAsync((async) {
      final transport = _SettingsTransport();
      final radio = MeshtasticRadio(transportFactory: () => transport);
      unawaited(radio.connect('radio-a', name: 'A'));
      async.flushMicrotasks();
      RadioSettings? settings;
      unawaited(radio.readSettings().then((value) => settings = value));
      async.flushMicrotasks();
      expect(settings, isNotNull);
      transport.heldTextWrite = Completer<void>();
      transport.onLastChannelRead = () {
        // Runs during save's last preflight read. This native chat write sits
        // ahead of the SET in the real adapter's serialization queue.
        unawaited(
          radio.sendText(channel: 0, text: 'Already queued').then<void>((_) {}),
        );
      };
      Object? failure;
      unawaited(
        radio
            .saveSettings(
              RadioNameChange(
                sessionToken: settings!.sessionToken,
                name: 'Must not apply',
              ),
            )
            .then<void>(
              (_) => fail('Expected timeout'),
              onError: (Object error) => failure = error,
            ),
      );
      async.flushMicrotasks();
      expect(transport.textWrites, 1);
      expect(transport.mutations, isEmpty);
      async.elapse(const Duration(seconds: 21));
      expect(failure, isA<TimeoutException>());
      transport.heldTextWrite!.complete();
      async.flushMicrotasks();
      expect(transport.mutations, isEmpty);
      expect(transport.owner.longName, 'Original');
      radio.dispose();
      async.flushMicrotasks();
    });
  });

  test(
    'reads all channel slots and local settings with one-based query indices',
    () async {
      final (radio, transport) = await connected();
      final settings = await radio.readSettings();
      expect(settings.name, 'Original');
      expect(settings.shortName, 'ORIG');
      expect(settings.channels, hasLength(8));
      expect(settings.channels.last.role, RadioChannelRole.disabled);
      expect(settings.publicKey, List.filled(32, 11));
      expect(settings.adminKeys!.single, List.filled(32, 13));
      expect(
        settings.lora.region,
        pb.Config_LoRaConfig_RegionCode.EU_868.value,
      );
      expect(
        transport.adminMessages
            .where((value) => value.hasGetChannelRequest())
            .map((value) => value.getChannelRequest),
        List.generate(8, (index) => index + 1),
      );
      expect(() => settings.channels.first.key.add(3), throwsUnsupportedError);
    },
  );

  test(
    'name write preserves unexposed identity and unknown fields then updates session',
    () async {
      final (radio, transport) = await connected();
      final settings = await radio.readSettings();
      final result = await radio.saveSettings(
        RadioNameChange(
          sessionToken: settings.sessionToken,
          name: 'New Name',
          shortName: 'NEW',
        ),
      );
      expect(result.status, SettingsWriteStatus.verified);
      expect(result.settings!.name, 'New Name');
      expect(transport.owner.isLicensed, isTrue);
      expect(transport.owner.publicKey, List.filled(32, 11));
      expect(transport.owner.unknownFields.hasField(100), isTrue);
      expect(radio.displayName, 'New Name');
      expect(radio.nodes.single.name, 'New Name');
    },
  );

  test(
    'channel edit retains hidden module and MQTT flags and verifies key bytes',
    () async {
      final (radio, transport) = await connected();
      final settings = await radio.readSettings();
      final result = await radio.saveSettings(
        RadioChannelChange(
          sessionToken: settings.sessionToken,
          channel: RadioChannelSettings(
            index: 0,
            name: 'Private',
            key: List.filled(32, 77),
          ),
        ),
      );
      expect(result.status, SettingsWriteStatus.verified);
      expect(transport.channels[0].settings.uplinkEnabled, isTrue);
      expect(
        transport.channels[0].settings.moduleSettings.positionPrecision,
        24,
      );
      expect(radio.channels.single.name, 'Private');
    },
  );

  test(
    'failed channel readback cannot retain stale private bridge eligibility',
    () async {
      final (radio, transport) = await connected();
      transport.channels[0].settings.psk = List.filled(16, 47);
      final before = await radio.readSettings();
      expect(radio.channels.single.privacy, RadioChannelPrivacy.private);
      transport.failReadback = true;
      await expectLater(
        radio.saveSettings(
          RadioChannelChange(
            sessionToken: before.sessionToken,
            channel: RadioChannelSettings(
              index: 0,
              name: 'Now public',
              key: [1],
            ),
          ),
        ),
        throwsStateError,
      );
      expect(transport.channels[0].settings.psk, [1]);
      expect(radio.isReady, isTrue);
      expect(radio.channels.single.privacy, RadioChannelPrivacy.unknown);
      transport.failReadback = false;
      await radio.readSettings();
      expect(radio.channels.single.privacy, RadioChannelPrivacy.public);
    },
  );

  test(
    'admin key edits preserve private identity key and security switches',
    () async {
      final (radio, transport) = await connected();
      final settings = await radio.readSettings();
      final result = await radio.saveSettings(
        RadioAdminKeysChange(
          sessionToken: settings.sessionToken,
          keys: [List.filled(32, 27)],
        ),
      );
      expect(result.status, SettingsWriteStatus.verified);
      expect(transport.security.privateKey, List.filled(32, 12));
      expect(transport.security.publicKey, List.filled(32, 11));
      expect(transport.security.serialEnabled, isTrue);
      expect(transport.security.debugLogApiEnabled, isTrue);
      expect(transport.security.adminKey.single, List.filled(32, 27));
    },
  );

  test(
    'primary promotion refreshes both changed channel roles from the radio',
    () async {
      final (radio, transport) = await connected();
      final settings = await radio.readSettings();
      final result = await radio.saveSettings(
        RadioChannelChange(
          sessionToken: settings.sessionToken,
          channel: RadioChannelSettings(
            index: 1,
            name: 'New primary',
            key: List.filled(16, 21),
            role: RadioChannelRole.primary,
          ),
        ),
      );
      expect(transport.mutations, hasLength(1));
      expect(result.settings!.channels[0].role, RadioChannelRole.secondary);
      expect(result.settings!.channels[1].role, RadioChannelRole.primary);
      expect(radio.channels.map((channel) => channel.index), [0, 1]);
    },
  );

  test('manual modem update retains untouched LoRa settings', () async {
    final (radio, transport) = await connected();
    final settings = await radio.readSettings();
    final result = await radio.saveSettings(
      RadioLoRaChange(
        sessionToken: settings.sessionToken,
        lora: RadioLoRaSettings(
          region: 3,
          bandwidthKhz: 62.5,
          spreadingFactor: 9,
          codingRate: 6,
          txPower: 10,
          frequencySlot: 7,
          hopLimit: 3,
          txEnabled: true,
        ),
      ),
    );
    expect(result.status, SettingsWriteStatus.verified);
    expect(transport.lora.bandwidth, 62);
    expect(transport.lora.ignoreMqtt, isTrue);
    expect(transport.lora.ignoreIncoming, [123]);
    expect(result.settings!.lora.bandwidthKhz, 62.5);
  });

  test('2.4 GHz bandwidths use documented special wire integers', () async {
    final (radio, transport) = await connected();
    transport.lora.usePreset = false;
    transport.lora.bandwidth = 800;
    transport.lora.spreadFactor = 9;
    transport.lora.codingRate = 6;
    final settings = await radio.readSettings();
    expect(settings.lora.bandwidthKhz, 812.5);
    expect(settings.lora.maxTxPower, isNull);
    for (final entry in {
      203.125: 200,
      406.25: 400,
      812.5: 800,
      1625.0: 1600,
    }.entries) {
      final result = await radio.saveSettings(
        RadioLoRaChange(
          sessionToken: settings.sessionToken,
          lora: RadioLoRaSettings(
            region: 13,
            bandwidthKhz: entry.key,
            spreadingFactor: 9,
            codingRate: 6,
          ),
        ),
      );
      expect(transport.lora.bandwidth, entry.value);
      expect(result.settings!.lora.bandwidthKhz, entry.key);
    }
  });

  test(
    'redacted identity cannot be overwritten while changing admin keys',
    () async {
      final (radio, transport) = await connected();
      transport.security.clearPrivateKey();
      final settings = await radio.readSettings();
      await expectLater(
        radio.saveSettings(
          RadioAdminKeysChange(
            sessionToken: settings.sessionToken,
            keys: [List.filled(32, 27)],
          ),
        ),
        throwsStateError,
      );
      expect(transport.mutations, isEmpty);
    },
  );

  test(
    'an acknowledged write with wrong readback is never reported saved',
    () async {
      final (radio, transport) = await connected();
      final settings = await radio.readSettings();
      transport.ignoreMutations = true;
      await expectLater(
        radio.saveSettings(
          RadioNameChange(
            sessionToken: settings.sessionToken,
            name: 'Not Applied',
          ),
        ),
        throwsStateError,
      );
      expect(radio.displayName, 'Original');
    },
  );

  test(
    'reboot interrupting a config write is explicitly pending verification',
    () async {
      final (radio, transport) = await connected();
      final settings = await radio.readSettings();
      transport.rebootOnMutation = true;
      final result = await radio.saveSettings(
        RadioAdminKeysChange(
          sessionToken: settings.sessionToken,
          keys: [List.filled(32, 27)],
        ),
      );
      expect(result.status, SettingsWriteStatus.pendingReconnect);
      expect(result.settings, isNull);
      expect(radio.isReady, isFalse);
    },
  );

  test('routing rejection stays failure and does not leak key bytes', () async {
    final (radio, transport) = await connected();
    final settings = await radio.readSettings();
    transport.rejectMutations = true;
    await expectLater(
      radio.saveSettings(
        RadioAdminKeysChange(
          sessionToken: settings.sessionToken,
          keys: [List.filled(32, 71)],
        ),
      ),
      throwsA(
        isA<StateError>().having(
          (error) => error.toString(),
          'safe error',
          contains('NOT_AUTHORIZED'),
        ),
      ),
    );
  });

  test(
    'invalid UTF8 names, keys and removal of the only primary never write',
    () async {
      final (radio, transport) = await connected();
      final settings = await radio.readSettings();
      for (final change in <RadioSettingsChange>[
        RadioNameChange(sessionToken: settings.sessionToken, name: 'ü' * 20),
        RadioNameChange(
          sessionToken: settings.sessionToken,
          name: 'Valid',
          shortName: '12345',
        ),
        RadioChannelChange(
          sessionToken: settings.sessionToken,
          channel: RadioChannelSettings(
            index: 0,
            name: 'Valid',
            key: List.filled(17, 1),
          ),
        ),
        RadioChannelChange(
          sessionToken: settings.sessionToken,
          channel: RadioChannelSettings(
            index: 0,
            name: '',
            key: [],
            role: RadioChannelRole.disabled,
          ),
        ),
        RadioAdminKeysChange(
          sessionToken: settings.sessionToken,
          keys: [List.filled(31, 1)],
        ),
        RadioAdminKeysChange(
          sessionToken: settings.sessionToken,
          keys: [List.filled(32, 1), List.filled(32, 1)],
        ),
      ]) {
        await expectLater(radio.saveSettings(change), throwsArgumentError);
      }
      expect(transport.mutations, isEmpty);
    },
  );

  test(
    'GPS and Smart settings preserve hidden protobuf fields and verify readback',
    () async {
      final (radio, transport) = await connected();
      final before = await radio.readSettings();
      expect(before.position!.gpsEnabled, isTrue);
      expect(before.position!.latitude, closeTo(52.520008, 0.00000001));
      final saved = await radio.saveSettings(
        RadioPositionChange(
          sessionToken: before.sessionToken,
          position: const RadioPositionSettings(
            fixedPosition: false,
            gpsEnabled: false,
            smartEnabled: false,
            smartMinimumDistanceMeters: 200,
            smartMinimumIntervalSeconds: 120,
            broadcastIntervalSeconds: 600,
            gpsUpdateIntervalSeconds: 0,
          ),
        ),
      );
      expect(saved.status, SettingsWriteStatus.verified);
      expect(saved.settings!.position!.gpsEnabled, isFalse);
      expect(saved.settings!.position!.smartMinimumDistanceMeters, 200);
      expect(saved.settings!.position!.gpsUpdateIntervalSeconds, 0);
      expect(transport.position.positionFlags, 0x121);
      expect(transport.position.rxGpio, 8);
      expect(transport.position.txGpio, 9);
      expect(transport.position.gpsEnGpio, 10);
      expect(transport.position.unknownFields.hasField(100), isTrue);
      expect(transport.mutations.single.hasSetConfig(), isTrue);
    },
  );

  test(
    'fixed coordinates use admin command and fresh NodeDB verification; removal clears map',
    () async {
      final (radio, transport) = await connected();
      final before = await radio.readSettings();
      final saved = await radio.saveSettings(
        RadioPositionChange(
          sessionToken: before.sessionToken,
          position: const RadioPositionSettings(
            fixedPosition: true,
            latitude: -12.3456789,
            longitude: 179.1234567,
            altitudeMeters: -24,
          ),
        ),
      );
      expect(saved.status, SettingsWriteStatus.verified);
      expect(transport.mutations.single.hasSetFixedPosition(), isTrue);
      expect(transport.configurationDownloads, 2);
      expect(saved.settings!.position!.latitude, -12.3456789);
      expect(saved.settings!.position!.altitudeMeters, -24);
      expect(radio.nodes.single.latitude, -12.3456789);
      transport.mutations.clear();
      final removed = await radio.saveSettings(
        RadioPositionChange(
          sessionToken: before.sessionToken,
          position: const RadioPositionSettings(fixedPosition: false),
        ),
      );
      expect(transport.mutations.single.removeFixedPosition, isTrue);
      expect(removed.settings!.position!.fixedPosition, isFalse);
      expect(radio.nodes.single.latitude, isNull);
    },
  );

  test('fixed position ACK with wrong coordinates is never verified', () async {
    final (radio, transport) = await connected();
    final before = await radio.readSettings();
    transport.ignoreFixedCoordinates = true;
    await expectLater(
      radio.saveSettings(
        RadioPositionChange(
          sessionToken: before.sessionToken,
          position: const RadioPositionSettings(
            fixedPosition: true,
            latitude: 1,
            longitude: 2,
          ),
        ),
      ),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'partial warning',
          contains('bereits wirksam'),
        ),
      ),
    );
    expect(radio.nodes.single.latitude, closeTo(52.520008, 0.00000001));
  });

  test(
    'fixed readback requires this local node, not just config-complete',
    () async {
      final (radio, transport) = await connected();
      final before = await radio.readSettings();
      transport.omitLocalNodeOnRefresh = true;
      await expectLater(
        radio.saveSettings(
          RadioPositionChange(
            sessionToken: before.sessionToken,
            position: const RadioPositionSettings(
              fixedPosition: true,
              latitude: 1,
              longitude: 2,
            ),
          ),
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'missing readback',
            contains('nicht zurückgelesen'),
          ),
        ),
      );
    },
  );

  test(
    'NOT_PRESENT and invalid coordinate/interval inputs reject before mutation',
    () async {
      final (radio, transport) = await connected();
      transport.position.gpsMode = pb.Config_PositionConfig_GpsMode.NOT_PRESENT;
      final before = await radio.readSettings();
      expect(before.position!.gpsEnabled, isNull);
      for (final input in [
        const RadioPositionSettings(fixedPosition: false, gpsEnabled: true),
        const RadioPositionSettings(
          fixedPosition: true,
          latitude: 91,
          longitude: 0,
        ),
        const RadioPositionSettings(
          fixedPosition: true,
          latitude: 0,
          longitude: double.nan,
        ),
        const RadioPositionSettings(
          fixedPosition: false,
          smartMinimumIntervalSeconds: -1,
        ),
        const RadioPositionSettings(
          fixedPosition: false,
          gpsUpdateIntervalSeconds: 4294967296,
        ),
      ]) {
        await expectLater(
          radio.saveSettings(
            RadioPositionChange(
              sessionToken: before.sessionToken,
              position: input,
            ),
          ),
          throwsArgumentError,
        );
      }
      expect(transport.mutations, isEmpty);
      final saved = await radio.saveSettings(
        RadioPositionChange(
          sessionToken: before.sessionToken,
          position: const RadioPositionSettings(
            fixedPosition: true,
            latitude: 0,
            longitude: 0,
          ),
        ),
      );
      expect(saved.status, SettingsWriteStatus.verified);
      expect(saved.settings!.position!.gpsEnabled, isNull);
      expect(saved.settings!.position!.altitudeMeters, 34);
    },
  );

  test(
    'reboot between fixed coordinate and config writes is pending, not verified',
    () async {
      final (radio, transport) = await connected();
      final before = await radio.readSettings();
      transport.rebootOnMutation = true;
      final saved = await radio.saveSettings(
        RadioPositionChange(
          sessionToken: before.sessionToken,
          position: const RadioPositionSettings(
            fixedPosition: true,
            latitude: 1,
            longitude: 2,
            smartEnabled: false,
          ),
        ),
      );
      expect(transport.mutations, hasLength(1));
      expect(transport.mutations.single.hasSetFixedPosition(), isTrue);
      expect(saved.status, SettingsWriteStatus.pendingReconnect);
      expect(saved.settings, isNull);
    },
  );

  test('old connection token cannot change a newly connected device', () async {
    final transports = Queue.of([_SettingsTransport(), _SettingsTransport()]);
    final radio = MeshtasticRadio(transportFactory: transports.removeFirst);
    addTearDown(radio.dispose);
    await radio.connect('a', name: 'A');
    final old = await radio.readSettings();
    final second = transports.first;
    await radio.connect('b', name: 'B');
    await expectLater(
      radio.saveSettings(
        RadioNameChange(
          sessionToken: old.sessionToken,
          name: 'Must Not Reach B',
        ),
      ),
      throwsStateError,
    );
    expect(second.adminMessages, isEmpty);
  });
}

class _SettingsTransport implements MeshtasticTransport {
  final _available = StreamController<void>.broadcast();
  final _lost = StreamController<void>.broadcast();
  final queue = Queue<List<int>>();
  final adminMessages = <pb.AdminMessage>[];
  final mutations = <pb.AdminMessage>[];
  var owner = pb.User.fromBuffer([
    ...pb.User(
      longName: 'Original',
      shortName: 'ORIG',
      isLicensed: true,
      publicKey: List.filled(32, 11),
    ).writeToBuffer(),
    0xa0,
    0x06,
    7,
  ]);
  var lora = pb.Config_LoRaConfig(
    usePreset: true,
    modemPreset: pb.Config_LoRaConfig_ModemPreset.LONG_FAST,
    region: pb.Config_LoRaConfig_RegionCode.EU_868,
    txEnabled: true,
    hopLimit: 3,
    ignoreMqtt: true,
    ignoreIncoming: [123],
  );
  var position = pb.Config_PositionConfig.fromBuffer([
    ...pb.Config_PositionConfig(
      gpsMode: pb.Config_PositionConfig_GpsMode.ENABLED,
      positionBroadcastSecs: 900,
      gpsUpdateInterval: 30,
      positionBroadcastSmartEnabled: true,
      broadcastSmartMinimumDistance: 100,
      broadcastSmartMinimumIntervalSecs: 60,
      positionFlags: 0x121,
      rxGpio: 8,
      txGpio: 9,
      gpsEnGpio: 10,
    ).writeToBuffer(),
    0xa0,
    0x06,
    7,
  ]);
  pb.Position? localPosition = pb.Position(
    latitudeI: 525200080,
    longitudeI: 134049540,
    altitude: 34,
    time: 5000,
  );
  bool ignoreFixedCoordinates = false;
  bool omitLocalNodeOnRefresh = false;
  int configurationDownloads = 0;
  var security = pb.Config_SecurityConfig(
    publicKey: List.filled(32, 11),
    privateKey: List.filled(32, 12),
    adminKey: [List.filled(32, 13)],
    serialEnabled: true,
    debugLogApiEnabled: true,
  );
  final channels = List.generate(
    8,
    (index) => pb.Channel(
      index: index,
      role: index == 0 ? pb.Channel_Role.PRIMARY : pb.Channel_Role.DISABLED,
      settings: pb.ChannelSettings(
        name: index == 0 ? 'Main' : '',
        psk: [1],
        uplinkEnabled: true,
        moduleSettings: pb.ModuleSettings(positionPrecision: 24),
      ),
    ),
  );
  bool ignoreMutations = false;
  bool failReadback = false;
  bool rejectMutations = false;
  bool rebootOnMutation = false;
  bool closed = false;
  Completer<void>? heldTextWrite;
  void Function()? onLastChannelRead;
  int textWrites = 0;

  @override
  Stream<void> get dataAvailable => _available.stream;
  @override
  Stream<void> get disconnected => _lost.stream;
  @override
  Future<void> open(String deviceId, {bool persistent = false}) async {}
  @override
  Future<List<int>> read() async => queue.isEmpty ? [] : queue.removeFirst();

  @override
  Future<void> write(List<int> bytes) async {
    final command = pb.ToRadio.fromBuffer(bytes);
    if (command.hasWantConfigId()) {
      enqueue(pb.FromRadio(myInfo: pb.MyNodeInfo(myNodeNum: 42)));
      configurationDownloads++;
      if (!omitLocalNodeOnRefresh || configurationDownloads == 1) {
        enqueue(
          pb.FromRadio(
            nodeInfo: pb.NodeInfo(
              num: 42,
              user: owner,
              position: localPosition,
            ),
          ),
        );
      }
      enqueue(pb.FromRadio(channel: channels[0]));
      enqueue(pb.FromRadio(config: pb.Config(lora: lora)));
      enqueue(pb.FromRadio(configCompleteId: command.wantConfigId));
      return;
    }
    if (command.packet.decoded.portnum == pb.PortNum.TEXT_MESSAGE_APP) {
      textWrites++;
      await heldTextWrite?.future;
      return;
    }
    final request = pb.AdminMessage.fromBuffer(command.packet.decoded.payload);
    adminMessages.add(request);
    pb.AdminMessage? response;
    if (request.hasGetOwnerRequest()) {
      if (failReadback && mutations.isNotEmpty) {
        throw StateError('Readback failed');
      }
      response = pb.AdminMessage(getOwnerResponse: owner);
    } else if (request.hasGetConfigRequest()) {
      response = pb.AdminMessage(
        getConfigResponse: switch (request.getConfigRequest) {
          pb.AdminMessage_ConfigType.LORA_CONFIG => pb.Config(lora: lora),
          pb.AdminMessage_ConfigType.POSITION_CONFIG => pb.Config(
            position: position,
          ),
          _ => pb.Config(security: security),
        },
      );
    } else if (request.hasGetChannelRequest()) {
      response = pb.AdminMessage(
        getChannelResponse: channels[request.getChannelRequest - 1],
      );
      if (request.getChannelRequest == 8) {
        final callback = onLastChannelRead;
        onLastChannelRead = null;
        callback?.call();
      }
    } else {
      mutations.add(request);
      if (!ignoreMutations && !rejectMutations) {
        if (request.hasSetOwner()) owner = request.setOwner;
        if (request.hasSetChannel()) {
          // Admin protobuf contract: promoting a channel automatically demotes
          // the previous primary; clients send only the newly primary channel.
          if (request.setChannel.role == pb.Channel_Role.PRIMARY) {
            for (final channel in channels) {
              if (channel.role == pb.Channel_Role.PRIMARY) {
                channel.role = pb.Channel_Role.SECONDARY;
              }
            }
          }
          channels[request.setChannel.index] = request.setChannel;
        }
        if (request.hasSetConfig() && request.setConfig.hasLora()) {
          lora = request.setConfig.lora;
        }
        if (request.hasSetConfig() && request.setConfig.hasSecurity()) {
          security = request.setConfig.security;
        }
        if (request.hasSetConfig() && request.setConfig.hasPosition()) {
          position = request.setConfig.position;
        }
        if (request.hasSetFixedPosition()) {
          if (!ignoreFixedCoordinates) localPosition = request.setFixedPosition;
          position.fixedPosition = true;
        }
        if (request.hasRemoveFixedPosition()) {
          position.fixedPosition = false;
          localPosition = null;
        }
      }
      if (rebootOnMutation) {
        _lost.add(null);
        return;
      }
    }
    response?.sessionPasskey = List.filled(8, 9);
    enqueue(
      pb.FromRadio(
        packet: pb.MeshPacket(
          from: 42,
          to: 0,
          decoded: pb.Data(
            requestId: command.packet.id,
            portnum: response == null
                ? pb.PortNum.ROUTING_APP
                : pb.PortNum.ADMIN_APP,
            payload:
                response?.writeToBuffer() ??
                pb.Routing(
                  errorReason: rejectMutations
                      ? pb.Routing_Error.NOT_AUTHORIZED
                      : pb.Routing_Error.NONE,
                ).writeToBuffer(),
          ),
        ),
      ),
    );
  }

  void enqueue(pb.FromRadio response) {
    queue.add(response.writeToBuffer());
    _available.add(null);
  }

  @override
  Future<void> close() async {
    if (closed) return;
    closed = true;
    await _available.close();
    await _lost.close();
  }
}
