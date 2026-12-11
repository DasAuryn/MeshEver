import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/l10n/app_localizations.dart';
import 'package:meshever/ui/android_node_map.dart';
import 'package:meshever/ui/node_map.dart';
import 'package:meshever/platform/phone_location.dart';

class _Tiles extends TileProvider {
  @override
  ImageProvider getImage(
    TileCoordinates coordinates,
    TileLayer options,
  ) => MemoryImage(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVQIHWP4z8DwHwAFgAI/ScLbtAAAAABJRU5ErkJggg==',
    ),
  );
}

MapNode _node(String device, int slot, double latitude) => MapNode(
  deviceId: device,
  nodeId: '!same-id',
  name: 'Radio $device',
  shortName: device,
  slotIndex: slot,
  latitude: latitude,
  longitude: 13.4,
);

Widget _app(
  List<MapNode> nodes, {
  GlobalKey<AndroidNodeMapState>? mapKey,
  ValueChanged<MapNode>? selected,
  PhonePosition? phone,
}) => MaterialApp(
  locale: const Locale('en'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: AndroidNodeMap(
      key: mapKey,
      nodes: nodes,
      onNodeSelected: selected,
      tileProvider: _Tiles(),
      phonePosition: phone,
    ),
  ),
);

void main() {
  testWidgets('Android shows a separate phone point without radio positions', (
    tester,
  ) async {
    final key = GlobalKey<AndroidNodeMapState>();
    const position = PhonePosition(
      latitude: 48.137,
      longitude: 11.575,
      approximate: false,
    );
    await tester.pumpWidget(_app([], mapKey: key, phone: position));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('map-phone-location')), findsOneWidget);
    final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
    key.currentState!.centerPhone();
    await tester.pumpAndSettle();
    expect(map.mapController!.camera.center.latitude, closeTo(48.137, 0.0001));
    expect(map.mapController!.camera.zoom, 16);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Android empty map and fit all are safe without positions', (
    tester,
  ) async {
    final key = GlobalKey<AndroidNodeMapState>();
    await tester.pumpWidget(_app([], mapKey: key));
    await tester.pumpAndSettle();
    key.currentState!.fitAll();
    key.currentState!.centerPhone();
    await tester.pumpAndSettle();
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Android map selects the exact radio and provides attribution', (
    tester,
  ) async {
    final first = _node('A', 0, 52.51);
    final second = _node('B', 1, 52.52);
    final selected = <MapNode>[];
    await tester.pumpWidget(_app([first, second], selected: selected.add));
    await tester.pumpAndSettle();
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.byType(UiKitView), findsNothing);
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
    final tiles = tester.widget<TileLayer>(find.byType(TileLayer));
    expect(
      tiles.tileProvider.headers['User-Agent'],
      'flutter_map (com.smartpsa.meshever)',
    );
    expect(tiles.panBuffer, 0);
    await tester.tap(find.byKey(ValueKey('map-node-${second.id}')));
    await tester.pumpAndSettle();
    expect(selected, [second]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('attribution wraps in a narrow map with large text', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2.5)),
            child: SizedBox(
              width: 180,
              height: 240,
              child: AndroidNodeMap(nodes: [], tileProvider: _Tiles()),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'phone point stays above a colocated radio without blocking its tap',
    (tester) async {
      final node = _node('A', 0, 52.51);
      final selected = <MapNode>[];
      await tester.pumpWidget(
        _app(
          [node],
          selected: selected.add,
          phone: PhonePosition(
            latitude: node.latitude,
            longitude: node.longitude,
            approximate: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final markers = tester
          .widget<MarkerLayer>(find.byType(MarkerLayer))
          .markers;
      expect(markers.last.key, const ValueKey('map-phone-location'));
      expect(markers.last.child, isA<IgnorePointer>());
      await tester.tap(find.byKey(ValueKey('map-node-${node.id}')));
      await tester.pumpAndSettle();
      expect(selected, [node]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('node updates keep camera position until fit is requested', (
    tester,
  ) async {
    final mapKey = GlobalKey<AndroidNodeMapState>();
    await tester.pumpWidget(_app([_node('A', 0, 52.51)], mapKey: mapKey));
    await tester.pumpAndSettle();
    final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
    final controller = map.mapController!;
    final center = controller.camera.center;
    await tester.pumpWidget(_app([_node('A', 0, 48.1)], mapKey: mapKey));
    await tester.pumpAndSettle();
    expect(controller.camera.center, center);
    mapKey.currentState!.fitAll();
    await tester.pumpAndSettle();
    expect(controller.camera.center.latitude, closeTo(48.1, 0.0001));
    expect(tester.takeException(), isNull);
  });
}
