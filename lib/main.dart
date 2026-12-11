import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'app_controller.dart';
import 'bridge/bridge_preferences.dart';
import 'bridge/message_bridge.dart';
import 'chat/chat_preferences.dart';
import 'platform/background_execution.dart';
import 'radio/radio_preferences.dart';
import 'radio/radio_endpoint.dart';
import 'radio/ble_permissions.dart';
import 'radio/ble_runtime_options.dart';
import 'services/chat_notifications.dart';
import 'services/app_language.dart';
import 'ui/mesh_ever_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
    await FlutterBluePlus.setOptions(
      restoreState: BleRuntimeOptions.iosRestoreState,
    );
  }
  // BLE frames now include channel secrets and administrative identity data.
  // Disable the plugin's default packet logging before opening any radio.
  await FlutterBluePlus.setLogLevel(LogLevel.none);
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString(
      'third_party/meshtastic/LICENSE',
    );
    yield LicenseEntryWithLineBreaks([
      'Meshtastic protobuf definitions',
    ], license);
    final notice = await rootBundle.loadString(
      'third_party/material_icons/NOTICE',
    );
    final iconsLicense = await rootBundle.loadString(
      'third_party/material_icons/LICENSE',
    );
    yield LicenseEntryWithLineBreaks([
      'Material Icons',
    ], '$notice\n\n$iconsLicense');
  });
  final backgroundExecution = android
      ? AndroidBackgroundExecution()
      : IosBackgroundExecution();
  final controller = AppController(
    preferences: SharedRadioPreferences(),
    bridgePreferences: SharedBridgePreferences(),
    additionalBridgePreferences: [
      SharedBridgePreferences(key: 'meshEver.bridge.0-2.v1'),
      SharedBridgePreferences(key: 'meshEver.bridge.1-2.v1'),
    ],
    chatPreferences: SharedChatPreferences(),
    backgroundExecution: backgroundExecution,
    bridgeContentionDelay: MessageBridge.randomContentionDelay,
    notifications: android
        ? AndroidChatNotifications()
        : IosChatNotifications(),
  );
  // Start restoration without requiring a Flutter view or its first frame.
  final lifetime = _RadioLifetime(controller, backgroundExecution);
  unawaited(controller.initialize());
  final language = AppLanguage(preferences: SharedLanguagePreferences());
  await language.initialize();
  runApp(_AppLifetime(lifetime: lifetime, language: language));
}

class _AppLifetime extends StatefulWidget {
  const _AppLifetime({required this.lifetime, required this.language});
  final _RadioLifetime lifetime;
  final AppLanguage language;

  @override
  State<_AppLifetime> createState() => _AppLifetimeState();
}

class _AppLifetimeState extends State<_AppLifetime> {
  @override
  Widget build(BuildContext context) => MeshEverApp(
    controller: widget.lifetime.controller,
    language: widget.language,
  );

  @override
  void dispose() {
    widget.lifetime.dispose();
    widget.language.dispose();
    super.dispose();
  }
}

class _RadioLifetime with WidgetsBindingObserver {
  _RadioLifetime(this.controller, this.backgroundExecution) {
    WidgetsBinding.instance.addObserver(this);
    if (backgroundExecution is AndroidBackgroundExecution) {
      controller.addListener(_syncRadioService);
    }
    final state = WidgetsBinding.instance.lifecycleState;
    controller.setAppBackground(
      state != AppLifecycleState.resumed && state != AppLifecycleState.inactive,
    );
    if (backgroundExecution is AndroidBackgroundExecution) {
      unawaited(_observeAndroidAdapter());
    } else {
      _observeAdapter();
    }
  }

  void _observeAdapter() {
    if (_disposed || _adapter != null) return;
    _adapter = FlutterBluePlus.adapterState.listen((state) {
      if (state == BluetoothAdapterState.on) controller.retryConnections();
    }, onError: (Object _) {});
  }

  final AppController controller;
  final MethodChannelBackgroundExecution backgroundExecution;
  StreamSubscription<BluetoothAdapterState>? _adapter;
  bool _disposed = false;
  bool _radiosActive = false;
  Future<void> _serviceOperations = Future.value();

  Future<void> _observeAndroidAdapter() async {
    if (_disposed || _adapter != null) return;
    try {
      await ensureBlePermissions();
      _observeAdapter();
    } on Object {
      return;
    }
  }

  void _syncRadioService({bool force = false}) {
    final execution = backgroundExecution;
    if (execution is! AndroidBackgroundExecution) return;
    final active = controller.slots.any(
      (slot) =>
          slot.reconnectEnabled ||
          slot.busy ||
          const {
            RadioStatus.ready,
            RadioStatus.connecting,
            RadioStatus.configuring,
          }.contains(slot.endpoint.status),
    );
    if (!force && active == _radiosActive) return;
    _radiosActive = active;
    _serviceOperations = _serviceOperations
        .then((_) async {
          await execution.setRadiosActive(active);
        })
        .catchError((Object _) {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        if (backgroundExecution is AndroidBackgroundExecution) {
          unawaited(_observeAndroidAdapter());
        }
        _syncRadioService(force: true);
        controller.resumeConnections();
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        controller.setAppBackground(true);
      case AppLifecycleState.inactive:
        // iOS permission and pairing dialogs temporarily make the app inactive.
        break;
    }
  }

  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    controller.removeListener(_syncRadioService);
    unawaited(_adapter?.cancel());
    controller.dispose();
    unawaited(backgroundExecution.dispose());
  }
}
