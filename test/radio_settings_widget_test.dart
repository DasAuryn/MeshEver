import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/l10n/app_localizations.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:meshever/radio/radio_settings.dart';
import 'package:meshever/ui/app_theme.dart';
import 'package:meshever/ui/radio_settings_page.dart';
import 'package:meshever/ui/radio_identity.dart';

import 'app_controller_test.dart' show TestRadio, TestScanner, deviceA;

RadioSettings _initial(MeshProtocol protocol) {
  final mt = protocol == MeshProtocol.meshtastic;
  return RadioSettings(
    sessionToken: Object(),
    deviceId: deviceA.id,
    name: 'Alpha',
    shortName: mt ? 'ALFA' : null,
    channels: [
      RadioChannelSettings(
        index: 0,
        name: 'Erster',
        key: mt ? [1] : List.filled(16, 1),
      ),
      RadioChannelSettings(
        index: 1,
        name: 'Zweiter',
        key: List.filled(16, 2),
        role: mt ? RadioChannelRole.secondary : RadioChannelRole.primary,
      ),
    ],
    lora: RadioLoRaSettings(
      region: mt ? 3 : null,
      regions: mt
          ? const [
              RadioSettingOption(3, 'EU 868'),
              RadioSettingOption(4, 'EU 433'),
            ]
          : [],
      usePreset: mt,
      preset: mt ? 0 : null,
      presets: mt
          ? const [
              RadioSettingOption(0, 'LONG FAST'),
              RadioSettingOption(4, 'MEDIUM FAST'),
            ]
          : [],
      bandwidthKhz: 250,
      spreadingFactor: 11,
      codingRate: 5,
      frequencyMhz: mt ? null : 869.525,
      frequencySlot: mt ? 12 : null,
      txPower: mt ? 40 : 20,
      maxTxPower: mt ? null : 22,
      hopLimit: mt ? 3 : null,
      txEnabled: mt ? true : null,
    ),
    publicKey: List.filled(32, 3),
    adminKeys: mt ? [List.filled(32, 4)] : null,
  );
}

class _SettingsRadio extends TestRadio {
  _SettingsRadio(super.protocol) : settings = _initial(protocol);

  RadioSettings settings;
  int reads = 0;
  Object? readFailure;
  bool pendingWrite = false;
  final changes = <RadioSettingsChange>[];

  @override
  bool get supportsSettings => true;
  @override
  Object? get settingsSessionToken => settings.sessionToken;

  @override
  Future<RadioSettings> readSettings() async {
    reads++;
    if (readFailure case final error?) throw error;
    return settings;
  }

  @override
  Future<SettingsWriteResult> saveSettings(RadioSettingsChange change) async {
    changes.add(change);
    if (pendingWrite) {
      return const SettingsWriteResult(
        status: SettingsWriteStatus.pendingReconnect,
        description: 'Das Funkgerät startet neu.',
      );
    }
    final old = settings;
    settings = RadioSettings(
      sessionToken: old.sessionToken,
      deviceId: old.deviceId,
      name: change is RadioNameChange ? change.name : old.name,
      shortName: change is RadioNameChange ? change.shortName : old.shortName,
      channels: change is RadioChannelChange
          ? [
              for (final channel in old.channels)
                channel.index == change.channel.index
                    ? change.channel
                    : channel,
            ]
          : old.channels,
      lora: change is RadioLoRaChange ? change.lora : old.lora,
      publicKey: old.publicKey,
      adminKeys: change is RadioAdminKeysChange ? change.keys : old.adminKeys,
    );
    return SettingsWriteResult(
      status: SettingsWriteStatus.verified,
      description: 'Vom Gerät erneut gelesen und bestätigt.',
      settings: settings,
    );
  }

  void invalidateSession() {
    status = RadioStatus.disconnected;
    notifyListeners();
  }

  void resumeSession() {
    final old = settings;
    settings = RadioSettings(
      sessionToken: Object(),
      deviceId: old.deviceId,
      name: old.name,
      shortName: old.shortName,
      channels: old.channels,
      lora: old.lora,
      publicKey: old.publicKey,
      adminKeys: old.adminKeys,
    );
    status = RadioStatus.ready;
    notifyListeners();
  }
}

Future<(AppController, _SettingsRadio)> _setup(MeshProtocol protocol) async {
  final controller = AppController(
    createRadio: (_) => _SettingsRadio(protocol),
    scanner: TestScanner(),
    reconnectDelays: const [Duration(hours: 1)],
  );
  await controller.connectDevice(0, deviceA);
  return (controller, controller.slots[0].endpoint as _SettingsRadio);
}

void _setLoRa(_SettingsRadio radio, RadioLoRaSettings lora) {
  final old = radio.settings;
  radio.settings = RadioSettings(
    sessionToken: old.sessionToken,
    deviceId: old.deviceId,
    name: old.name,
    shortName: old.shortName,
    channels: old.channels,
    lora: lora,
    publicKey: old.publicKey,
    adminKeys: old.adminKeys,
  );
}

Finder _choice(String id) => find.byWidgetPredicate(
  (widget) =>
      widget.key is ValueKey<String> &&
      (widget.key! as ValueKey<String>).value.startsWith('settings-$id-'),
);

Widget _app(AppController controller, {String language = 'de'}) => MaterialApp(
  locale: Locale(language),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: meshTheme(),
  home: RadioSettingsPage(controller: controller, slotIndex: 0),
);

Finder _key(String id) => find.byKey(ValueKey('settings-$id'));

Future<void> _expandSections(WidgetTester tester) async {
  for (final id in ['name', 'position', 'channels', 'lora', 'security']) {
    final finder = find.byKey(ValueKey('settings-section-$id'));
    if (finder.evaluate().isEmpty) continue;
    final tile = tester.widget<ExpansionTile>(finder);
    final title = find
        .descendant(of: finder, matching: find.byWidget(tile.title))
        .first;
    if (ExpansibleController.of(tester.element(title)).isExpanded) continue;
    await tester.ensureVisible(title);
    await tester.pumpAndSettle();
    await tester.tap(title);
    await tester.pumpAndSettle();
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) await _expandSections(tester);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, String id, String value) async {
  if (_key(id).evaluate().isEmpty) await _expandSections(tester);
  await tester.ensureVisible(_key(id));
  await tester.pumpAndSettle();
  await tester.enterText(_key(id), value);
  await tester.pump();
}

String _text(WidgetTester tester, String id) =>
    tester.widget<TextFormField>(_key(id)).controller!.text;

TextField _inputWidget(WidgetTester tester, String id) =>
    tester.widget<TextField>(
      find.descendant(of: _key(id), matching: find.byType(TextField)),
    );

void main() {
  for (final language in ['de', 'en', 'fr']) {
    testWidgets('$language: settings errors never show native diagnostics', (
      tester,
    ) async {
      final (controller, radio) = await _setup(MeshProtocol.meshtastic);
      addTearDown(controller.dispose);
      radio.readFailure = PlatformException(
        code: 'unknown_private_code',
        message: 'Flutter native stack /Users/private',
      );
      await tester.pumpWidget(_app(controller, language: language));
      await tester.pumpAndSettle();
      await _expandSections(tester);
      final l10n = lookupAppLocalizations(Locale(language));
      expect(
        find.text(l10n.settingsReadFailed(l10n.runtimeUnexpectedError)),
        findsOneWidget,
      );
      expect(find.textContaining('PlatformException'), findsNothing);
      expect(find.textContaining('private'), findsNothing);
    });
  }

  for (final protocol in MeshProtocol.values) {
    testWidgets(
      '${protocol.label} settings fit 320pt with enlarged text and keep secrets masked',
      (tester) async {
        tester.view.physicalSize = const Size(320, 852);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final (controller, radio) = await _setup(protocol);
        addTearDown(controller.dispose);
        await tester.pumpWidget(_app(controller));
        await tester.pumpAndSettle();
        await _expandSections(tester);
        expect(radio.reads, 1);
        expect(_text(tester, 'name'), 'Alpha');
        await tester.ensureVisible(_key('channel-key'));
        await tester.pumpAndSettle();
        expect(_inputWidget(tester, 'channel-key').obscureText, isTrue);
        await _tap(tester, find.byTooltip('Schlüssel anzeigen'));
        final keyField = _inputWidget(tester, 'channel-key');
        expect(keyField.obscureText, isFalse);
        expect(keyField.enableIMEPersonalizedLearning, isFalse);
        await tester.ensureVisible(_key('public-key'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        if (protocol == MeshProtocol.meshtastic) {
          await tester.ensureVisible(_key('save-admin'));
          await tester.pumpAndSettle();
          expect(_inputWidget(tester, 'admin-0').obscureText, isTrue);
        } else {
          expect(_key('short-name'), findsNothing);
          expect(_key('save-admin'), findsNothing);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'UTF8 name validation and verified name save preserve other section drafts',
    (tester) async {
      final (controller, radio) = await _setup(MeshProtocol.meshtastic);
      addTearDown(controller.dispose);
      await tester.pumpWidget(_app(controller));
      await tester.pumpAndSettle();
      await _expandSections(tester);
      await _enter(tester, 'name', '😀' * 10);
      await _enter(tester, 'short-name', 'ÄÄÄ');
      await _tap(tester, _key('save-name'));
      expect(radio.changes, isEmpty);
      expect(find.text('Höchstens 39 UTF-8-Bytes erlaubt.'), findsOneWidget);
      expect(find.text('Höchstens 4 UTF-8-Bytes erlaubt.'), findsOneWidget);
      await _enter(tester, 'channel-name', 'Entwurf');
      await _enter(tester, 'name', 'Neuer Name');
      await _enter(tester, 'short-name', 'ÄÄ');
      await _tap(tester, _key('save-name'));
      expect(radio.changes.single, isA<RadioNameChange>());
      expect((radio.changes.single as RadioNameChange).shortName, 'ÄÄ');
      expect(_text(tester, 'channel-name'), 'Entwurf');
      expect(radio.settings.channels.first.name, 'Erster');
      await tester.scrollUntilVisible(
        _key('result'),
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(_key('result')).data,
        contains('Änderung bestätigt.'),
      );
    },
  );

  testWidgets('selecting a second channel writes its own name key and role', (
    tester,
  ) async {
    final (controller, radio) = await _setup(MeshProtocol.meshtastic);
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(controller));
    await tester.pumpAndSettle();
    await _expandSections(tester);
    await _tap(tester, _key('channel-0'));
    await _tap(tester, find.text('1 · Zweiter').last);
    expect(_text(tester, 'channel-name'), 'Zweiter');
    expect(base64Decode(_text(tester, 'channel-key')), List.filled(16, 2));
    await _tap(tester, _key('generate-channel-key'));
    final generated = base64Decode(_text(tester, 'channel-key'));
    expect(generated, hasLength(16));
    expect(radio.changes, isEmpty);
    await _tap(tester, _key('save-channel'));
    final change = radio.changes.single as RadioChannelChange;
    expect(change.channel.index, 1);
    expect(change.channel.name, 'Zweiter');
    expect(change.channel.role, RadioChannelRole.secondary);
    expect(change.channel.key, generated);
    expect(radio.settings.channels.first.key, [1]);
  });

  testWidgets(
    'MeshCore validates hex keys and preserves LoRa fields on frequency change',
    (tester) async {
      final (controller, radio) = await _setup(MeshProtocol.meshcore);
      addTearDown(controller.dispose);
      await tester.pumpWidget(_app(controller));
      await tester.pumpAndSettle();
      await _expandSections(tester);
      await _enter(tester, 'channel-key', 'aa' * 15);
      await _tap(tester, _key('save-channel'));
      expect(radio.changes, isEmpty);
      expect(
        find.text('Bitte einen gültigen 128-Bit-Schlüssel eingeben.'),
        findsOneWidget,
      );
      await _tap(tester, _key('generate-channel-key'));
      expect(_text(tester, 'channel-key'), matches(RegExp(r'^[0-9a-f]{32}$')));
      await _tap(tester, _key('save-channel'));
      expect(
        (radio.changes.single as RadioChannelChange).channel.key,
        hasLength(16),
      );
      await _enter(tester, 'frequency', '868,125');
      await _tap(tester, _key('save-lora'));
      final lora = (radio.changes.last as RadioLoRaChange).lora;
      expect(lora.frequencyMhz, 868.125);
      expect(lora.bandwidthKhz, 250);
      expect(lora.spreadingFactor, 11);
      expect(lora.codingRate, 5);
      expect(lora.txPower, 20);
      expect(lora.maxTxPower, 22);
      expect(lora.region, isNull);
      expect(lora.preset, isNull);
    },
  );

  testWidgets(
    'Meshtastic manual bandwidth supports fractional values and preserves existing power',
    (tester) async {
      final (controller, radio) = await _setup(MeshProtocol.meshtastic);
      addTearDown(controller.dispose);
      await tester.pumpWidget(_app(controller));
      await tester.pumpAndSettle();
      await _expandSections(tester);
      await _tap(tester, _key('use-preset'));
      await _enter(tester, 'bandwidth', '203,125');
      await _tap(tester, _key('save-lora'));
      final lora = (radio.changes.single as RadioLoRaChange).lora;
      expect(lora.usePreset, isFalse);
      expect(lora.bandwidthKhz, 203.125);
      expect(lora.region, 3);
      expect(lora.frequencySlot, 12);
      expect(lora.txPower, 40);
      expect(lora.hopLimit, 3);
      expect(lora.txEnabled, isTrue);
    },
  );

  testWidgets(
    'admin public keys require 32 bytes and reject duplicate entries',
    (tester) async {
      final (controller, radio) = await _setup(MeshProtocol.meshtastic);
      addTearDown(controller.dispose);
      await tester.pumpWidget(_app(controller));
      await tester.pumpAndSettle();
      await _expandSections(tester);
      await _enter(tester, 'admin-1', base64Encode(List.filled(16, 4)));
      await _tap(tester, _key('save-admin'));
      expect(radio.changes, isEmpty);
      expect(
        find.text(
          'Bitte einen gültigen öffentlichen 256-Bit-Admin-Schlüssel eingeben.',
        ),
        findsOneWidget,
      );
      await _enter(tester, 'admin-1', base64Encode(List.filled(32, 4)));
      await _tap(tester, _key('save-admin'));
      expect(radio.changes, isEmpty);
      expect(
        find.text('Admin-Schlüssel dürfen nicht doppelt vorkommen.'),
        findsOneWidget,
      );
      await _enter(tester, 'admin-1', base64Encode(List.filled(32, 5)));
      await _tap(tester, _key('save-admin'));
      final change = radio.changes.single as RadioAdminKeysChange;
      expect(change.keys, hasLength(2));
      expect(change.keys.last, List.filled(32, 5));
      expect(radio.settings.publicKey, List.filled(32, 3));
    },
  );

  testWidgets(
    'failed reads can retry and pending writes never replay after reconnect',
    (tester) async {
      final (controller, radio) = await _setup(MeshProtocol.meshtastic);
      addTearDown(controller.dispose);
      radio.readFailure = StateError('Testfehler');
      await tester.pumpWidget(_app(controller));
      await tester.pumpAndSettle();
      await _expandSections(tester);
      expect(find.textContaining('Testfehler'), findsNothing);
      expect(
        find.textContaining('Das hat leider nicht geklappt.'),
        findsOneWidget,
      );
      radio.readFailure = null;
      await _tap(tester, _key('refresh'));
      await _expandSections(tester);
      expect(_text(tester, 'name'), 'Alpha');
      radio.pendingWrite = true;
      await _enter(tester, 'name', 'Nicht bestätigt');
      await _tap(tester, _key('save-name'));
      expect(radio.changes, hasLength(1));
      expect(find.textContaining('Noch nicht bestätigt.'), findsOneWidget);
      expect(_key('name'), findsNothing);
      radio.invalidateSession();
      await tester.pumpAndSettle();
      radio.resumeSession();
      await tester.pumpAndSettle();
      await _expandSections(tester);
      expect(radio.reads, 3);
      expect(radio.changes, hasLength(1));
      expect(_text(tester, 'name'), 'Alpha');
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await tester.pump();
      expect(
        find.textContaining('Prüfe die zuvor unbestätigte Änderung.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'open settings page refuses a different device in the same slot',
    (tester) async {
      final (controller, radio) = await _setup(MeshProtocol.meshtastic);
      addTearDown(controller.dispose);
      await tester.pumpWidget(_app(controller));
      await tester.pumpAndSettle();
      await _expandSections(tester);
      await controller.disconnectSlot(0);
      await controller.connectDevice(
        0,
        const DiscoveredRadio(id: 'replacement', name: 'Other', rssi: -40),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Gerätezuordnung hat sich geändert'),
        findsOneWidget,
      );
      expect(_key('save-name'), findsNothing);
      expect(radio.changes, isEmpty);
      expect(tester.widget<IconButton>(_key('refresh')).onPressed, isNull);
    },
  );

  for (final language in ['en', 'fr']) {
    testWidgets(
      '$language settings translate labels and validation without changing names',
      (tester) async {
        tester.view.physicalSize = const Size(320, 852);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final (controller, radio) = await _setup(MeshProtocol.meshtastic);
        addTearDown(controller.dispose);
        await tester.pumpWidget(_app(controller, language: language));
        await tester.pumpAndSettle();
        await _expandSections(tester);
        expect(
          find.text(
            language == 'en'
                ? '${radioName(controller.active)} settings'
                : 'Réglages de ${radioName(controller.active)}',
          ),
          findsOneWidget,
        );
        expect(_text(tester, 'name'), 'Alpha');
        expect(_text(tester, 'channel-name'), 'Erster');
        await _enter(tester, 'name', '');
        await _tap(tester, _key('save-name'));
        expect(
          find.text(language == 'en' ? 'Enter a name.' : 'Saisissez un nom.'),
          findsOneWidget,
        );
        expect(radio.changes, isEmpty);
        await _enter(tester, 'name', 'Alpha');
        await _tap(tester, _key('save-name'));
        expect(radio.changes, hasLength(1));
        await tester.scrollUntilVisible(
          _key('result'),
          -250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(
          tester.widget<Text>(_key('result')).data,
          startsWith(
            language == 'en' ? 'Change confirmed.' : 'Modification confirmée.',
          ),
        );
        await tester.ensureVisible(_key('save-admin'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.textContaining('Base64'), findsNothing);
        expect(find.textContaining('base64'), findsNothing);
      },
    );
  }

  testWidgets(
    'Meshtastic offers five key modes and generates matching unsaved keys',
    (tester) async {
      final (controller, radio) = await _setup(MeshProtocol.meshtastic);
      addTearDown(controller.dispose);
      await tester.pumpWidget(_app(controller));
      await tester.pumpAndSettle();
      await _expandSections(tester);
      Finder mode() => find.byWidgetPredicate(
        (widget) =>
            widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>).value.startsWith(
              'settings-encryption-',
            ),
      );
      for (final (label, length) in [
        ('128 Bit', 16),
        ('256 Bit', 32),
        ('1 Byte', 1),
        ('Leer', 0),
        ('Standardschlüssel', 1),
      ]) {
        await _tap(tester, mode());
        await _tap(tester, find.text(label).last);
        final bytes = base64Decode(_text(tester, 'channel-key'));
        expect(bytes, hasLength(length));
        if (label == '1 Byte') expect(bytes.single, inInclusiveRange(2, 255));
        if (label == 'Standardschlüssel') expect(bytes, [1]);
        expect(radio.changes, isEmpty);
        expect(
          find.textContaining('Neuer Schlüssel vorbereitet.'),
          findsOneWidget,
        );
        if (label == '128 Bit' || label == '256 Bit') {
          await _tap(tester, _key('generate-channel-key'));
          final replacement = base64Decode(_text(tester, 'channel-key'));
          expect(replacement, hasLength(length));
          expect(replacement, isNot(bytes));
        }
      }
      await _tap(tester, _key('save-channel'));
      expect((radio.changes.single as RadioChannelChange).channel.key, [1]);
      expect(find.textContaining('Base64'), findsNothing);
      expect(find.textContaining('64 Bit'), findsNothing);
    },
  );

  for (final originalKey in [
    <int>[],
    [0],
    [1],
    [42],
    List.filled(16, 7),
    List.filled(32, 8),
  ]) {
    testWidgets(
      'untouched primary empty name and key $originalKey remain raw values',
      (tester) async {
        final (controller, radio) = await _setup(MeshProtocol.meshtastic);
        addTearDown(controller.dispose);
        final old = radio.settings;
        radio.settings = RadioSettings(
          sessionToken: old.sessionToken,
          deviceId: old.deviceId,
          name: old.name,
          shortName: old.shortName,
          channels: [
            RadioChannelSettings(
              index: 0,
              name: '',
              key: originalKey,
              role: RadioChannelRole.primary,
            ),
          ],
          lora: old.lora,
          publicKey: old.publicKey,
          adminKeys: old.adminKeys,
        );
        await tester.pumpWidget(_app(controller));
        await tester.pumpAndSettle();
        await _expandSections(tester);
        expect(find.text('0 · Primary Channel'), findsOneWidget);
        expect(_text(tester, 'channel-name'), isEmpty);
        await _tap(tester, _key('save-channel'));
        final saved = (radio.changes.single as RadioChannelChange).channel;
        expect(saved.name, isEmpty);
        expect(saved.key, originalKey);
      },
    );
  }

  testWidgets(
    'MeshCore presets are searchable drafts and manual dropdowns select custom',
    (tester) async {
      tester.view.physicalSize = const Size(320, 852);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final (controller, radio) = await _setup(MeshProtocol.meshcore);
      addTearDown(controller.dispose);
      await tester.pumpWidget(_app(controller, language: 'fr'));
      await tester.pumpAndSettle();
      await _expandSections(tester);
      await _tap(tester, _key('community-preset'));
      await _enter(tester, 'preset-search', 'Canada');
      final unsupported = tester.widget<ListTile>(_key('preset-canada'));
      expect(unsupported.enabled, isFalse);
      expect(unsupported.onTap, isNull);
      expect(find.textContaining('firmware plus récent'), findsOneWidget);
      await _enter(tester, 'preset-search', 'EU/UK (Narrow)');
      expect(tester.takeException(), isNull);
      await _tap(tester, _key('preset-eu-uk-narrow'));
      expect(_text(tester, 'frequency'), '869.618');
      expect(radio.changes, isEmpty);
      expect(find.text('EU/UK (Narrow)'), findsOneWidget);
      expect(
        tester
            .widget<DropdownButtonFormField<num>>(_choice('bandwidth'))
            .initialValue,
        62.5,
      );
      expect(
        tester.widget<DropdownButtonFormField<num>>(_choice('sf')).initialValue,
        8,
      );
      expect(
        tester.widget<DropdownButtonFormField<num>>(_choice('cr')).initialValue,
        8,
      );
      await _tap(tester, _choice('sf'));
      await _tap(tester, find.text('9').last);
      expect(find.text('Personnalisé'), findsOneWidget);
      await _tap(tester, _key('save-lora'));
      final written = (radio.changes.single as RadioLoRaChange).lora;
      expect(written.frequencyMhz, 869.618);
      expect(written.bandwidthKhz, 62.5);
      expect(written.spreadingFactor, 9);
      expect(written.codingRate, 8);
      expect(written.usePreset, isFalse);
      expect(written.preset, isNull);
      expect(written.pathHashSize, isNull);
      expect(written.txPower, 20);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'MeshCore applies a preset hash and preserves it in presets without a hash',
    (tester) async {
      final (controller, radio) = await _setup(MeshProtocol.meshcore);
      addTearDown(controller.dispose);
      _setLoRa(
        radio,
        const RadioLoRaSettings(
          frequencyMhz: 869.525,
          bandwidthKhz: 250,
          spreadingFactor: 11,
          codingRate: 5,
          pathHashSize: 2,
        ),
      );
      await tester.pumpWidget(_app(controller));
      await tester.pumpAndSettle();
      await _expandSections(tester);
      await _tap(tester, _key('community-preset'));
      await _enter(tester, 'preset-search', 'Canada');
      await _tap(tester, _key('preset-canada'));
      expect(radio.changes, isEmpty);
      await _tap(tester, _key('save-lora'));
      expect((radio.changes.single as RadioLoRaChange).lora.pathHashSize, 3);
      await _tap(tester, _key('community-preset'));
      await _enter(tester, 'preset-search', 'Australia');
      await _tap(tester, _key('preset-australia'));
      await _tap(tester, _key('save-lora'));
      final saved = (radio.changes.last as RadioLoRaChange).lora;
      expect(saved.pathHashSize, 3);
      expect(saved.frequencyMhz, 915.8);
      expect(saved.spreadingFactor, 10);
      expect(saved.usePreset, isFalse);
      expect(saved.preset, isNull);
    },
  );

  testWidgets(
    'MeshCore dropdowns preserve unknown read values without adding unsupported wide bandwidths',
    (tester) async {
      final (controller, radio) = await _setup(MeshProtocol.meshcore);
      addTearDown(controller.dispose);
      _setLoRa(
        radio,
        const RadioLoRaSettings(
          frequencyMhz: 868,
          bandwidthKhz: 100,
          spreadingFactor: 14,
          codingRate: 9,
          pathHashSize: 2,
        ),
      );
      await tester.pumpWidget(_app(controller));
      await tester.pumpAndSettle();
      await _expandSections(tester);
      final bandwidth = tester.widget<DropdownButton<num>>(
        find.descendant(
          of: _choice('bandwidth'),
          matching: find.byType(DropdownButton<num>),
        ),
      );
      expect(bandwidth.items!.map((item) => item.value), contains(100));
      expect(
        bandwidth.items!.map((item) => item.value),
        isNot(contains(812.5)),
      );
      expect(bandwidth.items!.map((item) => item.value), isNot(contains(1625)));
      await _tap(tester, _key('save-lora'));
      final saved = (radio.changes.single as RadioLoRaChange).lora;
      expect(saved.bandwidthKhz, 100);
      expect(saved.spreadingFactor, 14);
      expect(saved.codingRate, 9);
      expect(saved.pathHashSize, 2);
    },
  );
}
