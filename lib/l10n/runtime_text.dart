import 'app_localizations.dart';

/// Localizes app-owned runtime errors and status strings at presentation time.
///
/// Stored statuses remain canonical, so legacy history follows locale changes.
/// Never call this for message bodies, radio names or contact names. Unknown
/// text is returned verbatim; only explicit error/detail parameters recurse.
String localizeRuntimeText(String text, AppLocalizations l10n) =>
    _translate(text, l10n, 0) ?? text;

/// Presents an error without exposing plugin names, native error codes, stack
/// traces or other unrecognized diagnostics. Only app-owned messages and a
/// small set of recognizable transport failures reach the interface.
///
/// Use this at error presentation boundaries, never for messages or names.
String localizeRuntimeError(Object error, AppLocalizations l10n) =>
    _errorCapture(error.toString(), l10n, 0);

String? _translate(String text, AppLocalizations l10n, int depth) {
  if (depth > 16) return null;
  final exact = switch (text) {
    "Diese Positionsoption wird von Meshtastic nicht unterstützt." =>
      l10n.runtimePositionUnsupported,
    "Dieses Funkgerät meldet kein verfügbares GPS." =>
      l10n.runtimePositionGpsUnavailable,
    "Positionsintervalle und Mindestabstand müssen zwischen 0 und 4294967295 liegen." =>
      l10n.runtimePositionIntervalRange,
    "Die Höhe liegt außerhalb des gültigen Bereichs." =>
      l10n.runtimePositionAltitudeRange,
    "Für eine feste Position sind gültige Breiten- und Längengrade erforderlich." =>
      l10n.runtimePositionCoordinatesRequired,
    "Die lokale Position wurde vom Funkgerät nicht zurückgelesen." =>
      l10n.runtimePositionLocalReadbackMissing,
    "Die Positionsprüfung wurde durch die getrennte Verbindung beendet." =>
      l10n.runtimePositionCheckDisconnected,
    "Ungültige MeshCore-Positionskoordinaten." =>
      l10n.runtimeMeshCorePositionInvalid,
    "MeshCore Companion unterstützt diese Positionseinstellung nicht überprüfbar." =>
      l10n.runtimeMeshCorePositionUnsupported,
    "Feste MeshCore-Position benötigt Breiten- und Längengrad." =>
      l10n.runtimeMeshCorePositionCoordinatesRequired,
    "MeshCore hat keinen steuerbaren GPS-Empfänger gemeldet." =>
      l10n.runtimeMeshCoreGpsUnavailable,
    "Für eine feste MeshCore-Position muss Geräte-GPS ausgeschaltet sein." =>
      l10n.runtimeMeshCoreFixedPositionGpsOff,
    'Die Bridge erfordert auf beiden Geräten einen privaten Kanal mit eigenem Schlüssel.' =>
      l10n.bridgePrivateChannelsRequired,
    'Kanal ist öffentlich oder ungeprüft; Bridge angehalten.' =>
      l10n.bridgePrivacyChanged,
    'Bridge angehalten: Beide Kanäle müssen privat verschlüsselt sein.' =>
      l10n.bridgeSavedRequiresPrivate,
    'Bereits über eine Bridge weitergeleitet.' => l10n.bridgeAlreadyForwarded,
    'Andere Bridge bereits gehört; doppelte Weiterleitung verworfen.' =>
      l10n.bridgeOtherRelayHeard,
    'Ungültige MeshCore-Pfadkennung.' => l10n.runtimeMeshCoreInvalidPathHash,
    'Diese MeshCore-Firmware unterstützt keine überprüfbare Pfadkennung.' =>
      l10n.runtimeMeshCorePathHashUnsupported,
    'An Funkgerät übergeben' => l10n.runtimeLegacyHandoffComplete,
    'Vom Funkgerät angenommen' => l10n.runtimeLegacyRadioAccepted,
    "Empfangen" => l10n.runtimeReceived,
    "Empfangen via MQTT" => l10n.runtimeReceivedMqtt,
    "Verbindung geändert. Einstellungen erneut laden." =>
      l10n.runtimeSettingsConnectionChanged,
    "Gerät geändert. Einstellungen erneut laden." =>
      l10n.runtimeSettingsDeviceChanged,
    "Funkgerät für Einstellungen verbinden." => l10n.runtimeConnectForSettings,
    "Funkgerät ist beschäftigt. Bitte kurz warten." => l10n.runtimeRadioBusy,
    "Bridge angehalten: Die gespeicherten Geräte oder Kanäle sind nicht verfügbar." =>
      l10n.runtimeBridgeSavedUnavailable,
    "Dieses Funkgerät ist bereits dem anderen Platz zugeordnet." =>
      l10n.runtimeDeviceAlreadyAssigned,
    "Funkgerät ist noch nicht bereit." => l10n.runtimeRadioNotReady,
    "Wird an Funkgerät übergeben …" => l10n.runtimeHandoffPending,
    "Übergabe nicht bestätigt" => l10n.runtimeHandoffUnconfirmed,
    'Senden nicht bestätigt. Die Nachricht kann bereits übergeben worden sein. Kein automatischer Neuversand.' =>
      l10n.runtimeSendUnconfirmedNoDetails,
    'Ungültiger Nachrichtenbezug.' => l10n.runtimeReplyInvalid,
    "MeshCore-Verbindung wurde beendet." => l10n.runtimeMeshCoreConnectionEnded,
    "Bridge-Weiterleitung abgebrochen." => l10n.runtimeBridgeForwardCancelled,
    "MeshCore antwortet nicht; bitte erneut verbinden." =>
      l10n.runtimeMeshCoreResponseTimeout,
    "Ungültige MeshCore-LoRa-Einstellungen." => l10n.runtimeMeshCoreInvalidLora,
    "MeshCore-Kanalschlüssel müssen 16 Bytes lang sein." =>
      l10n.runtimeMeshCoreChannelKeyLength,
    "MeshCore benötigt einen vollständigen öffentlichen Schlüssel." =>
      l10n.runtimeMeshCoreFullPublicKey,
    "Ungültige MeshCore-Kontaktantwort." => l10n.runtimeMeshCoreInvalidContact,
    "Leere MeshCore-Antwort." => l10n.runtimeMeshCoreEmptyResponse,
    "Unvollständige oder unerwartete MeshCore-Antwort." =>
      l10n.runtimeMeshCoreUnexpectedResponse,
    "Nachricht darf nicht leer sein oder Nullzeichen enthalten." =>
      l10n.runtimeMessageEmptyOrNull,
    "MeshCore-Namen dürfen höchstens 31 UTF-8-Bytes und keine Nullzeichen enthalten." =>
      l10n.runtimeMeshCoreNameLength,
    "MeshCore-Kontaktspeicher ist voll. Neue Kontakte wurden nicht übernommen." =>
      l10n.runtimeMeshcoreContactsFull,
    "MeshCore-Kontaktpfad nicht bestätigt." ||
    "MeshCore-Kontaktpfad nicht bestätigt. Kontakt erneut laden." =>
      l10n.runtimeMeshcoreContactPathUnverified,
    "Kontaktpfade werden nicht unterstützt." =>
      l10n.runtimeContactPathUnsupported,
    "Zeitstempel liegt außerhalb des Protokollbereichs." =>
      l10n.runtimeTimestampOutOfRange,
    "MeshCore-Verbindung wurde geschlossen." =>
      l10n.runtimeMeshCoreConnectionClosed,
    "MeshCore-Verbindungsaufbau wurde abgebrochen." =>
      l10n.runtimeMeshCoreConnectCancelled,
    "Bluetooth-Verbindung zum MeshCore-Gerät unterbrochen." =>
      l10n.runtimeMeshCoreBluetoothLost,
    "Bluetooth-Dienste wurden geändert. Bitte erneut verbinden." =>
      l10n.runtimeBluetoothServicesChanged,
    "Dieses Gerät bietet keinen MeshCore-Companion-Dienst an." =>
      l10n.runtimeMeshCoreServiceMissing,
    "MeshCore-Bluetooth-Eigenschaften fehlen." =>
      l10n.runtimeMeshCoreCharacteristicsMissing,
    "Unvollständiger MeshCore-Kontaktlistenanfang." =>
      l10n.runtimeMeshCoreContactsStartIncomplete,
    "Unvollständiger MeshCore-Kontaktlistenabschluss." =>
      l10n.runtimeMeshCoreContactsEndIncomplete,
    "MeshCore hat einen unerwarteten Kanal zurückgegeben." =>
      l10n.runtimeMeshCoreUnexpectedChannel,
    "MeshCore ist noch nicht bereit." => l10n.runtimeMeshCoreNotReady,
    "MeshCore-Einstellungen werden bereits bearbeitet." =>
      l10n.runtimeMeshCoreSettingsAlreadyBusy,
    "Die Verbindung hat sich geändert. Bitte Einstellungen neu laden." =>
      l10n.runtimeSettingsReloadAfterConnectionChange,
    "MeshCore unterstützt keinen separaten Kurznamen." =>
      l10n.runtimeMeshCoreShortNameUnsupported,
    "Ungültiger MeshCore-Kanal." => l10n.runtimeMeshCoreInvalidChannel,
    "MeshCore unterscheidet nicht zwischen primären und sekundären Kanälen." =>
      l10n.runtimeMeshCoreChannelRolesUnsupported,
    "MeshCore verwendet Frequenz, Bandbreite, SF und Coding Rate." =>
      l10n.runtimeMeshCoreLoraFields,
    "MeshCore hat den bestehenden Wiederholungsmodus nicht gemeldet; LoRa-Änderung abgebrochen." =>
      l10n.runtimeMeshCoreRepeatUnknown,
    "MeshCore Companion bietet keine Liste von Admin-Public-Keys an." =>
      l10n.runtimeMeshCoreAdminKeysUnsupported,
    "MeshCore hat die Änderung nicht vollständig bestätigt. Bitte die neu gelesenen Einstellungen prüfen." =>
      l10n.runtimeMeshCoreReadbackMismatch,
    "Vom Funkgerät gespeichert und zurückgelesen." =>
      l10n.runtimeMeshCoreSettingsVerified,
    "MeshCore-Einstellungen werden bearbeitet. Bitte kurz warten." =>
      l10n.runtimeMeshCoreSettingsBusy,
    "MeshCore-Empfänger ist kein bekannter Kontakt." =>
      l10n.runtimeMeshCoreUnknownRecipient,
    "MeshCore-Empfänger ist anhand seines Schlüsselpräfixes nicht eindeutig." =>
      l10n.runtimeMeshCoreAmbiguousRecipient,
    "Dieser MeshCore-Kanal ist nicht eingerichtet." =>
      l10n.runtimeMeshCoreChannelNotConfigured,
    "Unvollständige MeshCore-Sendebestätigung." =>
      l10n.runtimeMeshCoreSendReceiptIncomplete,
    "Vom Funkgerät angenommen; Zustellung unbestätigt." =>
      l10n.runtimeMeshCoreHandoffAccepted,
    "Vom Funkgerät angenommen; Kanalnachrichten haben keine Empfangsbestätigung." =>
      l10n.runtimeMeshCoreChannelAccepted,
    "Vom Funkgerät angenommen; warte auf Empfangsbestätigung." =>
      l10n.runtimeMeshCoreDirectAccepted,
    "MeshCore-Gerät ist weiterhin über Bluetooth verbunden." =>
      l10n.runtimeMeshCoreStillConnected,
    "Geräteverbindung wurde beendet." => l10n.runtimeDeviceConnectionEnded,
    "Das Gerät hat die Einstellungsanfrage nicht bestätigt." =>
      l10n.runtimeSettingsRequestUnconfirmed,
    "Der Einstellungsauftrag konnte nicht rechtzeitig übertragen werden." =>
      l10n.runtimeSettingsSendTimeout,
    "Einstellungsanfrage wurde beendet." => l10n.runtimeSettingsRequestEnded,
    "Das Gerät hat die Einstellungsanfrage abgelehnt." =>
      l10n.runtimeSettingsRequestRejected,
    "Verbindung während der Geräteeinstellung getrennt." =>
      l10n.runtimeSettingsConnectionLost,
    "Meshtastic muss für Einstellungen verbunden sein." =>
      l10n.runtimeMeshtasticConnectForSettings,
    "Eine Einstellungsanfrage läuft bereits." =>
      l10n.runtimeSettingsRequestBusy,
    "Die Einstellungen gehören zu einer früheren Verbindung. Bitte neu laden." =>
      l10n.runtimeSettingsOldConnection,
    "Das Gerät hat abweichende Einstellungen zurückgegeben. Bitte neu laden." =>
      l10n.runtimeMeshtasticReadbackMismatch,
    "Vom Gerät erneut gelesen und bestätigt." =>
      l10n.runtimeMeshtasticSettingsVerified,
    "Verbindung nach dem Speicherauftrag getrennt. Das Gerät kann neu starten. Nach der Wiederverbindung neu laden, um die Übernahme zu prüfen." =>
      l10n.runtimeSettingsPendingReconnect,
    "Funkgerät wurde freigegeben." => l10n.runtimeRadioDisposed,
    "Verbindungsversuch wurde abgebrochen." => l10n.runtimeConnectCancelled,
    "Bluetooth-Verbindung getrennt." => l10n.runtimeBluetoothDisconnected,
    "Das Gerät hat keine eigene Node-ID geliefert." =>
      l10n.runtimeOwnNodeIdMissing,
    "Meshtastic ist noch nicht bereit." => l10n.runtimeMeshtasticNotReady,
    "Dieser Kanal ist am Gerät nicht aktiv." => l10n.runtimeChannelInactive,
    "Senden ist in der Funkkonfiguration deaktiviert." =>
      l10n.runtimeTransmitDisabled,
    "Das Funkgerät ist nicht sendebereit." => l10n.runtimeRadioNotSendReady,
    "Per Bluetooth an das Gerät übergeben" => l10n.runtimeBluetoothHandoff,
    "Zeitüberschreitung beim Laden der Gerätedaten." =>
      l10n.runtimeConfigurationTimeout,
    "Bluetooth-Verbindung konnte nicht vollständig beendet werden." =>
      l10n.runtimeBluetoothCleanupIncomplete,
    "Verbindung wurde zwischenzeitlich beendet." =>
      l10n.runtimeConnectionEndedMeanwhile,
    "Einstellungsauftrag wurde abgebrochen." =>
      l10n.runtimeSettingsCommandCancelled,
    "Ungültige Meshtastic Node-ID." => l10n.runtimeMeshtasticInvalidNodeId,
    "Primärkanal" => l10n.runtimePrimaryChannel,
    "Meshtastic hat Kanalplätze 0 bis 7." => l10n.runtimeMeshtasticChannelSlots,
    "Der Kanalschlüssel muss 0, 1, 16 oder 32 Bytes haben." =>
      l10n.runtimeMeshtasticChannelKeyLength,
    "Zuerst einen anderen Kanal als Primärkanal wählen." =>
      l10n.runtimeSelectAnotherPrimary,
    "Ungültige Region oder ungültiges Modem-Preset." =>
      l10n.runtimeInvalidRegionPreset,
    "Ungültige Bandbreite, Spreizfaktor oder Coderate." =>
      l10n.runtimeInvalidModulation,
    "Frequenzplatz, Sendeleistung oder Hop-Limit ist ungültig." =>
      l10n.runtimeInvalidFrequencyPowerHop,
    "Das Gerät liefert seine bestehende Geräteidentität nicht vollständig. Admin-Schlüssel können deshalb nicht sicher geändert werden." =>
      l10n.runtimeAdminIdentityIncomplete,
    "Bis zu drei Admin-Schlüssel mit jeweils 32 Bytes sind erlaubt." =>
      l10n.runtimeAdminKeyLimits,
    "Admin-Schlüssel dürfen nicht doppelt vorkommen." =>
      l10n.runtimeAdminKeysDuplicate,
    "Ein verwaltetes Gerät benötigt mindestens einen Admin-Schlüssel." =>
      l10n.runtimeManagedDeviceNeedsAdminKey,
    "Die Bluetooth-Dienste wurden geändert. Bitte neu verbinden." =>
      l10n.runtimeMeshtasticServicesChanged,
    "Meshtastic BLE-Dienst fehlt." => l10n.runtimeMeshtasticServiceMissing,
    "Meshtastic BLE-Dienst unterstützt kein Lesen/Schreiben." =>
      l10n.runtimeMeshtasticServiceReadWriteMissing,
    "BLE ist noch nicht bereit." => l10n.runtimeBleNotReady,
    "BLE-Paket ist zu groß." => l10n.runtimeBlePacketTooLarge,
    "Bluetooth-MTU ist für diese Nachricht zu klein." =>
      l10n.runtimeBluetoothMtuTooSmall,
    "Bluetooth-Verbindung wurde beendet." =>
      l10n.runtimeBluetoothConnectionEnded,
    "Bluetooth-Verbindungsversuch abgebrochen." =>
      l10n.runtimeBluetoothConnectCancelled,
    "Bluetooth-Verbindungsüberwachung beendet." =>
      l10n.runtimeBluetoothConnectionMonitorEnded,
    "Bluetooth ist nicht verfügbar oder nicht erlaubt." =>
      l10n.runtimeBluetoothUnavailableOrDenied,
    "Bluetooth-Adapterüberwachung beendet." =>
      l10n.runtimeBluetoothAdapterMonitorEnded,
    "Geräteeinstellungen nicht unterstützt." => l10n.runtimeSettingsUnsupported,
    "Bluetooth LE ist auf diesem Gerät nicht verfügbar." =>
      l10n.runtimeBluetoothLeUnsupported,
    "Bluetooth-Zugriff fehlt. Bitte MeshEver in den iOS-Einstellungen erlauben." ||
    "Bluetooth-Zugriff fehlt. Bitte MeshEver in den Geräteeinstellungen erlauben." =>
      l10n.runtimeBluetoothPermissionMissing,
    "Bitte Bluetooth in den iOS-Einstellungen einschalten." ||
    "Bitte Bluetooth in den Geräteeinstellungen einschalten." =>
      l10n.runtimeBluetoothEnable,
    "Bluetooth ist derzeit nicht verfügbar." =>
      l10n.runtimeBluetoothUnavailable,
    "Bluetooth-Freigabe wurde nicht abgeschlossen." =>
      l10n.runtimeBluetoothPermissionTimeout,
    "iOS-Hintergrundzeit abgelaufen; ausstehende Weiterleitung verworfen." ||
    "Hintergrundzeit abgelaufen; ausstehende Weiterleitung verworfen." =>
      l10n.runtimeIosBackgroundExpired,
    "Geräteauswahl geändert." => l10n.runtimeDeviceSelectionChanged,
    "Bridge vor Kanalwechsel anhalten." =>
      l10n.runtimeStopBridgeBeforeChannelChange,
    "Kanalauswahl geändert." => l10n.runtimeChannelSelectionChanged,
    "Zwei verbundene Geräte und gültige Kanäle erforderlich." =>
      l10n.runtimeBridgeRequiresDevicesChannels,
    "Bridge angehalten." => l10n.runtimeBridgeStopped,
    "Bluetooth-Wachzeit abgelaufen; ausstehende Weiterleitung verworfen." =>
      l10n.runtimeBluetoothWakeExpired,
    "Verbundenes Gerät geändert; Bridge angehalten." =>
      l10n.runtimeBridgeDeviceChanged,
    "Verbindung geändert; ausstehende Weiterleitung verworfen." =>
      l10n.runtimeBridgeConnectionChanged,
    "Nachrichtenempfang unterbrochen; ausstehende Weiterleitung verworfen." =>
      l10n.runtimeBridgeReceptionInterrupted,
    "Bereits über eine MeshEver-Bridge weitergeleitet." =>
      l10n.runtimeBridgeAlreadyForwarded,
    "Doppelte Nachricht." => l10n.runtimeDuplicateMessage,
    "Text mit Bridge-Kennung ist für das Zielgerät zu lang." =>
      l10n.runtimeBridgeTextTooLong,
    "Warteschlange für das Zielgerät ist voll." => l10n.runtimeBridgeQueueFull,
    "iOS hat keine zusätzliche Hintergrundzeit gewährt." ||
    "Das Betriebssystem hat keine zusätzliche Hintergrundzeit gewährt." =>
      l10n.runtimeIosBackgroundDenied,
    "Native iOS-Anbindung fehlt; App vollständig neu bauen." ||
    "Native Hintergrundanbindung fehlt; App vollständig neu bauen." =>
      l10n.runtimeBackgroundUnavailable,
    "Text ist nach Zieländerung zu lang." =>
      l10n.runtimeBridgeTextTooLongAfterChange,
    "Wird weitergeleitet." => l10n.runtimeBridgeForwarding,
    "An Zielgerät übergeben." => l10n.runtimeBridgeHandedOff,
    "Bridge beendet." => l10n.runtimeBridgeEnded,
    "Übergabe vor App-Neustart nicht bestätigt" =>
      l10n.runtimeHandoffBeforeRestartUnconfirmed,
    _ => null,
  };
  if (exact != null) return exact;

  // Split app-owned wrappers before interpreting Dart exception prefixes.
  final cleanup = _cleanupFailure.firstMatch(text);
  if (cleanup != null) {
    return l10n.runtimeErrorWithCleanupFailure(
      _errorCapture(cleanup.group(1)!, l10n, depth),
      _errorCapture(cleanup.group(2)!, l10n, depth),
    );
  }

  // Only app-owned enclosed messages can be returned from this catalog.
  final wrapped =
      _exceptionPrefix.firstMatch(text) ?? _timeoutPrefix.firstMatch(text);
  if (wrapped != null) {
    return _translate(wrapped.group(1)!, l10n, depth + 1);
  }

  for (final template in _templates) {
    final match = template.pattern.firstMatch(text);
    if (match == null) continue;
    try {
      return template.render(match, l10n, depth);
    } on FormatException {
      // A malformed numeric parameter is not an app-produced runtime message.
      return null;
    }
  }
  return null;
}

String _errorCapture(String text, AppLocalizations l10n, int depth) =>
    _translate(text, l10n, depth + 1) ?? _transportError(text, l10n);

String _transportError(String text, AppLocalizations l10n) {
  final message = text.toLowerCase();
  final bluetooth = _bluetoothError.hasMatch(message);
  if (bluetooth) {
    if (_bluetoothPermission.hasMatch(message)) {
      return l10n.runtimeBluetoothPermissionMissing;
    }
    if (_bluetoothOff.hasMatch(message)) return l10n.runtimeBluetoothEnable;
    if (_bluetoothPairing.hasMatch(message)) {
      return l10n.runtimeBluetoothPairingFailed;
    }
    if (_bluetoothDisconnected.hasMatch(message)) {
      return l10n.runtimeBluetoothDisconnected;
    }
    if (_bluetoothConnect.hasMatch(message) || _timedOut.hasMatch(message)) {
      return l10n.runtimeDeviceUnreachable;
    }
    return l10n.runtimeBluetoothFailed;
  }
  if (_timedOut.hasMatch(message)) return l10n.runtimeRequestTimedOut;
  return l10n.runtimeUnexpectedError;
}

String _deliveryError(String code, AppLocalizations l10n) => switch (code) {
  'NO_ROUTE' ||
  'NO_RESPONSE' ||
  'MAX_RETRANSMIT' => l10n.runtimeRecipientUnreachable,
  'PKI_FAILED' ||
  'PKI_UNKNOWN_PUBKEY' ||
  'PKI_SEND_FAIL_PUBLIC_KEY' ||
  'PKI_SEND_FAIL_PRIVATE_KEY' => l10n.runtimeMessageEncryptionFailed,
  'DUTY_CYCLE_LIMIT' || 'RATE_LIMIT_EXCEEDED' => l10n.runtimeRadioSendWait,
  _ => l10n.runtimeMessageRejected,
};

final _bluetoothError = RegExp(
  r'flutterblueplus|cberror\b|cberrordomain|cbatterrordomain|corebluetooth|bluetooth|ble[-_ ]',
);
final _bluetoothPermission = RegExp(
  r'permission|unauthorized|not authorized|not allowed',
);
final _bluetoothOff = RegExp(
  r'adapter.{0,12}(?:off|poweredoff)|powered[ _-]?off|bluetooth.{0,12}off',
);
final _bluetoothPairing = RegExp(
  r'pairing|bonding|insufficient authentication|insufficient encryption|pin (?:code|incorrect)|encryption.{0,15}(?:fail|timeout)',
);
final _bluetoothDisconnected = RegExp(
  r'device (?:is |not )?disconnected|device is not connected|connection (?:was )?lost|peripheral (?:is )?disconnected',
);
final _bluetoothConnect = RegExp(
  r'\bconnect\b|connection failed|failed to connect',
);
final _timedOut = RegExp(r'timeout|timed[ _-]?out|time[ _-]?out');

String _fieldLabel(String value, AppLocalizations l10n) => switch (value) {
  'Name' => l10n.runtimeNameLabel,
  'Kurzname' => l10n.runtimeShortNameLabel,
  'Kanalname' => l10n.runtimeChannelNameLabel,
  _ => l10n.runtimeNameLabel,
};

final _exceptionPrefix = RegExp(
  r'^(?:Bad state|Invalid argument(?:\(s\))?|FormatException|Unsupported operation|Exception|StateError|ArgumentError): ([\s\S]+)$',
);
final _timeoutPrefix = RegExp(
  r'^TimeoutException(?: after [0-9:.]+)?: ([\s\S]+)$',
);
final _cleanupFailure = RegExp(
  r'^([\s\S]+); Bluetooth konnte nicht getrennt werden: ([\s\S]+)$',
);

final _templates = <_RuntimeTemplate>[
  _RuntimeTemplate(
    RegExp(
      r'^Positionseinstellungen konnten nicht vollständig bestätigt werden; Änderungen können bereits wirksam sein\. Bitte neu laden\. ([\s\S]+)$',
    ),
    (match, l10n, depth) => l10n.runtimePositionSettingsUnverified(
      _errorCapture(match.group(1)!, l10n, depth),
    ),
  ),
  _RuntimeTemplate(
    RegExp(r'^Gespeicherter Kanal (-?\d+)$'),
    (match, l10n, depth) =>
        l10n.runtimeSavedChannel(int.parse(match.group(1)!)),
  ),
  _RuntimeTemplate(
    RegExp(r'^Kanal (-?\d+)$'),
    (match, l10n, depth) => l10n.runtimeChannel(int.parse(match.group(1)!)),
  ),
  _RuntimeTemplate(
    RegExp(r'^Nachrichtenempfang fehlgeschlagen: ([\s\S]+)$'),
    (match, l10n, depth) =>
        l10n.runtimeReceiveFailed(_errorCapture(match.group(1)!, l10n, depth)),
  ),
  _RuntimeTemplate(
    RegExp(r'^Chatverlauf konnte nicht geladen werden: ([\s\S]+)$'),
    (match, l10n, depth) =>
        l10n.runtimeChatLoadFailed(_errorCapture(match.group(1)!, l10n, depth)),
  ),
  _RuntimeTemplate(
    RegExp(r'^Chatverlauf konnte nicht gespeichert werden: ([\s\S]+)$'),
    (match, l10n, depth) =>
        l10n.runtimeChatSaveFailed(_errorCapture(match.group(1)!, l10n, depth)),
  ),
  _RuntimeTemplate(
    RegExp(r'^Bridge konnte nicht geladen werden: ([\s\S]+)$'),
    (match, l10n, depth) => l10n.runtimeBridgeLoadFailed(
      _errorCapture(match.group(1)!, l10n, depth),
    ),
  ),
  _RuntimeTemplate(
    RegExp(r'^Bridge konnte nicht gespeichert werden: ([\s\S]+)$'),
    (match, l10n, depth) => l10n.runtimeBridgeSaveFailed(
      _errorCapture(match.group(1)!, l10n, depth),
    ),
  ),
  _RuntimeTemplate(
    RegExp(
      r'^Gespeicherte Funkgeräte konnten nicht geladen werden: ([\s\S]+)$',
    ),
    (match, l10n, depth) => l10n.runtimeRadiosLoadFailed(
      _errorCapture(match.group(1)!, l10n, depth),
    ),
  ),
  _RuntimeTemplate(
    RegExp(r'^Funkgeräte konnten nicht gespeichert werden: ([\s\S]+)$'),
    (match, l10n, depth) => l10n.runtimeRadiosSaveFailed(
      _errorCapture(match.group(1)!, l10n, depth),
    ),
  ),
  _RuntimeTemplate(
    RegExp(r'^Protokollwechsel fehlgeschlagen: ([\s\S]+)$'),
    (match, l10n, depth) => l10n.runtimeProtocolChangeFailed(
      _errorCapture(match.group(1)!, l10n, depth),
    ),
  ),
  _RuntimeTemplate(
    RegExp(r'^Bluetooth\-Suche konnte nicht beendet werden: ([\s\S]+)$'),
    (match, l10n, depth) => l10n.runtimeBluetoothScanStopFailed(
      _errorCapture(match.group(1)!, l10n, depth),
    ),
  ),
  _RuntimeTemplate(
    RegExp(r'^Verbindung fehlgeschlagen: ([\s\S]+)$'),
    (match, l10n, depth) => l10n.runtimeConnectionFailed(
      _errorCapture(match.group(1)!, l10n, depth),
    ),
  ),
  _RuntimeTemplate(
    RegExp(r'^Trennen fehlgeschlagen: ([\s\S]+)$'),
    (match, l10n, depth) => l10n.runtimeDisconnectFailed(
      _errorCapture(match.group(1)!, l10n, depth),
    ),
  ),
  _RuntimeTemplate(
    RegExp(
      r'^Senden nicht bestätigt: ([\s\S]+)\. Die Nachricht kann bereits übergeben worden sein\. Kein automatischer Neuversand\.$',
    ),
    (match, l10n, depth) => l10n.runtimeSendUnconfirmed(
      _errorCapture(match.group(1)!, l10n, depth),
    ),
  ),
  _RuntimeTemplate(
    RegExp(r'^MeshCore hat den Befehl abgelehnt \(Code ([\s\S]+)\)\.$'),
    (match, l10n, depth) => l10n.runtimeCommandRejected,
  ),
  _RuntimeTemplate(
    RegExp(r'^Sendeleistung muss zwischen \-9 und (-?\d+) dBm liegen\.$'),
    (match, l10n, depth) =>
        l10n.runtimeTxPowerRange(int.parse(match.group(1)!)),
  ),
  _RuntimeTemplate(
    RegExp(r'^MeshCore erlaubt hier maximal (-?\d+) UTF\-8\-Bytes\.$'),
    (match, l10n, depth) =>
        l10n.runtimeMeshCoreTextLimit(int.parse(match.group(1)!)),
  ),
  _RuntimeTemplate(
    RegExp(r'^([\s\S]+); Bluetooth konnte nicht getrennt werden: ([\s\S]+)$'),
    (match, l10n, depth) => l10n.runtimeErrorWithCleanupFailure(
      _errorCapture(match.group(1)!, l10n, depth),
      _errorCapture(match.group(2)!, l10n, depth),
    ),
  ),
  _RuntimeTemplate(
    RegExp(
      r'^MeshCore\-Einstellungen konnten nicht vollständig geprüft werden; Änderungen können bereits wirksam sein\. Bitte neu laden\. ([\s\S]+)$',
    ),
    (match, l10n, depth) => l10n.runtimeMeshCoreSettingsUnverified(
      _errorCapture(match.group(1)!, l10n, depth),
    ),
  ),
  _RuntimeTemplate(
    RegExp(
      r'^Bluetooth erlaubt aktuell (-?\d+) Bytes je Befehl; bitte Nachricht kürzen oder erneut verbinden\.$',
    ),
    (match, l10n, depth) =>
        l10n.runtimeBluetoothCommandLimit(int.parse(match.group(1)!)),
  ),
  _RuntimeTemplate(
    RegExp(r'^Bluetooth konnte nicht getrennt werden: ([\s\S]+)$'),
    (match, l10n, depth) => l10n.runtimeBluetoothDisconnectFailed(
      _errorCapture(match.group(1)!, l10n, depth),
    ),
  ),
  _RuntimeTemplate(
    RegExp(r'^Geräteeinstellung abgelehnt: ([\s\S]+)\.$'),
    (match, l10n, depth) => l10n.runtimeSettingsRequestRejected,
  ),
  _RuntimeTemplate(
    RegExp(r'^Die Nachricht muss 1–(-?\d+) UTF\-8\-Bytes haben\.$'),
    (match, l10n, depth) => l10n.runtimeTextLength(int.parse(match.group(1)!)),
  ),
  _RuntimeTemplate(
    RegExp(r'^Senden fehlgeschlagen: ([\s\S]+)$'),
    (match, l10n, depth) =>
        l10n.runtimeSendFailed(_errorCapture(match.group(1)!, l10n, depth)),
  ),
  _RuntimeTemplate(
    RegExp(r'^Gerät hat Paket (-?\d+) abgelehnt \(Code (-?\d+)\)\.$'),
    (match, l10n, depth) => l10n.runtimeMessageRejected,
  ),
  _RuntimeTemplate(
    RegExp(r'^Funkzustellung fehlgeschlagen: ([\s\S]+)\.$'),
    (match, l10n, depth) => _deliveryError(match.group(1)!, l10n),
  ),
  _RuntimeTemplate(
    RegExp(r'^Bluetooth konnte nicht sauber getrennt werden: ([\s\S]+)$'),
    (match, l10n, depth) => l10n.runtimeBluetoothCleanupFailed(
      _errorCapture(match.group(1)!, l10n, depth),
    ),
  ),
  _RuntimeTemplate(
    RegExp(
      r'^([\s\S]+) muss (-?\d+)–(-?\d+) UTF\-8\-Bytes ohne Steuerzeichen haben\.$',
    ),
    (match, l10n, depth) => l10n.runtimeNameLength(
      _fieldLabel(match.group(1)!, l10n),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
    ),
  ),
  _RuntimeTemplate(
    RegExp(r'^BLE\-Charakteristik ([\s\S]+) fehlt\.$'),
    (match, l10n, depth) => l10n.runtimeBluetoothServiceIncomplete,
  ),
  _RuntimeTemplate(
    RegExp(r'^Bluetooth\-Suche fehlgeschlagen: ([\s\S]+)$'),
    (match, l10n, depth) => l10n.runtimeBluetoothScanFailed(
      _errorCapture(match.group(1)!, l10n, depth),
    ),
  ),
  _RuntimeTemplate(
    RegExp(r'^Bluetooth\-Status fehlgeschlagen: ([\s\S]+)$'),
    (match, l10n, depth) => l10n.runtimeBluetoothStatusFailed(
      _errorCapture(match.group(1)!, l10n, depth),
    ),
  ),
  _RuntimeTemplate(
    RegExp(
      r'^Bluetooth\-Wachzeit abgelaufen; ausstehende Weiterleitung verworfen\. ([\s\S]+)$',
    ),
    (match, l10n, depth) => l10n.runtimeBluetoothWakeExpiredReason(
      _errorCapture(match.group(1)!, l10n, depth),
    ),
  ),
  _RuntimeTemplate(
    RegExp(
      r'^Native (?:iOS\-Ausführung|Hintergrundausführung) fehlgeschlagen \(([\s\S]+)\)\.$',
    ),
    (match, l10n, depth) => l10n.runtimeBackgroundUnavailable,
  ),
  _RuntimeTemplate(
    RegExp(r'^Zusätzliche Hintergrundzeit fehlgeschlagen: ([\s\S]+)$'),
    (match, l10n, depth) => l10n.runtimeBackgroundTimeFailed(
      _errorCapture(match.group(1)!, l10n, depth),
    ),
  ),
  _RuntimeTemplate(
    RegExp(r'^Übergabe fehlgeschlagen: ([\s\S]+)$'),
    (match, l10n, depth) =>
        l10n.runtimeHandoffFailed(_errorCapture(match.group(1)!, l10n, depth)),
  ),
  _RuntimeTemplate(
    RegExp(r'^([\s\S]+) Laufende Übergabe nicht bestätigt\.$'),
    (match, l10n, depth) => l10n.runtimePendingHandoffUnconfirmed(
      _errorCapture(match.group(1)!, l10n, depth),
    ),
  ),
  _RuntimeTemplate(
    RegExp(
      r'^Benachrichtigungen konnten nicht aktualisiert werden: ([\s\S]+)$',
    ),
    (match, l10n, depth) => l10n.runtimeNotificationsUpdateFailed(
      _errorCapture(match.group(1)!, l10n, depth),
    ),
  ),
  _RuntimeTemplate(
    RegExp(r'^Benachrichtigung konnte nicht angezeigt werden: ([\s\S]+)$'),
    (match, l10n, depth) => l10n.runtimeNotificationShowFailed(
      _errorCapture(match.group(1)!, l10n, depth),
    ),
  ),
];

class _RuntimeTemplate {
  const _RuntimeTemplate(this.pattern, this.render);
  final RegExp pattern;
  final String Function(RegExpMatch match, AppLocalizations l10n, int depth)
  render;
}
