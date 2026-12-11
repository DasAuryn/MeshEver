import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/l10n/app_localizations.dart';
import 'package:meshever/platform/phone_location.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:meshever/radio/radio_settings.dart';
import 'package:meshever/ui/app_theme.dart';
import 'package:meshever/ui/radio_position_section.dart';
import 'package:meshever/ui/radio_settings_page.dart';

import 'app_controller_test.dart' show TestRadio, TestScanner, deviceA;

const _mtPosition = RadioPositionSettings(
  gpsEnabled: true,
  fixedPosition: false,
  latitude: 51.5,
  longitude: 0,
  altitudeMeters: 75,
  smartEnabled: true,
  smartMinimumDistanceMeters: 100,
  smartMinimumIntervalSeconds: 30,
  broadcastIntervalSeconds: 900,
  gpsUpdateIntervalSeconds: 60,
);

RadioSettings _settings(RadioPositionSettings? position, {Object? session}) =>
    RadioSettings(
      sessionToken: session ?? Object(),
      deviceId: deviceA.id,
      name: 'Alpha',
      shortName: 'ALFA',
      channels: [],
      lora: const RadioLoRaSettings(
        bandwidthKhz: 250,
        spreadingFactor: 11,
        codingRate: 5,
      ),
      position: position,
    );

class _Phone implements PhoneLocationService {
  final requests = <bool>[];
  Object? error;
  Completer<PhonePosition>? pending;
  PhonePosition result = const PhonePosition(
    latitude: 52.52,
    longitude: 13.4,
    approximate: true,
  );

  @override
  Future<PhonePosition> current({required bool approximate}) async {
    requests.add(approximate);
    if (error case final error?) throw error;
    return await pending?.future ?? result;
  }
}

class _Radio extends TestRadio {
  _Radio(super.protocol);
  RadioSettings settings = _settings(_mtPosition);
  final writes = <RadioSettingsChange>[];

  @override
  bool get supportsSettings => true;

  @override
  Object get settingsSessionToken => settings.sessionToken;

  @override
  Future<RadioSettings> readSettings() async => settings;

  @override
  Future<SettingsWriteResult> saveSettings(RadioSettingsChange change) async {
    writes.add(change);
    if (change is RadioPositionChange) {
      settings = _settings(change.position, session: settings.sessionToken);
    }
    return SettingsWriteResult(
      status: SettingsWriteStatus.verified,
      description: 'Vom Gerät erneut gelesen und bestätigt.',
      settings: settings,
    );
  }
}

Widget _app(Widget child, {String language = 'de', double scale = 1}) =>
    MaterialApp(
      locale: Locale(language),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: meshTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );

Widget _section(
  RadioSettings settings,
  _Phone phone,
  List<RadioSettingsChange> writes, {
  MeshProtocol protocol = MeshProtocol.meshtastic,
  bool enabled = true,
}) => RadioPositionSection(
  settings: settings,
  protocol: protocol,
  enabled: enabled,
  save: (change) async => writes.add(change),
  phoneLocation: phone,
);

Finder _key(String value) => find.byKey(ValueKey(value));

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = _key(key);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, String id, String value) async {
  final finder = _key('position-$id');
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.enterText(finder, value);
  await tester.pump();
}

String _text(WidgetTester tester, String id) =>
    tester.widget<TextFormField>(_key('position-$id')).controller!.text;

void main() {
  testWidgets(
    'settings page injects phone lookup as draft; explicit save verifies',
    (tester) async {
      final phone = _Phone();
      final controller = AppController(
        createRadio: _Radio.new,
        scanner: TestScanner(),
      );
      addTearDown(controller.dispose);
      await controller.connectDevice(0, deviceA);
      final radio = controller.slots[0].endpoint as _Radio;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: meshTheme(),
          home: RadioSettingsPage(
            controller: controller,
            slotIndex: 0,
            phoneLocation: phone,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('GPS & Position'), findsOneWidget);
      expect(phone.requests, isEmpty);
      expect(radio.writes, isEmpty);

      await _tap(tester, 'settings-section-position');
      await _tap(tester, 'position-phone');
      expect(phone.requests, [true]);
      expect(radio.writes, isEmpty);
      expect(_text(tester, 'latitude'), '52.52');
      expect(_text(tester, 'longitude'), '13.4');
      expect(
        tester.widget<SwitchListTile>(_key('position-gps-enabled')).value,
        isFalse,
      );
      expect(
        tester.widget<SwitchListTile>(_key('position-fixed')).value,
        isTrue,
      );
      expect(
        find.textContaining('kann sofort eine Positionsmeldung'),
        findsOneWidget,
      );

      await _tap(tester, 'settings-save-position');
      final change = radio.writes.single as RadioPositionChange;
      expect(change.position.latitude, 52.52);
      expect(change.position.longitude, 13.4);
      expect(change.position.fixedPosition, isTrue);
      expect(change.position.gpsEnabled, isFalse);
      expect(change.position.altitudeMeters, 75);
      expect(change.position.smartMinimumDistanceMeters, 100);
      expect(change.position.smartMinimumIntervalSeconds, 30);
      expect(change.position.broadcastIntervalSeconds, 900);
      expect(change.position.gpsUpdateIntervalSeconds, 60);
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await tester.pump();
      expect(
        tester.widget<Text>(_key('settings-result')).data,
        contains('Änderung bestätigt.'),
      );
      expect(radio.sends, isEmpty);
      expect(phone.requests, [true]);
    },
  );

  testWidgets(
    'MT fixed coordinates accept zero axes and comma decimals; empty altitude preserves',
    (tester) async {
      final writes = <RadioSettingsChange>[];
      final settings = _settings(_mtPosition);
      await tester.pumpWidget(_app(_section(settings, _Phone(), writes)));
      await tester.pumpAndSettle();
      await _tap(tester, 'position-fixed');
      await _enter(tester, 'latitude', '0');
      await _enter(tester, 'longitude', '-12,5');
      await _enter(tester, 'altitude', '');
      await _enter(tester, 'minimum-distance', '0');
      await _enter(tester, 'minimum-interval', '4294967295');
      await _tap(tester, 'settings-save-position');
      final change = writes.single as RadioPositionChange;
      expect(identical(change.sessionToken, settings.sessionToken), isTrue);
      expect(change.position.latitude, 0);
      expect(change.position.longitude, -12.5);
      expect(change.position.altitudeMeters, 75);
      expect(change.position.smartMinimumDistanceMeters, 0);
      expect(change.position.smartMinimumIntervalSeconds, 4294967295);
    },
  );

  testWidgets(
    'invalid coordinates, altitude and intervals block the radio write',
    (tester) async {
      final writes = <RadioSettingsChange>[];
      await tester.pumpWidget(
        _app(_section(_settings(_mtPosition), _Phone(), writes)),
      );
      await tester.pumpAndSettle();
      await _tap(tester, 'position-fixed');
      for (final entry in <String, String>{
        'latitude': 'NaN',
        'longitude': '181',
        'altitude': '2147483648',
        'minimum-distance': '-1',
        'broadcast-interval': '4294967296',
      }.entries) {
        await _enter(tester, entry.key, entry.value);
      }
      await _tap(tester, 'settings-save-position');
      expect(writes, isEmpty);
      expect(find.textContaining('-90'), findsOneWidget);
      expect(find.textContaining('-180'), findsOneWidget);
      expect(find.textContaining('2147483647'), findsOneWidget);
      expect(find.textContaining('4294967295'), findsNWidgets(2));
    },
  );

  testWidgets(
    'MC exposes reported sharing and coordinates, no invented smart/fixed/altitude',
    (tester) async {
      final writes = <RadioSettingsChange>[];
      final settings = _settings(
        const RadioPositionSettings(
          fixedPosition: true,
          latitude: 0,
          longitude: 0,
          sharePosition: false,
        ),
      );
      await tester.pumpWidget(
        _app(
          _section(settings, _Phone(), writes, protocol: MeshProtocol.meshcore),
        ),
      );
      await tester.pumpAndSettle();
      for (final id in ['smart', 'fixed', 'gps-enabled', 'altitude']) {
        expect(_key('position-$id'), findsNothing);
      }
      await _tap(tester, 'position-share');
      expect(writes, isEmpty);
      await _tap(tester, 'settings-save-position');
      final change = writes.single as RadioPositionChange;
      expect(change.position.latitude, 0);
      expect(change.position.longitude, 0);
      expect(change.position.fixedPosition, isTrue);
      expect(change.position.sharePosition, isTrue);
      expect(change.position.smartEnabled, isNull);
      expect(change.position.gpsEnabled, isNull);
      expect(change.position.altitudeMeters, isNull);
    },
  );

  testWidgets(
    'MC hardware GPS can be disabled to edit the static coordinates',
    (tester) async {
      final writes = <RadioSettingsChange>[];
      await tester.pumpWidget(
        _app(
          _section(
            _settings(
              const RadioPositionSettings(
                gpsEnabled: true,
                fixedPosition: false,
                latitude: 48,
                longitude: 11,
                sharePosition: true,
              ),
            ),
            _Phone(),
            writes,
            protocol: MeshProtocol.meshcore,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_key('position-latitude'), findsNothing);
      await _tap(tester, 'position-gps-enabled');
      await _enter(tester, 'latitude', '49');
      await _tap(tester, 'settings-save-position');
      final p = (writes.single as RadioPositionChange).position;
      expect(p.gpsEnabled, isFalse);
      expect(p.fixedPosition, isTrue);
      expect(p.latitude, 49);
      expect(p.sharePosition, isTrue);
    },
  );

  testWidgets(
    'precise phone choice is explicit and altitude is rounded to metres',
    (tester) async {
      final writes = <RadioSettingsChange>[];
      final phone = _Phone()
        ..result = const PhonePosition(
          latitude: 12.345678,
          longitude: 98.765432,
          altitudeMeters: 32.7,
          approximate: false,
        );
      await tester.pumpWidget(
        _app(_section(_settings(_mtPosition), phone, writes)),
      );
      await tester.pumpAndSettle();
      await _tap(tester, 'position-phone-accuracy-true');
      await tester.tap(find.text('Genau').last);
      await tester.pumpAndSettle();
      await _tap(tester, 'position-phone');
      expect(phone.requests, [false]);
      expect(_text(tester, 'latitude'), '12.345678');
      expect(_text(tester, 'altitude'), '33');
      expect(
        find.textContaining('Genaue Position übernommen.'),
        findsOneWidget,
      );
      expect(writes, isEmpty);
    },
  );

  for (final language in ['de', 'en', 'fr']) {
    testWidgets('phone denial and title are localized in $language', (
      tester,
    ) async {
      final phone = _Phone()..error = const PhoneLocationException('denied');
      final writes = <RadioSettingsChange>[];
      await tester.pumpWidget(
        _app(
          _section(_settings(_mtPosition), phone, writes),
          language: language,
        ),
      );
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(
        tester.element(find.byType(RadioPositionSection)),
      );
      expect(find.text(l10n.positionTitle), findsOneWidget);
      await _tap(tester, 'position-phone');
      expect(find.text(l10n.positionPhonePermissionDenied), findsOneWidget);
      expect(writes, isEmpty);
      expect(_key('position-latitude'), findsNothing);
    });
  }

  testWidgets(
    'late phone result cannot fill a replacement connection session',
    (tester) async {
      final phone = _Phone()..pending = Completer<PhonePosition>();
      final writes = <RadioSettingsChange>[];
      await tester.pumpWidget(
        _app(_section(_settings(_mtPosition), phone, writes)),
      );
      await tester.pumpAndSettle();
      await _tap(tester, 'position-phone');
      expect(
        tester.widget<FilledButton>(_key('settings-save-position')).onPressed,
        isNull,
      );
      await tester.pumpWidget(
        _app(
          _section(
            _settings(
              const RadioPositionSettings(
                gpsEnabled: false,
                fixedPosition: true,
                latitude: 1,
                longitude: 2,
              ),
            ),
            phone,
            writes,
          ),
        ),
      );
      phone.pending!.complete(phone.result);
      await tester.pumpAndSettle();
      expect(_text(tester, 'latitude'), '1.0');
      expect(_text(tester, 'longitude'), '2.0');
      expect(find.textContaining('Position übernommen.'), findsNothing);
      expect(writes, isEmpty);
    },
  );

  testWidgets('position draft survives an unrelated settings rebuild', (
    tester,
  ) async {
    final writes = <RadioSettingsChange>[];
    final phone = _Phone();
    final session = Object();
    await tester.pumpWidget(
      _app(_section(_settings(_mtPosition, session: session), phone, writes)),
    );
    await tester.pumpAndSettle();
    await _tap(tester, 'position-fixed');
    await _enter(tester, 'latitude', '11.25');
    await tester.pumpWidget(
      _app(_section(_settings(_mtPosition, session: session), phone, writes)),
    );
    await tester.pumpAndSettle();
    expect(_text(tester, 'latitude'), '11.25');
    expect(tester.widget<SwitchListTile>(_key('position-fixed')).value, isTrue);
    expect(phone.requests, isEmpty);
  });

  testWidgets('position section fits 320 points and 1.6 text scale', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final writes = <RadioSettingsChange>[];
    await tester.pumpWidget(
      _app(
        Padding(
          padding: const EdgeInsets.all(20),
          child: _section(_settings(_mtPosition), _Phone(), writes),
        ),
        language: 'fr',
        scale: 1.6,
      ),
    );
    await tester.pumpAndSettle();
    await _tap(tester, 'position-fixed');
    await _enter(tester, 'latitude', '91');
    await _tap(tester, 'settings-save-position');
    expect(writes, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
