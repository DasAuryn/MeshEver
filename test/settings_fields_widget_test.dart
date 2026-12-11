import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/l10n/app_localizations.dart';
import 'package:meshever/radio/radio_settings.dart';
import 'package:meshever/ui/app_theme.dart';
import 'package:meshever/ui/radio_settings_group_page.dart';

void main() {
  Future<void> show(
    WidgetTester tester,
    List<RadioSettingsField> fields,
    Future<void> Function(Map<String, Object?>) save, {
    String locale = 'de',
    ValueChanged<bool>? dirty,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: meshTheme(),
        locale: Locale(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: RadioSettingsFieldsEditor(
              document: RadioSettingsDocument(
                sessionToken: Object(),
                deviceId: 'test-radio',
                groupId: 'module:0',
                fields: fields,
              ),
              enabled: true,
              save: save,
              onDirtyChanged: dirty,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final locale in ['de', 'en', 'fr']) {
    testWidgets(
      '$locale typed controls mask credentials and send only changed fields',
      (tester) async {
        Map<String, Object?>? saved;
        await show(
          tester,
          const [
            RadioSettingsField(
              id: '1',
              label: 'MQTT enabled',
              kind: RadioSettingsFieldKind.boolean,
              value: false,
            ),
            RadioSettingsField(
              id: '2',
              label: 'Password',
              kind: RadioSettingsFieldKind.text,
              value: 'fixture-secret',
              sensitive: true,
            ),
            RadioSettingsField(
              id: '3',
              label: 'Server',
              kind: RadioSettingsFieldKind.text,
              value: 'mqtt.example.org',
            ),
            RadioSettingsField(
              id: '4',
              label: 'Mode',
              kind: RadioSettingsFieldKind.choice,
              value: 1,
              options: [
                RadioSettingOption(0, 'Automatic'),
                RadioSettingOption(1, 'Manual'),
              ],
            ),
          ],
          (values) async => saved = values,
          locale: locale,
        );
        final password = tester.widget<TextField>(
          find.descendant(
            of: find.byKey(const ValueKey('settings-field-2')),
            matching: find.byType(TextField),
          ),
        );
        expect(password.obscureText, isTrue);
        await tester.tap(find.byKey(const ValueKey('settings-field-1')));
        await tester.pump();
        await tester.ensureVisible(
          find.byKey(const ValueKey('settings-group-save')),
        );
        await tester.tap(find.byKey(const ValueKey('settings-group-save')));
        await tester.pump();
        expect(saved, {'1': true});
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'restoring an integer input clears dirty state without a redundant write',
    (tester) async {
      bool? dirty;
      await show(
        tester,
        const [
          RadioSettingsField(
            id: '1',
            label: 'Interval',
            kind: RadioSettingsFieldKind.integer,
            value: 10,
            minimum: 0,
            maximum: 100,
          ),
        ],
        (_) async {},
        dirty: (value) => dirty = value,
      );
      await tester.enterText(
        find.byKey(const ValueKey('settings-field-1')),
        '20',
      );
      await tester.pump();
      expect(dirty, isTrue);
      await tester.enterText(
        find.byKey(const ValueKey('settings-field-1')),
        '10',
      );
      await tester.pump();
      expect(dirty, isFalse);
      final button = tester.widget<FilledButton>(
        find.byKey(const ValueKey('settings-group-save')),
      );
      expect(button.onPressed, isNull);
    },
  );

  testWidgets('numeric bounds reject invalid drafts before radio commands', (
    tester,
  ) async {
    var writes = 0;
    await show(tester, const [
      RadioSettingsField(
        id: '1',
        label: 'Hop limit',
        kind: RadioSettingsFieldKind.integer,
        value: 3,
        minimum: 0,
        maximum: 7,
      ),
    ], (_) async => writes++);
    await tester.enterText(find.byKey(const ValueKey('settings-field-1')), '8');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('settings-group-save')));
    await tester.pump();
    expect(writes, 0);
    expect(find.text('Ungültiger Wert'), findsOneWidget);
  });

  testWidgets(
    'repeated numbers are editable as individual lines and can be cleared',
    (tester) async {
      Map<String, Object?>? saved;
      await show(tester, const [
        RadioSettingsField(
          id: '103',
          label: 'Ignored nodes',
          kind: RadioSettingsFieldKind.integer,
          value: [10, 20],
          repeated: true,
          minimum: 0,
          maximum: 0xffffffff,
        ),
      ], (value) async => saved = value);
      await tester.enterText(
        find.byKey(const ValueKey('settings-field-103')),
        '',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('settings-group-save')));
      await tester.pump();
      expect(saved, {'103': <String>[]});
    },
  );

  testWidgets(
    'repeated message entries can be added without losing existing entry identity',
    (tester) async {
      Map<String, Object?>? saved;
      await show(tester, const [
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
                  minimum: 0,
                  maximum: 63,
                ),
              ],
            ),
          ],
          element: RadioSettingsField(
            id: '3',
            label: 'Pin',
            kind: RadioSettingsFieldKind.group,
            children: [
              RadioSettingsField(
                id: '1',
                label: 'GPIO',
                kind: RadioSettingsFieldKind.integer,
                value: 0,
                minimum: 0,
                maximum: 63,
              ),
            ],
          ),
        ),
      ], (value) async => saved = value);
      await tester.ensureVisible(find.text('Eintrag hinzufügen'));
      await tester.tap(find.text('Eintrag hinzufügen'));
      await tester.pump();
      await tester.enterText(
        find.byKey(const ValueKey('settings-field-3.new0.1')),
        '17',
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('settings-group-save')),
      );
      await tester.tap(find.byKey(const ValueKey('settings-group-save')));
      await tester.pump();
      final entries = saved!['3']! as List<RadioSettingsListEntry>;
      expect(entries, hasLength(2));
      expect(entries.first.originalIndex, 0);
      expect(entries.first.values, {'1': 12});
      expect(entries.last.originalIndex, isNull);
      expect(entries.last.values, {'1': '17'});
      expect(saved!.keys, ['3']);
    },
  );

  testWidgets('advanced field controls fit a narrow phone with enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: meshTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.8)),
          child: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: RadioSettingsFieldsEditor(
                document: RadioSettingsDocument(
                  sessionToken: Object(),
                  deviceId: 'test',
                  groupId: 'network',
                  fields: const [
                    RadioSettingsField(
                      id: '1',
                      label: 'Automatically enable wireless networking',
                      kind: RadioSettingsFieldKind.boolean,
                      value: true,
                      description:
                          'A firmware supplied explanation that can span multiple lines.',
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
                      value: 'secret',
                      sensitive: true,
                    ),
                  ],
                ),
                enabled: true,
                save: (_) async {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
