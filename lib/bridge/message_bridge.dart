import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../platform/background_execution.dart';
import '../radio/radio_endpoint.dart';
import 'bridge_text.dart';
import 'bridge_network_guard.dart';

enum BridgeEventStatus { forwarded, dropped, failed }

enum BridgeTransmissionStatus { sending, handedOff, failed }

@immutable
class BridgeTransmission {
  const BridgeTransmission({
    required this.id,
    required this.targetDeviceId,
    required this.channel,
    required this.text,
    required this.status,
    required this.detail,
    this.replacedByRelay = false,
    this.messageId,
    this.startedAt,
  });

  final String id;
  final String targetDeviceId;
  final int channel;
  final String text;
  final BridgeTransmissionStatus status;
  final String detail;

  /// Another phone's received copy replaces an outgoing chat placeholder.
  /// Only set when its queued write was cancelled before adapter handoff.
  final bool replacedByRelay;
  final String? messageId;
  final DateTime? startedAt;
}

@immutable
class BridgeEvent {
  const BridgeEvent({
    required this.at,
    required this.direction,
    required this.message,
    required this.status,
    this.detail,
  });

  final DateTime at;
  final String direction;
  final String message;
  final BridgeEventStatus status;
  final String? detail;
}

/// A single-hop text bridge. A successful send is only a local radio handoff.
class MessageBridge extends ChangeNotifier {
  MessageBridge({
    required RadioEndpoint first,
    required RadioEndpoint second,
    this.minInterval = const Duration(seconds: 3),
    this.dedupeTtl = const Duration(minutes: 10),
    this.relayObservationTtl = const Duration(seconds: 30),
    this.wakeBudget = const Duration(seconds: 8),
    this.maxQueued = 20,
    this.maxDedupe = 1000,
    this.preserveMeshtasticText = true,
    BridgeNetworkGuard? networkGuard,
    DateTime Function()? clock,
    Duration Function()? contentionDelay,
    BackgroundExecution backgroundExecution = const NoopBackgroundExecution(),
  }) : _first = first,
       _second = second,
       _ownsNetworkGuard = networkGuard == null,
       _networkGuard =
           networkGuard ??
           BridgeNetworkGuard(
             clock: clock,
             packetTtl: dedupeTtl,
             capacity: maxDedupe * 2,
           ),
       _contentionDelay = contentionDelay ?? (() => Duration.zero),
       _clock = clock ?? DateTime.now {
    if (minInterval.isNegative ||
        dedupeTtl <= Duration.zero ||
        relayObservationTtl <= Duration.zero ||
        wakeBudget <= Duration.zero) {
      throw ArgumentError(
        'Bridge durations must be nonnegative; TTL positive.',
      );
    }
    if (maxQueued < 1 || maxDedupe < 1) {
      throw ArgumentError(
        'Bridge queue and deduplication limits must be positive.',
      );
    }
    _backgroundExecution = _networkGuard.backgroundClient(backgroundExecution);
    _executionExpired = _backgroundExecution.expired.listen((_) {
      if (_disposed || _executionLease == null) return;
      if (_foreground) {
        _releaseExecution();
        return;
      }
      _invalidate(
        'Hintergrundzeit abgelaufen; ausstehende Weiterleitung verworfen.',
      );
      notifyListeners();
    });
    _listen();
  }

  final Duration minInterval;
  final Duration dedupeTtl;
  final Duration relayObservationTtl;
  final Duration wakeBudget;
  final int maxQueued;
  final int maxDedupe;

  /// Preserves only the decoded text. Target firmware supplies a new sender
  /// and packet identity; this is not transparent packet forwarding.
  final bool preserveMeshtasticText;
  final BridgeNetworkGuard _networkGuard;
  final bool _ownsNetworkGuard;
  final DateTime Function() _clock;
  final Duration Function() _contentionDelay;
  static final _random = Random();

  /// Give another phone time to relay first. Hearing its copy can cancel our
  /// queued write; phones that cannot hear one another may still both send.
  static Duration randomContentionDelay() =>
      Duration(milliseconds: 800 + _random.nextInt(1601));
  late final BackgroundExecution _backgroundExecution;
  StreamSubscription<void>? _executionExpired;
  Future<void> _executionTail = Future.value();
  _ExecutionLease? _executionLease;
  bool _foreground = true;
  DateTime? _wakeDeadline;
  Timer? _wakeTimer;
  String? _executionFailure;
  RadioEndpoint _first;
  RadioEndpoint _second;
  StreamSubscription<RadioMessage>? _firstMessages;
  StreamSubscription<RadioMessage>? _secondMessages;
  final _toB = _Lane('A → B');
  final _toA = _Lane('B → A');
  final _seen = <String, DateTime>{};
  final _observedRelays = <String, DateTime>{};
  final _events = Queue<BridgeEvent>();
  final _transmissions = StreamController<BridgeTransmission>.broadcast();
  static int _instanceCounter = 0;
  final _transmissionPrefix =
      '${DateTime.now().microsecondsSinceEpoch}-${++_instanceCounter}';
  int _transmissionCounter = 0;
  bool _enabled = false;
  bool _disposed = false;
  int _generation = 0;
  int? _channelA;
  int? _channelB;
  String? _observedConnection;
  String? _enabledFirstId;
  String? _enabledSecondId;
  int _forwardedAtoB = 0;
  int _forwardedBtoA = 0;
  int _dropped = 0;
  String? _blockedReason;

  bool get enabled => _enabled;
  int? get channelA => _channelA;
  int? get channelB => _channelB;
  int get forwardedAtoB => _forwardedAtoB;
  int get forwardedBtoA => _forwardedBtoA;
  int get dropped => _dropped;
  String? get blockedReason => _blockedReason;
  Stream<BridgeTransmission> get transmissions => _transmissions.stream;

  /// Most recent result first; retains at most 100 terminal results.
  List<BridgeEvent> get events => List.unmodifiable(_events);

  bool get ready {
    final firstId = _first.deviceId?.trim().toLowerCase();
    final secondId = _second.deviceId?.trim().toLowerCase();
    return _first.isReady &&
        _second.isReady &&
        firstId != null &&
        firstId.isNotEmpty &&
        secondId != null &&
        secondId.isNotEmpty &&
        firstId != secondId &&
        _privateChannels;
  }

  bool get _privateChannels =>
      _first.channels.any(
        (channel) =>
            channel.index == _channelA &&
            channel.privacy == RadioChannelPrivacy.private,
      ) &&
      _second.channels.any(
        (channel) =>
            channel.index == _channelB &&
            channel.privacy == RadioChannelPrivacy.private,
      );

  bool get _active => !_disposed && _enabled && ready;

  bool get _executionAllowed =>
      _foreground ||
      (_executionLease?.acquired == true &&
          _executionLease?.released == false) ||
      (_wakeDeadline != null && _clock().isBefore(_wakeDeadline!));

  bool get _hasWork =>
      _toB.queue.isNotEmpty ||
      _toA.queue.isNotEmpty ||
      _toB.inFlight != null ||
      _toA.inFlight != null;

  void attach(RadioEndpoint first, RadioEndpoint second) {
    if (identical(first, _first) && identical(second, _second)) return;
    _unlisten();
    _enabled = false;
    _blockedReason = null;
    _invalidate('Geräteauswahl geändert.');
    _first = first;
    _second = second;
    _channelA = null;
    _channelB = null;
    _seen.clear();
    _observedRelays.clear();
    _listen();
    notifyListeners();
  }

  void configure({required int channelA, required int channelB}) {
    if (_enabled) throw StateError('Bridge vor Kanalwechsel anhalten.');
    if (channelA < 0 || channelB < 0) {
      throw ArgumentError('Channel indices must be nonnegative.');
    }
    if (_channelA == channelA && _channelB == channelB) return;
    _invalidate('Kanalauswahl geändert.');
    _blockedReason = null;
    _channelA = channelA;
    _channelB = channelB;
    _observedConnection = _connection;
    notifyListeners();
  }

  void setEnabled(bool value) {
    if (value && _first.isReady && _second.isReady && !_privateChannels) {
      throw StateError(
        'Die Bridge erfordert auf beiden Geräten einen privaten Kanal mit eigenem Schlüssel.',
      );
    }
    if (value && !ready) {
      throw StateError(
        'Zwei verbundene Geräte und gültige Kanäle erforderlich.',
      );
    }
    if (_enabled == value) return;
    _blockedReason = null;
    _enabled = value;
    if (value) {
      _enabledFirstId = _first.deviceId?.trim().toLowerCase();
      _enabledSecondId = _second.deviceId?.trim().toLowerCase();
    } else {
      _invalidate('Bridge angehalten.');
    }
    notifyListeners();
  }

  void setForeground(bool value) {
    if (_disposed || _foreground == value) return;
    _foreground = value;
    if (value) {
      _clearWakeWindow();
      _releaseExecution();
    } else if (_hasWork) {
      // A foreground transfer already in progress may finish during the short
      // transition period even when UIKit declines an additional allowance.
      _markWake();
      _requestExecution();
    }
    _drain(_toB, true);
    _drain(_toA, false);
  }

  void _markWake() {
    if (_foreground) return;
    // Only a real incoming BLE event (or the foreground/background transition)
    // refreshes this deadline. Queue timers and denied requests never do.
    _wakeDeadline = _clock().add(wakeBudget);
    _wakeTimer?.cancel();
    if (_executionLease?.acquired != true) {
      _wakeTimer = Timer(wakeBudget, _expireWake);
    }
  }

  void _clearWakeWindow() {
    _wakeTimer?.cancel();
    _wakeTimer = null;
    _wakeDeadline = null;
    _executionFailure = null;
  }

  void _expireWake() {
    _wakeTimer = null;
    if (_disposed || _foreground || _executionLease?.acquired == true) return;
    final remaining = _wakeDeadline?.difference(_clock());
    if (remaining != null && remaining > Duration.zero) {
      _wakeTimer = Timer(remaining, _expireWake);
      return;
    }
    final reason = _executionFailure;
    _invalidate(
      'Bluetooth-Wachzeit abgelaufen; ausstehende Weiterleitung verworfen.'
      '${reason == null ? '' : ' $reason'}',
    );
  }

  /// Feeds only the bounded wake-up messages buffered while saved radios were
  /// being restored. All ordinary forwarding filters and limits still apply.
  void receiveRestored(RadioMessage message, {required bool fromFirst}) {
    _receive(message, fromFirst);
  }

  String get _connection => jsonEncode([
    _first.deviceId?.trim().toLowerCase(),
    _second.deviceId?.trim().toLowerCase(),
    ready,
  ]);

  void _listen() {
    _observedConnection = _connection;
    _first.addListener(_onRadioChanged);
    _second.addListener(_onRadioChanged);
    final first = _first;
    final second = _second;
    _firstMessages = first.messages.listen(
      (message) {
        if (identical(first, _first)) _receive(message, true);
      },
      onError: (Object error) {
        if (identical(first, _first)) _onStreamError();
      },
    );
    _secondMessages = second.messages.listen(
      (message) {
        if (identical(second, _second)) _receive(message, false);
      },
      onError: (Object error) {
        if (identical(second, _second)) _onStreamError();
      },
    );
  }

  void _unlisten() {
    _first.removeListener(_onRadioChanged);
    _second.removeListener(_onRadioChanged);
    unawaited(_firstMessages?.cancel());
    unawaited(_secondMessages?.cancel());
    _firstMessages = null;
    _secondMessages = null;
  }

  void _onRadioChanged() {
    if (_disposed) return;
    final connection = _connection;
    final firstId = _first.deviceId?.trim().toLowerCase();
    final secondId = _second.deviceId?.trim().toLowerCase();
    if (_enabled &&
        ((firstId != null &&
                firstId.isNotEmpty &&
                firstId != _enabledFirstId) ||
            (secondId != null &&
                secondId.isNotEmpty &&
                secondId != _enabledSecondId))) {
      _enabled = false;
      _observedConnection = connection;
      _invalidate('Verbundenes Gerät geändert; Bridge angehalten.');
      notifyListeners();
      return;
    }
    if (_enabled && _first.isReady && _second.isReady && !_privateChannels) {
      _enabled = false;
      _observedConnection = connection;
      _blockedReason =
          'Kanal ist öffentlich oder ungeprüft; Bridge angehalten.';
      _invalidate(_blockedReason!);
      notifyListeners();
      return;
    }
    if (connection != _observedConnection) {
      _observedConnection = connection;
      _invalidate('Verbindung geändert; ausstehende Weiterleitung verworfen.');
    }
    notifyListeners();
  }

  void _onStreamError() {
    if (_disposed) return;
    _invalidate(
      'Nachrichtenempfang unterbrochen; ausstehende Weiterleitung verworfen.',
    );
    notifyListeners();
  }

  void _receive(RadioMessage message, bool fromA) {
    if (!_active) return;
    _markWake();
    final lane = fromA ? _toB : _toA;
    final source = fromA ? _first : _second;
    final target = fromA ? _second : _first;
    final sourceChannel = fromA ? _channelA! : _channelB!;
    final targetChannel = fromA ? _channelB! : _channelA!;
    if (message.channel != sourceChannel ||
        message.isDirect ||
        (message.isSelf && !message.isDeviceOriginated) ||
        message.viaMqtt ||
        message.text.trim().isEmpty) {
      return;
    }
    final tagged = parseBridgeText(message.text);
    if (tagged != null) _observeRelay(tagged, receivedFromA: fromA);
    if (containsBridgeMarker(message.text)) {
      _drop(lane, message, 'Bereits über eine Bridge weitergeleitet.');
      return;
    }

    if (_networkGuard.observeReception(source, sourceChannel, message)) {
      _observeRelay(
        ParsedBridgeText(
          sourceProtocol: source.protocol,
          body: message.text,
          legacy: false,
        ),
        receivedFromA: fromA,
      );
      _drop(lane, message, _overheardDetail);
      return;
    }

    final now = _clock();
    _seen.removeWhere((_, at) => now.difference(at) >= dedupeTtl);
    _pruneRelayObservations(now);
    final identity = jsonEncode([
      source.protocol.name,
      source.deviceId?.trim().toLowerCase(),
      message.senderId ?? message.sender,
      message.id,
      message.channel,
    ]);
    if (_seen.containsKey(identity)) {
      _drop(lane, message, 'Doppelte Nachricht.');
      return;
    }
    _seen[identity] = now;
    while (_seen.length > maxDedupe) {
      _seen.remove(_seen.keys.first);
    }

    final fingerprint = _routeFingerprint(fromA, message.text);
    if (_observedRelays.containsKey(fingerprint)) {
      _drop(lane, message, _overheardDetail);
      return;
    }
    final unmarked =
        preserveMeshtasticText &&
        source.protocol == MeshProtocol.meshtastic &&
        target.protocol == MeshProtocol.meshtastic;
    final text = unmarked
        ? message.text
        : formatBridgeText(
            source.protocol,
            message.text,
            sender: message.sender,
          );
    if (utf8.encode(text).length >
        target.maxTextBytesFor(channel: targetChannel)) {
      _drop(
        lane,
        message,
        'Text mit Bridge-Kennung ist für das Zielgerät zu lang.',
      );
      return;
    }
    if (lane.queue.length >= maxQueued) {
      _drop(lane, message, 'Warteschlange für das Zielgerät ist voll.');
      return;
    }
    final claim = _networkGuard.claim(
      source: source,
      sourceChannel: sourceChannel,
      target: target,
      targetChannel: targetChannel,
      message: message,
      unmarked: unmarked,
    );
    if (claim == null) {
      _drop(lane, message, 'Doppelte Nachricht.');
      return;
    }
    // The injected delay is bounded independently of UIKit's wake allowance.
    final waitMicros = _contentionDelay().inMicroseconds.clamp(
      0,
      const Duration(seconds: 5).inMicroseconds,
    );
    lane.queue.add(
      _Pending(
        message,
        text,
        targetChannel,
        _generation,
        fingerprint,
        now.add(Duration(microseconds: waitMicros)),
        claim,
      ),
    );
    _requestExecution();
    _drain(lane, fromA);
  }

  static const _overheardDetail =
      'Andere Bridge bereits gehört; doppelte Weiterleitung verworfen.';

  String _routeFingerprint(bool fromA, String body) {
    final source = fromA ? _first : _second;
    final target = fromA ? _second : _first;
    return jsonEncode([
      source.protocol.name,
      source.deviceId?.trim().toLowerCase(),
      fromA ? _channelA : _channelB,
      target.protocol.name,
      target.deviceId?.trim().toLowerCase(),
      fromA ? _channelB : _channelA,
      bridgeBodyFingerprint(source.protocol, body),
    ]);
  }

  void _pruneRelayObservations(DateTime now) {
    _observedRelays.removeWhere(
      (_, at) => now.difference(at) >= relayObservationTtl,
    );
  }

  void _observeRelay(ParsedBridgeText text, {required bool receivedFromA}) {
    // A copy on the destination mesh competes with our opposite direction.
    // A different origin protocol cannot be evidence for that pending route.
    final fromA = !receivedFromA;
    final source = fromA ? _first : _second;
    if (source.protocol != text.sourceProtocol) return;
    final fingerprint = _routeFingerprint(fromA, text.body);
    final now = _clock();
    _pruneRelayObservations(now);
    // Record before publishing any event: listeners may synchronously deliver
    // the original message while processing a dropped-copy event.
    _observedRelays.remove(fingerprint);
    _observedRelays[fingerprint] = now;
    while (_observedRelays.length > maxDedupe) {
      _observedRelays.remove(_observedRelays.keys.first);
    }
    final lane = fromA ? _toB : _toA;
    final cancelled = lane.queue
        .where((pending) => pending.fingerprint == fingerprint)
        .toList();
    lane.queue.removeWhere((pending) => pending.fingerprint == fingerprint);
    for (final pending in cancelled) {
      pending.invalidated = true;
      pending.claim.release();
      _drop(lane, pending.message, _overheardDetail);
    }
    final inFlight = lane.inFlight;
    if (inFlight != null &&
        inFlight.fingerprint == fingerprint &&
        !inFlight.invalidated &&
        !inFlight.writeAuthorized) {
      inFlight.invalidated = true;
      inFlight.replacedByRelay = true;
      inFlight.claim.release();
      if (inFlight.started) {
        _transmit(inFlight, BridgeTransmissionStatus.failed, _overheardDetail);
      }
      _drop(lane, inFlight.message, _overheardDetail);
    }
    // Re-evaluate the next message's own contention/rate deadline.
    lane.timer?.cancel();
    lane.timer = null;
    _drain(lane, fromA);
  }

  void _requestExecution() {
    if (_foreground || _executionLease != null) return;
    final lease = _ExecutionLease(_generation);
    _executionLease = lease;
    // begin/end must be serialized: a late begin from an invalidated batch
    // must finish and be ended before a replacement batch can acquire a lease.
    _executionTail = _executionTail.then((_) async {
      if (lease.released || _disposed || lease.generation != _generation) {
        return;
      }
      String? failure;
      try {
        lease.acquired = await _backgroundExecution.begin();
        if (!lease.acquired) {
          failure =
              'Das Betriebssystem hat keine zusätzliche Hintergrundzeit gewährt.';
        }
      } on MissingPluginException {
        failure =
            'Native Hintergrundanbindung fehlt; App vollständig neu bauen.';
      } on PlatformException catch (error) {
        failure =
            'Native Hintergrundausführung fehlgeschlagen (${error.code}).';
      } catch (error) {
        failure = 'Zusätzliche Hintergrundzeit fehlgeschlagen: $error';
        lease.acquired = false;
      }
      final current =
          !lease.released && !_disposed && lease.generation == _generation;
      if (current) {
        _executionFailure = failure;
        if (lease.acquired) {
          _wakeTimer?.cancel();
          _wakeTimer = null;
        } else if (!_executionAllowed) {
          _expireWake();
        }
      }
    });
  }

  void _releaseExecution() {
    final lease = _executionLease;
    if (lease == null) return;
    lease.released = true;
    _executionLease = null;
    _executionTail = _executionTail.then((_) async {
      if (!lease.acquired) return;
      lease.acquired = false;
      try {
        await _backgroundExecution.end();
      } catch (_) {
        // Native expiration remains the final bound if the channel is gone.
      }
    });
  }

  void _releaseExecutionIfIdle() {
    if (_toB.queue.isEmpty &&
        _toA.queue.isEmpty &&
        _toB.inFlight == null &&
        _toA.inFlight == null) {
      _releaseExecution();
      _clearWakeWindow();
    }
  }

  void _drain(_Lane lane, bool fromA) {
    if (lane.queue.isEmpty) {
      _releaseExecutionIfIdle();
      return;
    }
    if (!_active || lane.inFlight != null || lane.timer != null) {
      return;
    }
    if (!_executionAllowed) {
      _expireWake();
      return;
    }
    var remaining = lane.queue.first.eligibleAt.difference(_clock());
    final lastStarted = lane.lastStarted;
    if (lastStarted != null) {
      final rateWait = minInterval - _clock().difference(lastStarted);
      if (rateWait > remaining) remaining = rateWait;
    }
    if (remaining > Duration.zero) {
      lane.timer = Timer(remaining, () {
        lane.timer = null;
        _drain(lane, fromA);
      });
      return;
    }
    final pending = lane.queue.removeFirst();
    final target = fromA ? _second : _first;
    if (utf8.encode(pending.text).length >
        target.maxTextBytesFor(channel: pending.channel)) {
      pending.claim.release();
      _drop(lane, pending.message, 'Text ist nach Zieländerung zu lang.');
      _drain(lane, fromA);
      return;
    }
    lane.inFlight = pending;
    unawaited(_send(lane, target, pending, fromA));
  }

  Future<void> _send(
    _Lane lane,
    RadioEndpoint target,
    _Pending pending,
    bool fromA,
  ) async {
    try {
      if (pending.generation != _generation ||
          pending.invalidated ||
          !_active) {
        return;
      }
      if (!_executionAllowed) {
        _expireWake();
        return;
      }
      bool current() =>
          pending.generation == _generation &&
          !pending.invalidated &&
          _active &&
          _executionAllowed;
      final receipt = await _networkGuard.serialize(
        pending.claim,
        minInterval: minInterval,
        isCurrent: current,
        send: () async {
          if (utf8.encode(pending.text).length >
              target.maxTextBytesFor(channel: pending.channel)) {
            throw StateError('Text ist nach Zieländerung zu lang.');
          }
          // Only publish a transmission once this route owns the physical
          // target's serial queue. Adapter queues may still defer the BLE write.
          pending.started = true;
          pending.startedAt = DateTime.now();
          pending.transmissionId =
              'bridge-$_transmissionPrefix-${++_transmissionCounter}';
          pending.targetDeviceId = target.deviceId!;
          lane.lastStarted = _clock();
          _transmit(
            pending,
            BridgeTransmissionStatus.sending,
            'Wird weitergeleitet.',
          );
          return target.sendBridgedText(
            channel: pending.channel,
            text: pending.text,
            isCurrent: () {
              final allowed = current() && pending.claim.authorize();
              if (allowed) pending.writeAuthorized = true;
              return allowed;
            },
          );
        },
      );
      pending.messageId = receipt.messageId;
      if (!_executionAllowed && pending.generation == _generation) {
        _expireWake();
      }
      if (!_disposed &&
          !pending.invalidated &&
          pending.generation == _generation &&
          _active) {
        if (fromA) {
          _forwardedAtoB++;
        } else {
          _forwardedBtoA++;
        }
        _transmit(
          pending,
          BridgeTransmissionStatus.handedOff,
          'An Zielgerät übergeben.',
        );
        _record(
          lane,
          pending.message,
          BridgeEventStatus.forwarded,
          'An Zielgerät übergeben.',
        );
      }
    } catch (error) {
      if (!_executionAllowed && pending.generation == _generation) {
        _expireWake();
      }
      if (!_disposed &&
          !pending.invalidated &&
          pending.generation == _generation &&
          _active) {
        _dropped++;
        if (pending.started) {
          _transmit(
            pending,
            BridgeTransmissionStatus.failed,
            'Übergabe fehlgeschlagen: $error',
          );
        }
        _record(
          lane,
          pending.message,
          BridgeEventStatus.failed,
          'Übergabe fehlgeschlagen: $error',
        );
      }
    } finally {
      pending.claim.release();
      // Adapter queues can delay the actual write. Space subsequent transfers
      // from completion as well, so a delayed handoff never causes a burst.
      if (pending.started) lane.lastStarted = _clock();
      lane.inFlight = null;
      if (!_disposed) _drain(lane, fromA);
      _releaseExecutionIfIdle();
    }
  }

  void _invalidate(String detail) {
    _generation++;
    _clearWakeWindow();
    for (final lane in [_toB, _toA]) {
      lane.timer?.cancel();
      lane.timer = null;
      while (lane.queue.isNotEmpty) {
        final queued = lane.queue.removeFirst();
        queued.claim.release();
        _drop(lane, queued.message, detail);
      }
      final pending = lane.inFlight;
      if (pending != null && !pending.invalidated) {
        pending.invalidated = true;
        pending.claim.release();
        final pendingDetail = pending.started
            ? '$detail Laufende Übergabe nicht bestätigt.'
            : detail;
        if (pending.started) {
          _transmit(pending, BridgeTransmissionStatus.failed, pendingDetail);
        }
        _drop(lane, pending.message, pendingDetail);
      }
    }
    _releaseExecution();
  }

  void _transmit(
    _Pending pending,
    BridgeTransmissionStatus status,
    String detail,
  ) {
    if (pending.transmissionFinished) return;
    if (status != BridgeTransmissionStatus.sending) {
      pending.transmissionFinished = true;
    }
    _transmissions.add(
      BridgeTransmission(
        id: pending.transmissionId!,
        targetDeviceId: pending.targetDeviceId!,
        channel: pending.channel,
        text: pending.text,
        status: status,
        detail: detail,
        replacedByRelay: pending.replacedByRelay,
        messageId: pending.messageId,
        startedAt: pending.startedAt,
      ),
    );
  }

  void _drop(_Lane lane, RadioMessage message, String detail) {
    _dropped++;
    _record(lane, message, BridgeEventStatus.dropped, detail);
  }

  void _record(
    _Lane lane,
    RadioMessage message,
    BridgeEventStatus status,
    String detail,
  ) {
    _events.addFirst(
      BridgeEvent(
        at: _clock(),
        direction: lane.direction,
        message: message.text,
        status: status,
        detail: detail,
      ),
    );
    while (_events.length > 100) {
      _events.removeLast();
    }
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(_executionExpired?.cancel());
    _unlisten();
    _invalidate('Bridge beendet.');
    if (_ownsNetworkGuard) {
      unawaited(_executionTail.then((_) => _networkGuard.dispose()));
    }
    unawaited(_transmissions.close());
    super.dispose();
  }
}

class _Lane {
  _Lane(this.direction);
  final String direction;
  final queue = Queue<_Pending>();
  Timer? timer;
  DateTime? lastStarted;
  _Pending? inFlight;
}

class _Pending {
  _Pending(
    this.message,
    this.text,
    this.channel,
    this.generation,
    this.fingerprint,
    this.eligibleAt,
    this.claim,
  );
  final RadioMessage message;
  final String text;
  final int channel;
  final int generation;
  final String fingerprint;
  final DateTime eligibleAt;
  final BridgeNetworkClaim claim;
  bool invalidated = false;
  bool writeAuthorized = false;
  bool replacedByRelay = false;
  String? messageId;
  DateTime? startedAt;
  bool started = false;
  String? transmissionId;
  String? targetDeviceId;
  bool transmissionFinished = false;
}

class _ExecutionLease {
  _ExecutionLease(this.generation);
  final int generation;
  bool acquired = false;
  bool released = false;
}
