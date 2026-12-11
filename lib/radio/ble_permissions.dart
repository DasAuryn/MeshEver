import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

Future<void> ensureBlePermissions() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  final granted = await const MethodChannel(
    'app.meshever/ble_permissions',
  ).invokeMethod<bool>('ensurePermissions');
  if (granted != true) {
    throw StateError(
      'Bluetooth-Zugriff fehlt. Bitte MeshEver in den Geräteeinstellungen erlauben.',
    );
  }
}
