import 'dart:async';
import 'dart:collection';

import 'meshcore_protocol.dart';

/// MeshCore replies carry no request ID. Only one command may be in flight.
/// A timeout invalidates the session so a late OK cannot acknowledge a new send.
class MeshCoreCommandQueue {
  MeshCoreCommandQueue({
    required this.write,
    this.onFatalError,
    this.timeout = const Duration(seconds: 15),
  });

  final Future<void> Function(List<int>) write;
  final void Function(Object error)? onFatalError;
  final Duration timeout;
  final Queue<_Command> _pending = Queue();
  _Command? _active;
  Timer? _timer;
  Object? _closedError;

  Future<List<int>> send(
    List<int> command, {
    required Set<int> responses,
    Set<int> intermediate = const {},
    void Function(List<int>)? onIntermediate,
    Duration? timeout,
    bool Function()? canWrite,
  }) {
    if (_closedError case final error?) return Future.error(error);
    final pending = _Command(
      List.unmodifiable(command),
      responses,
      intermediate,
      onIntermediate,
      timeout ?? this.timeout,
      canWrite,
    );
    _pending.add(pending);
    _pump();
    return pending.result.future;
  }

  void accept(List<int> frame) {
    final active = _active;
    if (frame.isEmpty || active == null) return;
    if (active.hasResponse) return;
    if (frame[0] == MeshCoreProtocol.error) {
      active.responseError = MeshCoreCommandException(
        frame.length > 1 ? frame[1] : null,
      );
      active.hasResponse = true;
      _finishIfReady();
    } else if (active.responses.contains(frame[0])) {
      active.response = List.unmodifiable(frame);
      active.hasResponse = true;
      _finishIfReady();
    } else if (active.intermediate.contains(frame[0])) {
      try {
        active.onIntermediate?.call(frame);
      } catch (error) {
        _fatal(error);
      }
    }
  }

  void close([Object? error]) {
    if (_closedError != null) return;
    _closedError = error ?? StateError('MeshCore-Verbindung wurde beendet.');
    _timer?.cancel();
    _active?.result.completeError(_closedError!);
    _active = null;
    for (final pending in _pending) {
      pending.result.completeError(_closedError!);
    }
    _pending.clear();
  }

  void _pump() {
    if (_active != null || _pending.isEmpty || _closedError != null) return;
    final active = _pending.removeFirst();
    try {
      if (active.canWrite != null && !active.canWrite!()) {
        throw StateError('Bridge-Weiterleitung abgebrochen.');
      }
    } catch (error, stack) {
      // Nothing reached the radio, so no firmware reply can be confused with
      // the next command. Cancellation must not invalidate the BLE session.
      active.result.completeError(error, stack);
      scheduleMicrotask(_pump);
      return;
    }
    _active = active;
    _timer = Timer(
      active.timeout,
      () => _fatal(
        TimeoutException(
          'MeshCore antwortet nicht; bitte erneut verbinden.',
          active.timeout,
        ),
      ),
    );
    Future.sync(() => write(active.command))
        .then((_) {
          if (identical(_active, active)) {
            active.writeCompleted = true;
            _finishIfReady();
          }
        })
        .catchError((Object error) {
          if (identical(_active, active)) _fatal(error);
        });
  }

  void _finishIfReady() {
    final active = _active!;
    if (!active.writeCompleted || !active.hasResponse) return;
    _timer?.cancel();
    _active = null;
    if (active.responseError != null) {
      active.result.completeError(active.responseError!);
    } else {
      active.result.complete(active.response!);
    }
    // Both the BLE write and the firmware response have now completed.
    scheduleMicrotask(_pump);
  }

  void _fatal(Object error) {
    if (_closedError != null) return;
    close(error);
    onFatalError?.call(error);
  }
}

class MeshCoreCommandException implements Exception {
  const MeshCoreCommandException(this.code);
  final int? code;
  @override
  String toString() =>
      'MeshCore hat den Befehl abgelehnt (Code ${code ?? "unbekannt"}).';
}

class _Command {
  _Command(
    this.command,
    this.responses,
    this.intermediate,
    this.onIntermediate,
    this.timeout,
    this.canWrite,
  );
  final List<int> command;
  final Set<int> responses;
  final Set<int> intermediate;
  final void Function(List<int>)? onIntermediate;
  final Duration timeout;
  final bool Function()? canWrite;
  final Completer<List<int>> result = Completer();
  bool writeCompleted = false;
  bool hasResponse = false;
  List<int>? response;
  Object? responseError;
}
