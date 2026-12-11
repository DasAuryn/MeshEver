import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/generated/meshtastic/channel.pb.dart' as pb;
import 'package:meshever/generated/meshtastic/config.pb.dart' as pb;
import 'package:meshever/generated/meshtastic/device_ui.pb.dart' as pb;
import 'package:meshever/generated/meshtastic/mesh.pb.dart' as pb;
import 'package:meshever/generated/meshtastic/module_config.pb.dart' as pb;
import 'package:meshever/l10n/app_localizations.dart';
import 'package:meshever/radio/meshtastic_settings.dart';
import 'package:meshever/radio/meshtastic_settings_groups.dart';
import 'package:meshever/radio/protobuf_settings_fields.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:meshever/radio/radio_settings.dart';
import 'package:meshever/ui/app_theme.dart';
import 'package:meshever/ui/radio_settings_group_page.dart';
import 'package:meshever/ui/radio_settings_page.dart';

import 'app_controller_test.dart' show TestRadio, TestScanner, deviceA;

const _captureSettings = bool.fromEnvironment('CAPTURE_SETTINGS_UI');
const _surface = ValueKey('settings-review-surface');

class _CatalogRadio extends TestRadio {
  _CatalogRadio() : super(MeshProtocol.meshtastic);

  final token = Object();
  final groupReads = <String>[];
  final snapshot = MeshtasticSettingsSnapshot(
    owner: pb.User(longName: 'Alpha', shortName: 'ALFA'),
    lora: pb.Config_LoRaConfig(
      region: pb.Config_LoRaConfig_RegionCode.EU_868,
      usePreset: true,
      modemPreset: pb.Config_LoRaConfig_ModemPreset.LONG_FAST,
      bandwidth: 250,
      spreadFactor: 11,
      codingRate: 5,
      frequencyOffset: 0.25,
      overrideFrequency: 869.525,
      txPower: 20,
      hopLimit: 3,
      txEnabled: true,
    ),
    security: pb.Config_SecurityConfig(
      publicKey: List.filled(32, 3),
      adminKey: [List.filled(32, 4)],
    ),
    position: pb.Config_PositionConfig(
      gpsMode: pb.Config_PositionConfig_GpsMode.DISABLED,
      positionBroadcastSecs: 900,
    ),
    channels: [
      for (var index = 0; index < 8; index++)
        pb.Channel(
          index: index,
          role: index == 0 ? pb.Channel_Role.PRIMARY : pb.Channel_Role.DISABLED,
          settings: pb.ChannelSettings(
            name: index == 0 ? 'Public' : '',
            psk: [1],
            uplinkEnabled: true,
            downlinkEnabled: false,
            moduleSettings: pb.ModuleSettings(positionPrecision: 16),
          ),
        ),
    ],
  );

  @override
  bool get supportsSettings => true;

  @override
  Object get settingsSessionToken => token;

  @override
  Future<RadioSettings> readSettings() async => snapshot.toSettings(
    token,
    deviceId!,
    localPosition: pb.Position(latitudeI: 500000000, longitudeI: 80000000),
  );

  @override
  Future<RadioSettingsDocument> readSettingsGroup(String groupId) async {
    groupReads.add(groupId);
    final group = switch (groupId) {
      'owner' => MeshtasticSettingsGroupSnapshot(
        id: groupId,
        message: snapshot.owner,
      ),
      'config:1' => MeshtasticSettingsGroupSnapshot(
        id: groupId,
        message: snapshot.position,
      ),
      'config:5' => MeshtasticSettingsGroupSnapshot(
        id: groupId,
        message: snapshot.lora,
      ),
      'config:7' => MeshtasticSettingsGroupSnapshot(
        id: groupId,
        message: snapshot.security,
      ),
      'module:6' => MeshtasticSettingsGroupSnapshot(
        id: groupId,
        message: pb.ModuleConfig_CannedMessageConfig(),
      ),
      'module:2' => MeshtasticSettingsGroupSnapshot(
        id: groupId,
        message: pb.ModuleConfig_ExternalNotificationConfig(enabled: true),
      ),
      'cannedMessages' => MeshtasticSettingsGroupSnapshot(
        id: groupId,
        text: 'Hallo|Bin unterwegs',
      ),
      'ringtone' => MeshtasticSettingsGroupSnapshot(
        id: groupId,
        text: 'alarm:d=4,o=5,b=120:c,e,g',
      ),
      _ when groupId.startsWith('channel:') => MeshtasticSettingsGroupSnapshot(
        id: groupId,
        message: snapshot.channels[int.parse(groupId.split(':')[1])],
      ),
      _ => throw UnsupportedError(groupId),
    };
    return group.document(token, deviceId!, firmwareVersion: '2.8.0');
  }
}

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await _reveal(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _reveal(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      300,
      scrollable: find.byType(Scrollable).first,
    );
  } else {
    await tester.ensureVisible(finder);
  }
  await tester.pumpAndSettle();
}

Future<_CatalogRadio> _show(
  WidgetTester tester,
  TargetPlatform platform, {
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final controller = AppController(
    createRadio: (_) => _CatalogRadio(),
    scanner: TestScanner(),
    reconnectDelays: const [Duration(hours: 1)],
  );
  addTearDown(controller.dispose);
  await controller.connectDevice(0, deviceA);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _surface,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: meshTheme().copyWith(platform: platform),
        locale: const Locale('de'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: RadioSettingsPage(controller: controller, slotIndex: 0),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller.slots.first.endpoint as _CatalogRadio;
}

Future<void> _capture(WidgetTester tester, String filename) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_surface),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final file = File('output/ui-review/$filename.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(data!.buffer.asUint8List());
  });
}

void main() {
  test('GPIO numbers stay visible while credentials remain sensitive', () {
    final gpioFields = ProtobufSettingsFields.describe(
      pb.ModuleConfig_CannedMessageConfig(
        inputbrokerPinA: 12,
        inputbrokerPinB: 13,
        inputbrokerPinPress: 14,
      ),
    );
    for (final id in ['2', '3', '4']) {
      expect(
        gpioFields.singleWhere((field) => field.id == id).sensitive,
        isFalse,
      );
    }
    for (final (fields, id) in [
      (
        ProtobufSettingsFields.describe(
          pb.ModuleConfig_DetectionSensorConfig(monitorPin: 12),
        ),
        '6',
      ),
      (
        ProtobufSettingsFields.describe(
          pb.ModuleConfig_AudioConfig(pttPin: 13),
        ),
        '2',
      ),
      (ProtobufSettingsFields.describe(pb.RemoteHardwarePin(gpioPin: 14)), '1'),
    ]) {
      expect(fields.singleWhere((field) => field.id == id).sensitive, isFalse);
    }
    for (final (fields, id) in [
      (
        ProtobufSettingsFields.describe(
          pb.Config_BluetoothConfig(fixedPin: 123456),
        ),
        '3',
      ),
      (
        ProtobufSettingsFields.describe(pb.DeviceUIConfig(pinCode: 123456)),
        '6',
      ),
      (
        ProtobufSettingsFields.describe(
          pb.Config_NetworkConfig(wifiPsk: 'fixture-password'),
        ),
        '4',
      ),
      (
        ProtobufSettingsFields.describe(
          pb.ModuleConfig_MQTTConfig(password: 'fixture-password'),
        ),
        '4',
      ),
      (
        ProtobufSettingsFields.describe(
          pb.ChannelSettings(psk: List.filled(32, 5)),
        ),
        '2',
      ),
      (
        ProtobufSettingsFields.describe(
          pb.Config_SecurityConfig(publicKey: List.filled(32, 6)),
        ),
        '1',
      ),
      (
        ProtobufSettingsFields.describe(
          pb.Config_SecurityConfig(adminKey: [List.filled(32, 7)]),
        ),
        '3',
      ),
    ]) {
      expect(fields.singleWhere((field) => field.id == id).sensitive, isTrue);
    }
  });

  testWidgets(
    'capture complete settings overview for visual review',
    (tester) async {
      await tester.runAsync(() async {
        final executable = File(Platform.resolvedExecutable);
        final sdk = executable.parent.parent.parent.parent.parent.parent;
        final fontDirectory =
            Platform.environment['PLAY_CAPTURE_FONT_DIR'] ??
            '${sdk.path}/bin/cache/artifacts/material_fonts';
        final loader = FontLoader('Roboto');
        for (final filename in [
          'Roboto-Regular.ttf',
          'Roboto-Medium.ttf',
          'Roboto-Bold.ttf',
        ]) {
          loader.addFont(
            Future.value(
              ByteData.sublistView(
                await File('$fontDirectory/$filename').readAsBytes(),
              ),
            ),
          );
        }
        await loader.load();
        await (FontLoader(
          'MaterialIcons',
        )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
      });
      await _show(tester, TargetPlatform.android);
      await _capture(tester, 'settings-overview');
      await _tap(tester, _key('settings-catalog-modules'));
      await _tap(tester, _key('settings-group-module:6'));
      await _capture(tester, 'settings-module');
      expect(tester.takeException(), isNull);
    },
    skip: !_captureSettings,
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      '$platform settings start compact and device catalog has no duplicates',
      (tester) async {
        await _show(
          tester,
          platform,
          size: const Size(320, 740),
          textScale: 1.4,
        );
        for (final section in [
          'name',
          'position',
          'channels',
          'lora',
          'security',
        ]) {
          expect(_key('settings-section-$section'), findsOneWidget);
        }
        expect(find.byType(TextFormField).hitTestable(), findsNothing);
        await _reveal(tester, _key('settings-catalog-modules'));
        expect(_key('settings-catalog-device'), findsOneWidget);
        expect(_key('settings-catalog-modules'), findsOneWidget);
        await _tap(tester, _key('settings-catalog-device'));
        for (final group in [
          'config:0',
          'config:2',
          'config:3',
          'config:4',
          'config:6',
          'config:9',
        ]) {
          expect(_key('settings-group-$group'), findsOneWidget);
        }
        for (final group in [
          'owner',
          'config:1',
          'config:5',
          'config:7',
          for (var index = 0; index < 8; index++) 'channel:$index',
        ]) {
          expect(_key('settings-group-$group'), findsNothing);
        }
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );

    testWidgets(
      '$platform modules expose messages and ringtone through their module',
      (tester) async {
        final radio = await _show(tester, platform);
        await _tap(tester, _key('settings-catalog-modules'));
        for (var index = 0; index < 17; index++) {
          expect(_key('settings-group-module:$index'), findsOneWidget);
        }
        expect(_key('settings-group-cannedMessages'), findsNothing);
        expect(_key('settings-group-ringtone'), findsNothing);
        expect(find.text('Vorgefertigte Nachrichten'), findsOneWidget);
        await _tap(tester, _key('settings-group-module:6'));
        final cannedModule = tester.widget<RadioSettingsGroupPage>(
          find.byType(RadioSettingsGroupPage),
        );
        expect(cannedModule.relatedGroups.map((group) => group.id), [
          'cannedMessages',
        ]);
        for (final id in ['2', '3', '4']) {
          final gpioInput = tester.widget<TextField>(
            find.descendant(
              of: _key('settings-field-$id'),
              matching: find.byType(TextField),
            ),
          );
          expect(gpioInput.obscureText, isFalse);
          expect(gpioInput.controller!.text, '0');
        }
        await _tap(tester, _key('settings-group-cannedMessages'));
        expect(radio.groupReads, ['module:6', 'cannedMessages']);
        expect(
          tester
              .widget<TextFormField>(_key('settings-field-value'))
              .controller!
              .text,
          'Hallo|Bin unterwegs',
        );
        await _tap(tester, find.byType(BackButton));
        await _tap(tester, find.byType(BackButton));
        await _tap(tester, _key('settings-group-module:2'));
        final notificationModule = tester.widget<RadioSettingsGroupPage>(
          find.byType(RadioSettingsGroupPage),
        );
        expect(notificationModule.relatedGroups.map((group) => group.id), [
          'ringtone',
        ]);
        await _tap(tester, _key('settings-group-ringtone'));
        expect(radio.groupReads.last, 'ringtone');
        expect(
          tester
              .widget<TextFormField>(_key('settings-field-value'))
              .controller!
              .text,
          'alarm:d=4,o=5,b=120:c,e,g',
        );
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );

    testWidgets(
      '$platform additional LoRa options retain frequency offset and override',
      (tester) async {
        final radio = await _show(tester, platform);
        await _tap(tester, _key('settings-section-lora'));
        await _tap(tester, _key('settings-advanced-lora'));
        final page = tester.widget<RadioSettingsGroupPage>(
          find.byType(RadioSettingsGroupPage),
        );
        expect(page.group.id, 'config:5');
        expect(page.excludedFieldIds, {
          '1',
          '2',
          '3',
          '4',
          '5',
          '7',
          '8',
          '9',
          '10',
          '11',
        });
        for (final id in page.excludedFieldIds) {
          expect(_key('settings-field-$id'), findsNothing);
        }
        await tester.ensureVisible(_key('settings-field-6'));
        expect(_key('settings-field-6').hitTestable(), findsOneWidget);
        await tester.ensureVisible(_key('settings-field-14'));
        expect(_key('settings-field-14').hitTestable(), findsOneWidget);
        expect(radio.groupReads, ['config:5']);
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );

    testWidgets(
      '$platform channel extras preserve MQTT and hide duplicate name key role',
      (tester) async {
        final radio = await _show(tester, platform);
        await _tap(tester, _key('settings-section-channels'));
        await _tap(tester, _key('settings-advanced-channels'));
        final page = tester.widget<RadioSettingsGroupPage>(
          find.byType(RadioSettingsGroupPage),
        );
        expect(page.group.id, 'channel:0');
        expect(page.excludedFieldIds, {'1', '2.2', '2.3', '3'});
        await _tap(
          tester,
          find.byKey(const PageStorageKey('settings-field-group-2')),
        );
        for (final id in page.excludedFieldIds) {
          expect(_key('settings-field-$id'), findsNothing);
        }
        await tester.ensureVisible(_key('settings-field-2.5'));
        expect(_key('settings-field-2.5').hitTestable(), findsOneWidget);
        expect(radio.groupReads, ['channel:0']);
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }
}
