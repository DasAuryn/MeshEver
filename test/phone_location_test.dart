import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/platform/phone_location.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('test.meshever/phone_location');
  const service = IosPhoneLocationService(channel: channel);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;
  late Object? result;

  setUp(() {
    calls = [];
    result = {
      'latitude': 52.51712345,
      'longitude': -13.40567891,
      'altitudeMeters': -12.25,
      'approximate': false,
    };
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return result;
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('cancellation releases the native snapshot request', () async {
    await service.cancel();
    expect(calls.single.method, 'cancel');
  });

  test(
    'constructing service does not request a location or permission',
    () async {
      const another = IosPhoneLocationService(channel: channel);
      expect(another, isA<PhoneLocationService>());
      await Future<void>.delayed(Duration.zero);
      expect(calls, isEmpty);
    },
  );

  test(
    'explicit approximate request coarsens coordinates and drops exact height',
    () async {
      final position = await service.current(approximate: true);
      expect(calls.single.method, 'current');
      expect(calls.single.arguments, {'approximate': true});
      expect(position.latitude, 52.52);
      expect(position.longitude, -13.4);
      expect(position.altitudeMeters, isNull);
      expect(position.approximate, isTrue);
    },
  );

  test(
    'iOS reduced accuracy remains approximate after a precise request',
    () async {
      (result as Map<String, Object>)['approximate'] = true;
      final position = await service.current(approximate: false);
      expect(calls.single.arguments, {'approximate': false});
      expect(position.latitude, 52.52);
      expect(position.longitude, -13.4);
      expect(position.altitudeMeters, isNull);
      expect(position.approximate, isTrue);
    },
  );

  test(
    'precise coordinates and legitimate below-sea-level height are retained',
    () async {
      final position = await service.current(approximate: false);
      expect(position.latitude, 52.51712345);
      expect(position.longitude, -13.40567891);
      expect(position.altitudeMeters, -12.25);
      expect(position.approximate, isFalse);
    },
  );

  test(
    'zero coordinates and range edges are valid in either accuracy mode',
    () async {
      for (final coordinate in [(0, 0), (-90, -180), (90, 180)]) {
        result = {
          'latitude': coordinate.$1,
          'longitude': coordinate.$2,
          'approximate': false,
        };
        for (final approximate in [true, false]) {
          final position = await service.current(approximate: approximate);
          expect(position.latitude, coordinate.$1);
          expect(position.longitude, coordinate.$2);
        }
      }
    },
  );

  test(
    'invalid heights are omitted without rejecting usable coordinates',
    () async {
      for (final altitude in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
        -2147483649,
        2147483648,
        '42',
        null,
      ]) {
        result = {
          'latitude': 0,
          'longitude': 1,
          'altitudeMeters': altitude,
          'approximate': false,
        };
        final position = await service.current(approximate: false);
        expect(position.latitude, 0);
        expect(position.altitudeMeters, isNull, reason: '$altitude');
      }
    },
  );

  test(
    'nonfinite or out-of-range coordinates cannot become a radio draft',
    () async {
      for (final coordinate in [
        (double.nan, 0),
        (0, double.nan),
        (double.infinity, 0),
        (0, double.negativeInfinity),
        (90.00001, 0),
        (-90.00001, 0),
        (0, 180.00001),
        (0, -180.00001),
      ]) {
        result = {
          'latitude': coordinate.$1,
          'longitude': coordinate.$2,
          'approximate': false,
        };
        await expectLater(
          service.current(approximate: true),
          _error('unavailable'),
        );
      }
    },
  );

  test(
    'malformed native replies fail closed including missing accuracy state',
    () async {
      for (final malformed in [
        null,
        'invalid',
        [],
        <String, Object?>{},
        {'latitude': 1, 'longitude': 2},
        {'latitude': '1', 'longitude': 2, 'approximate': false},
        {'latitude': 1, 'longitude': 2, 'approximate': 0},
      ]) {
        result = malformed;
        await expectLater(
          service.current(approximate: false),
          _error('unavailable'),
        );
      }
    },
  );

  for (final code in [
    'denied',
    'restricted',
    'unavailable',
    'timeout',
    'busy',
  ]) {
    test(
      'native $code is exposed as a stable error without sensitive details',
      () async {
        messenger.setMockMethodCallHandler(channel, (_) async {
          throw PlatformException(
            code: code,
            message: 'Private native details',
            details: {'latitude': 52.51712345},
          );
        });
        await expectLater(service.current(approximate: true), _error(code));
      },
    );
  }

  test(
    'missing native implementation has an explicit unsupported result',
    () async {
      messenger.setMockMethodCallHandler(channel, null);
      await expectLater(
        service.current(approximate: true),
        _error('unsupported'),
      );
    },
  );

  test(
    'busy second request does not replace the pending first result',
    () async {
      final firstResult = Completer<Object?>();
      var requested = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (++requested > 1) throw PlatformException(code: 'busy');
        return firstResult.future;
      });
      final first = service.current(approximate: true);
      await expectLater(service.current(approximate: false), _error('busy'));
      firstResult.complete(result);
      final position = await first;
      expect(position.approximate, isTrue);
      expect(position.altitudeMeters, isNull);
      expect(position.latitude, 52.52);
    },
  );
}

Matcher _error(String code) => throwsA(
  isA<PhoneLocationException>().having((error) => error.code, 'code', code),
);
