import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/platform/background_execution.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('test.meshever/background');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late IosBackgroundExecution execution;
  late List<String> calls;

  setUp(() {
    calls = [];
    execution = IosBackgroundExecution(channel: channel);
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return call.method == 'begin' ? true : null;
    });
  });

  tearDown(() async {
    await execution.dispose();
    messenger.setMockMethodCallHandler(channel, null);
  });

  Future<void> emitNative(String method) async {
    final reply = Completer<void>();
    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(MethodCall(method)),
      (_) => reply.complete(),
    );
    await reply.future;
  }

  test('forwards finite work begin and end to native service', () async {
    expect(await execution.begin(), isTrue);
    await execution.end();
    expect(calls, ['begin', 'end']);
  });

  test('native denial differs from unavailable native integration', () async {
    messenger.setMockMethodCallHandler(channel, (_) async => false);
    expect(await execution.begin(), isFalse);

    messenger.setMockMethodCallHandler(channel, (_) async {
      throw PlatformException(code: 'unavailable');
    });
    await expectLater(execution.begin(), throwsA(isA<PlatformException>()));
    await execution.end();

    messenger.setMockMethodCallHandler(channel, null);
    await expectLater(
      execution.begin(),
      throwsA(isA<MissingPluginException>()),
    );
    await execution.end();
  });

  test('broadcasts native expiration to all active work observers', () async {
    var first = 0;
    var second = 0;
    final firstSubscription = execution.expired.listen((_) => first++);
    final secondSubscription = execution.expired.listen((_) => second++);
    await emitNative('expired');
    expect(first, 1);
    expect(second, 1);
    await emitNative('unrelated');
    expect(first, 1);
    expect(second, 1);
    await firstSubscription.cancel();
    await secondSubscription.cancel();
  });

  test('dispose ends native work and prevents new assertions', () async {
    expect(await execution.begin(), isTrue);
    await execution.dispose();
    expect(await execution.begin(), isFalse);
    await execution.dispose();
    expect(calls, ['begin', 'end']);
    await expectLater(execution.expired, emitsDone);
  });
}
