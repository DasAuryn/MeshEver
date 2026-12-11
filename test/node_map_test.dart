import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/ui/node_map.dart';
import 'package:meshever/l10n/app_localizations.dart';
import 'package:meshever/platform/phone_location.dart';

class _Phone implements CancellablePhoneLocationService {
  int requests = 0;
  int cancellations = 0;
  Completer<PhonePosition>? pending;
  PhoneLocationException? error;
  PhonePosition position = const PhonePosition(
    latitude: 48.137,
    longitude: 11.575,
    approximate: false,
  );

  @override
  Future<PhonePosition> current({required bool approximate}) async {
    requests++;
    expect(approximate, isFalse);
    if (error case final error?) throw error;
    return pending == null ? position : await pending!.future;
  }

  @override
  Future<void> cancel() async {
    cancellations++;
    if (pending != null && !pending!.isCompleted) {
      pending!.completeError(const PhoneLocationException('cancelled'));
    }
  }
}

MapNode _node({
  String device = 'radio-a',
  String id = '!1234',
  String name = 'Knoten A',
  String? shortName,
  int slot = 0,
  double latitude = 52.52,
  double longitude = 13.405,
}) => MapNode(
  deviceId: device,
  nodeId: id,
  name: name,
  shortName: shortName,
  slotIndex: slot,
  latitude: latitude,
  longitude: longitude,
  lastSeen: DateTime.utc(2026, 9, 24, 12),
);

class _NativeMap {
  _NativeMap() {
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
      call,
    ) async {
      platformCalls.add(call);
      if (call.method == 'create') {
        final arguments = call.arguments as Map;
        final id = arguments['id'] as int;
        expect(arguments['viewType'], 'app.meshever/node_map');
        final data = arguments['params'] as Uint8List;
        creation[id] =
            const StandardMessageCodec().decodeMessage(
                  ByteData.sublistView(data),
                )
                as Map;
        calls[id] = [];
        final channel = MethodChannel('app.meshever/node_map/$id');
        messenger.setMockMethodCallHandler(channel, (call) async {
          calls[id]!.add(call);
          return null;
        });
      }
      return null;
    });
  }

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final creation = <int, Map>{};
  final calls = <int, List<MethodCall>>{};
  final platformCalls = <MethodCall>[];
  int get viewId => creation.keys.last;
  List<MethodCall> get latestCalls => calls[viewId]!;

  Future<void> emit(String method, [Object? arguments]) async {
    final channel = MethodChannel('app.meshever/node_map/$viewId');
    final replied = Completer<void>();
    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(MethodCall(method, arguments)),
      (_) => replied.complete(),
    );
    await replied.future;
  }

  void dispose() {
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
    for (final id in creation.keys) {
      messenger.setMockMethodCallHandler(
        MethodChannel('app.meshever/node_map/$id'),
        null,
      );
    }
  }
}

Widget _app(
  List<MapNode> nodes, {
  ValueChanged<MapNode>? selected,
  String language = 'de',
  PhoneLocationService? phone,
  bool active = true,
}) => MaterialApp(
  locale: Locale(language),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: NodeMap(
      nodes: nodes,
      onNodeSelected: selected,
      phoneLocation: phone,
      active: active,
    ),
  ),
);

void _iosTestWidgets(String description, WidgetTesterCallback callback) {
  testWidgets(
    description,
    callback,
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  _iosTestWidgets(
    'phone location creates a map without radio GPS and centers only on request',
    (tester) async {
      final native = _NativeMap();
      addTearDown(native.dispose);
      final phone = _Phone();
      await tester.pumpWidget(_app([], phone: phone));
      await tester.pumpAndSettle();
      expect(phone.requests, 0);
      expect(native.creation, isEmpty);
      await tester.tap(find.byKey(const ValueKey('map-locate-phone')));
      await tester.pumpAndSettle();
      expect(phone.requests, 1);
      expect(native.creation, hasLength(1));
      final position = native.creation.values.single['phonePosition'] as Map;
      expect(position['latitude'], 48.137);
      expect(position['longitude'], 11.575);
      expect(position['label'], 'Mein Standort');
      expect(native.creation.values.single['nodes'], isEmpty);
      expect(
        native.latestCalls.where((call) => call.method == 'centerPhone'),
        hasLength(1),
      );
      phone.position = const PhonePosition(
        latitude: 48.14,
        longitude: 11.58,
        approximate: true,
      );
      await tester.pump(const Duration(seconds: 11));
      await tester.pumpAndSettle();
      expect(phone.requests, 2);
      expect(
        native.latestCalls.where((call) => call.method == 'centerPhone'),
        hasLength(1),
      );
      expect(find.text('Mein Standort (ungefähr)'), findsOneWidget);
      await tester.pumpWidget(_app([], phone: phone, active: false));
      await tester.pump(const Duration(seconds: 25));
      expect(phone.requests, 2);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );

  _iosTestWidgets(
    'leaving the map cancels an outstanding phone request and ignores its result',
    (tester) async {
      final native = _NativeMap();
      addTearDown(native.dispose);
      final phone = _Phone()..pending = Completer<PhonePosition>();
      await tester.pumpWidget(_app([], phone: phone));
      await tester.tap(find.byKey(const ValueKey('map-locate-phone')));
      await tester.pump();
      expect(phone.requests, 1);
      await tester.pumpWidget(_app([], phone: phone, active: false));
      await tester.pumpAndSettle();
      expect(phone.cancellations, 1);
      expect(native.creation, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  _iosTestWidgets(
    'location denial has an actionable message and can be retried',
    (tester) async {
      final native = _NativeMap();
      addTearDown(native.dispose);
      final phone = _Phone()..error = const PhoneLocationException('denied');
      await tester.pumpWidget(_app([], phone: phone));
      await tester.tap(find.byKey(const ValueKey('map-locate-phone')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Geräteeinstellungen für MeshEver'),
        findsOneWidget,
      );
      expect(native.creation, isEmpty);
      phone.error = null;
      await tester.tap(find.byKey(const ValueKey('map-locate-phone')));
      await tester.pumpAndSettle();
      expect(phone.requests, 2);
      expect(native.creation, hasLength(1));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test('marker identity scopes equal node IDs to their physical radio', () {
    final a = _node();
    final b = _node(device: 'radio-b', slot: 1);
    expect(a.id, isNot(b.id));
    expect(_node(device: ' RADIO-A ').id, a.id);
    expect(_node(id: '!4321').id, isNot(a.id));
  });

  test('coordinate validation keeps equator and prime meridian positions', () {
    for (final (latitude, longitude) in [
      (0.0, 13.0),
      (52.0, 0.0),
      (0.0, 0.0),
      (90.0, 180.0),
      (-90.0, -180.0),
    ]) {
      expect(_node(latitude: latitude, longitude: longitude).isValid, isTrue);
    }
    for (final (latitude, longitude) in [
      (90.1, 13.0),
      (52.0, 180.1),
      (-90.1, 13.0),
      (52.0, -180.1),
      (double.nan, 0.0),
      (0.0, double.infinity),
    ]) {
      expect(_node(latitude: latitude, longitude: longitude).isValid, isFalse);
    }
    expect(_node(device: ' ').isValid, isFalse);
    expect(_node(id: '').isValid, isFalse);
    expect(_node(slot: 2).isValid, isTrue);
    expect(_node(slot: 3).isValid, isFalse);
  });

  test(
    'marker labels use short names or abbreviate complete Unicode characters',
    () {
      expect(
        _node(name: 'Long station', shortName: 'MSH1').markerLabel,
        'MSH1',
      );
      expect(_node(name: 'MeshCore Radio').markerLabel, 'Mesh');
      expect(_node(name: '😀e\u0301🇫🇷ab').markerLabel, '😀e\u0301🇫🇷a');
      expect(_node(name: '   ', id: '123456').markerLabel, '1234');
      final payload = _node(
        name: 'Full radio name',
        shortName: 'FRN',
      ).toPlatformMap();
      expect(payload['markerLabel'], 'FRN');
      expect(payload['name'], 'Full radio name');
    },
  );

  _iosTestWidgets(
    'empty map explains missing node GPS without creating native view',
    (tester) async {
      final native = _NativeMap();
      addTearDown(native.dispose);
      await tester.pumpWidget(_app([_node(latitude: double.nan)]));
      await tester.pumpAndSettle();
      expect(find.text('Noch keine Positionen'), findsOneWidget);
      expect(find.textContaining('GPS-Position'), findsOneWidget);
      expect(find.byType(UiKitView), findsNothing);
      expect(native.creation, isEmpty);
    },
  );

  _iosTestWidgets(
    'platform payload preserves both source radios and zero axes',
    (tester) async {
      final native = _NativeMap();
      addTearDown(native.dispose);
      final a = _node(latitude: 0);
      final b = _node(device: 'radio-b', slot: 1, longitude: 0);
      await tester.pumpWidget(_app([a, b, _node(id: '!bad', latitude: 99)]));
      await tester.pumpAndSettle();
      expect(native.creation, hasLength(1));
      final rows = native.creation.values.single['nodes'] as List;
      expect(rows, hasLength(2));
      expect(rows.map((row) => row['id']), [a.id, b.id]);
      expect(rows.first['latitude'], 0);
      expect(rows.last['longitude'], 0);
      expect(rows.first['lastSeen'], a.lastSeen!.millisecondsSinceEpoch);
      expect(find.text('A · 1 Knoten'), findsOneWidget);
      expect(find.text('B · 1 Knoten'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  _iosTestWidgets(
    'radio updates keep one map and only explicit button recenters',
    (tester) async {
      final native = _NativeMap();
      addTearDown(native.dispose);
      tester.view.physicalSize = const Size(320, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(_app([_node()]));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_app([_node()]));
      await tester.pumpAndSettle();
      expect(
        native.latestCalls.where((call) => call.method == 'setNodes'),
        hasLength(1),
      );
      await tester.pumpWidget(_app([_node(latitude: 52.6)]));
      await tester.pumpAndSettle();
      expect(native.creation, hasLength(1));
      expect(
        native.latestCalls.where((call) => call.method == 'setNodes'),
        hasLength(2),
      );
      expect(
        native.latestCalls.where((call) => call.method == 'fitAll'),
        isEmpty,
      );
      await tester.tap(find.byKey(const ValueKey('map-fit-all')));
      await tester.pumpAndSettle();
      expect(
        native.latestCalls.where((call) => call.method == 'fitAll'),
        hasLength(1),
      );
      await tester.tap(find.text('Satellit'));
      await tester.pumpAndSettle();
      expect(native.latestCalls.last.method, 'setMapType');
      expect(native.latestCalls.last.arguments, 'satellite');
      expect(tester.takeException(), isNull);
    },
  );

  _iosTestWidgets(
    'native selection returns current source node and ignores stale markers',
    (tester) async {
      final native = _NativeMap();
      addTearDown(native.dispose);
      final selected = <MapNode>[];
      final a = _node();
      final b = _node(device: 'radio-b', slot: 1, name: 'Knoten B');
      await tester.pumpWidget(_app([a, b], selected: selected.add));
      await tester.pumpAndSettle();
      await native.emit('nodeSelected', b.id);
      expect(selected, [b]);
      final renamed = _node(device: 'radio-b', slot: 1, name: 'Neuer Name');
      await tester.pumpWidget(_app([renamed], selected: selected.add));
      await tester.pumpAndSettle();
      await native.emit('nodeSelected', a.id);
      expect(selected, [b]);
      await native.emit('nodeSelected', b.id);
      expect(selected, [b, renamed]);
    },
  );

  _iosTestWidgets(
    'tile failure is visible and clears after successful loading',
    (tester) async {
      final native = _NativeMap();
      addTearDown(native.dispose);
      await tester.pumpWidget(_app([_node()]));
      await tester.pumpAndSettle();
      await native.emit('mapError');
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Prüfe die Internetverbindung'),
        findsOneWidget,
      );
      await native.emit('mapLoaded');
      await tester.pumpAndSettle();
      expect(find.textContaining('Prüfe die Internetverbindung'), findsNothing);
    },
  );

  _iosTestWidgets(
    'closing node details permits new map gestures and marker selection',
    (tester) async {
      final native = _NativeMap();
      addTearDown(native.dispose);
      final a = _node(shortName: 'AAA');
      final b = _node(device: 'radio-b', name: 'Long MeshCore Name', slot: 1);
      final selected = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => NodeMap(
                nodes: [a, b],
                onNodeSelected: (node) {
                  selected.add(node.id);
                  showDialog<void>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: Text(node.name),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Schließen'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final viewId = native.viewId;
      await native.emit('nodeSelected', a.id);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('Schließen'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(
        native.platformCalls.where((call) => call.method == 'rejectGesture'),
        isNotEmpty,
      );
      final before = native.platformCalls
          .where((call) => call.method == 'acceptGesture')
          .length;
      await tester.drag(find.byType(UiKitView), const Offset(50, 30));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(UiKitView));
      await tester.pumpAndSettle();
      expect(
        native.platformCalls
            .where((call) => call.method == 'acceptGesture')
            .length,
        greaterThanOrEqualTo(before + 2),
      );
      await native.emit('nodeSelected', b.id);
      await tester.pumpAndSettle();
      expect(find.text('Long MeshCore Name'), findsOneWidget);
      await tester.tap(find.text('Schließen'));
      await tester.pumpAndSettle();
      expect(selected, [a.id, b.id]);
      expect(native.creation, hasLength(1));
      expect(native.viewId, viewId);
      expect(
        native.latestCalls.where((call) => call.method == 'fitAll'),
        isEmpty,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final language in ['en', 'fr']) {
    _iosTestWidgets('$language map labels counts and errors are localized', (
      tester,
    ) async {
      final native = _NativeMap();
      addTearDown(native.dispose);
      await tester.pumpWidget(_app([], language: language));
      await tester.pumpAndSettle();
      expect(
        find.text(
          language == 'en'
              ? 'No positions yet'
              : 'Aucune position pour le moment',
        ),
        findsOneWidget,
      );
      await tester.pumpWidget(_app([_node()], language: language));
      await tester.pumpAndSettle();
      expect(
        find.text(language == 'en' ? 'A · 1 node' : 'A · 1 nœud'),
        findsOneWidget,
      );
      expect(find.text(language == 'en' ? 'Map' : 'Carte'), findsOneWidget);
      expect(
        find.byTooltip(
          language == 'en' ? 'Show all nodes' : 'Afficher tous les nœuds',
        ),
        findsOneWidget,
      );
      final rows = native.creation.values.single['nodes'] as List;
      expect(rows.single['name'], 'Knoten A');
      await native.emit('mapError');
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          language == 'en'
              ? 'Check your internet connection.'
              : 'Vérifiez votre connexion Internet.',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
