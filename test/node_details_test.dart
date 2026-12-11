import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/l10n/app_localizations.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:meshever/ui/app_theme.dart';
import 'package:meshever/ui/node_details.dart';
import 'package:meshever/ui/node_map.dart';

class _NativeMaps {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final creations = <int, Map>{};

  _NativeMaps() {
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
      call,
    ) async {
      if (call.method == 'create') {
        final arguments = call.arguments as Map;
        final id = arguments['id'] as int;
        final data = arguments['params'] as Uint8List;
        creations[id] =
            const StandardMessageCodec().decodeMessage(
                  ByteData.sublistView(data),
                )
                as Map;
        messenger.setMockMethodCallHandler(
          MethodChannel('app.meshever/node_map/$id'),
          (_) async => null,
        );
      }
      return null;
    });
  }

  void dispose() {
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
    for (final id in creations.keys) {
      messenger.setMockMethodCallHandler(
        MethodChannel('app.meshever/node_map/$id'),
        null,
      );
    }
  }
}

Widget _app(
  RadioNode node, {
  String language = 'de',
  VoidCallback? onMessage,
  Future<void> Function()? onResetPath,
}) => MaterialApp(
  locale: Locale(language),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: meshTheme(),
  home: Builder(
    builder: (context) => Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () => showNodeDetails(
            context,
            node: node,
            protocol: MeshProtocol.meshtastic,
            deviceName: 'Station West',
            deviceId: 'physical-radio-id',
            slotIndex: 1,
            onMessage: onMessage,
            onResetPath: onResetPath,
          ),
          child: const Text('Open'),
        ),
      ),
    ),
  ),
);

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('path reset reports success only after verified completion', (
    tester,
  ) async {
    final operation = Completer<void>();
    var calls = 0;
    await tester.pumpWidget(
      _app(
        const RadioNode(id: 'contact', name: 'Clara'),
        onResetPath: () {
          calls++;
          return operation.future;
        },
      ),
    );
    await _open(tester);
    final l10n = AppLocalizations.of(
      tester.element(find.byType(NodeDetailsDialog)),
    );
    await tester.tap(find.byKey(const ValueKey('reset-contact-path')));
    await tester.pump();
    expect(calls, 1);
    expect(find.text(l10n.nodeDetailsResetPathSuccess), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    final action = tester.widget<TextButton>(
      find.byKey(const ValueKey('reset-contact-path')),
    );
    expect(action.onPressed, isNull);
    operation.complete();
    await tester.pumpAndSettle();
    expect(find.text(l10n.nodeDetailsResetPathSuccess), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unconfirmed reset shows an actionable failure without replay', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      _app(
        const RadioNode(id: 'contact', name: 'Clara'),
        onResetPath: () async {
          calls++;
          throw StateError('Funkgerät ist beschäftigt. Bitte kurz warten.');
        },
      ),
    );
    await _open(tester);
    final l10n = AppLocalizations.of(
      tester.element(find.byType(NodeDetailsDialog)),
    );
    await tester.tap(find.byKey(const ValueKey('reset-contact-path')));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.text(l10n.nodeDetailsResetPathSuccess), findsNothing);
    expect(
      find.textContaining('Vor einem erneuten Versuch neu laden.'),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 15));
    expect(calls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'unknown sender identity has explanatory text and never an inferred map',
    (tester) async {
      await tester.pumpWidget(
        _app(
          const RadioNode(
            id: '',
            name: 'Unresolved sender',
            latitude: 1,
            longitude: 2,
          ),
        ),
      );
      await _open(tester);
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NodeDetailsDialog)),
      );
      expect(find.text(l10n.nodeDetailsUnknownId), findsOneWidget);
      expect(find.byType(SelectableText), findsNothing);
      expect(find.byType(NodeMap), findsNothing);
    },
  );

  for (final language in ['de', 'en', 'fr']) {
    testWidgets(
      '$language details show source radio and no map for unknown position',
      (tester) async {
        await tester.pumpWidget(
          _app(
            const RadioNode(id: '!00112233', name: 'Clara'),
            language: language,
          ),
        );
        await _open(tester);
        final l10n = AppLocalizations.of(
          tester.element(find.byType(NodeDetailsDialog)),
        );
        expect(find.text('Clara'), findsOneWidget);
        expect(find.text('!00112233'), findsOneWidget);
        expect(
          find.text(l10n.nodeDetailsRadio('Station West')),
          findsOneWidget,
        );
        expect(
          find.text(l10n.nodeDetailsProtocol('Meshtastic')),
          findsOneWidget,
        );
        expect(find.text(l10n.homeLastSeenUnknown), findsOneWidget);
        expect(find.text(l10n.nodeDetailsPositionUnknown), findsOneWidget);
        expect(find.byType(NodeMap), findsNothing);
        expect(find.text(l10n.homeMessageAction), findsNothing);
        await tester.tap(find.text(l10n.homeClose));
        await tester.pumpAndSettle();
        expect(find.byType(NodeDetailsDialog), findsNothing);
      },
    );
  }

  testWidgets(
    'known zero-axis GPS shows one exact source marker and fits narrow large text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final native = _NativeMaps();
      addTearDown(native.dispose);
      await tester.pumpWidget(
        _app(
          RadioNode(
            id: '1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdefabcd',
            name: 'Clara – station avec un nom très long',
            shortName: 'CLAR',
            latitude: 0,
            longitude: 0,
            lastSeen: DateTime.utc(2026, 9, 25, 12),
          ),
          language: 'fr',
        ),
      );
      await _open(tester);
      final map = tester.widget<NodeMap>(
        find.byKey(const ValueKey('node-details-map')),
      );
      expect(map.nodes, hasLength(1));
      expect(map.nodes.single.deviceId, 'physical-radio-id');
      expect(map.nodes.single.slotIndex, 1);
      expect(map.nodes.single.shortName, 'CLAR');
      expect(map.showControls, isFalse);
      expect(map.showLegend, isFalse);
      expect(map.deviceNames, {1: 'Station West'});
      await tester.ensureVisible(find.byType(UiKitView));
      await tester.pumpAndSettle();
      expect(native.creations, hasLength(1));
      final marker =
          (native.creations.values.single['nodes'] as List).single as Map;
      expect(marker['latitude'], 0);
      expect(marker['longitude'], 0);
      expect(marker['markerLabel'], 'CLAR');
      expect(marker['deviceName'], 'Station West');
      expect(find.byType(SegmentedButton<String>), findsNothing);
      expect(find.text('0.00000, 0.00000'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'nonfinite, out-of-range and partial coordinates never create a map',
    (tester) async {
      for (final (latitude, longitude) in <(double?, double?)>[
        (null, 0),
        (0, null),
        (double.nan, 1),
        (1, double.infinity),
        (91, 1),
        (1, -181),
      ]) {
        await tester.pumpWidget(
          _app(
            RadioNode(
              id: 'node',
              name: 'Name',
              latitude: latitude,
              longitude: longitude,
            ),
          ),
        );
        await _open(tester);
        expect(find.byType(NodeMap), findsNothing);
        final context = tester.element(find.byType(NodeDetailsDialog));
        final l10n = AppLocalizations.of(context);
        expect(find.text(l10n.nodeDetailsPositionUnknown), findsOneWidget);
        await tester.tap(find.text(l10n.homeClose));
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets(
    'message action closes details and invokes only the selected callback',
    (tester) async {
      var opened = 0;
      await tester.pumpWidget(
        _app(
          const RadioNode(id: 'peer', name: 'Clara'),
          onMessage: () => opened++,
        ),
      );
      await _open(tester);
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NodeDetailsDialog)),
      );
      await tester.tap(find.text(l10n.homeMessageAction));
      await tester.pumpAndSettle();
      expect(opened, 1);
      expect(find.byType(NodeDetailsDialog), findsNothing);
      await tester.pumpWidget(
        _app(
          const RadioNode(id: 'self', name: 'Own', isSelf: true),
          onMessage: () => opened++,
        ),
      );
      await _open(tester);
      expect(find.text(l10n.homeMessageAction), findsNothing);
      expect(find.text(l10n.homeYourConnectedRadio), findsOneWidget);
      expect(opened, 1);
    },
  );

  testWidgets('main map legend accepts actual source device names', (
    tester,
  ) async {
    final native = _NativeMaps();
    addTearDown(native.dispose);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(
          body: NodeMap(
            nodes: [
              MapNode(
                deviceId: 'a',
                nodeId: 'node',
                name: 'Clara',
                slotIndex: 0,
                latitude: 1,
                longitude: 2,
              ),
            ],
            deviceNames: {0: 'Roof radio', 1: 'Pocket radio'},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Roof radio · 1 node'), findsOneWidget);
    expect(find.text('Pocket radio · 0 nodes'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
