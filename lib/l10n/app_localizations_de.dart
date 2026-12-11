// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get bleDiagnosticsTitle => 'BLE-Diagnose';

  @override
  String get bleDiagnosticsDescription =>
      'Hier siehst du die Verbindungsschritte und technische Fehler. Kopiere die Diagnose und sende sie an den Support.';

  @override
  String get bleDiagnosticsPrivacy =>
      'PIN, Schlüssel und Nachrichteninhalte werden nicht aufgezeichnet.';

  @override
  String get bleDiagnosticsEmpty =>
      'Noch kein Verbindungsversuch. Starte eine Verbindung mit diesem MeshCore-Gerät, um die Diagnose aufzuzeichnen.';

  @override
  String get bleDiagnosticsCopy => 'Diagnose kopieren';

  @override
  String get bleDiagnosticsCopied => 'BLE-Diagnose kopiert.';

  @override
  String get appSettings => 'Einstellungen';

  @override
  String get appLanguage => 'Sprache';

  @override
  String get appSystemLanguage => 'Systemsprache';

  @override
  String get appLanguageSaveFailed =>
      'Sprache konnte nicht gespeichert werden.';

  @override
  String get appSourceCode => 'Quellcode auf GitHub';

  @override
  String get appPrivacyPolicy => 'Datenschutz';

  @override
  String get appTerms => 'Nutzungsbedingungen';

  @override
  String get appLinkFailed => 'Der Link konnte nicht geöffnet werden.';

  @override
  String get appGpsNavigation =>
      'GPS & Position findest du unter Geräte → Zahnrad am verbundenen Gerät.';

  @override
  String get chatConversations => 'Gespräche';

  @override
  String get chatSearch => 'Suchen';

  @override
  String get chatSearchMessages => 'Nachricht oder Absender suchen';

  @override
  String get chatSearchConversations => 'Kanal, Name oder Nachricht suchen';

  @override
  String get chatNoSearchResults => 'Keine Treffer';

  @override
  String chatMessagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Nachrichten',
      one: '1 Nachricht',
      zero: 'Keine Nachrichten',
    );
    return '$_temp0';
  }

  @override
  String get chatNewConversation => 'Noch keine Nachrichten';

  @override
  String get chatConfirmed => 'Bestätigt';

  @override
  String get chatUnconfirmed => 'Nicht bestätigt';

  @override
  String chatSenderCount(String name, int count) {
    return '$name: $count';
  }

  @override
  String get chatClearSearch => 'Suche schließen';

  @override
  String chatConversationRadio(String slot) {
    return 'Gespräche · $slot';
  }

  @override
  String get chatSavedDirect => 'Direktchats';

  @override
  String get chatSenderCounts => 'Nachrichten nach Absender';

  @override
  String get bridgeAlreadyForwarded =>
      'Bereits über eine Bridge weitergeleitet.';

  @override
  String get bridgeOtherRelayHeard =>
      'Andere Bridge bereits gehört; doppelte Weiterleitung verworfen.';

  @override
  String get bridgePrivateChannelsHint =>
      'Die Bridge verbindet ausschließlich private Kanäle mit eigenem Schlüssel. Öffentliche und ungeprüfte Kanäle stehen nicht zur Auswahl.';

  @override
  String get bridgeNoPrivateChannel => 'Kein privater Kanal verfügbar';

  @override
  String get bridgePrivateChannelsRequired =>
      'Die Bridge erfordert auf beiden Geräten einen privaten Kanal mit eigenem Schlüssel.';

  @override
  String get bridgePrivacyChanged =>
      'Kanal ist öffentlich oder ungeprüft; Bridge angehalten.';

  @override
  String get bridgeSavedRequiresPrivate =>
      'Bridge angehalten: Beide Kanäle müssen privat verschlüsselt sein.';

  @override
  String get corePrimaryChannel => 'Primary Channel';

  @override
  String coreChannel(int index) {
    return 'Kanal $index';
  }

  @override
  String coreSavedChannel(int index) {
    return 'Gespeicherter Kanal $index';
  }

  @override
  String get homeConnectedRadios => 'Verbundene Funkgeräte';

  @override
  String get homeAbout => 'Über MeshEver';

  @override
  String get homeAboutDescription => 'Meshtastic und MeshCore über Bluetooth.';

  @override
  String get homeDevices => 'Geräte';

  @override
  String get homeNodes => 'Knoten';

  @override
  String get homeChat => 'Chat';

  @override
  String get homeBridge => 'Bridge';

  @override
  String get homeMap => 'Karte';

  @override
  String get homeConnectionsEyebrow => 'DEINE VERBINDUNGEN';

  @override
  String get homeConnectionsTitle => 'Deine Funkgeräte.\nEin gemeinsamer Chat.';

  @override
  String get homeConnectionsIntro =>
      'Verbinde bis zu drei Meshtastic- oder MeshCore-Funkgeräte gleichzeitig. Alle Funktionen sind kostenlos.';

  @override
  String get homeBluetoothHint =>
      'Bluetooth am Smartphone und am Funkgerät aktivieren. Jedes Gerät belegt einen eigenen Platz.';

  @override
  String get homeReadyToConnect => 'Bereit zum Verbinden';

  @override
  String get homeChannels => 'Kanäle';

  @override
  String get homeOpenChat => 'Chat öffnen';

  @override
  String get homeDeviceSettings => 'Geräteeinstellungen';

  @override
  String get homeDisconnect => 'Verbindung trennen';

  @override
  String get homeConnectingButton => 'Verbinde …';

  @override
  String get homeConnectDevice => 'Gerät verbinden';

  @override
  String get homeReconnect => 'Erneut verbinden';

  @override
  String get homeStopReconnect => 'Wiederverbinden stoppen';

  @override
  String get homeChooseOtherDevice => 'Anderes Gerät auswählen';

  @override
  String get homeBridgeRestoring => 'Bridge wird wiederhergestellt';

  @override
  String get homeBridgeOff => 'Bridge ausgeschaltet';

  @override
  String get homeBridgeActive => 'Bridge aktiv · A ↔ B';

  @override
  String get homeBridgeWaiting => 'Warte auf beide Funkgeräte';

  @override
  String get homeBridgeEyebrow => 'DEINE BRIDGE';

  @override
  String get homeBridgeTitle => 'Zwei Netze.\nIn beide Richtungen.';

  @override
  String get homeBridgeIntro =>
      'Neue Nachrichten werden zwischen den ausgewählten privaten Kanälen der beiden Funkgeräte weitergeleitet.';

  @override
  String get homeBridgeConnectHint =>
      'Verbinde beide Funkgeräte, um die Bridge zu starten.';

  @override
  String get homeGoToDevices => 'Zu den Geräten';

  @override
  String get homeBridgeEditHint =>
      'Zum Ändern der Kanäle die Bridge ausschalten.';

  @override
  String get homeBridgeBackgroundHint =>
      'Die Bridge bleibt auch im Hintergrund und bei gesperrtem Bildschirm aktiv. Nach manuellem Beenden im App-Umschalter öffne MeshEver erneut. Die Herkunft wird ergänzt; zu lange Texte, Direktnachrichten und MQTT-Nachrichten werden nicht weitergeleitet.';

  @override
  String get homeBridgeTimeHint =>
      'Das Betriebssystem kann die Hintergrundausführung begrenzen. Ausgelassene und nicht bestätigte Übergaben erscheinen im Verlauf; es gibt keinen automatischen Neuversand.';

  @override
  String get homeDropped => 'Ausgelassen';

  @override
  String get homeBridgeHistoryEyebrow => 'LETZTE WEITERLEITUNGEN';

  @override
  String get homeBridgeHistoryEmpty =>
      'Hier erscheinen die nächsten Weiterleitungen und ausgelassenen Nachrichten.';

  @override
  String get homeHandoffComplete => 'An Funkgerät übergeben';

  @override
  String get homeHandoffFailed => 'Übergabe fehlgeschlagen';

  @override
  String get homeNotConnected => 'Nicht verbunden';

  @override
  String get homeChannel => 'Kanal';

  @override
  String get homeNoChannelAvailable => 'Kein Kanal verfügbar';

  @override
  String get homeSearchNodes => 'Name oder Knoten-ID suchen';

  @override
  String get homeNoMatch => 'Kein Treffer';

  @override
  String get homeNoNodes => 'Noch keine Knoten';

  @override
  String get homeNodeSearchHint =>
      'Versuche einen anderen Namen oder eine Knoten-ID.';

  @override
  String get homeKnownNodesHint =>
      'Hier erscheinen die bekannten Knoten deines Funkgeräts.';

  @override
  String get homeNoChannelYet => 'Noch kein Kanal';

  @override
  String get homeDirectMessage => 'Direktnachricht';

  @override
  String get homeBackToChannels => 'Zurück zu den Kanälen';

  @override
  String get homeOfflineHistory =>
      'Gespeicherter Verlauf · Zum Senden Gerät verbinden';

  @override
  String get homeSavedDirectChats => 'Gespeicherte Direktunterhaltungen';

  @override
  String get homeFirstMessageTitle => 'Platz für deine erste Nachricht';

  @override
  String get homeSelectSavedChatHint =>
      'Wähle eine Unterhaltung, um ihre gespeicherten Nachrichten zu lesen.';

  @override
  String get homeChannelMessagesHint =>
      'Neue Nachrichten im gewählten Kanal erscheinen hier.';

  @override
  String get homeChooseDirectChat => 'Direktunterhaltung auswählen';

  @override
  String get homeMessagePlaceholder => 'Nachricht schreiben …';

  @override
  String get homeDeviceNotConnected => 'Gerät nicht verbunden';

  @override
  String get homeSendMessage => 'Nachricht senden';

  @override
  String get homeChooseRadio => 'Funkgerät auswählen';

  @override
  String get homePairingHint =>
      'Lass dein Funkgerät eingeschaltet und in der Nähe. Eine PIN-Abfrage erfolgt bei Bedarf über das Betriebssystem.';

  @override
  String get homeScanning => 'Suche läuft …';

  @override
  String get homeNearbyDevices => 'Geräte in der Nähe';

  @override
  String get homeScanAgain => 'Erneut suchen';

  @override
  String get homeNoRadioFound => 'Noch kein Funkgerät gefunden';

  @override
  String get homeScanEmptyHint =>
      'Prüfe, ob Bluetooth am Funkgerät aktiv ist und es nicht bereits mit einer anderen App verbunden ist.';

  @override
  String get homeAlreadyAssigned => 'Bereits einem Gerät zugeordnet';

  @override
  String get homeUnknownProtocol => 'Protokoll unbekannt';

  @override
  String get homeNodeIdEyebrow => 'KNOTEN-ID';

  @override
  String get homeYourConnectedRadio => 'Dein verbundenes Funkgerät';

  @override
  String get homePositionEyebrow => 'POSITION';

  @override
  String get homeClose => 'Schließen';

  @override
  String get homeMessageAction => 'Nachricht';

  @override
  String get homeDismissNotice => 'Hinweis schließen';

  @override
  String get homeRestoringConnection => 'Verbindung wird wiederhergestellt …';

  @override
  String get homeWaitingRadio => 'Warte auf Funkgerät …';

  @override
  String get homeConnectedBluetooth => 'Über Bluetooth verbunden';

  @override
  String get homeChooseNearbyRadio => 'Wähle ein Funkgerät in deiner Nähe.';

  @override
  String get homeSavedRadioConnecting =>
      'Gespeichertes Funkgerät wird erneut verbunden.';

  @override
  String get homeAutoReconnectHint =>
      'Wird automatisch erneut verbunden, sobald es erreichbar ist.';

  @override
  String get homeSavedRadioHint =>
      'Gespeichertes Funkgerät. Du kannst es direkt wieder verbinden.';

  @override
  String get homeConnectionStarting => 'Verbindung wird aufgebaut …';

  @override
  String get homeDeviceSyncing => 'Gerät wird synchronisiert …';

  @override
  String get homeConnected => 'Verbunden';

  @override
  String get homeConnectionError => 'Verbindungsfehler';

  @override
  String get homeLastSeenUnknown => 'Zuletzt gesehen: unbekannt';

  @override
  String get homeLastSeenNow => 'Gerade eben gesehen';

  @override
  String homeDeviceSlot(String slot) {
    return '$slot';
  }

  @override
  String homeDeviceProtocol(String slot, String protocol) {
    return '$slot · $protocol';
  }

  @override
  String homeScannerEyebrow(String slot, String protocol) {
    return '$slot · $protocol';
  }

  @override
  String homeConnectForNodes(String slot) {
    return 'Verbinde $slot, um seine Knoten zu sehen.';
  }

  @override
  String homeYourRadioId(String id) {
    return 'Dein Funkgerät · $id';
  }

  @override
  String homeMessageTo(String name) {
    return 'Nachricht an $name';
  }

  @override
  String homeConversationHint(String name) {
    return 'Dein Gespräch mit $name beginnt hier.';
  }

  @override
  String homeConnectForMessages(String slot) {
    return 'Verbinde $slot, um Nachrichten zu empfangen und zu senden.';
  }

  @override
  String homeViaRadio(String slot, String protocol) {
    return 'Über $slot · $protocol';
  }

  @override
  String homeByteCount(int count, int limit) {
    return '$count/$limit Bytes';
  }

  @override
  String homeSavedChatId(String id) {
    return '$id · Gespeicherter Chat';
  }

  @override
  String homeLastSeenMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Vor $count Min. gesehen',
      one: 'Vor $count Min. gesehen',
    );
    return '$_temp0';
  }

  @override
  String homeLastSeenHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Vor $count Std. gesehen',
      one: 'Vor $count Std. gesehen',
    );
    return '$_temp0';
  }

  @override
  String homeLastSeenDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Vor $count Tagen gesehen',
      one: 'Vor $count Tag gesehen',
    );
    return '$_temp0';
  }

  @override
  String homeRadioScanDetails(String protocol, int rssi) {
    return '$protocol · $rssi dBm';
  }

  @override
  String homeRadioScanMismatch(String protocol, int rssi) {
    return '$protocol · $rssi dBm\nAnderes Protokoll ausgewählt';
  }

  @override
  String get homeYou => 'Du';

  @override
  String get bridgeRoutesIntro =>
      'Wähle die Verbindungen, die Nachrichten austauschen sollen. Jede Bridge funktioniert in beide Richtungen.';

  @override
  String nodeDetailsProtocol(String protocol) {
    return 'Protokoll: $protocol';
  }

  @override
  String nodeDetailsRadio(String name) {
    return 'Funkgerät: $name';
  }

  @override
  String nodeDetailsLastSeen(String time) {
    return 'Zuletzt gesehen: $time';
  }

  @override
  String get nodeDetailsPositionUnknown =>
      'Keine GPS-Position für diesen Knoten bekannt.';

  @override
  String mapDeviceNodeCount(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name · $count Knoten',
      one: '$name · 1 Knoten',
    );
    return '$_temp0';
  }

  @override
  String get nodeDetailsUnknownId => 'Keine Knotenkennung in dieser Nachricht.';

  @override
  String get notificationsTitle => 'Neue Nachrichten melden';

  @override
  String get notificationsSubtitle =>
      'Mitteilungen mit Absender und Nachrichtentext anzeigen.';

  @override
  String get notificationsPermissionDenied =>
      'Mitteilungen sind deaktiviert. Erlaube sie in den Geräteeinstellungen für MeshEver.';

  @override
  String get notificationsBusy => 'Berechtigung wird geprüft …';

  @override
  String get notificationsBackgroundHint =>
      'Benachrichtigungen erscheinen nur, wenn die App eine neue Nachricht vom verbundenen Funkgerät empfängt.';

  @override
  String get runtimePositionUnsupported =>
      'Diese Positionsoption wird von Meshtastic nicht unterstützt.';

  @override
  String get runtimePositionGpsUnavailable =>
      'Dieses Funkgerät meldet kein verfügbares GPS.';

  @override
  String get runtimePositionIntervalRange =>
      'Positionsintervalle und Mindestabstand müssen zwischen 0 und 4294967295 liegen.';

  @override
  String get runtimePositionAltitudeRange =>
      'Die Höhe liegt außerhalb des gültigen Bereichs.';

  @override
  String get runtimePositionCoordinatesRequired =>
      'Für eine feste Position sind gültige Breiten- und Längengrade erforderlich.';

  @override
  String get runtimePositionLocalReadbackMissing =>
      'Die lokale Position wurde vom Funkgerät nicht zurückgelesen.';

  @override
  String get runtimePositionCheckDisconnected =>
      'Die Positionsprüfung wurde durch die getrennte Verbindung beendet.';

  @override
  String get runtimeMeshCorePositionInvalid =>
      'Ungültige MeshCore-Positionskoordinaten.';

  @override
  String get runtimeMeshCorePositionUnsupported =>
      'MeshCore Companion unterstützt diese Positionseinstellung nicht überprüfbar.';

  @override
  String get runtimeMeshCorePositionCoordinatesRequired =>
      'Feste MeshCore-Position benötigt Breiten- und Längengrad.';

  @override
  String get runtimeMeshCoreGpsUnavailable =>
      'MeshCore hat keinen steuerbaren GPS-Empfänger gemeldet.';

  @override
  String get runtimeMeshCoreFixedPositionGpsOff =>
      'Für eine feste MeshCore-Position muss Geräte-GPS ausgeschaltet sein.';

  @override
  String runtimePositionSettingsUnverified(String error) {
    return 'Positionseinstellungen konnten nicht vollständig bestätigt werden; Änderungen können bereits wirksam sein. Bitte neu laden. $error';
  }

  @override
  String get positionTitle => 'GPS & Position';

  @override
  String get positionDraftHelp =>
      'Änderungen gelten erst nach dem Speichern auf dem Funkgerät.';

  @override
  String get positionGpsEnabled => 'Geräte-GPS aktivieren';

  @override
  String get positionGpsUnavailable =>
      'Das Funkgerät meldet kein steuerbares GPS.';

  @override
  String get positionFixed => 'Feste Position verwenden';

  @override
  String get positionFixedHelp =>
      'Eine feste Position ersetzt die laufende Geräte-GPS-Position.';

  @override
  String get positionLatitude => 'Breitengrad';

  @override
  String get positionLongitude => 'Längengrad';

  @override
  String get positionAltitude => 'Höhe in Metern (optional)';

  @override
  String get positionAltitudeHelp =>
      'Leer lassen, um die gespeicherte Höhe zu behalten.';

  @override
  String get positionSmart => 'Smart Position aktivieren';

  @override
  String get positionSmartHelp =>
      'Das Funkgerät berücksichtigt Bewegung und Mindestabstand bei Positionsmeldungen.';

  @override
  String get positionMinimumDistance => 'Mindestabstand in Metern';

  @override
  String get positionMinimumInterval => 'Mindestintervall in Sekunden';

  @override
  String get positionBroadcastInterval => 'Positionsintervall in Sekunden';

  @override
  String get positionGpsInterval => 'GPS-Abfrageintervall in Sekunden';

  @override
  String get positionDefaultHelp => '0 verwendet den Gerätestandard.';

  @override
  String get positionShare => 'Position in MeshCore-Announce teilen';

  @override
  String get positionShareHelp =>
      'Steuert die Positionsangabe bei künftigen Announce-Nachrichten. Speichern sendet kein Announce.';

  @override
  String get positionSave => 'Position speichern';

  @override
  String get positionSaveBroadcastHelp =>
      'Das Speichern einer festen Meshtastic-Position kann sofort eine Positionsmeldung senden.';

  @override
  String get positionPhoneTitle => 'Smartphone-Position übernehmen';

  @override
  String get positionPhoneHelp =>
      'Einmalig abfragen und als feste Position vormerken. Keine laufende Ortung; erst Speichern überträgt den Entwurf ans Funkgerät.';

  @override
  String get positionPhoneAccuracy => 'Genauigkeit';

  @override
  String get positionApproximate => 'Ungefähr';

  @override
  String get positionPrecise => 'Genau';

  @override
  String get positionPhoneLoading => 'Smartphone-Position wird abgerufen …';

  @override
  String get positionPhoneApproximateDraft =>
      'Ungefähre Position übernommen. Zum Übertragen auf das Funkgerät bitte speichern.';

  @override
  String get positionPhonePreciseDraft =>
      'Genaue Position übernommen. Zum Übertragen auf das Funkgerät bitte speichern.';

  @override
  String get positionPhonePermissionDenied =>
      'Standortzugriff ist nicht erlaubt. Bitte in den Geräteeinstellungen für MeshEver freigeben.';

  @override
  String get positionPhoneDisabled =>
      'Die Ortungsdienste des Smartphones sind deaktiviert.';

  @override
  String get positionPhonePrecisionDenied =>
      'Eine genaue Position ist nicht freigegeben. Bitte „Ungefähr“ wählen oder die genaue Ortung in den Geräteeinstellungen erlauben.';

  @override
  String get positionPhoneUnavailable =>
      'Die Smartphone-Position ist gerade nicht verfügbar. Bitte erneut versuchen.';

  @override
  String get positionPhoneTimeout =>
      'Die Standortabfrage hat zu lange gedauert. Bitte erneut versuchen.';

  @override
  String get positionPhoneUnsupported =>
      'Die Positionsübernahme ist auf diesem Gerät nicht verfügbar.';

  @override
  String get runtimeReceived => 'Empfangen';

  @override
  String get runtimeReceivedMqtt => 'Empfangen via MQTT';

  @override
  String get runtimeSettingsConnectionChanged =>
      'Verbindung geändert. Einstellungen erneut laden.';

  @override
  String get runtimeSettingsDeviceChanged =>
      'Gerät geändert. Einstellungen erneut laden.';

  @override
  String get runtimeConnectForSettings =>
      'Funkgerät für Einstellungen verbinden.';

  @override
  String get runtimeRadioBusy =>
      'Funkgerät ist beschäftigt. Bitte kurz warten.';

  @override
  String get runtimeBridgeSavedUnavailable =>
      'Bridge angehalten: Die gespeicherten Geräte oder Kanäle sind nicht verfügbar.';

  @override
  String get runtimeDeviceAlreadyAssigned =>
      'Dieses Funkgerät ist bereits dem anderen Platz zugeordnet.';

  @override
  String get runtimeRadioNotReady => 'Funkgerät ist noch nicht bereit.';

  @override
  String get runtimeHandoffPending => 'Wird an Funkgerät übergeben …';

  @override
  String get runtimeHandoffUnconfirmed => 'Übergabe nicht bestätigt';

  @override
  String get runtimeMeshCoreConnectionEnded =>
      'MeshCore-Verbindung wurde beendet.';

  @override
  String get runtimeBridgeForwardCancelled =>
      'Bridge-Weiterleitung abgebrochen.';

  @override
  String get runtimeMeshCoreResponseTimeout =>
      'MeshCore antwortet nicht; bitte erneut verbinden.';

  @override
  String get runtimeMeshCoreInvalidLora =>
      'Ungültige MeshCore-LoRa-Einstellungen.';

  @override
  String get runtimeMeshCoreChannelKeyLength =>
      'MeshCore-Kanalschlüssel müssen 16 Bytes lang sein.';

  @override
  String get runtimeMeshCoreFullPublicKey =>
      'MeshCore benötigt einen vollständigen öffentlichen Schlüssel.';

  @override
  String get runtimeMeshCoreInvalidContact =>
      'Ungültige MeshCore-Kontaktantwort.';

  @override
  String get runtimeMeshCoreEmptyResponse => 'Leere MeshCore-Antwort.';

  @override
  String get runtimeMeshCoreUnexpectedResponse =>
      'Unvollständige oder unerwartete MeshCore-Antwort.';

  @override
  String get runtimeMessageEmptyOrNull =>
      'Nachricht darf nicht leer sein oder Nullzeichen enthalten.';

  @override
  String get runtimeMeshCoreNameLength =>
      'MeshCore-Namen dürfen höchstens 31 UTF-8-Bytes und keine Nullzeichen enthalten.';

  @override
  String get runtimeTimestampOutOfRange =>
      'Zeitstempel liegt außerhalb des Protokollbereichs.';

  @override
  String get runtimeMeshCoreConnectionClosed =>
      'MeshCore-Verbindung wurde geschlossen.';

  @override
  String get runtimeMeshCoreConnectCancelled =>
      'MeshCore-Verbindungsaufbau wurde abgebrochen.';

  @override
  String get runtimeMeshCoreBluetoothLost =>
      'Bluetooth-Verbindung zum MeshCore-Gerät unterbrochen.';

  @override
  String get runtimeBluetoothServicesChanged =>
      'Bluetooth-Dienste wurden geändert. Bitte erneut verbinden.';

  @override
  String get runtimeMeshCoreServiceMissing =>
      'Dieses Gerät bietet keinen MeshCore-Companion-Dienst an.';

  @override
  String get runtimeMeshCoreCharacteristicsMissing =>
      'MeshCore-Bluetooth-Eigenschaften fehlen.';

  @override
  String get runtimeMeshCoreContactsStartIncomplete =>
      'Unvollständiger MeshCore-Kontaktlistenanfang.';

  @override
  String get runtimeMeshCoreContactsEndIncomplete =>
      'Unvollständiger MeshCore-Kontaktlistenabschluss.';

  @override
  String get runtimeMeshCoreUnexpectedChannel =>
      'MeshCore hat einen unerwarteten Kanal zurückgegeben.';

  @override
  String get runtimeMeshCoreNotReady => 'MeshCore ist noch nicht bereit.';

  @override
  String get runtimeMeshCoreSettingsAlreadyBusy =>
      'MeshCore-Einstellungen werden bereits bearbeitet.';

  @override
  String get runtimeSettingsReloadAfterConnectionChange =>
      'Die Verbindung hat sich geändert. Bitte Einstellungen neu laden.';

  @override
  String get runtimeMeshCoreShortNameUnsupported =>
      'MeshCore unterstützt keinen separaten Kurznamen.';

  @override
  String get runtimeMeshCoreInvalidChannel => 'Ungültiger MeshCore-Kanal.';

  @override
  String get runtimeMeshCoreChannelRolesUnsupported =>
      'MeshCore unterscheidet nicht zwischen primären und sekundären Kanälen.';

  @override
  String get runtimeMeshCoreLoraFields =>
      'MeshCore verwendet Frequenz, Bandbreite, SF und Coding Rate.';

  @override
  String get runtimeMeshCoreRepeatUnknown =>
      'MeshCore hat den bestehenden Wiederholungsmodus nicht gemeldet; LoRa-Änderung abgebrochen.';

  @override
  String get runtimeMeshCoreAdminKeysUnsupported =>
      'MeshCore Companion bietet keine Liste von Admin-Public-Keys an.';

  @override
  String get runtimeMeshCoreReadbackMismatch =>
      'MeshCore hat die Änderung nicht vollständig bestätigt. Bitte die neu gelesenen Einstellungen prüfen.';

  @override
  String get runtimeMeshCoreSettingsVerified =>
      'Vom Funkgerät gespeichert und zurückgelesen.';

  @override
  String get runtimeMeshCoreSettingsBusy =>
      'MeshCore-Einstellungen werden bearbeitet. Bitte kurz warten.';

  @override
  String get runtimeMeshCoreUnknownRecipient =>
      'MeshCore-Empfänger ist kein bekannter Kontakt.';

  @override
  String get runtimeMeshCoreAmbiguousRecipient =>
      'MeshCore-Empfänger ist anhand seines Schlüsselpräfixes nicht eindeutig.';

  @override
  String get runtimeMeshCoreChannelNotConfigured =>
      'Dieser MeshCore-Kanal ist nicht eingerichtet.';

  @override
  String get runtimeMeshCoreSendReceiptIncomplete =>
      'Unvollständige MeshCore-Sendebestätigung.';

  @override
  String get runtimeMeshCoreHandoffAccepted =>
      'Vom Funkgerät angenommen; Zustellung unbestätigt.';

  @override
  String get runtimeMeshCoreStillConnected =>
      'MeshCore-Gerät ist weiterhin über Bluetooth verbunden.';

  @override
  String get runtimeDeviceConnectionEnded => 'Geräteverbindung wurde beendet.';

  @override
  String get runtimeSettingsRequestUnconfirmed =>
      'Das Gerät hat die Einstellungsanfrage nicht bestätigt.';

  @override
  String get runtimeSettingsSendTimeout =>
      'Der Einstellungsauftrag konnte nicht rechtzeitig übertragen werden.';

  @override
  String get runtimeSettingsRequestEnded =>
      'Einstellungsanfrage wurde beendet.';

  @override
  String get runtimeSettingsRequestRejected =>
      'Das Gerät hat die Einstellungsanfrage abgelehnt.';

  @override
  String get runtimeSettingsConnectionLost =>
      'Verbindung während der Geräteeinstellung getrennt.';

  @override
  String get runtimeMeshtasticConnectForSettings =>
      'Meshtastic muss für Einstellungen verbunden sein.';

  @override
  String get runtimeSettingsRequestBusy =>
      'Eine Einstellungsanfrage läuft bereits.';

  @override
  String get runtimeSettingsOldConnection =>
      'Die Einstellungen gehören zu einer früheren Verbindung. Bitte neu laden.';

  @override
  String get runtimeMeshtasticReadbackMismatch =>
      'Das Gerät hat abweichende Einstellungen zurückgegeben. Bitte neu laden.';

  @override
  String get runtimeMeshtasticSettingsVerified =>
      'Vom Gerät erneut gelesen und bestätigt.';

  @override
  String get runtimeSettingsPendingReconnect =>
      'Verbindung nach dem Speicherauftrag getrennt. Das Gerät kann neu starten. Nach der Wiederverbindung neu laden, um die Übernahme zu prüfen.';

  @override
  String get runtimeRadioDisposed => 'Funkgerät wurde freigegeben.';

  @override
  String get runtimeConnectCancelled => 'Verbindungsversuch wurde abgebrochen.';

  @override
  String get runtimeBluetoothDisconnected => 'Bluetooth-Verbindung getrennt.';

  @override
  String get runtimeOwnNodeIdMissing =>
      'Das Gerät hat keine eigene Node-ID geliefert.';

  @override
  String get runtimeMeshtasticNotReady => 'Meshtastic ist noch nicht bereit.';

  @override
  String get runtimeChannelInactive => 'Dieser Kanal ist am Gerät nicht aktiv.';

  @override
  String get runtimeTransmitDisabled =>
      'Senden ist in der Funkkonfiguration deaktiviert.';

  @override
  String get runtimeRadioNotSendReady => 'Das Funkgerät ist nicht sendebereit.';

  @override
  String get runtimeBluetoothHandoff => 'Per Bluetooth an das Gerät übergeben';

  @override
  String get runtimeConfigurationTimeout =>
      'Zeitüberschreitung beim Laden der Gerätedaten.';

  @override
  String get runtimeBluetoothCleanupIncomplete =>
      'Bluetooth-Verbindung konnte nicht vollständig beendet werden.';

  @override
  String get runtimeConnectionEndedMeanwhile =>
      'Verbindung wurde zwischenzeitlich beendet.';

  @override
  String get runtimeSettingsCommandCancelled =>
      'Einstellungsauftrag wurde abgebrochen.';

  @override
  String get runtimeMeshtasticInvalidNodeId => 'Ungültige Meshtastic Node-ID.';

  @override
  String get runtimePrimaryChannel => 'Primärkanal';

  @override
  String get runtimeMeshtasticChannelSlots =>
      'Meshtastic hat Kanalplätze 0 bis 7.';

  @override
  String get runtimeMeshtasticChannelKeyLength =>
      'Der Kanalschlüssel muss 0, 1, 16 oder 32 Bytes haben.';

  @override
  String get runtimeSelectAnotherPrimary =>
      'Zuerst einen anderen Kanal als Primärkanal wählen.';

  @override
  String get runtimeInvalidRegionPreset =>
      'Ungültige Region oder ungültiges Modem-Preset.';

  @override
  String get runtimeInvalidModulation =>
      'Ungültige Bandbreite, Spreizfaktor oder Coderate.';

  @override
  String get runtimeInvalidFrequencyPowerHop =>
      'Frequenzplatz, Sendeleistung oder Hop-Limit ist ungültig.';

  @override
  String get runtimeAdminIdentityIncomplete =>
      'Das Gerät liefert seine bestehende Geräteidentität nicht vollständig. Admin-Schlüssel können deshalb nicht sicher geändert werden.';

  @override
  String get runtimeAdminKeyLimits =>
      'Bis zu drei Admin-Schlüssel mit jeweils 32 Bytes sind erlaubt.';

  @override
  String get runtimeAdminKeysDuplicate =>
      'Admin-Schlüssel dürfen nicht doppelt vorkommen.';

  @override
  String get runtimeManagedDeviceNeedsAdminKey =>
      'Ein verwaltetes Gerät benötigt mindestens einen Admin-Schlüssel.';

  @override
  String get runtimeMeshtasticServicesChanged =>
      'Die Bluetooth-Dienste wurden geändert. Bitte neu verbinden.';

  @override
  String get runtimeMeshtasticServiceMissing => 'Meshtastic BLE-Dienst fehlt.';

  @override
  String get runtimeMeshtasticServiceReadWriteMissing =>
      'Meshtastic BLE-Dienst unterstützt kein Lesen/Schreiben.';

  @override
  String get runtimeBleNotReady => 'BLE ist noch nicht bereit.';

  @override
  String get runtimeBlePacketTooLarge => 'BLE-Paket ist zu groß.';

  @override
  String get runtimeBluetoothMtuTooSmall =>
      'Bluetooth-MTU ist für diese Nachricht zu klein.';

  @override
  String get runtimeBluetoothConnectionEnded =>
      'Bluetooth-Verbindung wurde beendet.';

  @override
  String get runtimeBluetoothConnectCancelled =>
      'Bluetooth-Verbindungsversuch abgebrochen.';

  @override
  String get runtimeBluetoothConnectionMonitorEnded =>
      'Bluetooth-Verbindungsüberwachung beendet.';

  @override
  String get runtimeBluetoothUnavailableOrDenied =>
      'Bluetooth ist nicht verfügbar oder nicht erlaubt.';

  @override
  String get runtimeBluetoothAdapterMonitorEnded =>
      'Bluetooth-Adapterüberwachung beendet.';

  @override
  String get runtimeSettingsUnsupported =>
      'Geräteeinstellungen nicht unterstützt.';

  @override
  String get runtimeBluetoothLeUnsupported =>
      'Bluetooth LE ist auf diesem Gerät nicht verfügbar.';

  @override
  String get runtimeBluetoothPermissionMissing =>
      'Bluetooth-Zugriff fehlt. Bitte MeshEver in den Geräteeinstellungen erlauben.';

  @override
  String get runtimeBluetoothEnable =>
      'Bitte Bluetooth in den Geräteeinstellungen einschalten.';

  @override
  String get runtimeBluetoothUnavailable =>
      'Bluetooth ist derzeit nicht verfügbar.';

  @override
  String get runtimeBluetoothPermissionTimeout =>
      'Bluetooth-Freigabe wurde nicht abgeschlossen.';

  @override
  String get runtimeIosBackgroundExpired =>
      'Hintergrundzeit abgelaufen; ausstehende Weiterleitung verworfen.';

  @override
  String get runtimeDeviceSelectionChanged => 'Geräteauswahl geändert.';

  @override
  String get runtimeStopBridgeBeforeChannelChange =>
      'Bridge vor Kanalwechsel anhalten.';

  @override
  String get runtimeChannelSelectionChanged => 'Kanalauswahl geändert.';

  @override
  String get runtimeBridgeRequiresDevicesChannels =>
      'Zwei verbundene Geräte und gültige Kanäle erforderlich.';

  @override
  String get runtimeBridgeStopped => 'Bridge angehalten.';

  @override
  String get runtimeBluetoothWakeExpired =>
      'Bluetooth-Wachzeit abgelaufen; ausstehende Weiterleitung verworfen.';

  @override
  String get runtimeBridgeDeviceChanged =>
      'Verbundenes Gerät geändert; Bridge angehalten.';

  @override
  String get runtimeBridgeConnectionChanged =>
      'Verbindung geändert; ausstehende Weiterleitung verworfen.';

  @override
  String get runtimeBridgeReceptionInterrupted =>
      'Nachrichtenempfang unterbrochen; ausstehende Weiterleitung verworfen.';

  @override
  String get runtimeBridgeAlreadyForwarded =>
      'Bereits über eine MeshEver-Bridge weitergeleitet.';

  @override
  String get runtimeDuplicateMessage => 'Doppelte Nachricht.';

  @override
  String get runtimeBridgeTextTooLong =>
      'Text mit Bridge-Kennung ist für das Zielgerät zu lang.';

  @override
  String get runtimeBridgeQueueFull =>
      'Warteschlange für das Zielgerät ist voll.';

  @override
  String get runtimeIosBackgroundDenied =>
      'Das Betriebssystem hat keine zusätzliche Hintergrundzeit gewährt.';

  @override
  String get runtimeIosNativeMissing =>
      'Hintergrundausführung ist auf diesem Gerät nicht verfügbar.';

  @override
  String get runtimeBridgeTextTooLongAfterChange =>
      'Text ist nach Zieländerung zu lang.';

  @override
  String get runtimeBridgeForwarding => 'Wird weitergeleitet.';

  @override
  String get runtimeBridgeHandedOff => 'An Zielgerät übergeben.';

  @override
  String get runtimeBridgeEnded => 'Bridge beendet.';

  @override
  String get runtimeHandoffBeforeRestartUnconfirmed =>
      'Übergabe vor App-Neustart nicht bestätigt';

  @override
  String runtimeSavedChannel(int channel) {
    return 'Gespeicherter Kanal $channel';
  }

  @override
  String runtimeChannel(int channel) {
    return 'Kanal $channel';
  }

  @override
  String runtimeReceiveFailed(String error) {
    return 'Nachrichtenempfang fehlgeschlagen: $error';
  }

  @override
  String runtimeChatLoadFailed(String error) {
    return 'Chatverlauf konnte nicht geladen werden: $error';
  }

  @override
  String runtimeChatSaveFailed(String error) {
    return 'Chatverlauf konnte nicht gespeichert werden: $error';
  }

  @override
  String runtimeBridgeLoadFailed(String error) {
    return 'Bridge konnte nicht geladen werden: $error';
  }

  @override
  String runtimeBridgeSaveFailed(String error) {
    return 'Bridge konnte nicht gespeichert werden: $error';
  }

  @override
  String runtimeRadiosLoadFailed(String error) {
    return 'Gespeicherte Funkgeräte konnten nicht geladen werden: $error';
  }

  @override
  String runtimeRadiosSaveFailed(String error) {
    return 'Funkgeräte konnten nicht gespeichert werden: $error';
  }

  @override
  String runtimeProtocolChangeFailed(String error) {
    return 'Protokollwechsel fehlgeschlagen: $error';
  }

  @override
  String runtimeBluetoothScanStopFailed(String error) {
    return 'Bluetooth-Suche konnte nicht beendet werden: $error';
  }

  @override
  String runtimeConnectionFailed(String error) {
    return 'Verbindung fehlgeschlagen: $error';
  }

  @override
  String runtimeDisconnectFailed(String error) {
    return 'Trennen fehlgeschlagen: $error';
  }

  @override
  String runtimeSendUnconfirmed(String error) {
    return 'Senden nicht bestätigt: $error. Die Nachricht kann bereits übergeben worden sein. Kein automatischer Neuversand.';
  }

  @override
  String runtimeMeshCoreCommandRejected(String code) {
    return 'MeshCore hat den Befehl abgelehnt (Code $code).';
  }

  @override
  String runtimeTxPowerRange(int maximum) {
    return 'Sendeleistung muss zwischen -9 und $maximum dBm liegen.';
  }

  @override
  String runtimeMeshCoreTextLimit(int limit) {
    return 'MeshCore erlaubt hier maximal $limit UTF-8-Bytes.';
  }

  @override
  String runtimeErrorWithCleanupFailure(String error, String cleanupError) {
    return '$error; Bluetooth konnte nicht getrennt werden: $cleanupError';
  }

  @override
  String runtimeMeshCoreSettingsUnverified(String error) {
    return 'MeshCore-Einstellungen konnten nicht vollständig geprüft werden; Änderungen können bereits wirksam sein. Bitte neu laden. $error';
  }

  @override
  String runtimeBluetoothCommandLimit(int limit) {
    return 'Bluetooth erlaubt aktuell $limit Bytes je Befehl; bitte Nachricht kürzen oder erneut verbinden.';
  }

  @override
  String runtimeBluetoothDisconnectFailed(String error) {
    return 'Bluetooth konnte nicht getrennt werden: $error';
  }

  @override
  String runtimeSettingsRejected(String code) {
    return 'Geräteeinstellung abgelehnt: $code.';
  }

  @override
  String runtimeTextLength(int limit) {
    return 'Die Nachricht muss 1–$limit UTF-8-Bytes haben.';
  }

  @override
  String runtimeSendFailed(String error) {
    return 'Senden fehlgeschlagen: $error';
  }

  @override
  String runtimePacketRejected(int packetId, int code) {
    return 'Gerät hat Paket $packetId abgelehnt (Code $code).';
  }

  @override
  String runtimeRadioDeliveryFailed(String code) {
    return 'Funkzustellung fehlgeschlagen: $code.';
  }

  @override
  String runtimeBluetoothCleanupFailed(String error) {
    return 'Bluetooth konnte nicht sauber getrennt werden: $error';
  }

  @override
  String runtimeNameLength(String label, int minimum, int maximum) {
    return '$label muss $minimum–$maximum UTF-8-Bytes ohne Steuerzeichen haben.';
  }

  @override
  String runtimeBleCharacteristicMissing(String uuid) {
    return 'BLE-Charakteristik $uuid fehlt.';
  }

  @override
  String runtimeBluetoothScanFailed(String error) {
    return 'Bluetooth-Suche fehlgeschlagen: $error';
  }

  @override
  String runtimeBluetoothStatusFailed(String error) {
    return 'Bluetooth-Status fehlgeschlagen: $error';
  }

  @override
  String runtimeBluetoothWakeExpiredReason(String error) {
    return 'Bluetooth-Wachzeit abgelaufen; ausstehende Weiterleitung verworfen. $error';
  }

  @override
  String runtimeIosNativeExecutionFailed(String code) {
    return 'Hintergrundausführung fehlgeschlagen ($code).';
  }

  @override
  String runtimeBackgroundTimeFailed(String error) {
    return 'Zusätzliche Hintergrundzeit fehlgeschlagen: $error';
  }

  @override
  String runtimeHandoffFailed(String error) {
    return 'Übergabe fehlgeschlagen: $error';
  }

  @override
  String runtimePendingHandoffUnconfirmed(String detail) {
    return '$detail Laufende Übergabe nicht bestätigt.';
  }

  @override
  String get runtimeUnknownCode => 'unbekannt';

  @override
  String get runtimeNameLabel => 'Name';

  @override
  String get runtimeShortNameLabel => 'Kurzname';

  @override
  String get runtimeChannelNameLabel => 'Kanalname';

  @override
  String get runtimeLegacyHandoffComplete => 'An Funkgerät übergeben';

  @override
  String get runtimeLegacyRadioAccepted => 'Vom Funkgerät angenommen';

  @override
  String get runtimeMeshCoreInvalidPathHash =>
      'Ungültige MeshCore-Pfadkennung.';

  @override
  String get runtimeMeshCorePathHashUnsupported =>
      'Diese MeshCore-Firmware unterstützt keine überprüfbare Pfadkennung.';

  @override
  String runtimeNotificationsUpdateFailed(String error) {
    return 'Benachrichtigungen konnten nicht aktualisiert werden: $error';
  }

  @override
  String runtimeNotificationShowFailed(String error) {
    return 'Benachrichtigung konnte nicht angezeigt werden: $error';
  }

  @override
  String get settingsBindingLost =>
      'Die Gerätezuordnung hat sich geändert. Öffne die Einstellungen des gewünschten Geräts erneut.';

  @override
  String get settingsDeviceChanged => 'Das Funkgerät hat sich geändert.';

  @override
  String get settingsReadPending =>
      'Einstellungen erneut vom Gerät gelesen. Prüfe die zuvor unbestätigte Änderung.';

  @override
  String settingsReadFailed(String error) {
    return 'Einstellungen konnten nicht geladen werden: $error';
  }

  @override
  String settingsVerified(String description) {
    return 'Änderung bestätigt. $description';
  }

  @override
  String settingsPending(String description) {
    return 'Noch nicht bestätigt. $description Nach der Wiederverbindung erneut lesen; kein automatischer Neuversand.';
  }

  @override
  String get settingsSavedNotice =>
      'Änderung bestätigt. Die Bridge bleibt ausgeschaltet.';

  @override
  String get settingsPendingNotice =>
      'Übergabe noch nicht bestätigt. Nach der Wiederverbindung erneut lesen.';

  @override
  String settingsSaveFailed(String error) {
    return 'Änderung nicht bestätigt: $error Vor einem weiteren Versuch erneut vom Gerät lesen.';
  }

  @override
  String settingsTitle(String slot) {
    return '$slot einstellen';
  }

  @override
  String get settingsScopeHelp =>
      'Jeder Bereich wird einzeln gespeichert. Beim Speichern wird die Bridge ausgeschaltet und bleibt anschließend aus.';

  @override
  String get settingsReadAgain => 'Erneut vom Gerät lesen';

  @override
  String get settingsSaving => 'Änderung wird geprüft …';

  @override
  String get settingsLoading => 'Einstellungen werden gelesen …';

  @override
  String get settingsWrongDevice =>
      'Diese Einstellungsseite ist nicht mehr mit ihrem Gerät verbunden.';

  @override
  String get settingsWaiting =>
      'Warte auf das Funkgerät. Nach der Wiederverbindung werden die Einstellungen neu gelesen.';

  @override
  String get settingsUnsupported =>
      'Dieses Funkgerät stellt keine Einstellungen bereit.';

  @override
  String get settingsDeviceName => 'Gerätename';

  @override
  String get settingsName => 'Name';

  @override
  String settingsByteLimit(int max) {
    return 'Bis zu $max UTF-8-Bytes';
  }

  @override
  String get settingsShortName => 'Kurzname';

  @override
  String get settingsSaveName => 'Namen speichern';

  @override
  String get settingsChannels => 'Kanäle';

  @override
  String get settingsChannelSlot => 'Kanalplatz';

  @override
  String get settingsChannelName => 'Kanalname';

  @override
  String get settingsChannelRole => 'Kanalrolle';

  @override
  String get settingsRoleDisabled => 'Deaktiviert';

  @override
  String get settingsRolePrimary => 'Primär';

  @override
  String get settingsRoleSecondary => 'Sekundär';

  @override
  String get settingsChannelEnabled => 'Kanal aktiv';

  @override
  String get settingsChannelKey => 'Kanalschlüssel';

  @override
  String get settingsEncryption => 'Verschlüsselung';

  @override
  String get settingsEncryptionPublic => 'Standardschlüssel';

  @override
  String get settingsEncryptionNone => 'Leer';

  @override
  String get settingsEncryptionExisting => '1 Byte';

  @override
  String get settingsEncryption128 => '128 Bit';

  @override
  String get settingsEncryption256 => '256 Bit';

  @override
  String get settingsKeyHelp =>
      'Schlüssel unverändert zwischen Geräten kopieren oder neu erzeugen.';

  @override
  String get settingsKeyNeedsSave =>
      'Neuer Schlüssel vorbereitet. Erst „Kanal speichern“ überträgt ihn auf das Funkgerät.';

  @override
  String get settingsHideKey => 'Schlüssel verbergen';

  @override
  String get settingsShowKey => 'Schlüssel anzeigen';

  @override
  String get settingsGenerateKey => 'Neuen Schlüssel erzeugen';

  @override
  String get settingsSaveChannel => 'Kanal speichern';

  @override
  String get settingsInvalidKey => 'Bitte einen gültigen Schlüssel eingeben.';

  @override
  String get settingsKeyLength =>
      'Der Schlüssel muss zur gewählten Verschlüsselung passen.';

  @override
  String get settingsKey128Required =>
      'Bitte einen gültigen 128-Bit-Schlüssel eingeben.';

  @override
  String get settingsLoRa => 'LoRa-Funkeinstellungen';

  @override
  String get settingsRegion => 'Region';

  @override
  String get settingsUsePreset => 'Modem-Preset verwenden';

  @override
  String get settingsPreset => 'Modem-Preset';

  @override
  String get settingsFrequency => 'Frequenz (MHz)';

  @override
  String get settingsBandwidth => 'Bandbreite (kHz)';

  @override
  String get settingsBandwidthValues =>
      'Gültig: 20 / 31,25 / 62,5 / 125 / 203,125 / 250 / 406,25 / 500 / 812,5 / 1625';

  @override
  String get settingsSpreadingFactor => 'Spreading Factor';

  @override
  String get settingsCodingRate => 'Coding Rate · Nenner von 4/…';

  @override
  String get settingsTxPower => 'Sendeleistung (dBm)';

  @override
  String get settingsFrequencySlot => 'Frequenzplatz';

  @override
  String get settingsHopLimit => 'Hop-Limit';

  @override
  String get settingsTxEnabled => 'Funkübertragung aktiv';

  @override
  String get settingsSaveLoRa => 'LoRa speichern';

  @override
  String settingsUnknownOption(int value) {
    return 'Unbekannt ($value)';
  }

  @override
  String get settingsSelectOption => 'Bitte auswählen.';

  @override
  String get settingsPublicKeys => 'Öffentliche Schlüssel';

  @override
  String get settingsOwnPublicKey => 'Eigener öffentlicher Schlüssel';

  @override
  String get settingsNotReported => 'Nicht gemeldet.';

  @override
  String get settingsAdminKeys => 'Öffentliche Admin-Schlüssel';

  @override
  String get settingsAdminHelp =>
      'Bis zu drei öffentliche Admin-Schlüssel mit je 256 Bit. Ein leeres Feld entfernt diesen Eintrag.';

  @override
  String get settingsHideAdmins => 'Admin-Schlüssel verbergen';

  @override
  String get settingsShowAdmins => 'Admin-Schlüssel anzeigen';

  @override
  String settingsAdminKey(int number) {
    return 'Admin $number';
  }

  @override
  String get settingsAdminKeyInvalid =>
      'Bitte einen gültigen öffentlichen 256-Bit-Admin-Schlüssel eingeben.';

  @override
  String get settingsSaveAdmins => 'Admin-Schlüssel speichern';

  @override
  String get settingsDuplicateAdmins =>
      'Admin-Schlüssel dürfen nicht doppelt vorkommen.';

  @override
  String get settingsNameRequired => 'Bitte einen Namen eingeben.';

  @override
  String get settingsControlCharacters => 'Steuerzeichen sind nicht erlaubt.';

  @override
  String settingsNameTooLong(int max) {
    return 'Höchstens $max UTF-8-Bytes erlaubt.';
  }

  @override
  String settingsIntegerRange(String min, String max) {
    return 'Ganze Zahl zwischen $min und $max eingeben.';
  }

  @override
  String settingsNumberRange(String min, String max) {
    return 'Wert zwischen $min und $max eingeben.';
  }

  @override
  String get mapTilesError =>
      'Kartenkacheln konnten nicht geladen werden. Prüfe die Internetverbindung.';

  @override
  String get mapUnavailable => 'Die Karte ist gerade nicht verfügbar.';

  @override
  String get mapNoPositions => 'Noch keine Positionen';

  @override
  String get mapNoPositionsDescription =>
      'Knoten erscheinen hier, sobald dein Funkgerät ihre GPS-Position oder eine festgelegte Position kennt.';

  @override
  String get mapIphoneOnly => 'Die Karte ist auf diesem Gerät nicht verfügbar.';

  @override
  String get mapStandard => 'Karte';

  @override
  String get mapSatellite => 'Satellit';

  @override
  String get mapFitAll => 'Alle Knoten zeigen';

  @override
  String mapNodeCount(String slot, int count) {
    return '$slot · $count Knoten';
  }

  @override
  String get settingsPublicKeyHelp =>
      'Standardschlüssel und 1-Byte-Schlüssel sind öffentlich bekannt.';

  @override
  String get settingsMeshCoreEncryption => 'AES · 128 Bit';

  @override
  String get settingsCommunityPreset => 'Community-Funkprofil';

  @override
  String get settingsCustomPreset => 'Individuell';

  @override
  String get settingsPresetSearch => 'Funkprofil suchen';

  @override
  String get settingsNoPresetMatches => 'Keine passenden Funkprofile.';

  @override
  String get settingsCommunityPresetHelp =>
      'Ein Funkprofil füllt Frequenz, Bandbreite, Spreading Factor und Coding Rate aus. Erst „LoRa speichern“ überträgt diese Werte.';

  @override
  String settingsPresetParameters(
    String frequency,
    String bandwidth,
    String sf,
    String cr,
  ) {
    return '$frequency MHz · $bandwidth kHz · SF $sf · CR 4/$cr';
  }

  @override
  String get settingsClosePresetPicker => 'Schließen';

  @override
  String get settingsPresetUnsupported =>
      'Dieses Funkprofil benötigt eine neuere Firmware mit konfigurierbarer Pfad-Hash-Länge.';

  @override
  String chatUnreadCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ungelesene Nachrichten',
      one: '1 ungelesene Nachricht',
      zero: 'Keine ungelesenen Nachrichten',
    );
    return '$_temp0';
  }

  @override
  String get chatNewMessage => 'Neu';

  @override
  String get runtimeUnexpectedError =>
      'Das hat leider nicht geklappt. Bitte erneut versuchen.';

  @override
  String get runtimeDeviceUnreachable =>
      'Das Funkgerät ist nicht erreichbar. Prüfe, ob es eingeschaltet und in der Nähe ist.';

  @override
  String get runtimeBluetoothPairingFailed =>
      'Die Bluetooth-Kopplung konnte nicht abgeschlossen werden. Bitte erneut verbinden und die PIN am Funkgerät prüfen.';

  @override
  String get runtimeBluetoothFailed =>
      'Die Bluetooth-Verbindung konnte nicht hergestellt oder aufrechterhalten werden. Bitte erneut verbinden.';

  @override
  String get runtimeRequestTimedOut =>
      'Die Antwort hat zu lange gedauert. Bitte erneut versuchen.';

  @override
  String get runtimeRecipientUnreachable =>
      'Die Zustellung wurde nicht bestätigt. Der Empfänger ist möglicherweise nicht erreichbar.';

  @override
  String get runtimeMessageEncryptionFailed =>
      'Die Nachricht konnte nicht verschlüsselt werden. Prüfe die Schlüssel für den Empfänger.';

  @override
  String get runtimeRadioSendWait =>
      'Das Funkgerät muss vor dem nächsten Senden warten. Bitte später erneut versuchen.';

  @override
  String get runtimeMessageRejected =>
      'Das Funkgerät konnte die Nachricht nicht zustellen.';

  @override
  String get runtimeCommandRejected =>
      'Das Funkgerät hat die Anfrage abgelehnt. Bitte die Einstellungen prüfen.';

  @override
  String get runtimeBluetoothServiceIncomplete =>
      'Das Funkgerät stellt nicht alle benötigten Bluetooth-Funktionen bereit. Bitte Firmware und ausgewähltes Protokoll prüfen.';

  @override
  String get runtimeBackgroundUnavailable =>
      'Die Weiterleitung im Hintergrund ist momentan nicht verfügbar. Öffne MeshEver und versuche es erneut.';

  @override
  String get chatReplyAction => 'Antworten';

  @override
  String get chatRetryAction => 'Erneut senden';

  @override
  String get chatCancelReply => 'Antwort verwerfen';

  @override
  String chatReplyingTo(String name) {
    return 'Antwort an $name';
  }

  @override
  String get chatOriginalUnavailable =>
      'Ursprüngliche Nachricht nicht verfügbar';

  @override
  String get runtimeSendUnconfirmedNoDetails =>
      'Senden nicht bestätigt. Die Nachricht kann bereits übergeben worden sein. Kein automatischer Neuversand.';

  @override
  String get runtimeReplyInvalid =>
      'Die Antwort konnte keiner Nachricht zugeordnet werden. Bitte die Nachricht erneut auswählen.';

  @override
  String get mapPhoneLocation => 'Mein Standort';

  @override
  String get mapPhoneLocationApproximate => 'Mein Standort (ungefähr)';

  @override
  String get mapLocatePhone => 'Zum Handy-Standort';

  @override
  String get chatSending => 'Wird gesendet …';

  @override
  String get chatSendFailed => 'Senden fehlgeschlagen';

  @override
  String get chatChannelSent => 'Gesendet · Kanal ohne Empfangsbestätigung';

  @override
  String chatHeardRepeats(int count) {
    return 'Im Funknetz zurückgehört ($count×)';
  }

  @override
  String get runtimeMeshCoreChannelAccepted =>
      'Vom Funkgerät angenommen; Kanalnachrichten haben keine Empfangsbestätigung.';

  @override
  String get runtimeMeshCoreDirectAccepted =>
      'Vom Funkgerät angenommen; warte auf Empfangsbestätigung.';

  @override
  String get homeCancelConnection => 'Verbindungsversuch abbrechen';

  @override
  String get settingsMoreDevice => 'Weitere Geräteeinstellungen';

  @override
  String get settingsModuleGroups => 'Moduleinstellungen';

  @override
  String get settingsGroupHelp =>
      'Die Werte werden direkt vom Gerät gelesen. Die verfügbaren Felder hängen von Firmware und Hardware ab. Änderungen können das Gerät neu starten oder Bluetooth trennen.';

  @override
  String get settingsSaveGroup => 'Änderungen speichern';

  @override
  String get settingsNoChanges => 'Keine Änderungen';

  @override
  String get settingsAddEntry => 'Eintrag hinzufügen';

  @override
  String get settingsRemoveEntry => 'Eintrag entfernen';

  @override
  String get settingsListHelp => 'Ein Wert pro Zeile';

  @override
  String get settingsFieldReadOnly => 'Nur lesbar';

  @override
  String get settingsInvalidValue => 'Ungültiger Wert';

  @override
  String get settingsGroupUser => 'Benutzer und Geräteidentität';

  @override
  String get settingsGroupDevice => 'Gerät und Rolle';

  @override
  String get settingsGroupPosition => 'Position und GPS';

  @override
  String get settingsGroupPower => 'Energie und Stromsparmodus';

  @override
  String get settingsGroupNetwork => 'Netzwerk und WLAN';

  @override
  String get settingsGroupDisplay => 'Display';

  @override
  String get settingsGroupLoRa => 'LoRa und Funk';

  @override
  String get settingsGroupBluetooth => 'Bluetooth';

  @override
  String get settingsGroupSecurity => 'Sicherheit';

  @override
  String get settingsGroupDeviceUi => 'Geräteoberfläche';

  @override
  String get settingsGroupMqtt => 'MQTT';

  @override
  String get settingsGroupSerial => 'Serielle Schnittstelle';

  @override
  String get settingsGroupNotification => 'Externe Benachrichtigung';

  @override
  String get settingsGroupStoreForward => 'Store & Forward';

  @override
  String get settingsGroupRangeTest => 'Reichweitentest';

  @override
  String get settingsGroupTelemetry => 'Telemetrie und Sensoren';

  @override
  String get settingsGroupCannedMessages => 'Vorgefertigte Nachrichten';

  @override
  String get settingsGroupAudio => 'Audio';

  @override
  String get settingsGroupRemoteHardware => 'Hardware-Pins';

  @override
  String get settingsGroupNeighborInfo => 'Nachbarinformationen';

  @override
  String get settingsGroupAmbientLighting => 'Beleuchtung';

  @override
  String get settingsGroupDetectionSensor => 'Erkennungssensor';

  @override
  String get settingsGroupPaxcounter => 'Personenzähler';

  @override
  String get settingsGroupStatusMessage => 'Statusnachricht';

  @override
  String get settingsGroupTrafficManagement => 'Datenverkehr';

  @override
  String get settingsGroupTak => 'TAK';

  @override
  String get settingsGroupMeshBeacon => 'Mesh-Beacon';

  @override
  String get settingsGroupRingtone => 'Klingelton';

  @override
  String get settingsGroupOtherParams =>
      'Kontakte, Datenschutz und Bestätigungen';

  @override
  String get settingsGroupTuning => 'Funk-Timing';

  @override
  String get settingsGroupAutoAdd => 'Automatische Kontakte';

  @override
  String get settingsGroupCustom => 'Geräte- und Sensoroptionen';

  @override
  String get settingsGroupRepeater => 'Repeater-Modus';

  @override
  String get settingsGroupScope => 'Flood-Scope';

  @override
  String get settingsGroupPin => 'Bluetooth-PIN ändern';

  @override
  String get settingsPinUnverified =>
      'Die Firmware bestätigt den PIN-Auftrag. Der neue PIN lässt sich erst beim erneuten Koppeln prüfen.';

  @override
  String get chatAckTimeout => 'Keine Empfangsbestätigung';

  @override
  String get chatWaitingAck => 'Warte auf Empfangsbestätigung';

  @override
  String get settingsDiscardTitle => 'Änderungen verwerfen?';

  @override
  String get settingsDiscardBody =>
      'Diese Änderungen wurden noch nicht auf das Funkgerät übertragen.';

  @override
  String get settingsDiscard => 'Verwerfen';

  @override
  String get settingsKeepEditing => 'Weiter bearbeiten';

  @override
  String get settingsFirmwareUnsupported =>
      'Diese Einstellungen werden von der angeschlossenen Firmware nicht bereitgestellt.';

  @override
  String get nodeDetailsResetPath => 'Funkpfad zurücksetzen';

  @override
  String get nodeDetailsResetPathDescription =>
      'Die nächste Direktnachricht sucht den Funkpfad neu. Der Kontakt bleibt erhalten.';

  @override
  String get nodeDetailsResetPathSuccess =>
      'Funkpfad wurde am Gerät zurückgesetzt und überprüft.';

  @override
  String nodeDetailsResetPathFailed(String error) {
    return 'Zurücksetzen nicht bestätigt. Vor einem erneuten Versuch neu laden. $error';
  }

  @override
  String get runtimeMeshcoreContactsFull =>
      'Der Kontaktspeicher des MeshCore-Geräts ist voll. Neue Kontakte wurden nicht übernommen.';

  @override
  String get runtimeMeshcoreContactPathUnverified =>
      'Der Kontaktpfad wurde nicht bestätigt. Kontakt erneut laden.';

  @override
  String get runtimeContactPathUnsupported =>
      'Dieses Gerät unterstützt das Zurücksetzen von Kontaktpfaden nicht.';

  @override
  String get settingsHelp => 'Hilfe';

  @override
  String get settingsRefresh => 'Aktualisieren';

  @override
  String get settingsClose => 'Schließen';

  @override
  String get settingsGroupMessageTexts => 'Nachrichtentexte';

  @override
  String get settingsAdditionalOptions => 'Weitere Optionen';

  @override
  String get settingsDeviceGroups => 'Geräteeinstellungen';
}
