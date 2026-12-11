import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/l10n/app_localizations.dart';
import 'package:meshever/ui/mesh_ever_app.dart';

import 'app_controller_test.dart' show TestScanner, deviceA;
import 'app_reconnect_test.dart' show ReconnectTestRadio;

void main() {
  for (final language in ['de', 'en', 'fr']) {
    testWidgets(
      '$language: automatic reconnect timeout has a readable connection error',
      (tester) async {
        final controller = AppController(
          createRadio: ReconnectTestRadio.new,
          scanner: TestScanner(),
          reconnectDelays: const [Duration(seconds: 1)],
        );
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          MeshEverApp(controller: controller, locale: Locale(language)),
        );
        await tester.pumpAndSettle();
        final radio = controller.slots[0].endpoint as ReconnectTestRadio;
        await controller.connectDevice(0, deviceA);
        await tester.pumpAndSettle();
        radio.connectionFailures.add(
          FlutterBluePlusException(
            ErrorPlatform.fbp,
            'connect',
            FbpErrorCode.timeout.index,
            'Timed out after 20s',
          ),
        );
        radio.loseConnection();
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(radio.reconnectCalls, 1);
        final l10n = lookupAppLocalizations(Locale(language));
        expect(
          find.textContaining(l10n.runtimeDeviceUnreachable),
          findsWidgets,
        );
        expect(find.textContaining('FlutterBluePlus'), findsNothing);
        expect(find.textContaining('fbp-code'), findsNothing);
        expect(find.textContaining('Timed out after'), findsNothing);
        expect(tester.takeException(), isNull);
        await controller.disconnectSlot(0);
        await tester.pumpAndSettle();
      },
    );
  }
}
