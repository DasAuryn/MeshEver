import 'dart:async';
import 'dart:convert';

import '../platform/background_execution.dart';
import '../radio/radio_endpoint.dart';

/// Coordinates every route in one app. This is not a distributed mesh router.
/// Marker-free MT copies lose their original sender at the firmware boundary.
/// Exact body matches on visited radio/channel scopes are therefore suppressed
/// for [echoTtl], including intentional repetitions during that short window.
class BridgeNetworkGuard {
  BridgeNetworkGuard({
    DateTime Function()? clock,
    this.packetTtl = const Duration(minutes: 10),
    this.echoTtl = const Duration(seconds: 30),
    this.capacity = 2000,
  }) : _clock = clock ?? DateTime.now {
    if (packetTtl <= Duration.zero ||
        echoTtl <= Duration.zero ||
        capacity < 1) {
      throw ArgumentError('Bridge guard bounds must be positive.');
    }
  }

  final DateTime Function() _clock;
  final Duration packetTtl;
  final Duration echoTtl;
  final int capacity;
  final _seen = <String, DateTime>{};
  final _echoes = <String, ({String origin, DateTime at})>{};
  final _claims = <String, BridgeNetworkClaim>{};
  final _targets = <String, _TargetQueue>{};
  final _background = Map<BackgroundExecution, _SharedBackground>.identity();
  bool _disposed = false;

  BackgroundExecution backgroundClient(BackgroundExecution native) =>
      _BackgroundClient(
        _background.putIfAbsent(native, () => _SharedBackground(native)),
      );

  String _origin(RadioEndpoint source, RadioMessage message) => jsonEncode([
    source.protocol.name,
    message.senderId ?? message.sender,
    message.id,
    message.text,
  ]);

  /// A marker-free copy can be recognized only by its exact body at a scope
  /// we have visited or are about to write. This intentionally treats a new
  /// equal-text message there as an echo for the short bounded window.
  bool observeReception(
    RadioEndpoint source,
    int channel,
    RadioMessage message,
  ) {
    if (_disposed || source.protocol != MeshProtocol.meshtastic) return false;
    _prune();
    final origin = _origin(source, message);
    final bodyScope = jsonEncode([_scope(source, channel), message.text]);
    var echo = _isEcho(bodyScope, origin);
    for (final claim in _claims.values.toList()) {
      if (!claim._unmarked ||
          claim._authorized ||
          claim._targetEcho != bodyScope) {
        continue;
      }
      _seen[claim._key] = _clock();
      if (claim._origin != origin) {
        _echoes[bodyScope] = (origin: claim._origin, at: _clock());
        echo = true;
      }
    }
    _bound();
    return echo;
  }

  /// Packet identity is independent of the receiving radio, allowing the same
  /// MT packet heard by two radios to fan out once to each destination scope.
  /// The body disambiguates broken/reused sender IDs without normalizing text.
  BridgeNetworkClaim? claim({
    required RadioEndpoint source,
    required int sourceChannel,
    required RadioEndpoint target,
    required int targetChannel,
    required RadioMessage message,
    required bool unmarked,
  }) {
    if (_disposed) return null;
    _prune();
    final origin = _origin(source, message);
    final sourceScope = _scope(source, sourceChannel);
    final targetScope = _scope(target, targetChannel);
    // Reception also means this destination already has the original packet.
    _seen.putIfAbsent(jsonEncode([sourceScope, origin]), _clock);
    final key = jsonEncode([targetScope, origin]);
    if (_seen.containsKey(key) || _claims.containsKey(key)) return null;
    final sourceEcho = jsonEncode([sourceScope, message.text]);
    final targetEcho = jsonEncode([targetScope, message.text]);
    // A copy of the same original can still fan out. A changed ID/sender with
    // the same body at a scope already crossed by raw MT is conservatively an echo.
    final usesBodyGuard = source.protocol == MeshProtocol.meshtastic;
    if (usesBodyGuard &&
        (_isEcho(sourceEcho, origin) || _isEcho(targetEcho, origin))) {
      return null;
    }
    final claim = BridgeNetworkClaim._(
      this,
      key,
      origin,
      sourceEcho,
      targetEcho,
      target.deviceId!.trim().toLowerCase(),
      unmarked,
      usesBodyGuard,
    );
    _claims[key] = claim;
    _bound();
    return claim;
  }

  static String _scope(RadioEndpoint radio, int channel) => jsonEncode([
    radio.protocol.name,
    radio.deviceId?.trim().toLowerCase(),
    channel,
  ]);

  bool _isEcho(String key, String origin) {
    final echo = _echoes[key];
    return echo != null && echo.origin != origin;
  }

  bool _current(BridgeNetworkClaim claim) {
    _prune();
    if (_disposed ||
        claim._released ||
        !identical(_claims[claim._key], claim)) {
      return false;
    }
    if (claim._authorized) return true;
    return !_seen.containsKey(claim._key) &&
        (!claim._usesBodyGuard ||
            (!_isEcho(claim._sourceEcho, claim._origin) &&
                !_isEcho(claim._targetEcho, claim._origin)));
  }

  bool _authorize(BridgeNetworkClaim claim) {
    if (!_current(claim)) return false;
    if (claim._authorized) return true;
    claim._authorized = true;
    final now = _clock();
    _seen[claim._key] = now;
    if (claim._unmarked) {
      _echoes[claim._sourceEcho] = (origin: claim._origin, at: now);
      _echoes[claim._targetEcho] = (origin: claim._origin, at: now);
    }
    _bound();
    return true;
  }

  void _release(BridgeNetworkClaim claim) {
    if (claim._released) return;
    claim._released = true;
    if (identical(_claims[claim._key], claim)) _claims.remove(claim._key);
    claim._cancelled.complete();
    // Authorized writes may already be airborne, including failed/late Futures.
    // Keep their seen/echo records until expiry; never automatically retry them.
  }

  /// Serializes all routes writing to one physical device, across channels.
  /// Both native completion and the previous route's requested spacing apply.
  Future<T> serialize<T>(
    BridgeNetworkClaim claim, {
    required Duration minInterval,
    required bool Function() isCurrent,
    required Future<T> Function() send,
  }) {
    final target = _targets.putIfAbsent(claim._targetDevice, _TargetQueue.new);
    target.users++;
    var attempted = false;
    final operation = target.tail
        .then((_) async {
          bool current() => claim.isCurrent && isCurrent();
          if (!current()) throw StateError('Bridge-Weiterleitung abgebrochen.');
          final completed = target.completed;
          if (completed != null) {
            final gap = minInterval > target.spacing
                ? minInterval
                : target.spacing;
            final wait = completed.add(gap).difference(_clock());
            if (wait > Duration.zero) await claim._wait(wait);
          }
          if (!current()) throw StateError('Bridge-Weiterleitung abgebrochen.');
          attempted = true;
          try {
            return await send();
          } finally {
            target.completed = _clock();
            target.spacing = minInterval;
          }
        })
        .whenComplete(() {
          target.users--;
          if (!attempted && target.completed == null && target.users == 0) {
            _targets.remove(claim._targetDevice);
          }
        });
    target.tail = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return operation;
  }

  void _prune() {
    final now = _clock();
    bool expired(DateTime at, Duration ttl) {
      final age = now.difference(at);
      return age.isNegative || age >= ttl;
    }

    _seen.removeWhere((_, at) => expired(at, packetTtl));
    _echoes.removeWhere((_, entry) => expired(entry.at, echoTtl));
    _targets.removeWhere(
      (_, lane) =>
          lane.users == 0 &&
          lane.completed != null &&
          expired(lane.completed!, packetTtl),
    );
  }

  void _bound() {
    while (_seen.length > capacity) {
      _seen.remove(_seen.keys.first);
    }
    while (_echoes.length > capacity) {
      _echoes.remove(_echoes.keys.first);
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    for (final claim in _claims.values.toList()) {
      claim.release();
    }
    _seen.clear();
    _echoes.clear();
    await Future.wait(_background.values.map((pool) => pool.dispose()));
    _background.clear();
  }
}

class BridgeNetworkClaim {
  BridgeNetworkClaim._(
    this._guard,
    this._key,
    this._origin,
    this._sourceEcho,
    this._targetEcho,
    this._targetDevice,
    this._unmarked,
    this._usesBodyGuard,
  );
  final BridgeNetworkGuard _guard;
  final String _key, _origin, _sourceEcho, _targetEcho, _targetDevice;
  final bool _unmarked;
  final bool _usesBodyGuard;
  final _cancelled = Completer<void>();
  bool _released = false;
  bool _authorized = false;
  bool get isCurrent => _guard._current(this);
  bool authorize() => _guard._authorize(this);
  void release() => _guard._release(this);
  Future<void> _wait(Duration duration) async {
    final elapsed = Completer<void>();
    final timer = Timer(duration, elapsed.complete);
    try {
      await Future.any([elapsed.future, _cancelled.future]);
    } finally {
      timer.cancel();
    }
  }
}

class _TargetQueue {
  Future<void> tail = Future.value();
  DateTime? completed;
  Duration spacing = Duration.zero;
  int users = 0;
}

/// Each bridge owns one client; ending that client's lease cannot end another
/// bridge's native allowance. Native begin/end are serialized across clients.
class _SharedBackground {
  _SharedBackground(this.native) {
    subscription = native.expired.listen((_) {
      epoch++;
      acquired = false;
      clients.clear();
      if (!disposed) events.add(null);
    });
  }
  final BackgroundExecution native;
  final events = StreamController<void>.broadcast(sync: true);
  late final StreamSubscription<void> subscription;
  final clients = <_BackgroundClient>{};
  Future<void> tail = Future.value();
  bool acquired = false;
  bool disposed = false;
  int epoch = 0;

  Future<T> serial<T>(Future<T> Function() action) {
    final operation = tail.then((_) => action());
    tail = operation.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return operation;
  }

  Future<bool> begin(_BackgroundClient client) => serial(() async {
    if (disposed) return false;
    if (!acquired) {
      final startedEpoch = epoch;
      final allowed = await native.begin();
      if (!allowed) return false;
      if (disposed || startedEpoch != epoch) {
        await native.end();
        return false;
      }
      acquired = true;
    }
    clients.add(client);
    return true;
  });

  Future<void> end(_BackgroundClient client) => serial(() async {
    clients.remove(client);
    if (clients.isEmpty && acquired) {
      acquired = false;
      await native.end();
    }
  });

  Future<void> dispose() async {
    if (disposed) return;
    disposed = true;
    epoch++;
    await subscription.cancel();
    await serial(() async {
      clients.clear();
      if (acquired) {
        acquired = false;
        await native.end();
      }
    });
    await events.close();
  }
}

class _BackgroundClient implements BackgroundExecution {
  _BackgroundClient(this.pool);
  final _SharedBackground pool;
  @override
  Future<bool> begin() => pool.begin(this);
  @override
  Future<void> end() => pool.end(this);
  @override
  Stream<void> get expired => pool.events.stream;
}
