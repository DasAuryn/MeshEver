import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/chat/chat_preferences.dart';
import 'package:meshever/l10n/l10n.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:meshever/ui/mesh_ever_app.dart';
import 'package:meshever/ui/node_details.dart';
import 'package:meshever/ui/node_map.dart';

import 'app_controller_test.dart' show TestRadio, TestScanner, deviceA, deviceB;

class _NativeMaps {
  _NativeMaps() {
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
      call,
    ) async {
      if (call.method == 'create') {
        final arguments = call.arguments as Map;
        expect(arguments['viewType'], 'app.meshever/node_map');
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
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final creations = <int, Map>{};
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

const _westPeer = RadioNode(
  id: 'peer',
  name: 'West node',
  shortName: 'WEST',
  latitude: 52.52,
  longitude: 13.405,
);
const _eastPeer = RadioNode(
  id: 'peer',
  name: 'East node',
  latitude: 48.137,
  longitude: 11.576,
);

void _iosTest(String name, WidgetTesterCallback body) => testWidgets(
  name,
  body,
  variant: TargetPlatformVariant.only(TargetPlatform.iOS),
);

void main() {
  late AppController controller;
  late _NativeMaps native;
  var created = false;
  void create({ChatPreferences? chats}) {
    controller = AppController(
      createRadio: TestRadio.new,
      scanner: TestScanner(),
      chatPreferences: chats,
    );
    created = true;
  }

  setUp(() {
    native = _NativeMaps();
    created = false;
  });
  tearDown(() {
    if (created) controller.dispose();
    native.dispose();
  });

  TestRadio radio(int index) => controller.slots[index].endpoint as TestRadio;
  Future<void> connect({bool both = false}) async {
    if (!created) create();
    await controller.connectDevice(0, deviceA);
    radio(0).displayName = 'Cached BLE west';
    radio(0).nodes = const [
      RadioNode(
        id: 'self-west',
        name: 'Station West',
        shortName: 'SW',
        isSelf: true,
      ),
      _westPeer,
    ];
    if (both) {
      await controller.connectDevice(1, deviceB);
      radio(1).displayName = 'Cached BLE east';
      radio(1).nodes = const [
        RadioNode(id: 'self-east', name: 'Station East', isSelf: true),
        _eastPeer,
      ];
    }
    await controller.flushPreferences();
  }

  Future<void> openChat(WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MeshEverApp(controller: controller, locale: const Locale('de')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chat').last);
    await tester.pumpAndSettle();
  }

  Future<NodeDetailsDialog> tapSender(
    WidgetTester tester,
    ChatEntry entry,
  ) async {
    final sender = find.byKey(ValueKey('message-sender-${entry.id}'));
    await tester.ensureVisible(sender);
    await tester.tap(sender);
    await tester.pumpAndSettle();
    expect(find.byType(NodeDetailsDialog), findsOneWidget);
    return tester.widget<NodeDetailsDialog>(find.byType(NodeDetailsDialog));
  }

  Future<void> closeDetails(WidgetTester tester) async {
    final dialog = find.byType(NodeDetailsDialog);
    final l10n = tester.element(dialog).l10n;
    await tester.tap(
      find.descendant(of: dialog, matching: find.text(l10n.homeClose)),
    );
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
  }

  _iosTest('chat sender opens the known node with its Apple map position', (
    tester,
  ) async {
    await connect();
    radio(0).receive('Location from this sender', id: 'location');
    final entry = controller.active.history.single;
    expect(entry.senderId, 'peer');
    await openChat(tester);
    final dialog = await tapSender(tester, entry);
    expect(dialog.node, same(_westPeer));
    expect(dialog.protocol, MeshProtocol.meshtastic);
    expect(dialog.deviceName, 'Station West');
    expect(dialog.deviceId, deviceA.id);
    expect(dialog.slotIndex, 0);
    final map = tester.widget<NodeMap>(
      find.byKey(const ValueKey('node-details-map')),
    );
    expect(map.nodes.single.nodeId, 'peer');
    expect(map.nodes.single.deviceId, deviceA.id);
    expect(map.nodes.single.latitude, 52.52);
    expect(map.nodes.single.longitude, 13.405);
    await tester.ensureVisible(find.byType(UiKitView));
    await tester.pumpAndSettle();
    expect(native.creations, hasLength(1));
    final marker =
        (native.creations.values.single['nodes'] as List).single as Map;
    expect(marker['markerLabel'], 'WEST');
    expect(marker['latitude'], 52.52);
    expect(tester.takeException(), isNull);
  });

  _iosTest('identical sender IDs resolve within the selected physical radio', (
    tester,
  ) async {
    await connect(both: true);
    radio(0).receive('From west network', id: 'same');
    radio(1).receive('From east network', id: 'same');
    final westEntry = controller.slots[0].history.single;
    final eastEntry = controller.slots[1].history.single;
    expect(westEntry.senderId, eastEntry.senderId);
    await openChat(tester);
    for (final name in ['Station West', 'Station East']) {
      expect(find.text(name), findsWidgets);
    }
    expect(find.text('Gerät A'), findsNothing);
    expect(find.text('Gerät B'), findsNothing);
    final west = await tapSender(tester, westEntry);
    expect(west.node, same(_westPeer));
    expect(west.deviceId, deviceA.id);
    await closeDetails(tester);
    await tester.tap(find.byKey(const ValueKey('select-slot-1')));
    await tester.pumpAndSettle();
    final east = await tapSender(tester, eastEntry);
    expect(east.node, same(_eastPeer));
    expect(east.protocol, MeshProtocol.meshcore);
    expect(east.deviceName, 'Station East');
    expect(east.deviceId, deviceB.id);
    expect(east.slotIndex, 1);
    final map = tester.widget<NodeMap>(find.byType(NodeMap));
    expect(map.nodes.single.latitude, 48.137);
    expect(map.nodes.single.longitude, 11.576);
    expect(map.nodes.single.deviceId, deviceB.id);
    expect(tester.takeException(), isNull);
  });

  _iosTest(
    'stored sender identity without a current node shows details without a map',
    (tester) async {
      final chats = MemoryChatPreferences();
      final entry = ChatEntry(
        id: 'saved-sender',
        sender: 'Archived sender',
        senderId: 'missing-peer',
        text: 'Older message',
        at: DateTime(2026, 9, 24),
        outgoing: false,
        isDirect: false,
        channel: 0,
        status: 'Empfangen',
      );
      await chats.save(MeshProtocol.meshtastic, deviceA.id, [entry]);
      create(chats: chats);
      await connect();
      await openChat(tester);
      final dialog = await tapSender(tester, controller.active.history.single);
      expect(dialog.node.id, 'missing-peer');
      expect(dialog.node.name, 'Archived sender');
      expect(dialog.onMessage, isNull);
      expect(find.byType(NodeMap), findsNothing);
      expect(find.byType(UiKitView), findsNothing);
      expect(native.creations, isEmpty);
      final l10n = tester.element(find.byType(NodeDetailsDialog)).l10n;
      expect(find.text(l10n.nodeDetailsPositionUnknown), findsOneWidget);
      expect(find.text('missing-peer'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  _iosTest('direct conversation header opens the peer details', (tester) async {
    await connect();
    controller.selectPeer(_westPeer);
    await openChat(tester);
    await tester.tap(find.byKey(const ValueKey('chat-peer-details')));
    await tester.pumpAndSettle();
    final dialog = tester.widget<NodeDetailsDialog>(
      find.byType(NodeDetailsDialog),
    );
    expect(dialog.node, same(_westPeer));
    expect(dialog.deviceName, 'Station West');
    expect(dialog.onMessage, isNotNull);
    expect(find.byType(NodeMap), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  _iosTest(
    'legacy direct sender uses the stored peer ID when senderId is absent',
    (tester) async {
      final chats = MemoryChatPreferences();
      final entry = ChatEntry(
        id: 'legacy-direct',
        sender: 'Old name',
        peerId: 'peer',
        text: 'Saved direct message',
        at: DateTime(2026, 9, 24),
        outgoing: false,
        isDirect: true,
        channel: 0,
        status: 'Empfangen',
      );
      await chats.save(MeshProtocol.meshtastic, deviceA.id, [entry]);
      create(chats: chats);
      await connect();
      controller.selectPeer(_westPeer);
      await openChat(tester);
      final dialog = await tapSender(tester, controller.active.history.single);
      expect(dialog.node, same(_westPeer));
      expect(find.byType(NodeMap), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
