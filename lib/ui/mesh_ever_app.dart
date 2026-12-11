import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/l10n.dart';
import '../l10n/runtime_text.dart';

import '../app_controller.dart';
import '../services/app_language.dart';
import 'chat_conversations_sheet.dart';
import '../bridge/message_bridge.dart' show BridgeEventStatus;
import '../radio/radio_endpoint.dart';
import 'app_theme.dart';
import 'ble_diagnostics_sheet.dart';
import 'node_map.dart';
import 'node_details.dart';
import 'radio_identity.dart';
import 'read_aware_message_list.dart';
import 'unread_badge.dart';
import 'radio_settings_page.dart';

const _sourceCodeUrl = 'https://github.com/DasAuryn/MeshEver';

class MeshEverApp extends StatefulWidget {
  const MeshEverApp({
    super.key,
    required this.controller,
    this.locale,
    this.language,
  });
  final AppController controller;
  final Locale? locale;
  final AppLanguage? language;

  @override
  State<MeshEverApp> createState() => _MeshEverAppState();
}

class _MeshEverAppState extends State<MeshEverApp> {
  late final AppLanguage _fallbackLanguage = AppLanguage();
  final _routes = RouteObserver<ModalRoute<dynamic>>();
  AppLanguage get language => widget.language ?? _fallbackLanguage;

  @override
  void dispose() {
    _fallbackLanguage.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: language,
    builder: (context, _) => MaterialApp(
      title: 'MeshEver',
      navigatorObservers: [_routes],
      debugShowCheckedModeBanner: false,
      theme: meshTheme(),
      locale: widget.locale ?? language.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: _MeshHome(
        controller: widget.controller,
        language: language,
        routes: _routes,
      ),
    ),
  );
}

class _MeshHome extends StatefulWidget {
  const _MeshHome({
    required this.controller,
    required this.language,
    required this.routes,
  });
  final AppController controller;
  final AppLanguage language;
  final RouteObserver<ModalRoute<dynamic>> routes;

  @override
  State<_MeshHome> createState() => _MeshHomeState();
}

class _MeshHomeState extends State<_MeshHome> {
  final _draft = TextEditingController();
  final _draftFocus = FocusNode();
  final _nodeSearch = TextEditingController();
  final _chatSearch = TextEditingController();
  bool _searchChat = false;
  int _page = 0;
  int _lastNotificationOpenSequence = 0;

  AppController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _lastNotificationOpenSequence = controller.notificationOpenSequence;
    if (_lastNotificationOpenSequence > 0) _page = 2;
    controller.addListener(_onNotificationNavigation);
  }

  @override
  void didUpdateWidget(covariant _MeshHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != controller) {
      oldWidget.controller.removeListener(_onNotificationNavigation);
      _lastNotificationOpenSequence = 0;
      controller.addListener(_onNotificationNavigation);
      _onNotificationNavigation();
    }
  }

  void _onNotificationNavigation() {
    final sequence = controller.notificationOpenSequence;
    if (sequence == _lastNotificationOpenSequence) return;
    _lastNotificationOpenSequence = sequence;
    if (!mounted) return;
    _chatSearch.clear();
    setState(() {
      _page = 2;
      _searchChat = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    });
  }

  @override
  void dispose() {
    controller.removeListener(_onNotificationNavigation);
    _draft.dispose();
    _draftFocus.dispose();
    _nodeSearch.dispose();
    _chatSearch.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (context, _) {
      final chatKeyboard =
          _page == 2 && MediaQuery.viewInsetsOf(context).bottom > 0;
      if (_draft.text != controller.active.draft) {
        _draft.value = TextEditingValue(
          text: controller.active.draft,
          selection: TextSelection.collapsed(
            offset: controller.active.draft.length,
          ),
        );
      }
      return Scaffold(
        appBar: AppBar(
          toolbarHeight: chatKeyboard ? 56 : 80,
          titleSpacing: 24,
          title: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: Image.asset(
                  'assets/brand/meshever-mark-192.png',
                  width: 40,
                  height: 40,
                  excludeFromSemantics: true,
                ),
              ),
              const SizedBox(width: 12),
              const Flexible(
                child: Text(
                  'MeshEver',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 23, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          actions: [
            Tooltip(
              message: context.l10n.homeConnectedRadios,
              child: _StatusPill(
                label:
                    '${controller.slots.where((s) => s.endpoint.isReady).length}/${controller.slots.length}',
                active: controller.slots.any((s) => s.endpoint.isReady),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 4, right: 12),
              child: IconButton(
                tooltip: context.l10n.appSettings,
                icon: const Icon(Icons.settings_outlined, size: 21),
                onPressed: _openAppSettings,
              ),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: Column(
                children: [
                  if (controller.errorMessage case final String error)
                    _ErrorNotice(
                      message: localizeRuntimeError(error, context.l10n),
                      onDismiss: controller.clearError,
                    ),
                  if (_page == 1 || (_page == 2 && !chatKeyboard))
                    _slotSelector(),
                  Expanded(
                    child: switch (_page) {
                      0 => _connections(),
                      1 => _nodes(),
                      2 => _chat(),
                      3 => _bridge(),
                      _ => _map(),
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: chatKeyboard
            ? null
            : NavigationBar(
                selectedIndex: _page,
                onDestinationSelected: (value) => setState(() => _page = value),
                destinations: [
                  NavigationDestination(
                    icon: Icon(Icons.bluetooth_rounded),
                    selectedIcon: Icon(Icons.bluetooth_connected_rounded),
                    label: context.l10n.homeDevices,
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.hub_outlined),
                    selectedIcon: Icon(Icons.hub_rounded),
                    label: context.l10n.homeNodes,
                  ),
                  NavigationDestination(
                    icon: UnreadBadge(
                      count: controller.unreadCount,
                      badgeKey: const ValueKey('chat-unread-badge'),
                      child: Icon(
                        _page == 2
                            ? Icons.chat_bubble_rounded
                            : Icons.chat_bubble_outline_rounded,
                      ),
                    ),
                    label: context.l10n.homeChat,
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.swap_horiz_rounded),
                    selectedIcon: Icon(Icons.swap_horizontal_circle_rounded),
                    label: context.l10n.homeBridge,
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.map_outlined),
                    selectedIcon: Icon(Icons.map_rounded),
                    label: context.l10n.homeMap,
                  ),
                ],
              ),
      );
    },
  );

  Widget _connections() => ListView(
    key: const PageStorageKey('connections-page'),
    padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
    children: [
      _Eyebrow(context.l10n.homeConnectionsEyebrow),
      const SizedBox(height: 10),
      Text(
        context.l10n.homeConnectionsTitle,
        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.8,
          height: 1.15,
        ),
      ),
      const SizedBox(height: 14),
      Text(
        context.l10n.homeConnectionsIntro,
        style: TextStyle(color: MeshColors.muted, height: 1.5),
      ),
      const SizedBox(height: 28),
      Column(
        children: [
          for (var index = 0; index < controller.slots.length; index++) ...[
            _deviceCard(index),
            const SizedBox(height: 16),
          ],
        ],
      ),
      const SizedBox(height: 24),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.bluetooth_searching_rounded,
            color: MeshColors.muted,
            size: 19,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              context.l10n.homeBluetoothHint,
              style: TextStyle(
                color: MeshColors.muted,
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    ],
  );

  Widget _deviceCard(int index) {
    final slot = controller.slots[index];
    final radio = slot.endpoint;
    final savedRadio = slot.savedRadio;
    final connected = radio.isReady;
    final inProgress =
        slot.busy ||
        slot.settingsBusy ||
        radio.status == RadioStatus.connecting ||
        radio.status == RadioStatus.configuring;
    final canChange =
        !inProgress &&
        (radio.status == RadioStatus.disconnected ||
            radio.status == RadioStatus.error);
    final accent = MeshColors.forSlot(index);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _SlotBadge(index: index, size: 42, label: radioInitials(slot)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        radioName(slot),
                        key: ValueKey('radio-name-$index'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _slotStatusLabel(context, slot),
                        key: ValueKey('connection-status-$index'),
                        style: TextStyle(
                          color: connected ? accent : MeshColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  connected
                      ? Icons.bluetooth_connected_rounded
                      : Icons.bluetooth_rounded,
                  color: connected ? accent : MeshColors.muted,
                ),
              ],
            ),
            const SizedBox(height: 23),
            SegmentedButton<MeshProtocol>(
              segments: MeshProtocol.values
                  .map(
                    (protocol) => ButtonSegment(
                      value: protocol,
                      label: Text(protocol.label),
                    ),
                  )
                  .toList(),
              selected: {radio.protocol},
              showSelectedIcon: false,
              onSelectionChanged: canChange
                  ? (selection) =>
                        controller.setProtocol(index, selection.first)
                  : null,
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: accent.withValues(alpha: 0.14),
                selectedForegroundColor: accent,
                side: const BorderSide(color: MeshColors.line),
                visualDensity: VisualDensity.compact,
              ),
            ),
            const SizedBox(height: 22),
            if (radio.deviceId == null && savedRadio == null) ...[
              Text(
                context.l10n.homeReadyToConnect,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 7),
            ],
            Text(
              _connectionSummary(context, slot),
              style: const TextStyle(
                color: MeshColors.muted,
                fontSize: 13,
                height: 1.5,
              ),
            ),
            if (slot.connectionError ?? radio.lastError
                case final String error) ...[
              const SizedBox(height: 12),
              Text(
                localizeRuntimeError(error, context.l10n),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            if (radio.connectionDiagnostics case final diagnostics?) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                key: ValueKey('ble-diagnostics-$index'),
                onPressed: () =>
                    showBleDiagnostics(context, diagnostics: diagnostics),
                icon: const Icon(Icons.bug_report_outlined, size: 18),
                label: Text(context.l10n.bleDiagnosticsTitle),
              ),
            ],
            const SizedBox(height: 20),
            if (connected) ...[
              Row(
                children: [
                  _Stat(
                    value: '${radio.nodes.length}',
                    label: context.l10n.homeNodes,
                  ),
                  const SizedBox(width: 30),
                  _Stat(
                    value: '${radio.channels.length}',
                    label: context.l10n.homeChannels,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    controller.selectSlot(index);
                    _chatSearch.clear();
                    setState(() {
                      _page = 2;
                      _searchChat = false;
                    });
                  },
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                  label: Text(context.l10n.homeOpenChat),
                ),
              ),
              if (radio.supportsSettings) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    key: ValueKey('settings-$index'),
                    onPressed: inProgress || slot.isSending
                        ? null
                        : () => Navigator.of(context).push<void>(
                            MaterialPageRoute(
                              builder: (_) => RadioSettingsPage(
                                controller: controller,
                                slotIndex: index,
                              ),
                            ),
                          ),
                    icon: const Icon(Icons.settings_outlined, size: 18),
                    label: Text(context.l10n.homeDeviceSettings),
                  ),
                ),
              ],
              Center(
                child: TextButton(
                  key: ValueKey('disconnect-$index'),
                  onPressed: inProgress
                      ? null
                      : () => controller.disconnectSlot(index),
                  child: Text(context.l10n.homeDisconnect),
                ),
              ),
            ] else ...[
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: ValueKey(
                    savedRadio == null ? 'connect-$index' : 'reconnect-$index',
                  ),
                  onPressed: inProgress
                      ? null
                      : savedRadio == null
                      ? () => _openScanner(index)
                      : () => controller.reconnectSlot(index),
                  icon: inProgress
                      ? const SizedBox.square(
                          dimension: 17,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          savedRadio == null
                              ? Icons.add_rounded
                              : Icons.refresh_rounded,
                          size: 20,
                        ),
                  label: Text(
                    inProgress
                        ? context.l10n.homeConnectingButton
                        : savedRadio == null
                        ? context.l10n.homeConnectDevice
                        : context.l10n.homeReconnect,
                  ),
                ),
              ),
              if (slot.reconnectEnabled)
                Center(
                  child: TextButton(
                    key: ValueKey('stop-reconnect-$index'),
                    onPressed: () => controller.disconnectSlot(index),
                    child: Text(context.l10n.homeStopReconnect),
                  ),
                ),
              if (!slot.reconnectEnabled && slot.canCancelConnection)
                Center(
                  child: TextButton(
                    key: ValueKey('cancel-connect-$index'),
                    onPressed: () => controller.disconnectSlot(index),
                    child: Text(context.l10n.homeCancelConnection),
                  ),
                ),
              if (savedRadio != null)
                Center(
                  child: TextButton(
                    key: ValueKey('choose-device-$index'),
                    onPressed: inProgress
                        ? null
                        : () async {
                            await controller.disconnectSlot(index);
                            if (mounted) await _openScanner(index);
                          },
                    child: Text(context.l10n.homeChooseOtherDevice),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _slotSelector() => Padding(
    padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: List.generate(controller.slots.length, (index) {
          final slot = controller.slots[index];
          final radio = slot.endpoint;
          final selected = controller.activeSlotIndex == index;
          return SizedBox(
            width: (MediaQuery.sizeOf(context).width - 48) / 2,
            child: Padding(
              padding: EdgeInsets.only(left: index > 0 ? 10 : 0),
              child: Material(
                color: selected ? MeshColors.raised : MeshColors.panel,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: selected ? MeshColors.accent : MeshColors.line,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: ValueKey('select-slot-$index'),
                  onTap: () {
                    _nodeSearch.clear();
                    controller.selectSlot(index);
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        UnreadBadge(
                          count: slot.unreadCount,
                          badgeKey: ValueKey('slot-unread-badge-$index'),
                          child: _SlotBadge(
                            index: index,
                            size: 30,
                            label: radioInitials(slot),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                radioName(slot),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                radio.isReady
                                    ? radio.protocol.label
                                    : _slotStatusLabel(context, slot),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: MeshColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    ),
  );

  int? _bridgeChannelIndex(BridgeLink link, int index) {
    final bridge = link.bridge;
    final selected = index == link.first ? bridge.channelA : bridge.channelB;
    final channels = _privateBridgeChannels(index);
    if (channels.any((channel) => channel.index == selected)) return selected;
    return bridge.enabled || link.restoring
        ? null
        : channels.firstOrNull?.index;
  }

  List<RadioChannel> _privateBridgeChannels(int index) => controller
      .slots[index]
      .endpoint
      .channels
      .where((channel) => channel.privacy == RadioChannelPrivacy.private)
      .toList();

  void _configureBridge(BridgeLink link, {int? channelA, int? channelB}) {
    final selectedA = channelA ?? _bridgeChannelIndex(link, link.first);
    final selectedB = channelB ?? _bridgeChannelIndex(link, link.second);
    if (selectedA == null || selectedB == null) return;
    link.bridge.configure(channelA: selectedA, channelB: selectedB);
  }

  Widget _bridge() => ListView(
    key: const PageStorageKey('bridge-page'),
    padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
    children: [
      Text(
        context.l10n.homeBridgeTitle,
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 12),
      Text(context.l10n.bridgeRoutesIntro),
      const SizedBox(height: 24),
      for (final link in controller.bridges) ...[
        _bridgeLink(link),
        const SizedBox(height: 28),
      ],
      Text(
        context.l10n.homeBridgeBackgroundHint,
        style: const TextStyle(color: MeshColors.muted),
      ),
    ],
  );

  Widget _bridgeLink(BridgeLink link) {
    final bridge = link.bridge;
    final restoring = link.restoring;
    final pair = [controller.slots[link.first], controller.slots[link.second]];
    final routeName = '${radioName(pair.first)} ↔ ${radioName(pair.last)}';
    final enabled = bridge.enabled || restoring;
    final radiosReady = pair.every((slot) => slot.endpoint.isReady);
    final canStart = pair.every(
      (slot) =>
          slot.endpoint.isReady &&
          !slot.settingsBusy &&
          slot.endpoint.channels.any(
            (channel) => channel.privacy == RadioChannelPrivacy.private,
          ),
    );
    final status = restoring
        ? context.l10n.homeBridgeRestoring
        : !bridge.enabled
        ? context.l10n.homeBridgeOff
        : bridge.ready
        ? context.l10n.homeBridgeActive
        : context.l10n.homeBridgeWaiting;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          routeName,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        status,
                        key: ValueKey(
                          link.first == 0 && link.second == 1
                              ? 'bridge-status'
                              : 'bridge-status-${link.first}-${link.second}',
                        ),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Switch(
                      key: ValueKey(
                        link.first == 0 && link.second == 1
                            ? 'bridge-enabled'
                            : 'bridge-enabled-${link.first}-${link.second}',
                      ),
                      value: enabled,
                      onChanged: enabled || canStart
                          ? (enabled) {
                              try {
                                if (enabled) {
                                  _configureBridge(link);
                                  bridge.setEnabled(true);
                                } else {
                                  controller.stopBridge(link: link);
                                }
                              } catch (error) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      localizeRuntimeError(error, context.l10n),
                                    ),
                                  ),
                                );
                              }
                            }
                          : null,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  context.l10n.bridgePrivateChannelsHint,
                  style: const TextStyle(color: MeshColors.muted, height: 1.5),
                ),
                if (bridge.blockedReason case final reason?) ...[
                  const SizedBox(height: 12),
                  Text(
                    localizeRuntimeText(reason, context.l10n),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                _bridgeChannel(link, link.first),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: Icon(
                      Icons.swap_vert_rounded,
                      color: MeshColors.accent,
                    ),
                  ),
                ),
                _bridgeChannel(link, link.second),
                if (!canStart && !enabled) ...[
                  const SizedBox(height: 12),
                  Text(
                    radiosReady
                        ? context.l10n.bridgePrivateChannelsRequired
                        : context.l10n.homeBridgeConnectHint,
                    style: TextStyle(color: MeshColors.muted, height: 1.5),
                  ),
                  TextButton.icon(
                    onPressed: () => setState(() => _page = 0),
                    icon: const Icon(Icons.bluetooth_rounded),
                    label: Text(context.l10n.homeGoToDevices),
                  ),
                ],
                if (enabled) ...[
                  const SizedBox(height: 16),
                  Text(
                    context.l10n.homeBridgeEditHint,
                    style: TextStyle(color: MeshColors.muted, fontSize: 13),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 28,
          runSpacing: 16,
          children: [
            _Stat(
              value: '${bridge.forwardedAtoB}',
              label: _bridgeDirection(link, 'A → B'),
            ),
            _Stat(
              value: '${bridge.forwardedBtoA}',
              label: _bridgeDirection(link, 'B → A'),
            ),
            _Stat(value: '${bridge.dropped}', label: context.l10n.homeDropped),
          ],
        ),
        const SizedBox(height: 28),
        _Eyebrow(context.l10n.homeBridgeHistoryEyebrow),
        const SizedBox(height: 12),
        if (bridge.events.isEmpty)
          Text(
            context.l10n.homeBridgeHistoryEmpty,
            style: TextStyle(color: MeshColors.muted, height: 1.5),
          ),
        ...bridge.events.take(30).map((event) {
          final statusLabel = switch (event.status) {
            BridgeEventStatus.forwarded => context.l10n.homeHandoffComplete,
            BridgeEventStatus.dropped => context.l10n.homeDropped,
            BridgeEventStatus.failed => context.l10n.homeHandoffFailed,
          };
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_bridgeDirection(link, event.direction)} · ${_messageTime(context, event.at)}',
                      style: const TextStyle(
                        color: MeshColors.accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      event.message,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      event.detail == null
                          ? statusLabel
                          : '$statusLabel · ${localizeRuntimeError(event.detail!, context.l10n)}',
                      style: const TextStyle(
                        color: MeshColors.muted,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  String _bridgeDirection(
    BridgeLink link,
    String direction,
  ) => switch (direction) {
    'A → B' =>
      '${radioName(controller.slots[link.first])} → ${radioName(controller.slots[link.second])}',
    'B → A' =>
      '${radioName(controller.slots[link.second])} → ${radioName(controller.slots[link.first])}',
    _ => direction,
  };

  Widget _bridgeChannel(BridgeLink link, int index) {
    final pair = [controller.slots[link.first], controller.slots[link.second]];
    final slot = controller.slots[index];
    final radio = slot.endpoint;
    final summary = radio.radioSummary?.trim();
    final selected = _bridgeChannelIndex(link, index);
    final channels = _privateBridgeChannels(index);
    final canConfigure =
        !link.bridge.enabled &&
        !link.restoring &&
        pair.every(
          (slot) =>
              slot.endpoint.isReady &&
              !slot.settingsBusy &&
              slot.endpoint.channels.any(
                (channel) => channel.privacy == RadioChannelPrivacy.private,
              ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.l10n.homeDeviceProtocol(
            radioName(controller.slots[index]),
            radio.protocol.label,
          ),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(
          radio.isReady
              ? radio.displayName
              : slot.savedRadio?.name ?? context.l10n.homeNotConnected,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: MeshColors.muted, fontSize: 13),
        ),
        if (radio.isReady && summary != null && summary.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            localizeRuntimeText(summary, context.l10n),
            style: const TextStyle(
              color: MeshColors.muted,
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ],
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          key: ValueKey(
            link.first == 0 && link.second == 1
                ? 'bridge-channel-$index-$selected'
                : 'bridge-channel-${link.first}-${link.second}-$index-$selected',
          ),
          initialValue: selected,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: context.l10n.homeChannel,
            isDense: true,
          ),
          hint: Text(context.l10n.bridgeNoPrivateChannel),
          items: channels
              .map(
                (channel) => DropdownMenuItem(
                  value: channel.index,
                  child: Text(
                    localizedChannelLabel(channel, context.l10n),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
              .toList(),
          onChanged: canConfigure
              ? (value) {
                  if (value == null) return;
                  if (index == link.first) {
                    _configureBridge(link, channelA: value);
                  } else {
                    _configureBridge(link, channelB: value);
                  }
                }
              : null,
        ),
      ],
    );
  }

  Widget _map() => NodeMap(
    active: _page == 4,
    deviceNames: {
      for (final (index, slot) in controller.slots.indexed)
        index: radioName(slot),
    },
    nodes: [
      for (final (index, slot) in controller.slots.indexed)
        if (slot.endpoint.deviceId case final deviceId?)
          for (final node in slot.endpoint.nodes)
            if (node.latitude != null && node.longitude != null)
              MapNode(
                deviceId: deviceId,
                nodeId: node.id,
                name: node.name,
                shortName: node.shortName,
                slotIndex: index,
                latitude: node.latitude!,
                longitude: node.longitude!,
                lastSeen: node.lastSeen,
                isSelf: node.isSelf,
              ),
    ],
    onNodeSelected: (selected) {
      final radio = controller.slots[selected.slotIndex].endpoint;
      if (radio.deviceId?.trim().toLowerCase() !=
          selected.deviceId.trim().toLowerCase()) {
        return;
      }
      final node = radio.nodes
          .where((node) => node.id == selected.nodeId)
          .firstOrNull;
      if (node == null) return;
      controller.selectSlot(selected.slotIndex);
      _showNode(node);
    },
  );

  Widget _nodes() {
    final radio = controller.active.endpoint;
    final query = _nodeSearch.text.toLowerCase();
    final nodes = radio.nodes
        .where(
          (node) =>
              node.name.toLowerCase().contains(query) ||
              node.id.toLowerCase().contains(query) ||
              (node.shortName?.toLowerCase().contains(query) ?? false),
        )
        .toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 6, 24, 20),
          child: Column(
            children: [
              Row(
                children: [
                  Text(
                    context.l10n.homeNodes,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 10),
                  _CountBadge(radio.nodes.length),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _nodeSearch,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: context.l10n.homeSearchNodes,
                  prefixIcon: Icon(Icons.search_rounded),
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: nodes.isEmpty
              ? _EmptyState(
                  icon: Icons.hub_outlined,
                  title: query.isNotEmpty
                      ? context.l10n.homeNoMatch
                      : context.l10n.homeNoNodes,
                  text: query.isNotEmpty
                      ? context.l10n.homeNodeSearchHint
                      : radio.isReady
                      ? context.l10n.homeKnownNodesHint
                      : context.l10n.homeConnectForNodes(
                          radioName(controller.active),
                        ),
                  action: radio.isReady || query.isNotEmpty
                      ? null
                      : TextButton.icon(
                          onPressed: () => setState(() => _page = 0),
                          icon: const Icon(Icons.bluetooth_rounded),
                          label: Text(context.l10n.homeGoToDevices),
                        ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                  itemCount: nodes.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final node = nodes[index];
                    return Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: const BorderSide(color: MeshColors.line),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        leading: _NodeAvatar(node: node),
                        title: Text(
                          node.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            node.isSelf
                                ? context.l10n.homeYourRadioId(node.id)
                                : '${node.id}\n${_lastSeen(context, node.lastSeen)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: MeshColors.muted,
                              height: 1.5,
                            ),
                          ),
                        ),
                        onTap: () => _showNode(node),
                        trailing: node.isSelf
                            ? const Icon(
                                Icons.sensors_rounded,
                                color: MeshColors.accent,
                                size: 20,
                              )
                            : IconButton(
                                tooltip: context.l10n.homeMessageTo(node.name),
                                onPressed: radio.isReady
                                    ? () => _openDirectChat(node)
                                    : null,
                                icon: const Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  size: 21,
                                ),
                              ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _chat() {
    final slot = controller.active;
    final historyDeviceId = slot.historyDeviceId;
    final radio = slot.endpoint;
    final allMessages = controller.visibleMessages;
    final query = _searchChat ? _chatSearch.text.trim().toLowerCase() : '';
    final messages = query.isEmpty
        ? allMessages
        : allMessages
              .where(
                (entry) =>
                    entry.text.toLowerCase().contains(query) ||
                    (entry.outgoing ? context.l10n.homeYou : entry.sender)
                        .toLowerCase()
                        .contains(query),
              )
              .toList();
    final channels = controller.availableChatChannels;
    final peers = _directChatPeers();
    final peer = slot.selectedPeer;
    final compactTarget =
        MediaQuery.sizeOf(context).height < 700 &&
        MediaQuery.viewInsetsOf(context).bottom > 0;
    final selectedChannel = channels
        .where((channel) => channel.index == slot.selectedChannel)
        .firstOrNull;
    final onlyDirectHistory =
        peer == null &&
        channels.isEmpty &&
        slot.history.any((entry) => entry.isDirect && entry.peerId != null);
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(24, 0, 24, compactTarget ? 8 : 16),
          child: compactTarget
              ? InkWell(
                  key: const ValueKey('chat-compact-target'),
                  onTap: () {
                    _draftFocus.unfocus();
                    unawaited(_pickConversation());
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            peer?.name ??
                                (selectedChannel == null
                                    ? context.l10n.homeNoChannelYet
                                    : localizedChannelName(
                                        selectedChannel,
                                        context.l10n,
                                      )),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                        const Icon(Icons.expand_more_rounded, size: 20),
                      ],
                    ),
                  ),
                )
              : peer == null
              ? Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        key: ValueKey(
                          'channel-${controller.activeSlotIndex}-${slot.selectedChannel}-${channels.length}',
                        ),
                        initialValue:
                            channels.any(
                              (channel) =>
                                  channel.index == slot.selectedChannel,
                            )
                            ? slot.selectedChannel
                            : null,
                        isExpanded: true,
                        decoration: InputDecoration(
                          prefixIcon: MediaQuery.sizeOf(context).width >= 380
                              ? const Icon(Icons.tag_rounded)
                              : null,
                          labelText:
                              '${context.l10n.homeChannel} · ${context.l10n.chatMessagesCount(allMessages.length)}',
                          isDense: true,
                        ),
                        hint: Text(
                          context.l10n.homeNoChannelYet,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        items: channels
                            .map(
                              (channel) => DropdownMenuItem(
                                value: channel.index,
                                child: Text(
                                  localizedChannelName(channel, context.l10n),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null) controller.selectChannel(value);
                        },
                      ),
                    ),
                    const SizedBox(width: 6),
                    _chatConversationsButton(),
                    _chatSearchButton(),
                    IconButton.filledTonal(
                      tooltip: context.l10n.homeDirectMessage,
                      onPressed: peers.isNotEmpty ? _pickPeer : null,
                      icon: const Icon(Icons.edit_square),
                    ),
                  ],
                )
              : Row(
                  children: [
                    IconButton(
                      tooltip: context.l10n.homeBackToChannels,
                      onPressed: controller.showChannels,
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    const SizedBox(width: 4),
                    if (MediaQuery.sizeOf(context).width >= 380) ...[
                      InkWell(
                        onTap: () => _showNode(peer),
                        child: _NodeAvatar(node: peer),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InkWell(
                            key: const ValueKey('chat-peer-details'),
                            onTap: () => _showNode(peer),
                            child: Text(
                              peer.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${context.l10n.homeDirectMessage} · ${context.l10n.chatMessagesCount(allMessages.length)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: MeshColors.muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _chatConversationsButton(),
                    _chatSearchButton(),
                  ],
                ),
        ),
        if (_searchChat)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: TextField(
              key: const ValueKey('chat-search'),
              onTapOutside: (_) =>
                  FocusManager.instance.primaryFocus?.unfocus(),
              controller: _chatSearch,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: context.l10n.chatSearchMessages,
                prefixIcon: const Icon(Icons.search),
                isDense: true,
              ),
            ),
          ),
        const Divider(height: 1),
        if (!radio.isReady && slot.history.isNotEmpty)
          Padding(
            padding: EdgeInsets.fromLTRB(24, 12, 24, 0),
            child: Text(
              context.l10n.homeOfflineHistory,
              style: TextStyle(color: MeshColors.muted, fontSize: 12),
            ),
          ),
        Expanded(
          child: messages.isEmpty && query.isNotEmpty
              ? Center(child: Text(context.l10n.chatNoSearchResults))
              : messages.isEmpty
              ? _EmptyState(
                  icon: Icons.forum_outlined,
                  title: onlyDirectHistory
                      ? context.l10n.homeSavedDirectChats
                      : context.l10n.homeFirstMessageTitle,
                  text: onlyDirectHistory
                      ? context.l10n.homeSelectSavedChatHint
                      : radio.isReady
                      ? peer == null
                            ? context.l10n.homeChannelMessagesHint
                            : context.l10n.homeConversationHint(peer.name)
                      : context.l10n.homeConnectForMessages(
                          radioName(controller.active),
                        ),
                  action: onlyDirectHistory
                      ? TextButton.icon(
                          onPressed: _pickPeer,
                          icon: const Icon(Icons.forum_outlined),
                          label: Text(context.l10n.homeChooseDirectChat),
                        )
                      : null,
                )
              : ReadAwareMessageList(
                  key: ValueKey((
                    slot,
                    slot.historyDeviceId,
                    peer?.id,
                    peer == null ? slot.selectedChannel : null,
                  )),
                  messages: messages,
                  routes: widget.routes,
                  onRead: (ids) {
                    if (historyDeviceId != null) {
                      controller.markMessagesRead(
                        slot: slot,
                        deviceId: historyDeviceId,
                        messageIds: ids,
                      );
                    }
                  },
                  itemBuilder: (context, entry, highlighted) => _MessageBubble(
                    entry: entry,
                    protocol: radio.protocol,
                    highlighted: highlighted,
                    onSenderTap: () => _showNode(_messageNode(entry)),
                    canRetry: controller.canRetryMessage(entry),
                    onAction: (action) {
                      if (!identical(controller.active, slot) ||
                          slot.historyDeviceId != historyDeviceId) {
                        return;
                      }
                      switch (action) {
                        case _MessageAction.reply:
                          controller.selectReply(entry);
                          _draftFocus.requestFocus();
                        case _MessageAction.retry:
                          unawaited(controller.retryMessage(entry));
                      }
                    },
                  ),
                ),
        ),
        if (!_searchChat) _composer(),
      ],
    );
  }

  Widget _chatConversationsButton() => IconButton(
    key: const ValueKey('chat-conversations'),
    tooltip: context.l10n.chatConversations,
    onPressed: () => _pickConversation(),
    icon: const Icon(Icons.forum_outlined),
  );

  Widget _chatSearchButton() => IconButton(
    key: const ValueKey('chat-search-toggle'),
    tooltip: _searchChat
        ? context.l10n.chatClearSearch
        : context.l10n.chatSearch,
    onPressed: () => setState(() {
      _searchChat = !_searchChat;
      if (!_searchChat) _chatSearch.clear();
    }),
    icon: Icon(_searchChat ? Icons.search_off : Icons.search),
  );

  Widget _composer() {
    final slot = controller.active;
    final radio = slot.endpoint;
    final compact =
        MediaQuery.sizeOf(context).height < 700 &&
        MediaQuery.viewInsetsOf(context).bottom > 0;
    final bytes = controller.draftTextBytes;
    final limit = radio.maxTextBytesFor(
      channel: slot.selectedChannel ?? 0,
      destination: slot.selectedPeer?.id,
    );
    final tooLong = bytes > limit;
    return Container(
      padding: EdgeInsets.fromLTRB(20, compact ? 6 : 14, 20, compact ? 6 : 10),
      decoration: const BoxDecoration(
        color: MeshColors.background,
        border: Border(top: BorderSide(color: MeshColors.line)),
      ),
      child: Column(
        children: [
          if (slot.replyTarget case final target?)
            Padding(
              padding: EdgeInsets.only(bottom: compact ? 4 : 8),
              child: Row(
                key: const ValueKey('chat-reply-preview'),
                children: [
                  const Icon(
                    Icons.reply_rounded,
                    size: 18,
                    color: MeshColors.accent,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${context.l10n.chatReplyingTo(target.outgoing && target.sender == 'Du' ? context.l10n.homeYou : target.sender)}: ${target.text}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: MeshColors.muted,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('chat-cancel-reply'),
                    tooltip: context.l10n.chatCancelReply,
                    onPressed: controller.cancelReply,
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('message-input'),
                  controller: _draft,
                  focusNode: _draftFocus,
                  onTapOutside: (_) => _draftFocus.unfocus(),
                  onChanged: controller.setDraft,
                  enabled: radio.isReady && !slot.isSending,
                  minLines: 1,
                  maxLines: MediaQuery.sizeOf(context).height < 700
                      ? (MediaQuery.viewInsetsOf(context).bottom > 0 ? 1 : 2)
                      : 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintMaxLines: 1,
                    hintText: radio.isReady
                        ? context.l10n.homeMessagePlaceholder
                        : context.l10n.homeDeviceNotConnected,
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox.square(
                dimension: 50,
                child: IconButton.filled(
                  key: const ValueKey('send-message'),
                  tooltip: context.l10n.homeSendMessage,
                  onPressed: controller.canSend ? controller.sendMessage : null,
                  icon: slot.isSending
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.arrow_upward_rounded),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  context.l10n.homeViaRadio(
                    radioName(controller.active),
                    radio.protocol.label,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: MeshColors.muted, fontSize: 11),
                ),
              ),
              Text(
                context.l10n.homeByteCount(bytes, limit),
                style: TextStyle(
                  color: tooLong
                      ? Theme.of(context).colorScheme.error
                      : MeshColors.muted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<DiscoveredRadio> _scanResultsFor(MeshProtocol protocol) => controller
      .scanResults
      .where((device) => device.protocolHint == protocol)
      .toList(growable: false);

  Future<void> _openScanner(int index) async {
    final selectedProtocol = controller.slots[index].endpoint.protocol;
    final sheet = showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => FractionallySizedBox(
        heightFactor: 0.78,
        child: AnimatedBuilder(
          animation: controller,
          builder: (context, _) => Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Eyebrow(
                  context.l10n.homeScannerEyebrow(
                    radioName(controller.slots[index]),
                    selectedProtocol.label.toUpperCase(),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  context.l10n.homeChooseRadio,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  context.l10n.homePairingHint,
                  style: TextStyle(color: MeshColors.muted, height: 1.5),
                ),
                if (controller.errorMessage case final String error) ...[
                  const SizedBox(height: 14),
                  Text(
                    localizeRuntimeError(error, context.l10n),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (controller.isScanning) ...[
                      const SizedBox.square(
                        dimension: 15,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: Text(
                        controller.isScanning
                            ? context.l10n.homeScanning
                            : context.l10n.homeNearbyDevices,
                        style: const TextStyle(
                          color: MeshColors.muted,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: controller.isScanning
                        ? null
                        : controller.startScan,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(context.l10n.homeScanAgain),
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: _scanResultsFor(selectedProtocol).isEmpty
                      ? _EmptyState(
                          icon: Icons.bluetooth_searching_rounded,
                          title: context.l10n.homeNoRadioFound,
                          text: context.l10n.homeScanEmptyHint,
                        )
                      : ListView.separated(
                          itemCount: _scanResultsFor(selectedProtocol).length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, deviceIndex) {
                            final device = _scanResultsFor(
                              selectedProtocol,
                            )[deviceIndex];
                            final used = controller.slots.any(
                              (slot) => slot.endpoint.deviceId == device.id,
                            );
                            final mismatch =
                                device.protocolHint != null &&
                                device.protocolHint != selectedProtocol;
                            return Card(
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                enabled: !used && !mismatch,
                                leading: const Icon(
                                  Icons.settings_input_antenna_rounded,
                                ),
                                title: Text(
                                  device.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  used
                                      ? context.l10n.homeAlreadyAssigned
                                      : mismatch
                                      ? context.l10n.homeRadioScanMismatch(
                                          device.protocolHint?.label ??
                                              context.l10n.homeUnknownProtocol,
                                          device.rssi,
                                        )
                                      : context.l10n.homeRadioScanDetails(
                                          device.protocolHint?.label ??
                                              context.l10n.homeUnknownProtocol,
                                          device.rssi,
                                        ),
                                  style: const TextStyle(fontSize: 12),
                                ),
                                trailing: const Icon(
                                  Icons.chevron_right_rounded,
                                ),
                                onTap: used || mismatch
                                    ? null
                                    : () {
                                        Navigator.pop(context);
                                        unawaited(
                                          controller.connectDevice(
                                            index,
                                            device,
                                          ),
                                        );
                                      },
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    unawaited(controller.startScan());
    await sheet;
    await controller.stopScan();
  }

  void _openDirectChat(RadioNode node) {
    controller.selectPeer(node);
    _chatSearch.clear();
    setState(() {
      _page = 2;
      _searchChat = false;
    });
  }

  List<RadioNode> _directChatPeers() {
    final slot = controller.active;
    final names = <String, String>{};
    final savedIds = <String>{};
    // A later outgoing entry must not replace the last received sender name
    // with "Du". Never insert these history-only peers into the live NodeDB.
    for (final entry in slot.history.reversed) {
      final id = entry.peerId;
      if (!entry.isDirect || id == null || id.isEmpty) continue;
      savedIds.add(id);
      if (!entry.outgoing && entry.sender.trim().isNotEmpty) {
        names.putIfAbsent(id, () => entry.sender);
      }
    }
    final selfIds = slot.endpoint.nodes
        .where((node) => node.isSelf)
        .map((node) => node.id)
        .toSet();
    final peers = {
      for (final node in slot.endpoint.nodes.where((node) => !node.isSelf))
        node.id: node,
    };
    for (final id in savedIds.where((id) => !selfIds.contains(id))) {
      peers.putIfAbsent(id, () => RadioNode(id: id, name: names[id] ?? id));
    }
    return peers.values.toList(growable: false);
  }

  Future<void> _pickPeer() => _pickConversation(directOnly: true);

  Future<void> _pickConversation({bool directOnly = false}) async {
    final slot = controller.active;
    final deviceId = slot.endpoint.deviceId ?? slot.savedRadio?.deviceId;
    final selection = await showModalBottomSheet<ChatConversationSelection>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => ChatConversationsSheet(
        controller: controller,
        slot: slot,
        slotLabel: radioName(controller.active),
        directOnly: directOnly,
      ),
    );
    if (!mounted ||
        selection == null ||
        !identical(controller.active, slot) ||
        deviceId != (slot.endpoint.deviceId ?? slot.savedRadio?.deviceId)) {
      return;
    }
    _chatSearch.clear();
    setState(() => _searchChat = false);
    if (selection.peer case final RadioNode peer) {
      _openDirectChat(peer);
    } else if (selection.channel case final int channel) {
      controller.selectChannel(channel);
    }
  }

  Future<void> _openAppSettings() => showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (context) => AnimatedBuilder(
      animation: widget.language,
      builder: (context, _) => Padding(
        key: const ValueKey('app-settings-sheet'),
        padding: EdgeInsets.fromLTRB(
          24,
          12,
          24,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.l10n.appSettings,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 20),
            DropdownButtonFormField<String>(
              key: ValueKey('app-language-${widget.language.code}'),
              initialValue: widget.language.code ?? 'system',
              isExpanded: true,
              decoration: InputDecoration(
                labelText: context.l10n.appLanguage,
                prefixIcon: const Icon(Icons.language),
              ),
              items: [
                DropdownMenuItem(
                  value: 'system',
                  child: Text(context.l10n.appSystemLanguage),
                ),
                const DropdownMenuItem(value: 'de', child: Text('Deutsch')),
                const DropdownMenuItem(value: 'en', child: Text('English')),
                const DropdownMenuItem(value: 'fr', child: Text('Français')),
              ],
              onChanged: (value) async {
                try {
                  await widget.language.select(
                    value == 'system' ? null : value,
                  );
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(context.l10n.appLanguageSaveFailed),
                      ),
                    );
                  }
                }
              },
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                TextButton(
                  onPressed: () => _openSettingsLink(
                    context,
                    'https://www.smart-psa.com/datenschutz.php',
                  ),
                  child: Text(context.l10n.appPrivacyPolicy),
                ),
                TextButton(
                  onPressed: () => _openSettingsLink(
                    context,
                    defaultTargetPlatform == TargetPlatform.android
                        ? 'https://play.google.com/about/play-terms/index.html'
                        : 'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/',
                  ),
                  child: Text(context.l10n.appTerms),
                ),
                TextButton(
                  onPressed: () => _openLicenses(context),
                  child: Text(
                    MaterialLocalizations.of(context).licensesPageTitle,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  Future<void> _openLicenses(BuildContext context) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (context) => Scaffold(
            body: const LicensePage(
              applicationName: 'MeshEver',
              applicationLegalese: '© 2026 Smart PSA GmbH · AGPL-3.0-only',
            ),
            bottomNavigationBar: SafeArea(
              child: TextButton.icon(
                onPressed: () => _openSettingsLink(context, _sourceCodeUrl),
                icon: const Icon(Icons.code),
                label: Text(context.l10n.appSourceCode),
              ),
            ),
          ),
        ),
      );

  Future<void> _openSettingsLink(BuildContext context, String url) async {
    final opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    ).catchError((Object _) => false);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.appLinkFailed)));
    }
  }

  RadioNode _messageNode(ChatEntry entry) {
    final nodes = controller.active.endpoint.nodes;
    if (entry.outgoing) {
      return nodes.where((node) => node.isSelf).firstOrNull ??
          RadioNode(id: '', name: radioName(controller.active), isSelf: true);
    }
    final id = entry.senderId ?? (entry.isDirect ? entry.peerId : null);
    if (id != null) {
      return nodes.where((node) => node.id == id).firstOrNull ??
          RadioNode(id: id, name: entry.sender, lastSeen: entry.at);
    }
    // MeshCore channel frames contain a display name, not a sender identity.
    // Ambiguous names get an information-only fallback with no guessed GPS.
    final matching = nodes
        .where((node) => !node.isSelf && node.name == entry.sender)
        .toList();
    return matching.length == 1
        ? matching.single
        : RadioNode(id: '', name: entry.sender, lastSeen: entry.at);
  }

  Future<void> _showNode(RadioNode node) {
    final slot = controller.active;
    final slotIndex = controller.activeSlotIndex;
    final deviceId = slot.historyDeviceId ?? slot.endpoint.deviceId;
    return showNodeDetails(
      context,
      node: node,
      protocol: slot.endpoint.protocol,
      deviceName: radioName(slot),
      deviceId: deviceId,
      slotIndex: slotIndex,
      onResetPath:
          !node.isSelf &&
              slot.endpoint.isReady &&
              slot.endpoint.supportsContactPathReset &&
              RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(node.id) &&
              slot.endpoint.nodes.any((known) => known.id == node.id)
          ? () async {
              if (!identical(controller.slots[slotIndex], slot) ||
                  deviceId !=
                      (slot.historyDeviceId ?? slot.endpoint.deviceId)) {
                throw StateError('Gerät geändert. Einstellungen erneut laden.');
              }
              await controller.resetPeerPath(slotIndex, node);
            }
          : null,
      onMessage:
          !node.isSelf &&
              slot.endpoint.isReady &&
              slot.endpoint.nodes.any((known) => known.id == node.id)
          ? () {
              if (!identical(controller.active, slot) ||
                  deviceId !=
                      (slot.historyDeviceId ?? slot.endpoint.deviceId)) {
                return;
              }
              _openDirectChat(node);
            }
          : null,
    );
  }
}

enum _MessageAction { reply, retry }

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.entry,
    required this.protocol,
    this.highlighted = false,
    this.onSenderTap,
    this.canRetry = false,
    this.onAction,
  });
  final ChatEntry entry;
  final MeshProtocol protocol;
  final bool highlighted;
  final VoidCallback? onSenderTap;
  final bool canRetry;
  final ValueChanged<_MessageAction>? onAction;

  String _deliveryLabel(BuildContext context) {
    final l10n = context.l10n;
    if (entry.pending) return l10n.chatSending;
    if (entry.failed) {
      return entry.status.isEmpty
          ? l10n.chatSendFailed
          : localizeRuntimeError(entry.status, l10n);
    }
    if (entry.delivery == ChatDelivery.confirmed) return l10n.chatConfirmed;
    if (entry.isDirect && entry.deliveryTimedOut) return l10n.chatAckTimeout;
    if (entry.heardRepeats > 0) {
      return l10n.chatHeardRepeats(entry.heardRepeats);
    }
    if (protocol == MeshProtocol.meshcore && !entry.isDirect) {
      return l10n.chatChannelSent;
    }
    if (protocol == MeshProtocol.meshcore && entry.isDirect) {
      return l10n.chatWaitingAck;
    }
    return l10n.chatUnconfirmed;
  }

  @override
  Widget build(BuildContext context) => Align(
    alignment: entry.outgoing ? Alignment.centerRight : Alignment.centerLeft,
    child: Container(
      key: highlighted ? ValueKey('unread-message-${entry.id}') : null,
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width > 700
            ? 580
            : MediaQuery.sizeOf(context).width * 0.82,
      ),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      decoration: BoxDecoration(
        color: entry.outgoing
            ? const Color(0xFF1C443F)
            : highlighted
            ? const Color(0xFF1B3935)
            : MeshColors.panel,
        border: Border.all(
          color: entry.failed
              ? Theme.of(context).colorScheme.error
              : entry.outgoing
              ? const Color(0xFF2D655A)
              : highlighted
              ? MeshColors.accent
              : MeshColors.line,
          width: highlighted ? 1.5 : 1,
        ),
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(18),
          topRight: const Radius.circular(18),
          bottomLeft: Radius.circular(entry.outgoing ? 18 : 5),
          bottomRight: Radius.circular(entry.outgoing ? 5 : 18),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (highlighted)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                context.l10n.chatNewMessage,
                style: const TextStyle(
                  color: MeshColors.accent,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: InkWell(
                  key: ValueKey('message-sender-${entry.id}'),
                  onTap: onSenderTap,
                  child: Text(
                    entry.outgoing && entry.sender == 'Du'
                        ? context.l10n.homeYou
                        : entry.outgoing &&
                              entry.id.startsWith('bridge:') &&
                              entry.sender == 'Bridge'
                        ? context.l10n.homeBridge
                        : entry.sender,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: MeshColors.accent,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              if (onAction != null)
                PopupMenuButton<_MessageAction>(
                  key: ValueKey('message-actions-${entry.id}'),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 180),
                  onSelected: onAction,
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: _MessageAction.reply,
                      child: Text(context.l10n.chatReplyAction),
                    ),
                    if (canRetry)
                      PopupMenuItem(
                        value: _MessageAction.retry,
                        child: Text(context.l10n.chatRetryAction),
                      ),
                  ],
                  child: const SizedBox.square(
                    dimension: 32,
                    child: Icon(Icons.more_horiz_rounded, size: 20),
                  ),
                ),
            ],
          ),
          if (entry.reply case final reply?)
            Container(
              key: ValueKey('message-quote-${entry.id}'),
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.only(left: 10, top: 3, bottom: 3),
              decoration: const BoxDecoration(
                border: Border(
                  left: BorderSide(color: MeshColors.accent, width: 2),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (reply.sender.isNotEmpty)
                    Text(
                      reply.outgoing && reply.sender == 'Du'
                          ? context.l10n.homeYou
                          : reply.sender,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: MeshColors.accent,
                        fontSize: 11,
                      ),
                    ),
                  Text(
                    reply.text.isEmpty
                        ? context.l10n.chatOriginalUnavailable
                        : reply.text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: MeshColors.muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          SelectableText(
            entry.text,
            style: const TextStyle(fontSize: 15, height: 1.45),
          ),
          const SizedBox(height: 8),
          Text(
            '${_messageTime(context, entry.at)}${entry.outgoing
                ? ' · ${_deliveryLabel(context)}'
                : entry.status.isNotEmpty
                ? ' · ${entry.failed ? localizeRuntimeError(entry.status, context.l10n) : localizeRuntimeText(entry.status, context.l10n)}'
                : ''}',
            style: TextStyle(
              color: entry.failed
                  ? Theme.of(context).colorScheme.error
                  : MeshColors.muted,
              fontSize: 10,
              height: 1.4,
            ),
          ),
        ],
      ),
    ),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.text,
    this.action,
  });
  final IconData icon;
  final String title;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 26),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: const BoxDecoration(
                color: MeshColors.panel,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 32,
                color: MeshColors.accent.withValues(alpha: 0.8),
              ),
            ),
            const SizedBox(height: 22),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
            ),
            const SizedBox(height: 10),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: MeshColors.muted,
                height: 1.6,
                fontSize: 13,
              ),
            ),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    ),
  );
}

class _SlotBadge extends StatelessWidget {
  const _SlotBadge({
    required this.index,
    required this.size,
    required this.label,
  });
  final int index;
  final double size;
  final String label;

  @override
  Widget build(BuildContext context) {
    final color = MeshColors.forSlot(index);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: size * 0.45,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.active});
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: MeshColors.panel,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: MeshColors.line),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: active ? MeshColors.accent : MeshColors.muted,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 7),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: MeshColors.muted),
        ),
      ],
    ),
  );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        value,
        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 2),
      Text(
        label,
        style: const TextStyle(color: MeshColors.muted, fontSize: 12),
      ),
    ],
  );
}

class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      color: MeshColors.muted,
      fontSize: 10,
      fontWeight: FontWeight.w600,
      letterSpacing: 1.8,
    ),
  );
}

class _CountBadge extends StatelessWidget {
  const _CountBadge(this.count);
  final int count;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(
      color: MeshColors.raised,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      '$count',
      style: const TextStyle(color: MeshColors.accent, fontSize: 12),
    ),
  );
}

class _NodeAvatar extends StatelessWidget {
  const _NodeAvatar({required this.node});
  final RadioNode node;

  @override
  Widget build(BuildContext context) {
    final text = node.shortName?.trim().isNotEmpty == true
        ? node.shortName!
        : node.name;
    return CircleAvatar(
      backgroundColor: MeshColors.raised,
      foregroundColor: MeshColors.accent,
      child: Text(
        text.characters.take(3).toString().toUpperCase(),
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _ErrorNotice extends StatelessWidget {
  const _ErrorNotice({required this.message, required this.onDismiss});
  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(24, 0, 24, 14),
    padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.errorContainer,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        Icon(
          Icons.info_outline_rounded,
          color: Theme.of(context).colorScheme.onErrorContainer,
          size: 20,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onErrorContainer,
              fontSize: 13,
            ),
          ),
        ),
        IconButton(
          onPressed: onDismiss,
          tooltip: context.l10n.homeDismissNotice,
          icon: Icon(
            Icons.close_rounded,
            size: 18,
            color: Theme.of(context).colorScheme.onErrorContainer,
          ),
        ),
      ],
    ),
  );
}

String _slotStatusLabel(BuildContext context, RadioSlot slot) {
  if (slot.reconnecting) return context.l10n.homeRestoringConnection;
  if (!slot.endpoint.isReady && slot.reconnectEnabled) {
    return context.l10n.homeWaitingRadio;
  }
  return _statusLabel(context, slot.endpoint.status);
}

String _connectionSummary(BuildContext context, RadioSlot slot) {
  if (slot.endpoint.isReady) {
    return slot.endpoint.radioSummary == null
        ? context.l10n.homeConnectedBluetooth
        : localizeRuntimeText(slot.endpoint.radioSummary!, context.l10n);
  }
  if (slot.savedRadio == null) return context.l10n.homeChooseNearbyRadio;
  if (slot.reconnecting) {
    return context.l10n.homeSavedRadioConnecting;
  }
  if (slot.reconnectEnabled) {
    return context.l10n.homeAutoReconnectHint;
  }
  return context.l10n.homeSavedRadioHint;
}

String _statusLabel(BuildContext context, RadioStatus status) =>
    switch (status) {
      RadioStatus.disconnected => context.l10n.homeNotConnected,
      RadioStatus.connecting => context.l10n.homeConnectionStarting,
      RadioStatus.configuring => context.l10n.homeDeviceSyncing,
      RadioStatus.ready => context.l10n.homeConnected,
      RadioStatus.error => context.l10n.homeConnectionError,
    };

String _lastSeen(BuildContext context, DateTime? time) {
  if (time == null) return context.l10n.homeLastSeenUnknown;
  final difference = DateTime.now().difference(time);
  if (difference.inMinutes < 1) return context.l10n.homeLastSeenNow;
  if (difference.inHours < 1) {
    return context.l10n.homeLastSeenMinutes(difference.inMinutes);
  }
  if (difference.inDays < 1) {
    return context.l10n.homeLastSeenHours(difference.inHours);
  }
  return context.l10n.homeLastSeenDays(difference.inDays);
}

String _messageTime(BuildContext context, DateTime time) {
  final local = time.toLocal();
  final now = DateTime.now();
  final locale = context.l10n.localeName;
  final sameDay =
      local.year == now.year &&
      local.month == now.month &&
      local.day == now.day;
  return sameDay
      ? DateFormat.jm(locale).format(local)
      : DateFormat.yMMMd(locale).add_jm().format(local);
}
