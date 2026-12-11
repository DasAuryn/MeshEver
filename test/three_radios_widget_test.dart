import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/ui/mesh_ever_app.dart';

import 'app_controller_test.dart' show TestRadio, TestScanner;

void main() {
  testWidgets(
    'all three radios are available on a fresh install without a purchase',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = AppController(
        createRadio: TestRadio.new,
        scanner: TestScanner(),
      );
      addTearDown(controller.dispose);
      await controller.initialize();
      await tester.pumpWidget(
        MeshEverApp(controller: controller, locale: const Locale('de')),
      );
      await tester.pumpAndSettle();
      for (var index = 0; index < 3; index++) {
        final connect = find.byKey(ValueKey('connect-$index'));
        expect(connect, findsOneWidget);
        expect(tester.widget<FilledButton>(connect).onPressed, isNotNull);
        expect(find.byKey(ValueKey('locked-slot-$index')), findsNothing);
      }
      expect(find.byKey(const ValueKey('device-subscriptions')), findsNothing);
      expect(find.byIcon(Icons.workspace_premium_outlined), findsNothing);
      await tester.tap(find.byIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Datenschutz'), findsOneWidget);
      expect(find.text('Nutzungsbedingungen'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(DropdownButtonFormField<String>),
        ),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.workspace_premium_outlined), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'three radio route switches stay independent and third chat is selectable',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = AppController(
        createRadio: TestRadio.new,
        scanner: TestScanner(),
      );
      addTearDown(controller.dispose);
      for (var index = 0; index < 3; index++) {
        await controller.connectDevice(
          index,
          DiscoveredRadio(id: 'radio-$index', name: 'Radio $index', rssi: -40),
        );
        (controller.slots[index].endpoint as TestRadio).displayName =
            'Radio $index';
      }
      await tester.pumpWidget(
        MeshEverApp(controller: controller, locale: const Locale('de')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bridge').last);
      await tester.pumpAndSettle();
      for (final key in ['bridge-enabled', 'bridge-enabled-0-2']) {
        final toggle = find.byKey(ValueKey(key));
        await tester.scrollUntilVisible(toggle, 250);
        await tester.tap(toggle);
        await tester.pumpAndSettle();
      }
      expect(controller.bridges.map((link) => link.bridge.enabled), [
        true,
        true,
        false,
      ]);
      await tester.tap(find.text('Chat').last);
      await tester.pumpAndSettle();
      final third = find.byKey(const ValueKey('select-slot-2'));
      await tester.ensureVisible(third);
      await tester.pumpAndSettle();
      await tester.tap(third);
      await tester.pumpAndSettle();
      expect(controller.activeSlotIndex, 2);
      expect(tester.takeException(), isNull);
    },
  );
}
