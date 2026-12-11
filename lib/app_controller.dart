import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'bridge/message_bridge.dart';
import 'bridge/bridge_network_guard.dart';
import 'bridge/bridge_preferences.dart';
import 'platform/background_execution.dart';
import 'chat/chat_entry.dart';
import 'chat/chat_preferences.dart';
import 'chat/incoming_bridge_deduplicator.dart';
import 'radio/meshcore_radio.dart';
import 'radio/meshtastic_radio.dart';
import 'radio/radio_endpoint.dart';
import 'radio/radio_preferences.dart';
import 'radio/radio_scanner.dart';
import 'radio/radio_settings.dart';
import 'services/chat_notifications.dart';

export 'radio/radio_scanner.dart' show DiscoveredRadio;
export 'chat/chat_entry.dart';

typedef _DraftConversation = ({String deviceId, String? peerId, int? channel});

class RadioSlot {
  RadioSlot(this.endpoint);

  final RadioEndpoint endpoint;
  bool busy = false;
  bool isSending = false;
  bool settingsBusy = false;
  bool _settingsWriting = false;
  int? selectedChannel;
  RadioNode? selectedPeer;
  String draft = '';
  final Map<_DraftConversation, String> _drafts = {};
  _DraftConversation? _draftConversation;
  ChatEntry? replyTarget;
  final List<ChatEntry> _history = [];
  final LinkedHashSet<String> _seen = LinkedHashSet();
  final Set<String> _persistedMessageIds = {};
  final Set<String> _readWhileLoading = {};
  String? _historyDevice;
  bool _historyLoaded = false;
  Future<void>? _historyLoad;
  String? _reservedDevice;
  SavedRadio? savedRadio;
  bool reconnectEnabled = false;
  bool reconnecting = false;
  int reconnectAttempt = 0;
  int _backoffStep = 0;
  DateTime? nextReconnectAt;
  String? connectionError;
  Timer? _reconnectTimer;
  Future<void>? _connectionJob;
  Future<void>? _disconnectJob;
  int _intent = 0;
  bool _backgroundAttempted = false;
  bool _reconnectQueued = false;
  Object _deliverySession = Object();
  String? _deliveryDevice;
  bool _deliveryReady = false;
  final Map<String, String> _deliveryEntries = {};
  final Map<String, DateTime> _earlyDeliveryAcks = {};
  final Map<String, DateTime> _earlyDeliveryTimeouts = {};
  final Map<String, ({DateTime at, int repeatCount})> _earlyReceptionEvidence =
      {};
  List<ChatEntry> get history => List.unmodifiable(_history);
  String? get historyDeviceId => _historyDevice;
  bool get canCancelConnection =>
      _connectionJob != null && _disconnectJob == null;
  int get unreadCount =>
      _history.where((entry) => !entry.outgoing && entry.unread).length;
}

/// One independently selectable, bidirectional connection between two radios.
class BridgeLink {
  BridgeLink(this.first, this.second, this.bridge, this.preferences);
  final int first;
  final int second;
  final MessageBridge bridge;
  final BridgePreferences preferences;
  SavedBridge? pendingRestore;
  bool preferencesLoaded = false;
  bool loadFailed = false;
  String? lastSnapshot;
  bool get restoring => pendingRestore != null;
  bool includes(int slot) => first == slot || second == slot;
}

class AppController extends ChangeNotifier {
  AppController({
    RadioEndpoint Function(MeshProtocol)? createRadio,
    RadioScanner? scanner,
    RadioPreferences? preferences,
    BridgePreferences? bridgePreferences,
    List<BridgePreferences>? additionalBridgePreferences,
    ChatPreferences? chatPreferences,
    BackgroundExecution? backgroundExecution,
    ChatNotifications? notifications,
    IncomingBridgeDeduplicator? bridgeChatDeduplicator,
    Duration Function()? bridgeContentionDelay,
    DateTime Function()? bridgeClock,
    List<Duration> reconnectDelays = const [
      Duration(seconds: 2),
      Duration(seconds: 5),
      Duration(seconds: 10),
      Duration(seconds: 20),
      Duration(seconds: 30),
    ],
  }) : _createRadio = createRadio ?? _defaultRadio,
       _scanner = scanner ?? BleRadioScanner(),
       _preferences = preferences ?? MemoryRadioPreferences(),
       _chatPreferences = chatPreferences ?? MemoryChatPreferences(),
       _notifications = notifications ?? NoopChatNotifications(),
       _bridgeChatDeduplicator =
           bridgeChatDeduplicator ?? IncomingBridgeDeduplicator(),
       _reconnectDelays = List.unmodifiable(reconnectDelays) {
    if (_reconnectDelays.isEmpty ||
        _reconnectDelays.any((delay) => delay <= Duration.zero)) {
      throw ArgumentError('Wiederverbindungsabstände müssen positiv sein.');
    }
    _slots.addAll([
      RadioSlot(_createRadio(MeshProtocol.meshtastic)),
      RadioSlot(_createRadio(MeshProtocol.meshcore)),
      RadioSlot(_createRadio(MeshProtocol.meshtastic)),
    ]);
    for (var i = 0; i < _slots.length; i++) {
      _attach(i);
    }
    final guard = _networkGuard = BridgeNetworkGuard(clock: bridgeClock);
    final execution = backgroundExecution ?? const NoopBackgroundExecution();
    final preferences = [
      bridgePreferences ?? MemoryBridgePreferences(),
      ...?additionalBridgePreferences,
    ];
    for (final (i, pair) in const [(0, 1), (0, 2), (1, 2)].indexed) {
      final engine = MessageBridge(
        first: _slots[pair.$1].endpoint,
        second: _slots[pair.$2].endpoint,
        backgroundExecution: execution,
        contentionDelay: bridgeContentionDelay,
        clock: bridgeClock,
        networkGuard: guard,
      );
      _bridges.add(
        BridgeLink(
          pair.$1,
          pair.$2,
          engine,
          i < preferences.length ? preferences[i] : MemoryBridgePreferences(),
        ),
      );
      engine.addListener(_bridgeChanged);
      _bridgeTransmissions.add(
        engine.transmissions.listen(_onBridgeTransmission),
      );
    }
    _scanner.addListener(_scanChanged);
    _notifications.addListener(_notify);
    _notificationOpens = _notifications.opened.listen((target) {
      if (!_initialized) {
        _pendingNotificationOpen = target;
      } else {
        unawaited(_openNotification(target));
      }
    });
  }

  static RadioEndpoint _defaultRadio(MeshProtocol protocol) =>
      switch (protocol) {
        MeshProtocol.meshtastic => MeshtasticRadio(),
        MeshProtocol.meshcore => MeshCoreRadio(),
      };

  final RadioEndpoint Function(MeshProtocol) _createRadio;
  final RadioScanner _scanner;
  final RadioPreferences _preferences;
  final ChatPreferences _chatPreferences;
  final ChatNotifications _notifications;
  final IncomingBridgeDeduplicator _bridgeChatDeduplicator;
  late final StreamSubscription<NotificationChatTarget> _notificationOpens;
  NotificationChatTarget? _pendingNotificationOpen;
  bool _initialized = false;
  bool _notificationsBusy = false;
  int _notificationOpenSequence = 0;
  final Map<String, Future<void>> _chatWrites = {};
  late final BridgeNetworkGuard _networkGuard;
  final List<BridgeLink> _bridges = [];
  List<BridgeLink> get bridges => List.unmodifiable(_bridges);
  MessageBridge get bridge => _bridges.first.bridge;
  final List<StreamSubscription<BridgeTransmission>> _bridgeTransmissions = [];

  final List<Duration> _reconnectDelays;
  final List<RadioSlot> _slots = [];
  final Map<int, StreamSubscription<RadioMessage>> _messageSubscriptions = {};
  final Map<int, StreamSubscription<RadioDeliveryAck>> _deliverySubscriptions =
      {};
  final Map<int, StreamSubscription<RadioReceptionEvidence>>
  _receptionSubscriptions = {};
  final Map<int, StreamSubscription<RadioDeliveryTimeout>>
  _timeoutSubscriptions = {};
  final Map<int, VoidCallback> _radioListeners = {};
  int _activeSlotIndex = 0;
  int _localSequence = 0;
  bool _disposed = false;
  bool _background = false;
  final List<({int slot, String deviceId, RadioMessage message})>
  _restoreMessages = [];
  final String _sessionId = DateTime.now().microsecondsSinceEpoch.toString();
  bool _wasScanning = false;
  Future<void>? _initializationJob;
  Future<void> _saveTail = Future.value();
  String? _errorMessage;

  List<RadioSlot> get slots => List.unmodifiable(_slots);
  int get activeSlotIndex => _activeSlotIndex;
  RadioSlot get active => _slots[_activeSlotIndex];
  int get unreadCount =>
      _slots.fold(0, (count, slot) => count + slot.unreadCount);
  bool get isScanning => _scanner.isScanning;
  List<DiscoveredRadio> get scanResults => _scanner.results;
  String? get errorMessage => _errorMessage;
  bool get restoringBridge => _bridges.any((link) => link.restoring);
  bool get notificationsEnabled => _notifications.enabled;
  bool get notificationPermissionDenied => _notifications.permissionDenied;
  bool get notificationsBusy => _notificationsBusy;
  int get notificationOpenSequence => _notificationOpenSequence;
  List<RadioChannel> get availableChatChannels => _chatChannels(active);

  List<RadioChannel> _chatChannels(RadioSlot slot) {
    final channels = {
      for (final channel in slot.endpoint.channels) channel.index: channel,
    };
    for (final entry in slot._history.where((entry) => !entry.isDirect)) {
      channels.putIfAbsent(
        entry.channel,
        () => RadioChannel(
          index: entry.channel,
          name: 'Gespeicherter Kanal ${entry.channel}',
          nameKind: RadioChannelNameKind.saved,
        ),
      );
    }
    return channels.values.toList()..sort((a, b) => a.index.compareTo(b.index));
  }

  bool get canSend =>
      active.endpoint.isReady &&
      !active.busy &&
      !active.settingsBusy &&
      !active.isSending &&
      (active.replyTarget == null ||
          _inConversation(active, active.replyTarget!)) &&
      active.draft.trim().isNotEmpty &&
      draftTextBytes <=
          active.endpoint.maxTextBytesFor(
            channel: active.selectedChannel ?? 0,
            destination: active.selectedPeer?.id,
          ) &&
      (active.selectedPeer != null
          ? active.endpoint.nodes.any(
              (node) => node.id == active.selectedPeer!.id && !node.isSelf,
            )
          : active.endpoint.channels.any(
              (channel) => channel.index == active.selectedChannel,
            ));

  int get draftTextBytes => _messageBytes(
    active,
    active.draft.trim(),
    active.replyTarget == null ? null : ChatReply.to(active.replyTarget!),
  );

  String _quotedSender(RadioSlot slot, ChatReply reply) => reply.outgoing
      ? slot.endpoint.nodes.where((node) => node.isSelf).firstOrNull?.name ??
            slot.endpoint.displayName
      : reply.sender;

  int _messageBytes(RadioSlot slot, String text, ChatReply? reply) =>
      reply == null
      ? utf8.encode(text).length
      : slot.endpoint.replyTextBytes(
          text: text,
          quotedSender: _quotedSender(slot, reply),
          quotedText: reply.text,
          replyId: reply.radioMessageId,
        );

  List<ChatEntry> get visibleMessages => active.history
      .where((entry) {
        final peer = active.selectedPeer;
        return peer != null
            ? entry.isDirect && entry.peerId == peer.id
            : !entry.isDirect && entry.channel == active.selectedChannel;
      })
      .toList(growable: false);

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _scanChanged() {
    if (_scanner.error != null) _errorMessage = _scanner.error;
    final ended = _wasScanning && !_scanner.isScanning;
    _wasScanning = _scanner.isScanning;
    if (ended) {
      for (final entry in _slots.indexed) {
        _scheduleReconnect(entry.$1, entry.$2, delay: Duration.zero);
      }
    }
    _notify();
  }

  void _attach(int index) {
    final slot = _slots[index];
    slot.endpoint.setAppBackground(_background);
    void listener() {
      if (_disposed || !identical(_slots[index], slot)) return;
      _refreshDeliverySession(slot);
      // Do not discard the selected channel while the handshake clears/reloads
      // the device configuration after a transient disconnection.
      if (slot.endpoint.isReady &&
          !slot.endpoint.channels.any((c) => c.index == slot.selectedChannel)) {
        slot.selectedChannel = slot.endpoint.channels.firstOrNull?.index;
        slot.replyTarget = null;
      }
      _syncConversationDraft(slot);
      final peer = slot.selectedPeer;
      if (peer != null) {
        slot.selectedPeer =
            slot.endpoint.nodes
                .where((node) => node.id == peer.id)
                .firstOrNull ??
            peer;
      }
      if (slot.endpoint.isReady) {
        _cancelReconnect(slot);
        slot.reconnectAttempt = 0;
        slot._backoffStep = 0;
        slot.connectionError = null;
        slot._backgroundAttempted = false;
      } else if (!slot.busy) {
        slot.connectionError = slot.endpoint.lastError;
        _scheduleReconnect(index, slot);
      }
      _tryRestoreBridge();
      _notify();
    }

    _radioListeners[index] = listener;
    slot.endpoint.addListener(listener);
    _refreshDeliverySession(slot);
    _deliverySubscriptions[index] = slot.endpoint.deliveryAcks.listen(
      (ack) {
        if (_disposed ||
            !identical(_slots[index], slot) ||
            !slot.endpoint.isReady) {
          return;
        }
        _refreshDeliverySession(slot);
        final entryId = slot._deliveryEntries[ack.messageId];
        if (entryId != null) {
          _confirmDelivery(slot, entryId);
        } else {
          final now = DateTime.now();
          slot._earlyDeliveryAcks.removeWhere(
            (_, time) => now.difference(time) > const Duration(minutes: 2),
          );
          slot._earlyDeliveryAcks[ack.messageId] = now;
          while (slot._earlyDeliveryAcks.length > 128) {
            slot._earlyDeliveryAcks.remove(slot._earlyDeliveryAcks.keys.first);
          }
        }
      },
      onError: (Object _) {
        // A missing delivery event must never upgrade a local handoff to success.
      },
    );
    _receptionSubscriptions[index] = slot.endpoint.receptionEvidence.listen((
      evidence,
    ) {
      if (_disposed ||
          !identical(_slots[index], slot) ||
          !slot.endpoint.isReady ||
          slot.endpoint.protocol != MeshProtocol.meshcore ||
          evidence.repeatCount <= 0) {
        return;
      }
      _refreshDeliverySession(slot);
      final entryId = slot._deliveryEntries[evidence.messageId];
      if (entryId != null) {
        _recordReceptionEvidence(slot, entryId, evidence.repeatCount);
      } else {
        final now = DateTime.now();
        slot._earlyReceptionEvidence.removeWhere(
          (_, event) => now.difference(event.at) > const Duration(minutes: 2),
        );
        slot._earlyReceptionEvidence[evidence.messageId] = (
          at: now,
          repeatCount: evidence.repeatCount,
        );
        while (slot._earlyReceptionEvidence.length > 128) {
          slot._earlyReceptionEvidence.remove(
            slot._earlyReceptionEvidence.keys.first,
          );
        }
      }
    }, onError: (Object _) {});
    _timeoutSubscriptions[index] = slot.endpoint.deliveryTimeouts.listen((
      timeout,
    ) {
      if (_disposed ||
          !identical(_slots[index], slot) ||
          !slot.endpoint.isReady) {
        return;
      }
      _refreshDeliverySession(slot);
      final entryId = slot._deliveryEntries[timeout.messageId];
      if (entryId != null) {
        _recordDeliveryTimeout(slot, entryId);
      } else {
        final now = DateTime.now();
        slot._earlyDeliveryTimeouts.removeWhere(
          (_, at) => now.difference(at) > const Duration(minutes: 2),
        );
        slot._earlyDeliveryTimeouts[timeout.messageId] = now;
        while (slot._earlyDeliveryTimeouts.length > 128) {
          slot._earlyDeliveryTimeouts.remove(
            slot._earlyDeliveryTimeouts.keys.first,
          );
        }
      }
    }, onError: (Object _) {});
    slot.selectedChannel = slot.endpoint.channels.firstOrNull?.index;
    _messageSubscriptions[index] = slot.endpoint.messages.listen(
      (message) {
        if (_disposed || !identical(_slots[index], slot)) {
          return;
        }
        if (message.isSelf) {
          if (message.isDeviceOriginated) {
            _bufferRestoredMessage(index, slot, message);
          }
          return;
        }
        final key = jsonEncode([
          message.id,
          message.senderId ?? message.sender,
          message.channel,
          message.isDirect,
          message.recipientId,
        ]);
        if (!slot._seen.add(key)) return;
        if (slot._seen.length > 2000) slot._seen.remove(slot._seen.first);
        final sourceId = slot.endpoint.deviceId;
        final entry = ChatEntry(
          id: key,
          sender: message.sender,
          senderId: message.senderId,
          text: message.text,
          at: message.receivedAt,
          seenAt: _bridgeChatDeduplicator.now,
          outgoing: false,
          unread: true,
          isDirect: message.isDirect,
          channel: message.channel,
          peerId: message.isDirect ? message.senderId : null,
          status: message.viaMqtt ? 'Empfangen via MQTT' : 'Empfangen',
          radioMessageId: message.radioMessageId,
          reply: _incomingReply(slot, message),
        );
        if (sourceId != null &&
            !_bridgeChatDeduplicator.accept(
              slot.endpoint.protocol,
              sourceId,
              entry,
            )) {
          return;
        }
        _append(slot, entry);
        if (sourceId != null) {
          unawaited(_notifyIncoming(slot, sourceId, key, message));
        }
        _bufferRestoredMessage(index, slot, message);
        _notify();
      },
      onError: (Object error) {
        if (_disposed || !identical(_slots[index], slot)) return;
        _errorMessage = 'Nachrichtenempfang fehlgeschlagen: $error';
        _notify();
      },
    );
  }

  void _bufferRestoredMessage(int index, RadioSlot slot, RadioMessage message) {
    final sourceId = slot.endpoint.deviceId;
    if (restoringBridge && sourceId != null && _restoreMessages.length < 40) {
      _restoreMessages.add((slot: index, deviceId: sourceId, message: message));
    }
  }

  ChatReply? _incomingReply(RadioSlot slot, RadioMessage message) {
    final replyId = message.replyId;
    if (replyId == null) return null;
    final matches = slot._history
        .where(
          (entry) =>
              entry.referencesRadioMessage(replyId) &&
              entry.isDirect == message.isDirect &&
              (message.isDirect
                  ? entry.peerId == message.senderId
                  : entry.channel == message.channel),
        )
        .toList();
    if (matches.length == 1) {
      return ChatReply.to(matches.single, radioMessageId: replyId);
    }
    // Missing or ambiguous IDs must never expose an unrelated conversation.
    return ChatReply(
      entryId: 'radio:$replyId',
      sender: '',
      text: '',
      radioMessageId: replyId,
    );
  }

  void _resolveReplies(RadioSlot slot, {int? radioMessageId}) {
    for (var index = 0; index < slot._history.length; index++) {
      final entry = slot._history[index];
      final reply = entry.reply;
      if (reply == null ||
          reply.radioMessageId == null ||
          reply.text.isNotEmpty ||
          (radioMessageId != null && reply.radioMessageId != radioMessageId)) {
        continue;
      }
      final originals = slot._history
          .where(
            (original) =>
                original.id != entry.id &&
                original.referencesRadioMessage(reply.radioMessageId!) &&
                original.isDirect == entry.isDirect &&
                (entry.isDirect
                    ? original.peerId == entry.peerId
                    : original.channel == entry.channel),
          )
          .toList();
      if (originals.length != 1) continue;
      slot._history[index] = entry.withStatus(
        entry.status,
        failed: entry.failed,
        pending: entry.pending,
        reply: ChatReply.to(
          originals.single,
          radioMessageId: reply.radioMessageId,
        ),
      );
    }
  }

  void _refreshDeliverySession(RadioSlot slot) {
    final device = slot.endpoint.deviceId == null
        ? null
        : _canonical(slot.endpoint.deviceId!);
    final ready = slot.endpoint.isReady;
    if (device != slot._deliveryDevice || (!ready && slot._deliveryReady)) {
      slot._deliverySession = Object();
      slot._deliveryEntries.clear();
      slot._earlyDeliveryAcks.clear();
      slot._earlyDeliveryTimeouts.clear();
      slot._earlyReceptionEvidence.clear();
    }
    slot._deliveryDevice = device;
    slot._deliveryReady = ready;
  }

  void _registerDelivery(
    RadioSlot slot,
    String entryId,
    String? messageId,
    DateTime startedAt,
  ) {
    if (messageId == null || messageId.isEmpty || !slot.endpoint.isReady) {
      return;
    }
    slot._deliveryEntries[messageId] = entryId;
    while (slot._deliveryEntries.length > 1000) {
      slot._deliveryEntries.remove(slot._deliveryEntries.keys.first);
    }
    final early = slot._earlyDeliveryAcks.remove(messageId);
    if (early != null && !early.isBefore(startedAt)) {
      _confirmDelivery(slot, entryId);
    }
    final evidence = slot._earlyReceptionEvidence.remove(messageId);
    if (evidence != null && !evidence.at.isBefore(startedAt)) {
      _recordReceptionEvidence(slot, entryId, evidence.repeatCount);
    }
    final timeout = slot._earlyDeliveryTimeouts.remove(messageId);
    if (timeout != null && !timeout.isBefore(startedAt)) {
      _recordDeliveryTimeout(slot, entryId);
    }
  }

  void _recordDeliveryTimeout(RadioSlot slot, String entryId) {
    final index = slot._history.indexWhere(
      (entry) => entry.id == entryId && entry.outgoing && entry.isDirect,
    );
    if (index < 0 ||
        slot._history[index].deliveryTimedOut ||
        slot._history[index].delivery == ChatDelivery.confirmed) {
      return;
    }
    final entry = slot._history[index];
    slot._history[index] = entry.withStatus(
      entry.status,
      failed: entry.failed,
      pending: entry.pending,
      deliveryTimedOut: true,
    );
    _saveChat(slot);
    _notify();
  }

  void _recordReceptionEvidence(
    RadioSlot slot,
    String entryId,
    int repeatCount,
  ) {
    final index = slot._history.indexWhere(
      (entry) => entry.id == entryId && entry.outgoing && !entry.isDirect,
    );
    if (index < 0 || slot._history[index].heardRepeats >= repeatCount) return;
    final entry = slot._history[index];
    slot._history[index] = entry.withStatus(
      entry.status,
      failed: entry.failed,
      pending: entry.pending,
      heardRepeats: repeatCount.clamp(0, 1000),
    );
    _saveChat(slot);
    _notify();
  }

  void _confirmDelivery(RadioSlot slot, String entryId) {
    final index = slot._history.indexWhere(
      (entry) => entry.id == entryId && entry.outgoing,
    );
    if (index < 0 || slot._history[index].delivery == ChatDelivery.confirmed) {
      return;
    }
    final entry = slot._history[index];
    slot._history[index] = entry.withStatus(
      entry.status,
      failed: entry.failed,
      pending: entry.pending,
      delivery: ChatDelivery.confirmed,
      deliveryTimedOut: false,
    );
    _saveChat(slot);
    _notify();
  }

  Future<void> _notifyIncoming(
    RadioSlot slot,
    String deviceId,
    String key,
    RadioMessage message,
  ) async {
    // Only new stream events reach this method. Device clocks are not used as
    // arrival clocks: unread radio queues and skewed sender clocks are valid.
    if (!_notifications.enabled || !slot.endpoint.isReady) {
      return;
    }
    try {
      await slot._historyLoad;
      if (_disposed ||
          !_slots.contains(slot) ||
          slot._persistedMessageIds.contains(key) ||
          !slot._history.any((entry) => entry.id == key) ||
          _canonical(slot.endpoint.deviceId ?? '') != _canonical(deviceId)) {
        return;
      }
      await _notifications.show(
        ChatNotification(
          id: jsonEncode([
            slot.endpoint.protocol.name,
            _canonical(deviceId),
            key,
          ]),
          target: NotificationChatTarget(
            protocol: slot.endpoint.protocol,
            deviceId: deviceId,
            channel: message.channel,
            peerId: message.isDirect ? message.senderId : null,
            peerName: message.isDirect ? message.sender : null,
          ),
          sender: message.sender,
          radioName: slot.endpoint.displayName,
          text: message.text,
        ),
      );
    } catch (error) {
      _errorMessage = 'Benachrichtigung konnte nicht angezeigt werden: $error';
      _notify();
    }
  }

  Future<void> setNotificationsEnabled(bool enabled) async {
    if (_disposed || _notificationsBusy) return;
    _notificationsBusy = true;
    _notify();
    try {
      await _notifications.setEnabled(enabled);
    } catch (error) {
      _errorMessage =
          'Benachrichtigungen konnten nicht aktualisiert werden: $error';
    } finally {
      _notificationsBusy = false;
      _notify();
    }
  }

  Future<void> _refreshNotifications() async {
    try {
      await _notifications.refreshPermission();
    } catch (error) {
      _errorMessage =
          'Benachrichtigungen konnten nicht aktualisiert werden: $error';
      _notify();
    }
  }

  Future<void> _openNotification(NotificationChatTarget target) async {
    bool matches(RadioSlot slot) =>
        slot.endpoint.protocol == target.protocol &&
        _canonical(slot.endpoint.deviceId ?? slot.savedRadio?.deviceId ?? '') ==
            _canonical(target.deviceId);
    final slot = _slots.where(matches).firstOrNull;
    if (_disposed || slot == null) return;
    await _loadChat(slot, target.deviceId);
    if (_disposed || !_slots.contains(slot) || !matches(slot)) return;
    if (target.peerId == null &&
        !_chatChannels(
          slot,
        ).any((channel) => channel.index == target.channel)) {
      return;
    }
    _activeSlotIndex = _slots.indexOf(slot);
    _saveConversationDraft(slot);
    slot.replyTarget = null;
    slot.selectedChannel = target.channel;
    slot.selectedPeer = target.peerId == null
        ? null
        : slot.endpoint.nodes
                  .where((node) => node.id == target.peerId)
                  .firstOrNull ??
              RadioNode(
                id: target.peerId!,
                name: target.peerName ?? target.peerId!,
              );
    _syncConversationDraft(slot);
    _notificationOpenSequence++;
    _notify();
  }

  void _append(RadioSlot slot, ChatEntry entry) {
    slot._history.add(entry);
    if (slot._history.length > 1000) slot._history.removeAt(0);
    if (entry.radioMessageId != null) {
      _resolveReplies(slot, radioMessageId: entry.radioMessageId);
    }
    _saveChat(slot);
  }

  /// Marks only the incoming rows that the foreground UI actually displayed.
  /// A stale viewport callback cannot clear another device's unread history.
  void markMessagesRead({
    required RadioSlot slot,
    required String deviceId,
    required Iterable<String> messageIds,
  }) {
    final id = _canonical(deviceId);
    if (_disposed ||
        !_slots.contains(slot) ||
        id.isEmpty ||
        slot._historyDevice != id) {
      return;
    }
    final ids = messageIds.toSet();
    var changed = false;
    for (var i = 0; i < slot._history.length; i++) {
      final entry = slot._history[i];
      if (entry.outgoing || !entry.unread || !ids.contains(entry.id)) continue;
      slot._history[i] = entry.withRead();
      if (!slot._historyLoaded) slot._readWhileLoading.add(entry.id);
      changed = true;
    }
    if (!changed) return;
    _saveChat(slot);
    _notify();
  }

  String _chatKey(RadioSlot slot, String id) =>
      '${slot.endpoint.protocol.name}:${_canonical(id)}';

  Future<void> _loadChat(RadioSlot slot, String deviceId) {
    final id = _canonical(deviceId);
    if (slot._historyDevice == id) {
      if (slot._historyLoad case final loading?) return loading;
      if (slot._historyLoaded) return Future.value();
    } else {
      _saveConversationDraft(slot);
      slot._history.clear();
      slot._seen.clear();
      slot._persistedMessageIds.clear();
      slot._readWhileLoading.clear();
      slot.draft = '';
      slot._draftConversation = null;
      slot.replyTarget = null;
      slot.selectedPeer = null;
      slot.selectedChannel = null;
      slot._historyDevice = id;
      slot._historyLoaded = false;
    }
    return slot._historyLoad = _readChat(slot, id);
  }

  Future<void> _readChat(RadioSlot slot, String id) async {
    var loaded = false;
    try {
      await _chatWrites[_chatKey(slot, id)];
      final saved = await _chatPreferences.load(slot.endpoint.protocol, id);
      if (_disposed || !_slots.contains(slot) || slot._historyDevice != id) {
        return;
      }
      // BLE callbacks may arrive during disk I/O. Their newer status wins.
      slot._persistedMessageIds
        ..clear()
        ..addAll(saved.map((entry) => entry.id));
      _bridgeChatDeduplicator.restore(slot.endpoint.protocol, id, saved);
      final suppressed = _bridgeChatDeduplicator.suppressedByHistory(
        slot.endpoint.protocol,
        id,
        saved,
        slot._history,
      );
      final merged = {
        for (final entry in saved)
          entry.id: slot._readWhileLoading.contains(entry.id)
              ? entry.withRead()
              : entry,
        for (final entry in slot._history)
          if ((entry.outgoing ||
                  !slot._persistedMessageIds.contains(entry.id)) &&
              !suppressed.contains(entry.id))
            entry.id: entry,
      };
      final history = merged.values.toList()
        ..sort((a, b) => a.at.compareTo(b.at));
      slot._history
        ..clear()
        ..addAll(
          history.skip((history.length - 1000).clamp(0, history.length)),
        );
      _resolveReplies(slot);
      slot._seen.addAll(
        slot._history
            .where((entry) => !entry.outgoing)
            .map((entry) => entry.id),
      );
      slot._readWhileLoading.clear();
      slot.selectedChannel ??= _chatChannels(slot).firstOrNull?.index;
      _syncConversationDraft(slot);
      loaded = true;
    } catch (error) {
      _errorMessage = 'Chatverlauf konnte nicht geladen werden: $error';
    } finally {
      if (!_disposed && _slots.contains(slot) && slot._historyDevice == id) {
        slot._historyLoad = null;
        slot._historyLoaded = loaded;
        _saveChat(slot);
        _notify();
      }
    }
  }

  void _saveChat(RadioSlot slot) {
    final id = slot._historyDevice;
    if (id == null || !slot._historyLoaded) return;
    final key = _chatKey(slot, id);
    final protocol = slot.endpoint.protocol;
    final snapshot = slot.history;
    _chatWrites[key] = (_chatWrites[key] ?? Future.value()).then((_) async {
      try {
        await _chatPreferences.save(protocol, id, snapshot);
      } catch (error) {
        _errorMessage = 'Chatverlauf konnte nicht gespeichert werden: $error';
        _notify();
      }
    });
  }

  void clearError() {
    _errorMessage = null;
    _notify();
  }

  void selectSlot(int index) {
    if (index < 0 || index >= _slots.length || _disposed) return;
    _activeSlotIndex = index;
    _notify();
  }

  /// Restore all identities before scheduling their independent reconnects.
  Future<void> initialize() => _initializationJob ??= _initialize();

  Future<void> _initialize() async {
    await Future.wait([_restoreDevices(), _initializeNotifications()]);
    if (_disposed) return;
    _initialized = true;
    final target = _pendingNotificationOpen;
    _pendingNotificationOpen = null;
    if (target != null) await _openNotification(target);
  }

  Future<void> _initializeNotifications() async {
    try {
      await _notifications.initialize();
    } catch (error) {
      _errorMessage =
          'Benachrichtigungen konnten nicht aktualisiert werden: $error';
      _notify();
    }
  }

  Future<SavedBridge?> _loadBridge(BridgeLink link) async {
    try {
      return await link.preferences.load();
    } catch (error) {
      link.loadFailed = true;
      _errorMessage = 'Bridge konnte nicht geladen werden: $error';
      return null;
    }
  }

  void _bridgeChanged() {
    for (final link in _bridges) {
      if (link.bridge.enabled &&
          (_slots[link.first]._settingsWriting ||
              _slots[link.second]._settingsWriting)) {
        stopBridge(link: link);
        return;
      }
      if (link.loadFailed && link.bridge.enabled) link.preferencesLoaded = true;
    }
    _saveBridgeIntent();
    _notify();
  }

  /// With no link, explicitly stop every selected route.
  void stopBridge({BridgeLink? link}) {
    for (final item in link == null ? _bridges : [link]) {
      if (item.loadFailed) item.preferencesLoaded = true;
      item.pendingRestore = null;
      item.bridge.setEnabled(false);
    }
    if (!restoringBridge) _restoreMessages.clear();
    _saveBridgeIntent();
    _notify();
  }

  void stopBridgesForSlot(int index) {
    for (final link in _bridges.where((link) => link.includes(index))) {
      stopBridge(link: link);
    }
  }

  void _attachBridges() {
    for (final link in _bridges) {
      link.bridge.attach(
        _slots[link.first].endpoint,
        _slots[link.second].endpoint,
      );
    }
  }

  Future<RadioSettings> readRadioSettings(int index) async {
    final slot = _settingsSlot(index);
    final intent = slot._intent;
    slot.settingsBusy = true;
    _notify();
    try {
      final settings = await slot.endpoint.readSettings();
      if (!_settingsCurrent(index, slot, intent) ||
          !slot.endpoint.isReady ||
          _canonical(settings.deviceId) !=
              _canonical(slot.endpoint.deviceId ?? '')) {
        throw StateError('Verbindung geändert. Einstellungen erneut laden.');
      }
      return settings;
    } finally {
      slot.settingsBusy = false;
      _scheduleReconnect(index, slot);
      _notify();
    }
  }

  Future<RadioSettingsDocument> readRadioSettingsGroup(
    int index,
    String groupId,
  ) async {
    final slot = _settingsSlot(index);
    final intent = slot._intent;
    final deviceId = _canonical(slot.endpoint.deviceId ?? '');
    final sessionToken = slot.endpoint.settingsSessionToken;
    if (deviceId.isEmpty || sessionToken == null) {
      throw StateError('Verbindung geändert. Einstellungen erneut laden.');
    }
    slot.settingsBusy = true;
    _notify();
    try {
      final document = await slot.endpoint.readSettingsGroup(groupId);
      if (!_settingsCurrent(index, slot, intent) ||
          !slot.endpoint.isReady ||
          _canonical(slot.endpoint.deviceId ?? '') != deviceId ||
          _canonical(document.deviceId) != deviceId ||
          !identical(slot.endpoint.settingsSessionToken, sessionToken) ||
          !identical(document.sessionToken, sessionToken) ||
          document.groupId != groupId) {
        throw StateError('Verbindung geändert. Einstellungen erneut laden.');
      }
      return document;
    } finally {
      slot.settingsBusy = false;
      _scheduleReconnect(index, slot);
      _notify();
    }
  }

  Future<void> resetPeerPath(int index, RadioNode peer) async {
    final slot = _settingsSlot(index);
    final intent = slot._intent;
    final deviceId = _canonical(slot.endpoint.deviceId ?? '');
    final sessionToken = slot.endpoint.settingsSessionToken;
    if (!slot.endpoint.supportsContactPathReset ||
        peer.isSelf ||
        !slot.endpoint.nodes.any(
          (node) => node.id == peer.id && !node.isSelf,
        )) {
      throw StateError('MeshCore-Empfänger ist kein bekannter Kontakt.');
    }
    if (deviceId.isEmpty || sessionToken == null) {
      throw StateError('Verbindung geändert. Einstellungen erneut laden.');
    }
    slot.settingsBusy = true;
    _notify();
    try {
      await slot.endpoint.resetContactPath(peer.id);
      if (!_settingsCurrent(index, slot, intent) ||
          !slot.endpoint.isReady ||
          _canonical(slot.endpoint.deviceId ?? '') != deviceId ||
          !identical(slot.endpoint.settingsSessionToken, sessionToken)) {
        throw StateError('Verbindung geändert. Einstellungen erneut laden.');
      }
    } finally {
      slot.settingsBusy = false;
      _scheduleReconnect(index, slot);
      _notify();
    }
  }

  Future<SettingsWriteResult> saveRadioSettings(
    int index,
    RadioSettingsChange change,
  ) async {
    final slot = _settingsSlot(index);
    final intent = slot._intent;
    final deviceId = _canonical(slot.endpoint.deviceId ?? '');
    final sessionToken = slot.endpoint.settingsSessionToken;
    if (sessionToken == null || !identical(sessionToken, change.sessionToken)) {
      throw StateError('Verbindung geändert. Einstellungen erneut laden.');
    }
    slot.settingsBusy = true;
    slot._settingsWriting = true;
    // Network/key changes invalidate the selected bridge route. Re-enabling
    // requires an explicit choice after the radio configuration is verified.
    stopBridgesForSlot(index);
    _notify();
    try {
      final result = await slot.endpoint.saveSettings(change);
      if (!_settingsCurrent(index, slot, intent)) {
        throw StateError('Verbindung geändert. Einstellungen erneut laden.');
      }
      if (result.status == SettingsWriteStatus.verified &&
          (_canonical(slot.endpoint.deviceId ?? '') != deviceId ||
              !identical(slot.endpoint.settingsSessionToken, sessionToken))) {
        throw StateError('Verbindung geändert. Einstellungen erneut laden.');
      }
      if (result.status == SettingsWriteStatus.verified &&
          change is RadioSettingsGroupChange) {
        final document = result.document;
        if (document == null ||
            _canonical(document.deviceId) != deviceId ||
            !identical(document.sessionToken, sessionToken) ||
            document.groupId != change.groupId) {
          throw StateError('Gerät geändert. Einstellungen erneut laden.');
        }
        if (change.groupId == 'owner') {
          if (slot.savedRadio case final saved?) {
            _remember(index, slot, saved.deviceId, slot.endpoint.displayName);
          }
        }
      }
      final settings = result.settings;
      if (result.status == SettingsWriteStatus.verified && settings != null) {
        if (_canonical(settings.deviceId) !=
            _canonical(slot.endpoint.deviceId ?? '')) {
          throw StateError('Gerät geändert. Einstellungen erneut laden.');
        }
        if (slot.savedRadio case final saved?) {
          _remember(index, slot, saved.deviceId, settings.name);
        }
      }
      return result;
    } finally {
      slot.settingsBusy = false;
      slot._settingsWriting = false;
      _scheduleReconnect(index, slot);
      _notify();
    }
  }

  RadioSlot _settingsSlot(int index) {
    final slot = _slots[index];
    if (_disposed ||
        !slot.endpoint.isReady ||
        !slot.endpoint.supportsSettings) {
      throw StateError('Funkgerät für Einstellungen verbinden.');
    }
    if (slot.busy || slot.settingsBusy || slot.isSending) {
      throw StateError('Funkgerät ist beschäftigt. Bitte kurz warten.');
    }
    return slot;
  }

  bool _settingsCurrent(int index, RadioSlot slot, int intent) =>
      !_disposed && identical(_slots[index], slot) && slot._intent == intent;

  void _tryRestoreBridge() {
    for (final link in _bridges) {
      _tryRestoreLink(link);
    }
    if (!restoringBridge) _restoreMessages.clear();
  }

  void _tryRestoreLink(BridgeLink link) {
    final bridge = link.bridge;
    final saved = link.pendingRestore;
    if (saved == null || _disposed) return;
    final a = _slots[link.first];
    final b = _slots[link.second];
    // Bind restoration to exactly the saved radios, never just slot positions.
    if (a.savedRadio?.deviceId.trim().toLowerCase() !=
            saved.deviceA.trim().toLowerCase() ||
        b.savedRadio?.deviceId.trim().toLowerCase() !=
            saved.deviceB.trim().toLowerCase() ||
        a.endpoint.protocol != saved.protocolA ||
        b.endpoint.protocol != saved.protocolB ||
        !a.reconnectEnabled ||
        !b.reconnectEnabled) {
      stopBridge(link: link);
      return;
    }
    if (!a.endpoint.isReady || !b.endpoint.isReady) return;
    if (!saved.matches(a.endpoint, b.endpoint) ||
        !a.endpoint.channels.any((c) => c.index == saved.channelA) ||
        !b.endpoint.channels.any((c) => c.index == saved.channelB)) {
      link.pendingRestore = null;
      _errorMessage =
          'Bridge angehalten: Die gespeicherten Geräte oder Kanäle sind nicht verfügbar.';
      _saveBridgeIntent();
      return;
    }
    if (!a.endpoint.channels.any(
          (channel) =>
              channel.index == saved.channelA &&
              channel.privacy == RadioChannelPrivacy.private,
        ) ||
        !b.endpoint.channels.any(
          (channel) =>
              channel.index == saved.channelB &&
              channel.privacy == RadioChannelPrivacy.private,
        )) {
      link.pendingRestore = null;
      _errorMessage =
          'Bridge angehalten: Beide Kanäle müssen privat verschlüsselt sein.';
      _saveBridgeIntent();
      return;
    }
    bridge.configure(channelA: saved.channelA, channelB: saved.channelB);
    bridge.setEnabled(true);
    link.pendingRestore = null;
    final messages = List.of(_restoreMessages);
    for (final entry in messages) {
      if (link.includes(entry.slot) &&
          _canonical(entry.deviceId) ==
              _canonical(
                entry.slot == link.first ? saved.deviceA : saved.deviceB,
              )) {
        bridge.receiveRestored(
          entry.message,
          fromFirst: entry.slot == link.first,
        );
      }
    }
  }

  void _saveBridgeIntent() {
    for (final link in _bridges) {
      _saveLinkIntent(link);
    }
  }

  void _saveLinkIntent(BridgeLink link) {
    final bridge = link.bridge;
    if (_disposed || (!link.preferencesLoaded && _initializationJob != null)) {
      return;
    }
    SavedBridge? saved = link.pendingRestore;
    if (bridge.enabled && bridge.channelA != null && bridge.channelB != null) {
      final a = _slots[link.first].savedRadio;
      final b = _slots[link.second].savedRadio;
      if (a != null && b != null) {
        saved = SavedBridge(
          deviceA: a.deviceId,
          protocolA: a.protocol,
          channelA: bridge.channelA!,
          deviceB: b.deviceId,
          protocolB: b.protocol,
          channelB: bridge.channelB!,
        );
      }
    }
    final snapshot = jsonEncode(saved?.toJson());
    if (snapshot == link.lastSnapshot) return;
    link.lastSnapshot = snapshot;
    final configuration = saved;
    _saveTail = _saveTail.then((_) async {
      try {
        await link.preferences.save(configuration);
      } catch (error) {
        link.lastSnapshot = null;
        _errorMessage = 'Bridge konnte nicht gespeichert werden: $error';
        _notify();
      }
    });
  }

  void _onBridgeTransmission(BridgeTransmission transmission) {
    if (_disposed) return;
    final slot = _slots
        .where(
          (slot) =>
              slot._historyDevice == _canonical(transmission.targetDeviceId),
        )
        .firstOrNull;
    if (slot == null) return;
    final id = 'bridge:$_sessionId:${transmission.id}';
    final index = slot._history.indexWhere((entry) => entry.id == id);
    if (transmission.replacedByRelay) {
      if (index >= 0) {
        slot._history.removeAt(index);
        _saveChat(slot);
        _notify();
      }
      return;
    }
    final failed = transmission.status == BridgeTransmissionStatus.failed;
    final pending = transmission.status == BridgeTransmissionStatus.sending;
    final handedOff = transmission.status == BridgeTransmissionStatus.handedOff;
    final localHandoff = handedOff ? _bridgeChatDeduplicator.now : null;
    if (index < 0) {
      _append(
        slot,
        ChatEntry(
          id: id,
          sender: 'Bridge',
          text: transmission.text,
          at: DateTime.now(),
          seenAt: localHandoff,
          outgoing: true,
          isDirect: false,
          channel: transmission.channel,
          status: transmission.detail,
          failed: failed,
          pending: pending,
        ),
      );
    } else {
      slot._history[index] = slot._history[index].withStatus(
        transmission.detail,
        failed: failed,
        pending: pending,
        seenAt: localHandoff,
      );
      _saveChat(slot);
    }
    if (handedOff) {
      if (transmission.startedAt case final startedAt?) {
        _registerDelivery(slot, id, transmission.messageId, startedAt);
      }
      final completed = slot._history
          .where((entry) => entry.id == id)
          .firstOrNull;
      if (completed != null &&
          !_bridgeChatDeduplicator.handedOff(
            slot.endpoint.protocol,
            transmission.targetDeviceId,
            completed,
          )) {
        slot._history.removeWhere((entry) => entry.id == id);
        _saveChat(slot);
      }
    }
    _notify();
  }

  Future<void> _restoreDevices() async {
    try {
      final bridgeLoad = Future.wait(_bridges.map(_loadBridge));
      final saved = await _preferences.load();
      final savedBridge = await bridgeLoad;
      if (_disposed) return;
      for (final target in saved) {
        if (target.slotIndex < 0 || target.slotIndex >= _slots.length) continue;
        final old = _slots[target.slotIndex];
        if (old._intent != 0 || old.busy || old.savedRadio != null) continue;
        if (_claimedByOther(target.slotIndex, target.deviceId)) continue;
        old.endpoint.removeListener(_radioListeners.remove(target.slotIndex)!);
        unawaited(_messageSubscriptions.remove(target.slotIndex)?.cancel());
        unawaited(_deliverySubscriptions.remove(target.slotIndex)?.cancel());
        unawaited(_receptionSubscriptions.remove(target.slotIndex)?.cancel());
        unawaited(_timeoutSubscriptions.remove(target.slotIndex)?.cancel());
        old.endpoint.dispose();
        final slot = RadioSlot(_createRadio(target.protocol))
          ..savedRadio = target
          ..reconnectEnabled = target.autoReconnect
          .._historyDevice = _canonical(target.deviceId)
          .._reservedDevice = target.autoReconnect ? target.deviceId : null;
        _slots[target.slotIndex] = slot;
        _attach(target.slotIndex);
      }
      _attachBridges();
      for (final slot in _slots.where((slot) => slot.savedRadio != null)) {
        unawaited(_loadChat(slot, slot.savedRadio!.deviceId));
      }
      for (final (i, link) in _bridges.indexed) {
        link.preferencesLoaded = !link.loadFailed;
        if (_slots[link.first]._intent == 0 &&
            _slots[link.second]._intent == 0) {
          link.pendingRestore = savedBridge[i];
        }
      }
      _tryRestoreBridge();
      _saveBridgeIntent();
      for (final entry in _slots.indexed) {
        _scheduleReconnect(entry.$1, entry.$2, delay: Duration.zero);
      }
    } catch (error) {
      _errorMessage =
          'Gespeicherte Funkgeräte konnten nicht geladen werden: $error';
    }
    _notify();
  }

  void _savePreferences() {
    // Serialize writes and take the snapshot after restoration so a slow load
    // cannot erase the other saved slot or overwrite a newer user decision.
    _saveTail = _saveTail.then((_) async {
      await _initializationJob;
      final snapshot = _slots
          .map((slot) => slot.savedRadio)
          .whereType<SavedRadio>()
          .toList();
      try {
        await _preferences.save(snapshot);
      } catch (error) {
        _errorMessage = 'Funkgeräte konnten nicht gespeichert werden: $error';
        _notify();
      }
    });
  }

  Future<void> flushPreferences() async {
    await _initializationJob;
    await Future.wait(
      _slots.map((slot) => slot._historyLoad).whereType<Future<void>>(),
    );
    await _saveTail;
    await Future.wait(_chatWrites.values);
  }

  void _remember(int index, RadioSlot slot, String deviceId, String name) {
    slot.savedRadio = SavedRadio(
      slotIndex: index,
      protocol: slot.endpoint.protocol,
      deviceId: deviceId,
      name: name,
      autoReconnect: slot.reconnectEnabled,
    );
    _savePreferences();
  }

  void _cancelReconnect(RadioSlot slot) {
    slot._reconnectTimer?.cancel();
    slot._reconnectTimer = null;
    slot.nextReconnectAt = null;
  }

  void _scheduleReconnect(int index, RadioSlot slot, {Duration? delay}) {
    if (_disposed ||
        !identical(_slots[index], slot) ||
        !slot.reconnectEnabled ||
        slot.savedRadio == null ||
        slot.busy ||
        slot.settingsBusy ||
        slot.isSending ||
        slot.endpoint.isReady) {
      return;
    }
    if (_background) {
      _cancelReconnect(slot);
      if (_scanner.isScanning ||
          slot._backgroundAttempted ||
          slot._reconnectQueued) {
        return;
      }
      slot._reconnectQueued = true;
      final intent = slot._intent;
      scheduleMicrotask(() {
        slot._reconnectQueued = false;
        if (_disposed || slot._intent != intent || !slot.reconnectEnabled) {
          return;
        }
        if (!_background) {
          _scheduleReconnect(index, slot);
          return;
        }
        if (_scanner.isScanning) return;
        slot._backgroundAttempted = true;
        unawaited(_beginReconnect(index, slot));
      });
      return;
    }
    if (slot._reconnectTimer != null && delay == null) return;
    _cancelReconnect(slot);
    final interval =
        delay ??
        _reconnectDelays[slot._backoffStep.clamp(
          0,
          _reconnectDelays.length - 1,
        )];
    final intent = slot._intent;
    slot.nextReconnectAt = DateTime.now().add(interval);
    slot._reconnectTimer = Timer(interval, () {
      slot._reconnectTimer = null;
      slot.nextReconnectAt = null;
      if (_disposed || slot._intent != intent || !slot.reconnectEnabled) return;
      if (_scanner.isScanning) {
        // Automatic recovery never stops an interactive scan of the other slot.
        _scheduleReconnect(index, slot);
        _notify();
        return;
      }
      if (delay == null) slot._backoffStep++;
      unawaited(_beginReconnect(index, slot));
    });
  }

  void setAppBackground(bool value) {
    if (_disposed) return;
    _background = value;
    for (final link in _bridges) {
      link.bridge.setForeground(!value);
    }
    for (final slot in _slots) {
      slot.endpoint.setAppBackground(value);
    }
    if (value) unawaited(stopScan());
    retryConnections();
    _notify();
  }

  void resumeConnections() {
    if (_disposed) return;
    setAppBackground(false);
    unawaited(_refreshNotifications());
  }

  /// A native adapter event can recover a failed attempt without a Dart timer.
  void retryConnections() {
    if (_disposed) return;
    for (final entry in _slots.indexed) {
      entry.$2._backgroundAttempted = false;
      _scheduleReconnect(entry.$1, entry.$2, delay: Duration.zero);
    }
    _notify();
  }

  bool _claimedByOther(int index, String deviceId) {
    final id = _canonical(deviceId);
    return _slots.indexed.any(
      (entry) =>
          entry.$1 != index &&
          [
            entry.$2._reservedDevice,
            entry.$2.endpoint.deviceId,
          ].whereType<String>().any((other) => _canonical(other) == id),
    );
  }

  bool _claim(int index, RadioSlot slot, String deviceId) {
    if (_claimedByOther(index, deviceId)) {
      slot.connectionError =
          'Dieses Funkgerät ist bereits dem anderen Platz zugeordnet.';
      _errorMessage = slot.connectionError;
      _notify();
      return false;
    }
    slot._reservedDevice = deviceId;
    // A stopped saved device may be deliberately moved to the other slot.
    for (final other in _slots) {
      if (!identical(other, slot) &&
          other.savedRadio != null &&
          _canonical(other.savedRadio!.deviceId) == _canonical(deviceId)) {
        other.savedRadio = null;
      }
    }
    return true;
  }

  Future<void> setProtocol(int index, MeshProtocol protocol) async {
    final old = _slots[index];
    if (_disposed ||
        old.busy ||
        old.settingsBusy ||
        old.isSending ||
        old.endpoint.protocol == protocol) {
      return;
    }
    if (old.endpoint.status != RadioStatus.disconnected &&
        old.endpoint.status != RadioStatus.error) {
      return;
    }
    // Keep the old slot and its claim until native teardown has finished. An
    // earlier error may still have a disconnect operation in flight.
    old._intent++;
    stopBridgesForSlot(index);
    old.reconnectEnabled = false;
    _cancelReconnect(old);
    if (old.savedRadio case final target?) {
      _remember(index, old, target.deviceId, target.name);
    }
    old.busy = true;
    _notify();
    try {
      await old.endpoint.disconnect();
      if (_disposed || !identical(_slots[index], old)) return;
      await _messageSubscriptions[index]?.cancel();
      await _deliverySubscriptions[index]?.cancel();
      await _receptionSubscriptions[index]?.cancel();
      await _timeoutSubscriptions[index]?.cancel();
      if (_disposed) return;
      old.endpoint.removeListener(_radioListeners.remove(index)!);
      _messageSubscriptions.remove(index);
      _deliverySubscriptions.remove(index);
      _receptionSubscriptions.remove(index);
      _timeoutSubscriptions.remove(index);
      old.endpoint.dispose();
      _slots[index] = RadioSlot(_createRadio(protocol)).._intent = old._intent;
      _attach(index);
      _attachBridges();
      _savePreferences();
      _errorMessage = null;
    } catch (error) {
      _errorMessage = 'Protokollwechsel fehlgeschlagen: $error';
    } finally {
      old.busy = false;
      _notify();
    }
  }

  Future<void> startScan() async {
    if (_disposed) return;
    _errorMessage = null;
    await _scanner.start();
  }

  Future<void> stopScan() async {
    try {
      await _scanner.stop();
    } catch (error) {
      _errorMessage = 'Bluetooth-Suche konnte nicht beendet werden: $error';
      _notify();
    }
  }

  static String _canonical(String value) => value.trim().toLowerCase();

  Future<void> connectDevice(int index, DiscoveredRadio device) {
    final slot = _slots[index];
    if (_disposed || slot.busy || slot.settingsBusy || slot.isSending) {
      return Future.value();
    }
    if (slot.endpoint.status != RadioStatus.disconnected &&
        slot.endpoint.status != RadioStatus.error) {
      return Future.value();
    }
    if (!_claim(index, slot, device.id)) return Future.value();
    if (slot._historyDevice != _canonical(device.id)) stopBridgesForSlot(index);
    _cancelReconnect(slot);
    slot._intent++;
    // An initial failed pairing must not repeatedly reopen the iOS PIN dialog.
    slot.reconnectEnabled = false;
    slot.reconnectAttempt = 0;
    slot._backoffStep = 0;
    _remember(index, slot, device.id, device.name);
    return slot._connectionJob = _performConnect(index, slot, automatic: false);
  }

  Future<void> reconnectSlot(int index) {
    final slot = _slots[index];
    final target = slot.savedRadio;
    if (_disposed ||
        slot.busy ||
        slot.settingsBusy ||
        slot.isSending ||
        target == null ||
        slot.endpoint.isReady) {
      return Future.value();
    }
    if (!_claim(index, slot, target.deviceId)) return Future.value();
    _cancelReconnect(slot);
    slot._intent++;
    slot.reconnectEnabled = true;
    slot.reconnectAttempt = 0;
    slot._backoffStep = 0;
    _remember(index, slot, target.deviceId, target.name);
    return _beginReconnect(index, slot);
  }

  Future<void> _beginReconnect(int index, RadioSlot slot) {
    if (_disposed ||
        !identical(_slots[index], slot) ||
        slot.busy ||
        slot.settingsBusy ||
        slot.isSending ||
        !slot.reconnectEnabled ||
        slot.endpoint.isReady ||
        slot.savedRadio == null) {
      return Future.value();
    }
    if (_scanner.isScanning) {
      _scheduleReconnect(index, slot);
      _notify();
      return Future.value();
    }
    if (!_claim(index, slot, slot.savedRadio!.deviceId)) return Future.value();
    slot.reconnectAttempt++;
    return slot._connectionJob = _performConnect(index, slot, automatic: true);
  }

  Future<void> _performConnect(
    int index,
    RadioSlot slot, {
    required bool automatic,
  }) async {
    final target = slot.savedRadio!;
    final intent = slot._intent;
    bool current() =>
        !_disposed && identical(_slots[index], slot) && slot._intent == intent;
    slot.busy = true;
    slot.reconnecting = automatic;
    slot.connectionError = null;
    if (!automatic) _errorMessage = null;
    _notify();
    try {
      if (!automatic) await _scanner.stop();
      if (!current()) return;
      // Disk reads must not block registering/cancelling native BLE requests.
      unawaited(_loadChat(slot, target.deviceId));
      if (!current()) return;
      if (automatic) {
        await slot.endpoint.reconnect(target.deviceId, name: target.name);
      } else {
        await slot.endpoint.connect(target.deviceId, name: target.name);
      }
      if (!current()) return;
      if (!slot.endpoint.isReady) {
        throw StateError('Funkgerät ist noch nicht bereit.');
      }
      slot.reconnectEnabled = true;
      slot.reconnectAttempt = 0;
      slot._backoffStep = 0;
      slot.connectionError = null;
      _remember(index, slot, target.deviceId, target.name);
    } catch (error) {
      if (!current()) return;
      slot.connectionError = 'Verbindung fehlgeschlagen: $error';
      if (!automatic) _errorMessage = slot.connectionError;
      // Retain the device reservation throughout automatic recovery.
      try {
        await slot.endpoint.disconnect();
        if (current() && !slot.reconnectEnabled) slot._reservedDevice = null;
      } catch (_) {
        // Unknown native connection state: retain the claim until disconnect.
      }
    } finally {
      if (current()) {
        slot.busy = false;
        slot.reconnecting = false;
        slot._connectionJob = null;
        _scheduleReconnect(index, slot);
        _notify();
      }
    }
  }

  Future<void> disconnectSlot(int index) {
    final slot = _slots[index];
    if (_disposed) return Future.value();
    if (slot._disconnectJob case final job?) return job;
    stopBridgesForSlot(index);
    slot._intent++;
    slot.reconnectEnabled = false;
    slot.reconnecting = false;
    _cancelReconnect(slot);
    if (slot.savedRadio case final target?) {
      _remember(index, slot, target.deviceId, target.name);
    }
    final connecting = slot._connectionJob;
    slot.busy = true;
    _notify();
    return slot._disconnectJob = _disconnect(index, slot, connecting);
  }

  Future<void> _disconnect(
    int index,
    RadioSlot slot,
    Future<void>? connecting,
  ) async {
    try {
      await slot.endpoint.disconnect();
      await connecting;
      if (_disposed || !identical(_slots[index], slot)) return;
      // A native connect may finish after cancellation; settle it before
      // releasing the identity for reuse by the other slot.
      if (slot.endpoint.deviceId != null || slot.endpoint.isReady) {
        await slot.endpoint.disconnect();
      }
      slot._reservedDevice = null;
      slot.connectionError = null;
    } catch (error) {
      _errorMessage = 'Trennen fehlgeschlagen: $error';
      slot.connectionError = _errorMessage;
    } finally {
      slot.busy = false;
      slot._disconnectJob = null;
      slot._connectionJob = null;
      _notify();
    }
  }

  void selectChannel(int channel) {
    if (!_chatChannels(active).any((c) => c.index == channel)) return;
    _saveConversationDraft(active);
    active.selectedChannel = channel;
    active.selectedPeer = null;
    active.replyTarget = null;
    _syncConversationDraft(active);
    _notify();
  }

  void selectPeer(RadioNode node) {
    if (node.isSelf) return;
    _saveConversationDraft(active);
    active.selectedPeer = node;
    active.replyTarget = null;
    _syncConversationDraft(active);
    _notify();
  }

  void showChannels() {
    _saveConversationDraft(active);
    active.selectedPeer = null;
    active.replyTarget = null;
    _syncConversationDraft(active);
    _notify();
  }

  void setDraft(String text) {
    _syncConversationDraft(active);
    active.draft = text;
    _saveConversationDraft(active);
    _notify();
  }

  _DraftConversation? _conversationForDraft(RadioSlot slot) {
    final deviceId = slot._historyDevice;
    final peerId = slot.selectedPeer?.id;
    if (deviceId == null ||
        deviceId.isEmpty ||
        (peerId == null && slot.selectedChannel == null)) {
      return null;
    }
    return (
      deviceId: deviceId,
      peerId: peerId == null ? null : _canonical(peerId),
      channel: peerId == null ? slot.selectedChannel : null,
    );
  }

  void _saveConversationDraft(RadioSlot slot) {
    final conversation = slot._draftConversation;
    if (conversation == null) return;
    if (slot.draft.isEmpty) {
      slot._drafts.remove(conversation);
    } else {
      slot._drafts[conversation] = slot.draft;
    }
  }

  void _syncConversationDraft(RadioSlot slot) {
    final conversation = _conversationForDraft(slot);
    if (conversation == slot._draftConversation) return;
    _saveConversationDraft(slot);
    slot._draftConversation = conversation;
    slot.draft = conversation == null ? '' : slot._drafts[conversation] ?? '';
  }

  bool _inConversation(RadioSlot slot, ChatEntry entry) =>
      slot.selectedPeer != null
      ? entry.isDirect && entry.peerId == slot.selectedPeer!.id
      : !entry.isDirect && entry.channel == slot.selectedChannel;

  void selectReply(ChatEntry entry) {
    if (_disposed) return;
    final current = active._history
        .where((item) => item.id == entry.id)
        .firstOrNull;
    if (current == null || !_inConversation(active, current)) return;
    active.replyTarget = current;
    _notify();
  }

  void cancelReply() {
    active.replyTarget = null;
    _notify();
  }

  bool canRetryMessage(ChatEntry entry) {
    if (_disposed) return false;
    final slot = active;
    final current = slot._history
        .where((item) => item.id == entry.id)
        .firstOrNull;
    return current != null &&
        current.outgoing &&
        current.id.startsWith('local:') &&
        !current.pending &&
        current.delivery != ChatDelivery.confirmed &&
        _inConversation(slot, current) &&
        slot.endpoint.isReady &&
        slot._historyDevice == _canonical(slot.endpoint.deviceId ?? '') &&
        !slot.busy &&
        !slot.settingsBusy &&
        !slot.isSending &&
        (current.isDirect
            ? slot.endpoint.nodes.any(
                (node) => node.id == current.peerId && !node.isSelf,
              )
            : slot.endpoint.channels.any(
                (channel) => channel.index == current.channel,
              )) &&
        _messageBytes(slot, current.text, current.reply) <=
            slot.endpoint.maxTextBytesFor(
              channel: current.channel,
              destination: current.peerId,
            );
  }

  Future<void> retryMessage(ChatEntry entry) async {
    if (!canRetryMessage(entry)) return;
    final slot = active;
    final index = slot._history.indexWhere((item) => item.id == entry.id);
    final current = slot._history[index];
    // A previous attempt's delayed ACK cannot confirm this new attempt.
    slot._deliveryEntries.removeWhere((_, id) => id == current.id);
    final retry = current.withStatus(
      'Wird an Funkgerät übergeben …',
      pending: true,
      sendAttempts: current.sendAttempts + 1,
      heardRepeats: 0,
      deliveryTimedOut: false,
      clearRadioMessageId: true,
    );
    slot._history[index] = retry;
    _saveChat(slot);
    await _sendEntry(slot, retry);
  }

  Future<void> sendMessage() async {
    if (_disposed || !canSend) return;
    // Capture the destination and reply before any asynchronous work.
    final slot = active;
    final peerId = slot.selectedPeer?.id;
    final entry = ChatEntry(
      id: 'local:$_sessionId:${++_localSequence}',
      sender: 'Du',
      text: slot.draft.trim(),
      at: DateTime.now(),
      outgoing: true,
      isDirect: peerId != null,
      channel: slot.selectedChannel ?? 0,
      peerId: peerId,
      reply: slot.replyTarget == null ? null : ChatReply.to(slot.replyTarget!),
      status: 'Wird an Funkgerät übergeben …',
      pending: true,
    );
    _append(slot, entry);
    await _sendEntry(slot, entry);
  }

  Future<void> _sendEntry(RadioSlot slot, ChatEntry entry) async {
    _refreshDeliverySession(slot);
    final deliverySession = slot._deliverySession;
    final deliveryStartedAt = DateTime.now();
    final originalDraft = slot.draft;
    final originalConversation = slot._draftConversation;
    final originalReply = slot.replyTarget;
    final originalHistoryDevice = slot._historyDevice;
    bool sameHistory() =>
        !_disposed &&
        _slots.contains(slot) &&
        slot._historyDevice == originalHistoryDevice;
    slot.isSending = true;
    _notify();
    try {
      final reply = entry.reply;
      final receipt = reply == null
          ? await slot.endpoint.sendText(
              channel: entry.channel,
              text: entry.text,
              destination: entry.peerId,
            )
          : await slot.endpoint.sendReply(
              channel: entry.channel,
              text: entry.text,
              destination: entry.peerId,
              replyId: reply.radioMessageId,
              quotedSender: _quotedSender(slot, reply),
              quotedText: reply.text,
            );
      if (!sameHistory()) return;
      final index = slot._history.indexWhere((item) => item.id == entry.id);
      if (index >= 0) {
        slot._history[index] = slot._history[index].withStatus(
          receipt.description,
          radioMessageId: receipt.radioMessageId,
        );
        if (receipt.radioMessageId != null) {
          _resolveReplies(slot, radioMessageId: receipt.radioMessageId);
        }
      }
      if (identical(deliverySession, slot._deliverySession)) {
        _registerDelivery(slot, entry.id, receipt.messageId, deliveryStartedAt);
        // Retrying an older bubble must not erase a different draft or reply.
        if (originalDraft.trim() == entry.text &&
            originalReply?.id == entry.reply?.entryId) {
          if (originalConversation != null &&
              slot._drafts[originalConversation] == originalDraft) {
            slot._drafts.remove(originalConversation);
          }
          if (slot._draftConversation == originalConversation &&
              slot.draft == originalDraft &&
              identical(slot.replyTarget, originalReply)) {
            slot.draft = '';
            slot.replyTarget = null;
          }
        }
      }
    } catch (_) {
      if (!sameHistory()) return;
      final index = slot._history.indexWhere((item) => item.id == entry.id);
      if (index >= 0) {
        slot._history[index] = slot._history[index].withStatus(
          'Übergabe nicht bestätigt',
          failed: true,
        );
      }
      _errorMessage =
          'Senden nicht bestätigt. Die Nachricht kann bereits '
          'übergeben worden sein. Kein automatischer Neuversand.';
    } finally {
      slot.isSending = false;
      if (sameHistory()) {
        _saveChat(slot);
        _scheduleReconnect(_slots.indexOf(slot), slot);
      }
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _notifications.removeListener(_notify);
    unawaited(_notificationOpens.cancel());
    _notifications.dispose();
    for (final sub in _bridgeTransmissions) {
      unawaited(sub.cancel());
    }
    for (final link in _bridges) {
      link.bridge.removeListener(_bridgeChanged);
      link.bridge.dispose();
    }
    unawaited(_networkGuard.dispose());
    _scanner.removeListener(_scanChanged);
    _scanner.dispose();
    for (final entry in _slots.indexed) {
      _cancelReconnect(entry.$2);
      entry.$2._intent++;
      entry.$2.endpoint.removeListener(_radioListeners[entry.$1]!);
      unawaited(_messageSubscriptions[entry.$1]?.cancel());
      unawaited(_deliverySubscriptions[entry.$1]?.cancel());
      unawaited(_receptionSubscriptions[entry.$1]?.cancel());
      unawaited(_timeoutSubscriptions[entry.$1]?.cancel());
      entry.$2.endpoint.dispose();
    }
    super.dispose();
  }
}
