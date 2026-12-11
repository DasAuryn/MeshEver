import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/l10n/l10n.dart';
import 'package:meshever/radio/ble_connection_diagnostics.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:meshever/ui/ble_diagnostics_sheet.dart';
import 'package:meshever/ui/mesh_ever_app.dart';

import 'app_controller_test.dart' show TestRadio, TestScanner;

class _DiagnosticRadio extends TestRadio {
  _DiagnosticRadio(super.protocol);

  final diagnostics = BleConnectionDiagnostics();

  @override
  BleConnectionDiagnostics? get connectionDiagnostics =>
      protocol == MeshProtocol.meshcore ? diagnostics : null;

  @override
  void dispose() {
    diagnostics.dispose();
    super.dispose();
  }
}

void main() {
  for (final (language, status) in [
    ('de', RadioStatus.connecting),
    ('en', RadioStatus.error),
    ('fr', RadioStatus.disconnected),
  ]) {
    testWidgets('$language: diagnostics remain available while $status', (
      tester,
    ) async {
      final controller = AppController(
        createRadio: _DiagnosticRadio.new,
        scanner: TestScanner(),
      );
      addTearDown(controller.dispose);
      final radio = controller.slots[1].endpoint as _DiagnosticRadio;
      radio.status = status;
      controller.slots[1].busy = status == RadioStatus.connecting;
      if (status == RadioStatus.error) {
        radio.lastError = 'PlatformException(connect, Pairing failed)';
      }
      await tester.pumpWidget(
        MeshEverApp(controller: controller, locale: Locale(language)),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(const ValueKey('ble-diagnostics-0')), findsNothing);
      final button = find.byKey(const ValueKey('ble-diagnostics-1'));
      await tester.ensureVisible(button);
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.widget<TextButton>(button).onPressed, isNotNull);
      await tester.tap(button);
      await tester.pump(const Duration(milliseconds: 500));
      final l10n = lookupAppLocalizations(Locale(language));
      expect(find.text(l10n.bleDiagnosticsEmpty), findsOneWidget);
      expect(find.text(l10n.bleDiagnosticsPrivacy), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('ble-diagnostics-copy')),
            )
            .onPressed,
        isNull,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('open diagnostics update live and copy the technical report', (
    tester,
  ) async {
    String? copiedText;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copiedText = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final controller = AppController(
      createRadio: _DiagnosticRadio.new,
      scanner: TestScanner(),
    );
    addTearDown(controller.dispose);
    final radio = controller.slots[1].endpoint as _DiagnosticRadio;
    radio.diagnostics.start(persistent: false);
    radio.diagnostics.step('Enable BLE notifications');
    await tester.pumpWidget(
      MeshEverApp(controller: controller, locale: const Locale('de')),
    );
    await tester.pumpAndSettle();
    final button = find.byKey(const ValueKey('ble-diagnostics-1'));
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    final report = find.byKey(const ValueKey('ble-diagnostics-report'));
    expect(
      tester.widget<SelectableText>(report).data,
      contains('Enable BLE notifications'),
    );
    radio.diagnostics.failure(
      PlatformException(code: 'CBATTErrorDomain:5', message: 'Authentication'),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<SelectableText>(report).data,
      contains('CBATTErrorDomain:5'),
    );
    expect(copiedText, isNull);
    await tester.tap(find.byKey(const ValueKey('ble-diagnostics-copy')));
    await tester.pumpAndSettle();
    expect(copiedText, radio.diagnostics.report);
    expect(find.text('BLE-Diagnose kopiert.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('diagnostics fit a small iPhone with larger text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final diagnostics = BleConnectionDiagnostics();
    addTearDown(diagnostics.dispose);
    diagnostics.start(persistent: false);
    diagnostics.step('Enable notifications (pairing may be requested by iOS)');
    diagnostics.failure(
      PlatformException(
        code: 'CBATTErrorDomain:5',
        message: 'Insufficient authentication when enabling notifications',
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(1.3)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  showBleDiagnostics(context, diagnostics: diagnostics),
              child: const Text('Open diagnostics'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open diagnostics'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final copy = find.byKey(const ValueKey('ble-diagnostics-copy'));
    expect(copy.hitTestable(), findsOneWidget);
    expect(
      tester
          .widget<SelectableText>(
            find.byKey(const ValueKey('ble-diagnostics-report')),
          )
          .data,
      contains('CBATTErrorDomain:5'),
    );
  });
}
