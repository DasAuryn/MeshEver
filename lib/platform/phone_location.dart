import 'package:flutter/services.dart';

class PhonePosition {
  const PhonePosition({
    required this.latitude,
    required this.longitude,
    required this.approximate,
    this.altitudeMeters,
  });
  final double latitude;
  final double longitude;
  final double? altitudeMeters;
  final bool approximate;
}

class PhoneLocationException implements Exception {
  const PhoneLocationException(this.code);
  final String code;
}

abstract interface class PhoneLocationService {
  Future<PhonePosition> current({required bool approximate});
}

abstract interface class CancellablePhoneLocationService
    implements PhoneLocationService {
  Future<void> cancel();
}

/// A user-initiated snapshot, never an automatic location subscription.
class MethodChannelPhoneLocationService
    implements CancellablePhoneLocationService {
  const MethodChannelPhoneLocationService({
    MethodChannel channel = const MethodChannel('app.meshever/phone_location'),
  }) : _channel = channel;
  final MethodChannel _channel;

  @override
  Future<void> cancel() async {
    try {
      await _channel.invokeMethod<void>('cancel');
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }

  @override
  Future<PhonePosition> current({required bool approximate}) async {
    try {
      final result = await _channel.invokeMapMethod<String, Object?>(
        'current',
        {'approximate': approximate},
      );
      final latitude = result?['latitude'];
      final longitude = result?['longitude'];
      final reportedApproximate = result?['approximate'];
      if (latitude is! num ||
          longitude is! num ||
          reportedApproximate is! bool ||
          !latitude.isFinite ||
          !longitude.isFinite ||
          latitude.abs() > 90 ||
          longitude.abs() > 180) {
        throw const PhoneLocationException('unavailable');
      }
      final coarse = approximate || reportedApproximate;
      // Defense in depth: approximate coordinates are coarsened before any
      // caller can pass them to a radio, and never carry a precise altitude.
      double grid(num value) => (value * 50).round() / 50;
      final altitude = result?['altitudeMeters'];
      // Negative altitude is valid below sea level. Invalid or unrepresentable
      // heights are omitted so the UI can retain the radio's existing height.
      final usableAltitude =
          altitude is num &&
          altitude.isFinite &&
          altitude >= -2147483648 &&
          altitude <= 2147483647;
      return PhonePosition(
        latitude: coarse ? grid(latitude) : latitude.toDouble(),
        longitude: coarse ? grid(longitude) : longitude.toDouble(),
        altitudeMeters: !coarse && usableAltitude ? altitude.toDouble() : null,
        approximate: coarse,
      );
    } on MissingPluginException {
      throw const PhoneLocationException('unsupported');
    } on PlatformException catch (error) {
      throw PhoneLocationException(error.code);
    } on TypeError {
      throw const PhoneLocationException('unavailable');
    }
  }
}

class IosPhoneLocationService extends MethodChannelPhoneLocationService {
  const IosPhoneLocationService({super.channel});
}

class AndroidPhoneLocationService extends MethodChannelPhoneLocationService {
  const AndroidPhoneLocationService({super.channel});
}
