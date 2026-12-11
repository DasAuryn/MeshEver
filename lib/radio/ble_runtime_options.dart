abstract final class BleRuntimeOptions {
  static const iosRestoreState = bool.fromEnvironment(
    'BLE_RESTORE_STATE',
    defaultValue: true,
  );
}
