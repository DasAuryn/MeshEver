import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/radio/ble_connection_diagnostics.dart';
import 'package:meshever/radio/ble_runtime_options.dart';

void main() {
  test('iOS reports the effective CoreBluetooth restoration mode', () {
    final previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);
    final diagnostics = BleConnectionDiagnostics();
    addTearDown(diagnostics.dispose);
    diagnostics.start(persistent: false);
    expect(
      diagnostics.report,
      contains(
        'CoreBluetooth restoreState=${BleRuntimeOptions.iosRestoreState}',
      ),
    );
    const comparisonMode =
        'Comparison mode: iOS BLE restoration after process termination is disabled';
    expect(
      diagnostics.report,
      BleRuntimeOptions.iosRestoreState
          ? isNot(contains(comparisonMode))
          : contains(comparisonMode),
    );
  });

  test('Android does not report an iOS restoration or comparison mode', () {
    final previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);
    final diagnostics = BleConnectionDiagnostics();
    addTearDown(diagnostics.dispose);
    diagnostics.start(persistent: false);
    expect(diagnostics.report, contains('Platform: android;'));
    expect(diagnostics.report, isNot(contains('CoreBluetooth restoreState=')));
    expect(diagnostics.report, isNot(contains('Comparison mode:')));
    expect(
      diagnostics.report,
      isNot(contains('iOS BLE restoration after process termination')),
    );
  });

  test('retains the latest 240 events and reports omitted history', () {
    final diagnostics = BleConnectionDiagnostics();
    addTearDown(diagnostics.dispose);
    for (
      var index = 0;
      index < BleConnectionDiagnostics.maxEntries + 5;
      index++
    ) {
      diagnostics.add('Event $index');
    }
    expect(diagnostics.entries, hasLength(240));
    expect(diagnostics.entries.first.message, 'Event 5');
    expect(diagnostics.entries.last.message, 'Event 244');
    expect(diagnostics.report, contains('Older entries omitted: 5'));
    expect(diagnostics.report, isNot(contains('Event 0\n')));
  });

  test('retains earlier connection attempts when a retry starts', () {
    final diagnostics = BleConnectionDiagnostics();
    addTearDown(diagnostics.dispose);
    diagnostics.start(persistent: false);
    diagnostics.step('Discover services');
    diagnostics.failure(StateError('First attempt failed'));
    diagnostics.start(persistent: true);
    diagnostics.step('Wait for connection');
    expect(diagnostics.currentStep, 'Wait for connection');
    expect(diagnostics.startedAt, isNotNull);
    expect(
      diagnostics.report,
      contains('Attempt 1: MeshCore BLE, autoConnect=false'),
    );
    expect(
      diagnostics.report,
      contains('Attempt 2: MeshCore BLE, autoConnect=true'),
    );
    expect(diagnostics.report, contains('First attempt failed'));
    expect(diagnostics.report, contains('Step: Discover services'));
    expect(diagnostics.report, contains('Latest step: Wait for connection'));
  });

  test('format failures omit source data while retaining error and offset', () {
    final diagnostics = BleConnectionDiagnostics();
    addTearDown(diagnostics.dispose);
    diagnostics.failure(
      const FormatException('Invalid response', 'private payload contents', 4),
    );
    expect(diagnostics.report, contains('FormatException: Invalid response'));
    expect(diagnostics.report, contains('offset=4'));
    expect(diagnostics.report, isNot(contains('private payload contents')));
  });

  test(
    'platform failures retain code and message without details or stack',
    () {
      final diagnostics = BleConnectionDiagnostics();
      addTearDown(diagnostics.dispose);
      diagnostics.failure(
        PlatformException(
          code: 'CBATTErrorDomain:5',
          message: 'Insufficient authentication',
          details: {'receivedFrame': 'private packet contents'},
          stacktrace: 'native stack with private context',
        ),
      );
      expect(diagnostics.report, contains('code=CBATTErrorDomain:5'));
      expect(
        diagnostics.report,
        contains('message=Insufficient authentication'),
      );
      expect(diagnostics.report, isNot(contains('private packet contents')));
      expect(diagnostics.report, isNot(contains('receivedFrame')));
      expect(diagnostics.report, isNot(contains('native stack')));
    },
  );

  test('redacts PINs and keys from event and failure text', () {
    final diagnostics = BleConnectionDiagnostics();
    addTearDown(diagnostics.dispose);
    final key = List.filled(64, 'a').join();
    diagnostics.add('PIN=123456 passkey:654321 private_key=key-value $key');
    diagnostics.failure(StateError('password=hunter secret=hidden psk=abc'));
    expect(diagnostics.report, contains('PIN=[redacted]'));
    expect(diagnostics.report, contains('passkey=[redacted]'));
    expect(diagnostics.report, contains('private_key=[redacted]'));
    expect(diagnostics.report, contains('[redacted key]'));
    for (final secret in [
      '123456',
      '654321',
      'key-value',
      key,
      'hunter',
      'hidden',
      'psk=abc',
    ]) {
      expect(diagnostics.report, isNot(contains(secret)));
    }
  });

  test('redacts the current step in both the report header and UI value', () {
    final diagnostics = BleConnectionDiagnostics();
    addTearDown(diagnostics.dispose);
    diagnostics.start(persistent: false);
    diagnostics.step('Pairing PIN=123456');
    expect(diagnostics.currentStep, 'Pairing PIN=[redacted]');
    expect(diagnostics.report, contains('Latest step: Pairing PIN=[redacted]'));
    expect(diagnostics.report, isNot(contains('123456')));
  });

  test('caps individual events without losing the truncation marker', () {
    final diagnostics = BleConnectionDiagnostics();
    addTearDown(diagnostics.dispose);
    diagnostics.add(List.filled(2000, 'x').join());
    final message = diagnostics.entries.single.message;
    expect(message, endsWith(' [truncated]'));
    expect(message.length, lessThan(1250));
  });

  test('entry snapshots cannot mutate recorded diagnostics', () {
    final diagnostics = BleConnectionDiagnostics();
    addTearDown(diagnostics.dispose);
    diagnostics.add('First event');
    final snapshot = diagnostics.entries;
    expect(snapshot.clear, throwsUnsupportedError);
    diagnostics.add('Second event');
    expect(snapshot, hasLength(1));
    expect(diagnostics.entries, hasLength(2));
  });

  test('late callbacks become no-ops after disposal', () {
    final diagnostics = BleConnectionDiagnostics();
    diagnostics.start(persistent: false);
    diagnostics.step('Enable notifications');
    final report = diagnostics.report;
    final startedAt = diagnostics.startedAt;
    final currentStep = diagnostics.currentStep;
    final entries = diagnostics.entries;
    diagnostics.dispose();
    expect(() {
      diagnostics.start(persistent: true);
      diagnostics.step('Unexpected late step');
      diagnostics.add('Unexpected late callback');
      diagnostics.failure(StateError('Unexpected late failure'));
    }, returnsNormally);
    expect(diagnostics.report, report);
    expect(diagnostics.startedAt, startedAt);
    expect(diagnostics.currentStep, currentStep);
    expect(diagnostics.entries, orderedEquals(entries));
  });
}
