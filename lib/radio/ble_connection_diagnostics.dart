import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'ble_runtime_options.dart';

class BleDiagnosticEntry {
  const BleDiagnosticEntry({
    required this.timestamp,
    required this.elapsed,
    required this.message,
  });

  final DateTime timestamp;
  final Duration elapsed;
  final String message;
}

class BleConnectionDiagnostics extends ChangeNotifier {
  static const maxEntries = 240;
  final List<BleDiagnosticEntry> _entries = [];
  final Stopwatch _clock = Stopwatch();
  DateTime? _startedAt;
  String? _currentStep;
  int _attempt = 0;
  int _discarded = 0;
  bool _disposed = false;

  List<BleDiagnosticEntry> get entries => List.unmodifiable(_entries);
  String? get currentStep => _currentStep;
  DateTime? get startedAt => _startedAt;

  void start({required bool persistent}) {
    if (_disposed) return;
    _startedAt = DateTime.now();
    _clock
      ..reset()
      ..start();
    _currentStep = 'Start';
    add('Attempt ${++_attempt}: MeshCore BLE, autoConnect=$persistent');
    const version = String.fromEnvironment(
      'FLUTTER_BUILD_NAME',
      defaultValue: 'unknown',
    );
    const build = String.fromEnvironment(
      'FLUTTER_BUILD_NUMBER',
      defaultValue: 'unknown',
    );
    add('MeshEver version=$version, build=$build');
    add(
      'Platform: ${defaultTargetPlatform.name}; '
      '${kIsWeb ? 'web' : Platform.operatingSystemVersion}; '
      'mode=${kReleaseMode
          ? 'release'
          : kProfileMode
          ? 'profile'
          : 'debug'}',
    );
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      add('CoreBluetooth restoreState=${BleRuntimeOptions.iosRestoreState}');
      if (!BleRuntimeOptions.iosRestoreState) {
        add(
          'Comparison mode: iOS BLE restoration after process termination is disabled',
        );
      }
    }
  }

  void step(String message) {
    if (_disposed) return;
    _currentStep = _sanitize(message);
    add('Step: $message');
  }

  void add(String message) {
    if (_disposed) return;
    if (_entries.length == maxEntries) {
      _entries.removeAt(0);
      _discarded++;
    }
    _entries.add(
      BleDiagnosticEntry(
        timestamp: DateTime.now(),
        elapsed: _clock.elapsed,
        message: _sanitize(message),
      ),
    );
    notifyListeners();
  }

  void failure(Object error, {String? context}) {
    final details = switch (error) {
      FlutterBluePlusException() =>
        'FlutterBluePlusException: platform=${error.platform}, '
            'function=${error.function}, code=${error.code}, '
            'description=${error.description}',
      PlatformException() =>
        'PlatformException: code=${error.code}, message=${error.message}',
      FormatException() =>
        'FormatException: ${error.message}; offset=${error.offset}',
      TimeoutException() =>
        'TimeoutException: ${error.message}; timeout=${error.duration}',
      _ => error.toString(),
    };
    add('ERROR [${context ?? _currentStep ?? 'unknown'}]: $details');
  }

  String get report {
    final buffer = StringBuffer(
      'MeshEver TestFlight - MeshCore BLE diagnosis\n',
    );
    if (_startedAt != null) {
      buffer.writeln(
        'Latest attempt: ${_startedAt!.toUtc().toIso8601String()}',
      );
      buffer.writeln('Latest step: $_currentStep');
    }
    if (_discarded > 0) buffer.writeln('Older entries omitted: $_discarded');
    for (final entry in _entries) {
      final seconds = (entry.elapsed.inMilliseconds / 1000).toStringAsFixed(3);
      buffer.writeln(
        '${entry.timestamp.toUtc().toIso8601String()} +${seconds}s '
        '${entry.message}',
      );
    }
    return buffer.toString();
  }

  static String _sanitize(String value) {
    final redacted = value
        .replaceAllMapped(
          RegExp(
            r'\b(pin|passkey|password|secret|psk|private[_ ]?key)\s*[:=]\s*[^\s,;]+',
            caseSensitive: false,
          ),
          (match) => '${match.group(1)}=[redacted]',
        )
        .replaceAll(RegExp(r'\b[0-9a-fA-F]{64}\b'), '[redacted key]');
    return redacted.length > 1200
        ? '${redacted.substring(0, 1200)} [truncated]'
        : redacted;
  }

  @override
  void dispose() {
    _disposed = true;
    _clock.stop();
    super.dispose();
  }
}
