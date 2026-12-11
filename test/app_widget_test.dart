import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/bridge/bridge_preferences.dart';
import 'package:meshever/chat/chat_preferences.dart';
import 'package:meshever/l10n/l10n.dart';
import 'package:meshever/l10n/runtime_text.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:meshever/radio/radio_preferences.dart';
import 'package:meshever/radio/radio_scanner.dart';
import 'package:meshever/services/chat_notifications.dart';
import 'package:meshever/services/app_language.dart';
import 'package:meshever/ui/mesh_ever_app.dart';
import 'package:meshever/ui/node_map.dart';

void main() {
  testWidgets('scanner shows only devices of the selected mesh protocol', (
    tester,
  ) async {
    final controller = AppController(
      createRadio: _FakeRadio.new,
      scanner: _MixedScanner(),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MeshEverApp(controller: controller, locale: const Locale('de')),
    );
    for (final index in [0, 1]) {
      final button = find.byKey(ValueKey('connect-$index'));
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text(index == 0 ? 'MT radio' : 'MC radio'), findsOneWidget);
      expect(find.text(index == 0 ? 'MC radio' : 'MT radio'), findsNothing);
      expect(find.text('Headphones'), findsNothing);
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
    }
  });

  for (final language in ['de', 'en', 'fr']) {
    testWidgets(
      '$language bridge offers only private keys and explains a policy stop',
      (tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final controller = AppController(
          createRadio: _FakeRadio.new,
          scanner: _FakeScanner(),
        );
        addTearDown(controller.dispose);
        for (var index = 0; index < 2; index++) {
          await controller.connectDevice(
            index,
            DiscoveredRadio(
              id: 'radio-$index',
              name: 'Radio $index',
              rssi: -40,
            ),
          );
        }
        final first = controller.slots[0].endpoint as _FakeRadio;
        final second = controller.slots[1].endpoint as _FakeRadio;
        first.channels = const [
          RadioChannel(
            index: 0,
            name: 'Primary Channel',
            nameKind: RadioChannelNameKind.primary,
            privacy: RadioChannelPrivacy.private,
          ),
          RadioChannel(
            index: 1,
            name: 'Public excluded',
            privacy: RadioChannelPrivacy.public,
          ),
          RadioChannel(index: 2, name: 'Unverified excluded'),
          RadioChannel(
            index: 3,
            name: 'Own key',
            privacy: RadioChannelPrivacy.private,
          ),
        ];
        second.channels = const [
          RadioChannel(
            index: 0,
            name: 'Public only',
            privacy: RadioChannelPrivacy.public,
          ),
        ];
        await tester.pumpWidget(
          MeshEverApp(controller: controller, locale: Locale(language)),
        );
        await tester.pumpAndSettle();
        final l10n = tester.element(find.byType(Scaffold)).l10n;
        await tester.tap(find.text(l10n.homeBridge).last);
        await tester.pumpAndSettle();
        final toggle = find.byKey(const ValueKey('bridge-enabled'));
        expect(tester.widget<Switch>(toggle).onChanged, isNull);
        expect(find.text(l10n.bridgePrivateChannelsHint), findsOneWidget);
        expect(find.text(l10n.bridgeNoPrivateChannel), findsOneWidget);
        second.updateChannels(const [
          RadioChannel(
            index: 0,
            name: 'Private B',
            privacy: RadioChannelPrivacy.private,
          ),
        ]);
        await tester.pumpAndSettle();
        expect(tester.widget<Switch>(toggle).onChanged, isNotNull);
        final picker = find.byKey(const ValueKey('bridge-channel-0-0'));
        await tester.ensureVisible(picker);
        await tester.pumpAndSettle();
        await tester.tap(picker);
        await tester.pumpAndSettle();
        expect(find.textContaining('Public excluded'), findsNothing);
        expect(find.textContaining('Unverified excluded'), findsNothing);
        expect(find.textContaining(l10n.corePrimaryChannel), findsWidgets);
        await tester.tap(find.text('3 · Own key').last);
        await tester.pumpAndSettle();
        await tester.ensureVisible(toggle);
        await tester.pumpAndSettle();
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(controller.bridge.enabled, isTrue);
        first.updateChannels(const [
          RadioChannel(
            index: 0,
            name: 'Other private',
            privacy: RadioChannelPrivacy.private,
          ),
          RadioChannel(index: 3, name: 'Same name, unverified key'),
        ]);
        await tester.pumpAndSettle();
        expect(controller.bridge.enabled, isFalse);
        expect(find.text(l10n.bridgePrivacyChanged), findsOneWidget);
        expect(tester.widget<Switch>(toggle).value, isFalse);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final language in ['de', 'en', 'fr']) {
    testWidgets(
      '$language notification opt-in card is removed from device settings',
      (tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final notifications = _FakeChatNotifications();
        final controller = AppController(
          createRadio: _FakeRadio.new,
          scanner: _FakeScanner(),
          notifications: notifications,
        );
        addTearDown(controller.dispose);
        await controller.initialize();
        await tester.pumpWidget(
          MeshEverApp(controller: controller, locale: Locale(language)),
        );
        await tester.pumpAndSettle();
        expect(notifications.requests, isEmpty);
        expect(
          find.byKey(const ValueKey('notifications-enabled')),
          findsNothing,
        );
        final l10n = tester.element(find.byType(Scaffold)).l10n;
        expect(find.text(l10n.notificationsTitle), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('German settings open the license page and source link', (
    tester,
  ) async {
    final controller = AppController(
      createRadio: _FakeRadio.new,
      scanner: _FakeScanner(),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MeshEverApp(controller: controller, locale: const Locale('de')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Einstellungen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lizenzen'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final licensePage = tester.widget<LicensePage>(find.byType(LicensePage));
    expect(licensePage.applicationName, 'MeshEver');
    expect(licensePage.applicationLegalese, contains('Smart PSA GmbH'));
    expect(licensePage.applicationLegalese, contains('AGPL-3.0-only'));
    expect(find.text('Quellcode auf GitHub'), findsOneWidget);
  });

  testWidgets('notification tap opens the matching radio chat above dialogs', (
    tester,
  ) async {
    final notifications = _FakeChatNotifications();
    final controller = AppController(
      createRadio: _FakeRadio.new,
      scanner: _FakeScanner(),
      notifications: notifications,
    );
    addTearDown(controller.dispose);
    await controller.initialize();
    for (final (index, protocol) in MeshProtocol.values.indexed) {
      await controller.connectDevice(
        index,
        DiscoveredRadio(
          id: 'radio-$index',
          name: 'Radio $index',
          rssi: -40,
          protocolHint: protocol,
        ),
      );
    }
    final secondRadio = controller.slots[1].endpoint as _FakeRadio;
    secondRadio.channels = const [
      RadioChannel(
        privacy: RadioChannelPrivacy.private,
        index: 0,
        name: 'General',
      ),
      RadioChannel(
        privacy: RadioChannelPrivacy.private,
        index: 2,
        name: 'Operations',
      ),
    ];
    secondRadio.receive(
      RadioMessage(
        id: 'alert-message',
        senderId: 'peer-radio-1',
        sender: 'Sender B',
        text: 'Message from radio B',
        channel: 2,
        receivedAt: DateTime.now(),
      ),
    );
    await tester.pumpWidget(
      MeshEverApp(controller: controller, locale: const Locale('en')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('app-settings-sheet')), findsOneWidget);
    notifications.open(
      const NotificationChatTarget(
        protocol: MeshProtocol.meshcore,
        deviceId: 'radio-1',
        channel: 2,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('app-settings-sheet')), findsNothing);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      2,
    );
    expect(controller.activeSlotIndex, 1);
    expect(controller.active.selectedChannel, 2);
    expect(find.text('Message from radio B'), findsOneWidget);
    expect(find.text('Operations'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final language in ['en', 'fr']) {
    final french = language == 'fr';
    testWidgets(
      '$language system locale covers empty navigation and scanner failure',
      (tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.localesTestValue = [Locale(language)];
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        final scanner = _FakeScanner()..empty = true;
        final controller = AppController(
          createRadio: _FakeRadio.new,
          scanner: scanner,
        );
        addTearDown(controller.dispose);
        await tester.pumpWidget(MeshEverApp(controller: controller));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('radio-name-0')), findsOneWidget);
        expect(find.text(french ? 'Appareil A' : 'Device A'), findsNothing);
        await tester.tap(find.text(french ? 'Nœuds' : 'Nodes').last);
        await tester.pumpAndSettle();
        expect(
          find.text(french ? 'Aucun nœud pour le moment' : 'No nodes yet'),
          findsOneWidget,
        );
        await tester.tap(find.text(french ? 'Discussion' : 'Chat').last);
        await tester.pumpAndSettle();
        expect(
          find.text(french ? 'Appareil non connecté' : 'Device not connected'),
          findsOneWidget,
        );
        await tester.tap(find.text(french ? 'Passerelle' : 'Bridge').last);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('bridge-enabled')),
          180,
        );
        expect(
          find.text(french ? 'Passerelle désactivée' : 'Bridge off'),
          findsOneWidget,
        );
        await tester.tap(find.text(french ? 'Appareils' : 'Devices').last);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const ValueKey('connect-0')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('connect-0')));
        await tester.pumpAndSettle();
        expect(
          find.text(
            french
                ? 'Aucune radio trouvée pour le moment'
                : 'No radio found yet',
          ),
          findsOneWidget,
        );
        const source = 'Bitte Bluetooth in den iOS-Einstellungen einschalten.';
        scanner.failure = source;
        await scanner.start();
        await tester.pumpAndSettle();
        final l10n = tester.element(find.byType(Scaffold).first).l10n;
        final localized = localizeRuntimeText(source, l10n);
        expect(localized, isNot(source));
        expect(find.text(localized), findsWidgets);
        expect(find.text(source), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '$language chat preserves user text and names while localizing send state',
      (tester) async {
        final controller = AppController(
          createRadio: _FakeRadio.new,
          scanner: _FakeScanner(),
        );
        addTearDown(controller.dispose);
        await controller.connectDevice(
          0,
          const DiscoveredRadio(
            id: 'radio-a',
            name: 'Mein Funkgerät',
            rssi: -40,
            protocolHint: MeshProtocol.meshtastic,
          ),
        );
        final radio = controller.slots[0].endpoint as _FakeRadio;
        radio.channels = const [
          RadioChannel(
            privacy: RadioChannelPrivacy.private,
            index: 0,
            name: 'Ausgelassen',
          ),
          RadioChannel(
            privacy: RadioChannelPrivacy.private,
            index: 1,
            name: 'Primary Channel',
            nameKind: RadioChannelNameKind.primary,
          ),
        ];
        radio.nodes = [
          RadioNode(
            id: 'node-1',
            name: 'Nachricht',
            lastSeen: DateTime.now().subtract(
              const Duration(days: 1, hours: 1),
            ),
          ),
          RadioNode(
            id: 'node-2',
            name: 'Geräte',
            lastSeen: DateTime.now().subtract(
              const Duration(days: 2, hours: 1),
            ),
          ),
        ];
        await tester.pumpWidget(
          MeshEverApp(controller: controller, locale: Locale(language)),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(french ? 'Nœuds' : 'Nodes').last);
        await tester.pumpAndSettle();
        expect(
          find.textContaining(
            french ? 'Détecté il y a 1 jour' : 'Seen 1 day ago',
          ),
          findsOneWidget,
        );
        expect(
          find.textContaining(
            french ? 'Détecté il y a 2 jours' : 'Seen 2 days ago',
          ),
          findsOneWidget,
        );
        expect(find.text('Nachricht'), findsOneWidget);
        await tester.tap(find.text(french ? 'Discussion' : 'Chat').last);
        await tester.pumpAndSettle();
        expect(find.text('Ausgelassen'), findsOneWidget);
        await tester.tap(find.text('Ausgelassen'));
        await tester.pumpAndSettle();
        expect(
          find.text(french ? 'Canal principal' : 'Primary Channel'),
          findsWidgets,
        );
        await tester.tap(find.text('Ausgelassen').last);
        await tester.pumpAndSettle();
        final receivedAt = DateTime(2020, 1, 2, 15, 4);
        radio.receive(
          RadioMessage(
            id: 'incoming',
            sender: 'Du',
            channel: 0,
            text: 'Geräte bleiben unverändert',
            receivedAt: receivedAt,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Du'), findsOneWidget);
        expect(find.text('Geräte bleiben unverändert'), findsOneWidget);
        expect(
          find.textContaining(
            DateFormat.yMMMd(language).add_jm().format(receivedAt),
          ),
          findsOneWidget,
        );
        const outgoing = 'Nachricht mit Namen und Umlauten: Grüße';
        await tester.enterText(
          find.byKey(const ValueKey('message-input')),
          outgoing,
        );
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('send-message')));
        await tester.pumpAndSettle();
        expect(radio.sentText, outgoing);
        expect(find.text(outgoing), findsOneWidget);
        expect(find.text(french ? 'Vous' : 'You'), findsOneWidget);
        final l10n = tester
            .element(find.byKey(const ValueKey('message-input')))
            .l10n;
        expect(find.textContaining(l10n.chatUnconfirmed), findsOneWidget);
        expect(find.textContaining('Bluetooth'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('unsupported system language falls back to English', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('es')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final controller = AppController(
      createRadio: _FakeRadio.new,
      scanner: _FakeScanner(),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(MeshEverApp(controller: controller));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('radio-name-0')), findsOneWidget);
    expect(find.text('Device A'), findsNothing);
    expect(find.text('Gerät A'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final (width, scale) in [(393.0, 1.0), (320.0, 1.0), (393.0, 1.6)]) {
    testWidgets(
      'connection screen and empty views fit ${width.toInt()}pt iPhone at $scale text scale',
      (tester) async {
        tester.view.physicalSize = Size(width, 852);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final controller = AppController(
          createRadio: _FakeRadio.new,
          scanner: _FakeScanner(),
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          MeshEverApp(controller: controller, locale: const Locale('de')),
        );
        expect(find.text('MeshEver'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('radio-name-0')),
          180,
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('radio-name-0')), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('connect-1')),
          180,
        );
        expect(find.byKey(const ValueKey('radio-name-1')), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Knoten').last);
        await tester.pumpAndSettle();
        expect(find.text('Noch keine Knoten'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Chat'));
        await tester.pumpAndSettle();
        expect(find.text('Gerät nicht verbunden'), findsOneWidget);
        expect(
          tester
              .widget<IconButton>(find.byKey(const ValueKey('send-message')))
              .onPressed,
          isNull,
        );
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Bridge'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('bridge-enabled')),
          180,
        );
        expect(find.text('Bridge ausgeschaltet'), findsOneWidget);
        expect(
          tester
              .widget<Switch>(find.byKey(const ValueKey('bridge-enabled')))
              .onChanged,
          isNull,
        );
        await tester.scrollUntilVisible(find.text('MeshCore · MeshCore'), 180);
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Karte'));
        await tester.pumpAndSettle();
        expect(find.text('Noch keine Positionen'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('scanner connects selected radio to the chosen slot', (
    tester,
  ) async {
    final scanner = _FakeScanner();
    final controller = AppController(
      createRadio: _FakeRadio.new,
      scanner: scanner,
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MeshEverApp(controller: controller, locale: const Locale('de')),
    );
    await tester.ensureVisible(find.byKey(const ValueKey('connect-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('connect-0')));
    await tester.pumpAndSettle();
    expect(scanner.startCount, 1);
    expect(find.text('Funkgerät auswählen'), findsOneWidget);
    await tester.tap(find.text('Meshtastic Testfunkgerät'));
    await tester.pumpAndSettle();
    expect(controller.slots[0].endpoint.deviceId, 'radio-a');
    expect(controller.slots[0].endpoint.isReady, isTrue);
    expect(controller.slots[1].endpoint.deviceId, isNull);
    expect(find.text('Chat öffnen'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'both saved radios can stop and reconnect without scanning on a narrow iPhone',
    (tester) async {
      tester.view.physicalSize = const Size(320, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final radios = <_FakeRadio>[];
      final scanner = _FakeScanner();
      final controller = AppController(
        createRadio: (protocol) {
          final radio = _FakeRadio(protocol);
          radios.add(radio);
          return radio;
        },
        scanner: scanner,
        reconnectDelays: const [Duration(minutes: 1)],
      );
      addTearDown(controller.dispose);
      await controller.connectDevice(
        0,
        const DiscoveredRadio(id: 'a', name: 'Meshtastic A', rssi: -45),
      );
      await controller.connectDevice(
        1,
        const DiscoveredRadio(id: 'b', name: 'MeshCore B', rssi: -60),
      );
      await tester.pumpWidget(
        MeshEverApp(controller: controller, locale: const Locale('de')),
      );

      // Losing the radio clears the live name; each saved target stays visible.
      await radios[0].disconnect();
      await radios[1].disconnect();
      await tester.pump();
      expect(find.text('Meshtastic A'), findsOneWidget);
      expect(find.text('MeshCore B'), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('connection-status-0')))
            .data,
        'Warte auf Funkgerät …',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('connection-status-1')))
            .data,
        'Warte auf Funkgerät …',
      );

      for (final index in [0, 1]) {
        final stop = find.byKey(ValueKey('stop-reconnect-$index'));
        await tester.ensureVisible(stop);
        await tester.pumpAndSettle();
        await tester.tap(stop);
        await tester.pumpAndSettle();
        expect(controller.slots[index].reconnectEnabled, isFalse);
        expect(find.byKey(ValueKey('stop-reconnect-$index')), findsNothing);
        if (index == 0) {
          expect(controller.slots[1].reconnectEnabled, isTrue);
        }
        expect(tester.takeException(), isNull);
      }

      for (final index in [0, 1]) {
        final reconnect = find.byKey(ValueKey('reconnect-$index'));
        await tester.ensureVisible(reconnect);
        await tester.pumpAndSettle();
        await tester.tap(reconnect);
        await tester.pumpAndSettle();
        expect(radios[index].connectCount, 2);
        expect(controller.slots[index].reconnectEnabled, isTrue);
        expect(controller.slots[index].endpoint.isReady, isTrue);
        if (index == 0) {
          expect(controller.slots[1].endpoint.isReady, isFalse);
          expect(controller.slots[1].reconnectEnabled, isFalse);
        }
        expect(tester.takeException(), isNull);
      }
      expect(scanner.startCount, 0);
      expect(radios[0].deviceId, 'a');
      expect(radios[1].deviceId, 'b');
    },
  );

  testWidgets('node and chat selection keep two device sessions separate', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final radios = <_FakeRadio>[];
    final controller = AppController(
      createRadio: (protocol) {
        final radio = _FakeRadio(protocol);
        radios.add(radio);
        return radio;
      },
      scanner: _FakeScanner(),
    );
    addTearDown(controller.dispose);
    await controller.connectDevice(
      0,
      const DiscoveredRadio(id: 'a', name: 'Funkgerät A', rssi: -45),
    );
    await controller.connectDevice(
      1,
      const DiscoveredRadio(id: 'b', name: 'Funkgerät B', rssi: -60),
    );
    await tester.pumpWidget(
      MeshEverApp(controller: controller, locale: const Locale('de')),
    );
    await tester.tap(find.text('Knoten').last);
    await tester.pumpAndSettle();
    expect(find.text('Knoten a'), findsOneWidget);
    expect(find.text('Knoten b'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('select-slot-1')));
    await tester.pumpAndSettle();
    expect(find.text('Knoten b'), findsOneWidget);
    expect(find.text('Knoten a'), findsNothing);
    await tester.tap(find.byTooltip('Nachricht an Knoten b'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('message-input')),
      'Hallo von Gerät B',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('send-message')));
    await tester.pumpAndSettle();
    expect(radios[0].sentDestination, isNull);
    expect(radios[1].sentDestination, 'peer-b');
    expect(radios[1].sentText, 'Hallo von Gerät B');
    expect(find.text('Hallo von Gerät B'), findsOneWidget);
    expect(
      find.textContaining(
        tester.element(find.byType(Scaffold)).l10n.chatWaitingAck,
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('select-slot-0')));
    await tester.pumpAndSettle();
    expect(find.text('Hallo von Gerät B'), findsNothing);
    expect(find.text('Knoten b'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bridge selects channels and remains stoppable after a drop', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final radios = <_FakeRadio>[];
    final controller = AppController(
      createRadio: (protocol) {
        final radio = _FakeRadio(protocol);
        radios.add(radio);
        return radio;
      },
      scanner: _FakeScanner(),
      reconnectDelays: const [Duration(minutes: 1)],
    );
    addTearDown(controller.dispose);
    await controller.connectDevice(
      0,
      const DiscoveredRadio(id: 'a', name: 'Meshtastic A', rssi: -45),
    );
    await controller.connectDevice(
      1,
      const DiscoveredRadio(id: 'b', name: 'MeshCore B', rssi: -60),
    );
    radios[0].channels = const [
      RadioChannel(
        privacy: RadioChannelPrivacy.private,
        index: 0,
        name: 'Allgemein',
      ),
      RadioChannel(
        privacy: RadioChannelPrivacy.private,
        index: 1,
        name: 'Einsatz',
      ),
    ];
    radios[0].radioSummary = 'LongFast · EU_868';
    radios[1].radioSummary = '868.100 MHz · SF7 · BW125';
    await tester.pumpWidget(
      MeshEverApp(controller: controller, locale: const Locale('de')),
    );
    await tester.tap(find.text('Bridge'));
    await tester.pumpAndSettle();
    final channelA = find.byKey(const ValueKey('bridge-channel-0-0'));
    await tester.ensureVisible(channelA);
    await tester.pumpAndSettle();
    expect(find.text('LongFast · EU_868'), findsOneWidget);
    expect(find.text('868.100 MHz · SF7 · BW125'), findsOneWidget);
    await tester.tap(channelA);
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 · Einsatz').last);
    await tester.pumpAndSettle();
    expect(controller.bridge.channelA, 1);
    expect(controller.bridge.channelB, 0);

    final toggle = find.byKey(const ValueKey('bridge-enabled'));
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(controller.bridge.enabled, isTrue);
    expect(find.text('Bridge aktiv · A ↔ B'), findsOneWidget);
    expect(
      tester
          .widget<DropdownButtonFormField<int>>(
            find.byKey(const ValueKey('bridge-channel-0-1')),
          )
          .onChanged,
      isNull,
    );

    radios[0].receive(
      RadioMessage(
        id: 'bridge-ui-message',
        sender: 'Knoten A',
        senderId: 'peer-a',
        channel: 1,
        text: 'Hallo über die Bridge',
        receivedAt: DateTime(2026, 9, 24, 12),
      ),
    );
    await tester.pumpAndSettle();
    expect(radios[1].sentText, contains('Hallo über die Bridge'));
    expect(controller.bridge.forwardedAtoB, 1);
    await tester.scrollUntilVisible(
      find.textContaining('Hallo über die Bridge'),
      180,
    );
    expect(tester.takeException(), isNull);

    await radios[0].disconnect();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(toggle, -180);
    await tester.pumpAndSettle();
    expect(find.text('Warte auf beide Funkgeräte'), findsOneWidget);
    expect(find.text('LongFast · EU_868'), findsNothing);
    expect(controller.bridge.enabled, isTrue);
    expect(tester.widget<Switch>(toggle).onChanged, isNotNull);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(controller.bridge.enabled, isFalse);
    expect(tester.takeException(), isNull);
    expect(controller.slots[0].reconnectEnabled, isTrue);
    await controller.disconnectSlot(0);
  });

  testWidgets('saved channel chats remain readable offline after restart', (
    tester,
  ) async {
    final chats = MemoryChatPreferences();
    for (final (protocol, deviceId, text) in [
      (MeshProtocol.meshtastic, 'a', 'Gespeicherter Chat A'),
      (MeshProtocol.meshcore, 'b', 'Gespeicherter Chat B'),
    ]) {
      await chats.save(protocol, deviceId, [
        ChatEntry(
          id: 'saved-$deviceId',
          sender: 'Knoten $deviceId',
          text: text,
          at: DateTime(2026, 9, 24, 12),
          outgoing: false,
          isDirect: false,
          channel: 2,
          status: 'Empfangen',
        ),
      ]);
    }
    final delayedChats = _DelayedChatPreferences(chats);
    final controller = AppController(
      createRadio: _FakeRadio.new,
      scanner: _FakeScanner(),
      chatPreferences: delayedChats,
      preferences: MemoryRadioPreferences([
        const SavedRadio(
          slotIndex: 0,
          protocol: MeshProtocol.meshtastic,
          deviceId: 'a',
          name: 'Funkgerät A',
          autoReconnect: false,
        ),
        const SavedRadio(
          slotIndex: 1,
          protocol: MeshProtocol.meshcore,
          deviceId: 'b',
          name: 'Funkgerät B',
          autoReconnect: false,
        ),
      ]),
    );
    addTearDown(controller.dispose);
    await controller.initialize();
    await tester.pumpWidget(
      MeshEverApp(controller: controller, locale: const Locale('de')),
    );
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    expect(find.text('Gespeicherter Chat A'), findsNothing);
    delayedChats.loaded.complete();
    await tester.pumpAndSettle();
    expect(find.text('Gespeicherter Chat A'), findsOneWidget);
    expect(find.text('Gespeicherter Chat B'), findsNothing);
    expect(
      find.text('Gespeicherter Verlauf · Zum Senden Gerät verbinden'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<IconButton>(find.byKey(const ValueKey('send-message')))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<DropdownButtonFormField<int>>(
            find.byType(DropdownButtonFormField<int>),
          )
          .onChanged,
      isNotNull,
    );
    await tester.tap(find.byKey(const ValueKey('select-slot-1')));
    await tester.pumpAndSettle();
    expect(find.text('Gespeicherter Chat B'), findsOneWidget);
    expect(find.text('Gespeicherter Chat A'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('saved direct chats can be selected without a connected NodeDB', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final chats = MemoryChatPreferences();
    await chats.save(MeshProtocol.meshtastic, 'a', [
      for (final (index, sender, outgoing, peerId, text) in [
        (0, 'Alter Name', false, '!AAAA', 'Ältere Direktnachricht'),
        (1, 'Anna aktuell', false, '!AAAA', 'Gespeicherte private Nachricht'),
        (2, 'Du', true, '!AAAA', 'Meine gespeicherte Antwort'),
        (3, 'Du', true, '!BBBB', 'Direkttext ohne bekannten Namen'),
      ])
        ChatEntry(
          id: 'dm-$index',
          sender: sender,
          text: text,
          at: DateTime(2026, 9, 24, 12, index),
          outgoing: outgoing,
          isDirect: true,
          channel: 0,
          peerId: peerId,
          status: outgoing ? 'An Funkgerät übergeben' : 'Empfangen',
        ),
    ]);
    final controller = AppController(
      createRadio: _FakeRadio.new,
      scanner: _FakeScanner(),
      chatPreferences: chats,
      preferences: MemoryRadioPreferences([
        const SavedRadio(
          slotIndex: 0,
          protocol: MeshProtocol.meshtastic,
          deviceId: 'a',
          name: 'Funkgerät A',
          autoReconnect: false,
        ),
      ]),
    );
    addTearDown(controller.dispose);
    await controller.initialize();
    await tester.pumpWidget(
      MeshEverApp(controller: controller, locale: const Locale('de')),
    );
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    expect(controller.active.endpoint.nodes, isEmpty);
    expect(find.text('Gespeicherte Direktunterhaltungen'), findsOneWidget);
    await tester.tap(find.byTooltip('Direktnachricht'));
    await tester.pumpAndSettle();
    expect(find.text('Anna aktuell'), findsOneWidget);
    expect(find.text('Alter Name'), findsNothing);
    expect(find.text('!BBBB'), findsOneWidget);
    await tester.tap(find.text('Anna aktuell'));
    await tester.pumpAndSettle();
    expect(find.text('Gespeicherte private Nachricht'), findsOneWidget);
    expect(find.text('Meine gespeicherte Antwort'), findsOneWidget);
    expect(controller.active.selectedPeer?.id, '!AAAA');
    expect(
      tester
          .widget<IconButton>(find.byKey(const ValueKey('send-message')))
          .onPressed,
      isNull,
    );
    await tester.tap(find.byTooltip('Zurück zu den Kanälen'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Direktnachricht'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('!BBBB'));
    await tester.pumpAndSettle();
    expect(find.text('Direkttext ohne bekannten Namen'), findsOneWidget);
    expect(find.text('Meine gespeicherte Antwort'), findsNothing);
    expect(controller.active.endpoint.nodes, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'pending bridge restoration can be stopped before radios return',
    (tester) async {
      final connectionGate = Completer<void>();
      final controller = AppController(
        createRadio: (protocol) =>
            _FakeRadio(protocol)..connectionGate = connectionGate,
        scanner: _FakeScanner(),
        preferences: MemoryRadioPreferences([
          const SavedRadio(
            slotIndex: 0,
            protocol: MeshProtocol.meshtastic,
            deviceId: 'a',
            name: 'Funkgerät A',
            autoReconnect: true,
          ),
          const SavedRadio(
            slotIndex: 1,
            protocol: MeshProtocol.meshcore,
            deviceId: 'b',
            name: 'Funkgerät B',
            autoReconnect: true,
          ),
        ]),
        bridgePreferences: MemoryBridgePreferences(
          const SavedBridge(
            deviceA: 'a',
            protocolA: MeshProtocol.meshtastic,
            channelA: 0,
            deviceB: 'b',
            protocolB: MeshProtocol.meshcore,
            channelB: 0,
          ),
        ),
      );
      addTearDown(controller.dispose);
      await controller.initialize();
      await tester.pumpWidget(
        MeshEverApp(controller: controller, locale: const Locale('de')),
      );
      await tester.tap(find.text('Bridge'));
      await tester.pumpAndSettle();
      final toggle = find.byKey(const ValueKey('bridge-enabled'));
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      expect(find.text('Bridge wird wiederhergestellt'), findsOneWidget);
      expect(tester.widget<Switch>(toggle).value, isTrue);
      expect(tester.widget<Switch>(toggle).onChanged, isNotNull);
      for (final dropdown in tester.widgetList<DropdownButtonFormField<int>>(
        find.byType(DropdownButtonFormField<int>),
      )) {
        expect(dropdown.onChanged, isNull);
      }
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(controller.restoringBridge, isFalse);
      expect(find.text('Bridge ausgeschaltet'), findsOneWidget);
      connectionGate.complete();
      await tester.pumpAndSettle();
      expect(controller.bridge.enabled, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('target chat shows bridge sender and changing handoff status', (
    tester,
  ) async {
    final radios = <_FakeRadio>[];
    final controller = AppController(
      createRadio: (protocol) {
        final radio = _FakeRadio(protocol);
        radios.add(radio);
        return radio;
      },
      scanner: _FakeScanner(),
    );
    addTearDown(controller.dispose);
    await controller.connectDevice(
      0,
      const DiscoveredRadio(id: 'a', name: 'A', rssi: -40),
    );
    await controller.connectDevice(
      1,
      const DiscoveredRadio(id: 'b', name: 'B', rssi: -40),
    );
    controller.bridge.configure(channelA: 0, channelB: 0);
    controller.bridge.setEnabled(true);
    final handoff = Completer<SendReceipt>();
    radios[1].sendGate = handoff;
    await tester.pumpWidget(
      MeshEverApp(controller: controller, locale: const Locale('de')),
    );
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('select-slot-1')));
    await tester.pumpAndSettle();
    radios[0].receive(
      RadioMessage(
        id: 'bridge-chat',
        sender: 'Anna',
        senderId: 'peer-a',
        channel: 0,
        text: 'Weitergeleiteter Text',
        receivedAt: DateTime(2026, 9, 24, 12),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('[MT:Anna] Weitergeleiteter Text'),
      findsOneWidget,
    );
    expect(find.text('Bridge'), findsNWidgets(2));
    expect(find.text('Du'), findsNothing);
    expect(
      find.textContaining(
        tester.element(find.byType(Scaffold)).l10n.chatSending,
      ),
      findsOneWidget,
    );
    handoff.complete(const SendReceipt('An Funkgerät übergeben'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Wird weitergeleitet'), findsNothing);
    expect(
      find.textContaining(
        tester.element(find.byType(Scaffold)).l10n.chatChannelSent,
      ),
      findsOneWidget,
    );

    final failed = Completer<SendReceipt>();
    radios[0].sendGate = failed;
    await tester.tap(find.byKey(const ValueKey('select-slot-0')));
    await tester.pumpAndSettle();
    radios[1].receive(
      RadioMessage(
        id: 'bridge-chat-fail',
        sender: 'Anna',
        senderId: 'peer-b',
        channel: 0,
        text: 'Unbestätigter Text',
        receivedAt: DateTime(2026, 9, 24, 12, 1),
      ),
    );
    await tester.pumpAndSettle();
    failed.completeError(StateError('Funkgerät nicht erreichbar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Unbestätigter Text'), findsOneWidget);
    expect(
      find.textContaining(
        localizeRuntimeError(
          controller.slots[0].history
              .singleWhere((entry) => entry.failed)
              .status,
          tester.element(find.byType(Scaffold)).l10n,
        ),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('map details route equal node IDs through their source radio', (
    tester,
  ) async {
    final controller = AppController(
      createRadio: _FakeRadio.new,
      scanner: _FakeScanner(),
    );
    addTearDown(controller.dispose);
    for (var index = 0; index < 2; index++) {
      await controller.connectDevice(
        index,
        DiscoveredRadio(id: 'radio-$index', name: 'Radio $index', rssi: -40),
      );
      (controller.slots[index].endpoint as _FakeRadio).nodes = [
        RadioNode(
          id: 'same-node-id',
          name: 'Knoten $index',
          latitude: 52 + index.toDouble(),
          longitude: 13,
        ),
      ];
    }
    await tester.pumpWidget(
      MeshEverApp(controller: controller, locale: const Locale('de')),
    );
    await tester.tap(find.text('Karte'));
    await tester.pumpAndSettle();
    final map = tester.widget<NodeMap>(find.byType(NodeMap));
    expect(map.nodes, hasLength(2));
    expect(map.nodes[0].id, isNot(map.nodes[1].id));
    map.onNodeSelected!(map.nodes[1]);
    await tester.pumpAndSettle();
    expect(find.text('Knoten 1'), findsOneWidget);
    await tester.tap(find.text('Nachricht'));
    await tester.pumpAndSettle();
    expect(controller.activeSlotIndex, 1);
    expect(controller.active.selectedPeer?.id, 'same-node-id');
    await tester.enterText(
      find.byKey(const ValueKey('message-input')),
      'Über B',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('send-message')));
    await tester.pumpAndSettle();
    expect((controller.slots[0].endpoint as _FakeRadio).sentText, isNull);
    expect((controller.slots[1].endpoint as _FakeRadio).sentText, 'Über B');
    expect(tester.takeException(), isNull);
  });

  testWidgets('outgoing bubble changes only after its matching receipt', (
    tester,
  ) async {
    final controller = AppController(
      createRadio: _FakeRadio.new,
      scanner: _FakeScanner(),
    );
    addTearDown(controller.dispose);
    await controller.connectDevice(
      0,
      const DiscoveredRadio(id: 'a', name: 'A', rssi: -40),
    );
    final radio = controller.active.endpoint as _FakeRadio;
    radio.receiptMessageId = 'wire-1';
    await tester.pumpWidget(
      MeshEverApp(controller: controller, locale: const Locale('de')),
    );
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('message-input')),
      'Bestätige mich',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('send-message')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Nicht bestätigt'), findsOneWidget);
    expect(find.textContaining('An Funkgerät übergeben'), findsNothing);
    radio.delivery.add(const RadioDeliveryAck(messageId: 'unrelated'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Nicht bestätigt'), findsOneWidget);
    radio.delivery.add(const RadioDeliveryAck(messageId: 'wire-1'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Nicht bestätigt'), findsNothing);
    expect(find.textContaining(' · Bestätigt'), findsOneWidget);
  });

  testWidgets('visible language selection persists and replaces license menu', (
    tester,
  ) async {
    final controller = AppController(
      createRadio: _FakeRadio.new,
      scanner: _FakeScanner(),
    );
    final preferences = MemoryLanguagePreferences();
    final language = AppLanguage(preferences: preferences);
    addTearDown(controller.dispose);
    addTearDown(language.dispose);
    await language.select('de');
    await tester.pumpWidget(
      MeshEverApp(controller: controller, language: language),
    );
    await tester.tap(find.byTooltip('Einstellungen'));
    await tester.pumpAndSettle();
    expect(find.text('Sprache'), findsOneWidget);
    expect(find.textContaining('GPS & Position'), findsNothing);
    expect(find.byType(AboutDialog), findsNothing);
    expect(find.text('Lizenzen ansehen'), findsNothing);
    await tester.tap(find.text('Deutsch'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Français').last);
    await tester.pumpAndSettle();
    expect(find.text('Langue'), findsOneWidget);
    expect(find.text('Réglages'), findsOneWidget);
    expect(preferences.value, 'fr');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'chat conversations show counts, saved DMs and search without node navigation',
    (tester) async {
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = AppController(
        createRadio: _FakeRadio.new,
        scanner: _FakeScanner(),
      );
      addTearDown(controller.dispose);
      await controller.connectDevice(
        0,
        const DiscoveredRadio(id: 'a', name: 'A', rssi: -40),
      );
      final radio = controller.active.endpoint as _FakeRadio;
      radio.nodes = [];
      for (final (id, sender, direct, text) in [
        ('1', 'Anna', false, 'Kanalnachricht'),
        ('2', 'Ben', false, 'Zweite Nachricht'),
        ('3', 'Clara', true, 'Privat gespeichert'),
      ]) {
        radio.receive(
          RadioMessage(
            id: id,
            sender: sender,
            senderId: 'peer-c',
            channel: 0,
            text: text,
            isDirect: direct,
            receivedAt: DateTime.now(),
          ),
        );
      }
      await tester.pumpWidget(
        MeshEverApp(controller: controller, locale: const Locale('de')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chat').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('2 Nachrichten'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('chat-search-toggle')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('chat-search')), 'Ben');
      await tester.pumpAndSettle();
      expect(find.text('Zweite Nachricht'), findsOneWidget);
      expect(find.text('Kanalnachricht'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('chat-conversations')));
      await tester.pumpAndSettle();
      expect(find.text('Anna: 1 · Ben: 1'), findsOneWidget);
      expect(find.text('Clara'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('conversation-search')),
        'Privat gespeichert',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('conversation-channel-0')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('conversation-peer-c')));
      await tester.pumpAndSettle();
      expect(controller.active.selectedPeer?.id, 'peer-c');
      expect(find.text('Privat gespeichert'), findsOneWidget);
      expect(find.textContaining('1 Nachricht'), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(find.byKey(const ValueKey('send-message')))
            .onPressed,
        isNull,
      );
      expect(tester.takeException(), isNull);
    },
  );
}

class _FakeChatNotifications extends ChatNotifications {
  final _opened = StreamController<NotificationChatTarget>.broadcast(
    sync: true,
  );
  final List<bool> requests = [];
  bool allowPermission = false;
  Completer<void>? permissionGate;

  @override
  bool enabled = false;
  @override
  bool permissionDenied = false;
  @override
  Stream<NotificationChatTarget> get opened => _opened.stream;
  @override
  Future<void> initialize() async {}
  @override
  Future<void> refreshPermission() async {}
  @override
  Future<void> show(ChatNotification notification) async {}

  @override
  Future<void> setEnabled(bool value) async {
    requests.add(value);
    await permissionGate?.future;
    permissionDenied = value && !allowPermission;
    enabled = value && allowPermission;
    notifyListeners();
  }

  void open(NotificationChatTarget target) => _opened.add(target);

  @override
  void dispose() {
    unawaited(_opened.close());
    super.dispose();
  }
}

class _DelayedChatPreferences implements ChatPreferences {
  _DelayedChatPreferences(this.delegate);

  final ChatPreferences delegate;
  final loaded = Completer<void>();

  @override
  Future<List<ChatEntry>> load(MeshProtocol protocol, String deviceId) async {
    await loaded.future;
    return delegate.load(protocol, deviceId);
  }

  @override
  Future<void> save(
    MeshProtocol protocol,
    String deviceId,
    List<ChatEntry> entries,
  ) => delegate.save(protocol, deviceId, entries);
}

class _FakeRadio extends RadioEndpoint {
  _FakeRadio(this.protocol);
  final _messages = StreamController<RadioMessage>.broadcast();
  final delivery = StreamController<RadioDeliveryAck>.broadcast();
  String? receiptMessageId;
  @override
  Stream<RadioDeliveryAck> get deliveryAcks => delivery.stream;

  @override
  final MeshProtocol protocol;
  @override
  RadioStatus status = RadioStatus.disconnected;
  @override
  String? deviceId;
  @override
  String displayName = '';
  @override
  String? radioSummary;
  @override
  String? get lastError => null;
  @override
  List<RadioChannel> channels = [];
  @override
  List<RadioNode> nodes = [];
  @override
  Stream<RadioMessage> get messages => _messages.stream;
  @override
  int get maxTextBytes => 200;

  String? sentDestination;
  String? sentText;
  int connectCount = 0;
  Completer<void>? connectionGate;
  Completer<SendReceipt>? sendGate;

  void receive(RadioMessage message) => _messages.add(message);

  void updateChannels(List<RadioChannel> value) {
    channels = value;
    notifyListeners();
  }

  @override
  Future<void> connect(String deviceId, {required String name}) async {
    connectCount++;
    this.deviceId = deviceId;
    displayName = name;
    status = RadioStatus.connecting;
    await connectionGate?.future;
    status = RadioStatus.ready;
    channels = const [
      RadioChannel(
        privacy: RadioChannelPrivacy.private,
        index: 0,
        name: 'Allgemein',
      ),
    ];
    nodes = [RadioNode(id: 'peer-$deviceId', name: 'Knoten $deviceId')];
    notifyListeners();
  }

  @override
  Future<void> disconnect() async {
    status = RadioStatus.disconnected;
    deviceId = null;
    displayName = '';
    notifyListeners();
  }

  @override
  Future<SendReceipt> sendText({
    required int channel,
    required String text,
    String? destination,
  }) async {
    sentDestination = destination;
    sentText = text;
    return sendGate?.future ??
        SendReceipt('An Funkgerät übergeben', messageId: receiptMessageId);
  }

  @override
  void dispose() {
    unawaited(_messages.close());
    unawaited(delivery.close());
    super.dispose();
  }
}

class _FakeScanner extends RadioScanner {
  int startCount = 0;
  bool empty = false;
  String? failure;
  @override
  bool get isScanning => false;
  @override
  String? get error => failure;
  @override
  List<DiscoveredRadio> get results => empty
      ? const []
      : const [
          DiscoveredRadio(
            id: 'radio-a',
            name: 'Meshtastic Testfunkgerät',
            rssi: -47,
            protocolHint: MeshProtocol.meshtastic,
          ),
        ];

  @override
  Future<void> start() async {
    startCount++;
    notifyListeners();
  }

  @override
  Future<void> stop() async {}
}

class _MixedScanner extends _FakeScanner {
  @override
  List<DiscoveredRadio> get results => const [
    DiscoveredRadio(
      id: 'mt',
      name: 'MT radio',
      rssi: -30,
      protocolHint: MeshProtocol.meshtastic,
    ),
    DiscoveredRadio(
      id: 'mc',
      name: 'MC radio',
      rssi: -40,
      protocolHint: MeshProtocol.meshcore,
    ),
    DiscoveredRadio(id: 'other', name: 'Headphones', rssi: -10),
  ];
}
