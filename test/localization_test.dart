import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/generated/meshtastic/channel.pb.dart' as pb;
import 'package:meshever/generated/meshtastic/mesh.pb.dart' as pb;
import 'package:meshever/l10n/l10n.dart';
import 'package:meshever/radio/meshtastic_session.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:meshever/ui/mesh_ever_app.dart';

import 'app_controller_test.dart' show TestRadio, TestScanner;

void main() {
  test('all three catalogs contain the same messages and placeholders', () {
    final catalogs = {
      for (final language in ['en', 'de', 'fr'])
        language:
            jsonDecode(File('lib/l10n/app_$language.arb').readAsStringSync())
                as Map<String, dynamic>,
    };
    final expectedKeys = catalogs['en']!.keys
        .where((key) => !key.startsWith('@'))
        .toSet();
    expect(expectedKeys, isNotEmpty);
    for (final (language, catalog) in catalogs.entries.map(
      (e) => (e.key, e.value),
    )) {
      expect(
        catalog.keys.where((key) => !key.startsWith('@')).toSet(),
        expectedKeys,
        reason: 'Missing messages in $language',
      );
      for (final key in expectedKeys) {
        expect(catalog[key], isA<String>());
        expect((catalog[key] as String).trim(), isNotEmpty);
        expect(
          RegExp(
            r'\b(?:iPhone|iPad|iOS|Apple|StoreKit)\b',
            caseSensitive: false,
          ).hasMatch(catalog[key] as String),
          isFalse,
          reason: 'Platform-specific visible text: $language/$key',
        );
        expect(
          (catalog[key] as String).toLowerCase(),
          isNot(contains('base64')),
        );
        final expected = catalogs['en']!['@$key']?['placeholders'];
        final actual = catalog['@$key']?['placeholders'];
        // Flutter requires typed metadata only in the template catalog.
        if (actual != null) {
          expect(
            actual,
            expected,
            reason: 'Placeholder metadata: $language/$key',
          );
        }
        final placeholders = RegExp(r'\{(\w+)[,}]')
            .allMatches(catalog[key] as String)
            .map((match) => match.group(1)!)
            .toSet();
        expect(
          placeholders,
          (expected as Map?)?.keys.toSet() ?? <String>{},
          reason: 'Translated placeholders: $language/$key',
        );
      }
    }
  });

  test('unnamed primary channels are labeled without changing radio names', () {
    final session = MeshtasticSession(1);
    final unnamed = pb.Channel(
      index: 0,
      role: pb.Channel_Role.PRIMARY,
      settings: pb.ChannelSettings(name: '', psk: [1]),
    );
    session.accept(pb.FromRadio(channel: unnamed));
    final channel = session.channels.single;
    expect(channel.nameKind, RadioChannelNameKind.primary);
    expect(unnamed.settings.name, isEmpty);
    expect(
      localizedChannelName(channel, lookupAppLocalizations(const Locale('de'))),
      'Primary Channel',
    );
    expect(
      localizedChannelName(channel, lookupAppLocalizations(const Locale('en'))),
      'Primary Channel',
    );
    expect(
      localizedChannelName(channel, lookupAppLocalizations(const Locale('fr'))),
      'Canal principal',
    );
  });

  test('user channel names resembling UI labels are never translated', () {
    for (final language in ['en', 'de', 'fr']) {
      final l10n = lookupAppLocalizations(Locale(language));
      for (final name in ['Primärkanal', 'Kanal 3', 'Gespeicherter Kanal 0']) {
        final channel = RadioChannel(index: 0, name: name);
        expect(localizedChannelName(channel, l10n), name);
      }
      final saved = RadioChannel(
        index: 2,
        name: 'Gespeicherter Kanal 2',
        nameKind: RadioChannelNameKind.saved,
      );
      expect(localizedChannelName(saved, l10n), l10n.coreSavedChannel(2));
    }
  });

  testWidgets(
    'system regional locales resolve and update without replacing radios',
    (tester) async {
      tester.platformDispatcher.localesTestValue = const [Locale('fr', 'CA')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final controller = AppController(
        createRadio: TestRadio.new,
        scanner: TestScanner(),
      );
      addTearDown(controller.dispose);
      final original = controller.slots[0].endpoint;
      await tester.pumpWidget(MeshEverApp(controller: controller));
      await tester.pumpAndSettle();
      expect(find.text('Appareils'), findsOneWidget);
      expect(find.text('Nœuds'), findsOneWidget);
      tester.platformDispatcher.localesTestValue = const [Locale('en', 'GB')];
      await tester.pumpAndSettle();
      expect(find.text('Devices'), findsOneWidget);
      expect(find.text('Nodes'), findsOneWidget);
      expect(controller.slots[0].endpoint, same(original));
      tester.platformDispatcher.localesTestValue = const [Locale('de', 'AT')];
      await tester.pumpAndSettle();
      expect(find.text('Geräte'), findsOneWidget);
      expect(controller.slots[0].endpoint, same(original));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('unsupported system language uses English', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('es', 'MX')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final controller = AppController(
      createRadio: TestRadio.new,
      scanner: TestScanner(),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(MeshEverApp(controller: controller));
    await tester.pumpAndSettle();
    expect(find.text('Devices'), findsOneWidget);
    expect(find.text('Nodes'), findsOneWidget);
  });
}
