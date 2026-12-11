import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/l10n/app_localizations.dart';
import 'package:meshever/radio/radio_settings.dart';
import 'package:meshever/ui/app_theme.dart';
import 'package:meshever/ui/radio_settings_group_page.dart';

void main() {
  Future<void> showEditor(
    WidgetTester tester,
    List<RadioSettingsField> fields, {
    Set<String> excludedFieldIds = const {},
    Future<void> Function(Map<String, Object?>)? save,
    TargetPlatform platform = TargetPlatform.android,
    double scale = 1,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: meshTheme().copyWith(platform: platform),
        locale: const Locale('de'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: RadioSettingsFieldsEditor(
                document: RadioSettingsDocument(
                  sessionToken: Object(),
                  deviceId: 'fixture-radio',
                  groupId: 'module:0',
                  fields: fields,
                ),
                excludedFieldIds: excludedFieldIds,
                enabled: true,
                save: save ?? (_) async {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'field descriptions open on request and text inputs stay compact',
    (tester) async {
      const description = 'Fixture help explaining this individual setting.';
      await showEditor(tester, const [
        RadioSettingsField(
          id: '1',
          label: 'Fixture endpoint',
          kind: RadioSettingsFieldKind.text,
          value: 'mqtt.example.org',
          description: description,
        ),
        RadioSettingsField(
          id: '2',
          label: 'Password',
          kind: RadioSettingsFieldKind.text,
          value: 'fixture-secret',
          sensitive: true,
        ),
      ]);
      expect(find.text(description), findsNothing);
      final server = tester.widget<TextField>(
        find.descendant(
          of: find.byKey(const ValueKey('settings-field-1')),
          matching: find.byType(TextField),
        ),
      );
      expect(server.maxLines, 1);
      final password = tester.widget<TextField>(
        find.descendant(
          of: find.byKey(const ValueKey('settings-field-2')),
          matching: find.byType(TextField),
        ),
      );
      expect(password.obscureText, isTrue);
      await tester.tap(find.byKey(const ValueKey('settings-field-help-1')));
      await tester.pumpAndSettle();
      expect(find.text(description), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('fixture-secret'),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('excluded paths disappear and nested drafts survive collapsing', (
    tester,
  ) async {
    Map<String, Object?>? saved;
    await showEditor(
      tester,
      const [
        RadioSettingsField(
          id: '1',
          label: 'Already shown',
          kind: RadioSettingsFieldKind.boolean,
          value: false,
        ),
        RadioSettingsField(
          id: '2',
          label: 'Extra settings',
          kind: RadioSettingsFieldKind.group,
          children: [
            RadioSettingsField(
              id: '2.1',
              label: 'Already shown nested field',
              kind: RadioSettingsFieldKind.boolean,
              value: false,
            ),
            RadioSettingsField(
              id: '2.2',
              label: 'Interval',
              kind: RadioSettingsFieldKind.integer,
              value: 3,
            ),
          ],
        ),
        RadioSettingsField(
          id: '3',
          label: 'Already shown group',
          kind: RadioSettingsFieldKind.group,
          children: [
            RadioSettingsField(
              id: '3.1',
              label: 'Already shown descendant',
              kind: RadioSettingsFieldKind.boolean,
              value: false,
            ),
          ],
        ),
      ],
      excludedFieldIds: {'1', '2.1', '3'},
      save: (values) async => saved = values,
    );
    expect(find.byKey(const ValueKey('settings-field-1')), findsNothing);
    expect(find.byKey(const ValueKey('settings-field-2.1')), findsNothing);
    expect(find.byKey(const ValueKey('settings-field-3.1')), findsNothing);
    expect(find.byKey(const ValueKey('settings-field-2.2')), findsNothing);
    final group = find.text('Extra settings');
    await tester.tap(group);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('settings-field-2.2')),
      '4',
    );
    await tester.tap(group);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-group-save')));
    await tester.pumpAndSettle();
    expect(saved, {'2.2': '4'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('removing a repeated entry preserves remaining source identity', (
    tester,
  ) async {
    Map<String, Object?>? saved;
    await showEditor(tester, const [
      RadioSettingsField(
        id: '3',
        label: 'Available pins',
        kind: RadioSettingsFieldKind.group,
        repeated: true,
        children: [
          RadioSettingsField(
            id: '3.0',
            label: '1',
            kind: RadioSettingsFieldKind.group,
            children: [
              RadioSettingsField(
                id: '3.0.1',
                label: 'GPIO',
                kind: RadioSettingsFieldKind.integer,
                value: 12,
              ),
            ],
          ),
          RadioSettingsField(
            id: '3.1',
            label: '2',
            kind: RadioSettingsFieldKind.group,
            children: [
              RadioSettingsField(
                id: '3.1.1',
                label: 'GPIO',
                kind: RadioSettingsFieldKind.integer,
                value: 15,
              ),
            ],
          ),
        ],
      ),
    ], save: (values) async => saved = values);
    await tester.tap(find.text('Eintrag entfernen').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('settings-group-save')),
    );
    await tester.tap(find.byKey(const ValueKey('settings-group-save')));
    await tester.pumpAndSettle();
    final entries = saved!['3']! as List<RadioSettingsListEntry>;
    expect(entries, hasLength(1));
    expect(entries.single.originalIndex, 1);
    expect(entries.single.values, {'1': 15});
    expect(tester.takeException(), isNull);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('$platform compact fields fit a narrow phone with large text', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await showEditor(
        tester,
        const [
          RadioSettingsField(
            id: '1',
            label: 'Automatically enable wireless networking',
            kind: RadioSettingsFieldKind.boolean,
            value: true,
            description:
                'Detailed device help stays behind the information button.',
          ),
          RadioSettingsField(
            id: '2',
            label: 'Selected operating mode',
            kind: RadioSettingsFieldKind.choice,
            value: 0,
            options: [
              RadioSettingOption(
                0,
                'A longer readable operating mode selection',
              ),
            ],
          ),
          RadioSettingsField(
            id: '3',
            label: 'Password',
            kind: RadioSettingsFieldKind.text,
            value: 'fixture-secret',
            sensitive: true,
          ),
        ],
        platform: platform,
        scale: 1.8,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
