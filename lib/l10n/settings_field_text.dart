import '../radio/radio_settings.dart';
import 'app_localizations.dart';

String settingsFieldLabel(RadioSettingsField field, AppLocalizations l10n) {
  final key = _key(field.label);
  return _translated(_fieldLabels[key], l10n) ??
      _englishFieldLabels[key] ??
      _humanize(field.label);
}

String settingsFieldOptionLabel(
  RadioSettingsField field,
  RadioSettingOption option,
  AppLocalizations l10n,
) {
  final key = _key(option.label);
  final translated = _translated(_optionLabels[key], l10n);
  if (translated != null) return translated;
  final english = _englishOptionLabels[key];
  if (english != null) return english;
  if (_key(field.label) == 'region') {
    final region = option.label.replaceAll('_', ' ').toUpperCase();
    final band = RegExp(r'^(.+) (\d{3})$').firstMatch(region);
    return band == null ? region : '${band[1]} · ${band[2]} MHz';
  }
  final baud = RegExp(r'^baud(\d+)$').firstMatch(key);
  if (baud != null) return '${baud[1]} baud';
  final codec = RegExp(r'^codec2(\d+[bc]?)$').firstMatch(key);
  if (codec != null) return 'Codec2 ${codec[1]!.toUpperCase()}';
  final angle = RegExp(r'^degrees(\d+)(inverted)?$').firstMatch(key);
  if (angle != null) {
    if (angle[2] == null) return '${angle[1]}°';
    final inverted = _translated(('invertiert', 'inversé'), l10n) ?? 'inverted';
    return '${angle[1]}° · $inverted';
  }
  return _humanize(option.label);
}

String settingsFieldDescription(
  RadioSettingsField field,
  AppLocalizations l10n,
) {
  final description = field.description?.trim() ?? '';
  if (description.isEmpty) return '';
  return _translated(_fieldDescriptions[_key(field.label)], l10n) ??
      description;
}

String _key(String value) =>
    value.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');

String? _translated((String, String)? text, AppLocalizations l10n) {
  if (text == null) return null;
  return switch (l10n.localeName.split('_').first) {
    'de' => text.$1,
    'fr' => text.$2,
    _ => null,
  };
}

String _humanize(String value) {
  final text = value
      .replaceAll('_', ' ')
      .replaceAllMapped(
        RegExp(r'([a-z0-9])([A-Z])'),
        (match) => '${match[1]} ${match[2]}',
      );
  const acronyms = {
    'ADC',
    'API',
    'BLE',
    'CSV',
    'DEC',
    'DHCP',
    'DMS',
    'DNS',
    'GPIO',
    'GPS',
    'HQ',
    'I2S',
    'IP',
    'K9',
    'LED',
    'MGRS',
    'MLS',
    'MQTT',
    'NMEA',
    'NTP',
    'OLED',
    'OLC',
    'OSGR',
    'PAX',
    'POSIX',
    'PSK',
    'PTT',
    'PWM',
    'RSSI',
    'RTO',
    'RX',
    'SSID',
    'TAK',
    'TLS',
    'TX',
    'UDP',
    'USB',
    'UTM',
    'WS85',
  };
  return text
      .split(' ')
      .map((word) {
        if (word.isEmpty) return word;
        if (acronyms.contains(word.toUpperCase())) return word.toUpperCase();
        if (word == 'LoRa') return word;
        if (word == word.toUpperCase() && RegExp('[A-Z]').hasMatch(word)) {
          return '${word[0]}${word.substring(1).toLowerCase()}';
        }
        return word;
      })
      .join(' ');
}

const _englishFieldLabels = <String, String>{
  'ledheartbeat': 'Disable status LED',
  'ledheartbeatdisabled': 'Disable status LED',
  'gpsinterval': 'GPS update interval',
  'gps': 'GPS',
  'triggertype': 'Trigger type',
  'use12hclock': '12-hour clock',
  'femlnamode': 'FEM / LNA mode',
  'isclockfaceanalog': 'Analog clock',
  'sdssecs': 'Deep sleep duration',
  'lssecs': 'Light sleep duration',
  'minwakesecs': 'Minimum awake duration',
  'devicemetricsinterval': 'Device metrics interval',
  'rtttl': 'Ringtone (RTTTL)',
  'psk': 'Channel key',
  'hwmodel': 'Hardware model',
};

const _fieldLabels = <String, (String, String)>{
  'devicerole': ('Geräterolle', 'Rôle de l’appareil'),
  'role': ('Rolle', 'Rôle'),
  'buttongpio': ('Tasten-GPIO', 'GPIO du bouton'),
  'buzzergpio': ('Summer-GPIO', 'GPIO du buzzer'),
  'rebroadcastmode': ('Weiterleitung', 'Retransmission'),
  'nodeinfobroadcastinterval': (
    'Intervall der Geräteinformationen',
    'Intervalle des informations du nœud',
  ),
  'nodeinfobroadcastsecs': (
    'Intervall der Geräteinformationen',
    'Intervalle des informations du nœud',
  ),
  'doubletapasbutton': (
    'Doppeltippen als Tastendruck',
    'Double appui comme bouton',
  ),
  'doubletapasbuttonpress': (
    'Doppeltippen als Tastendruck',
    'Double appui comme bouton',
  ),
  'disabletripleclick': (
    'Dreifachklick deaktivieren',
    'Désactiver le triple appui',
  ),
  'timezone': ('Zeitzone', 'Fuseau horaire'),
  'tzdef': ('Zeitzone', 'Fuseau horaire'),
  'ledheartbeat': ('Status-LED deaktivieren', 'Désactiver la LED d’état'),
  'ledheartbeatdisabled': (
    'Status-LED deaktivieren',
    'Désactiver la LED d’état',
  ),
  'buzzermode': ('Summer-Modus', 'Mode du buzzer'),
  'broadcastinterval': ('Sendeintervall', 'Intervalle d’émission'),
  'broadcastintervalsecs': ('Sendeintervall', 'Intervalle d’émission'),
  'positionbroadcastsecs': ('Positionsintervall', 'Intervalle de position'),
  'smartposition': (
    'Intelligente Positionsübertragung',
    'Position intelligente',
  ),
  'positionbroadcastsmartenabled': (
    'Intelligente Positionsübertragung',
    'Position intelligente',
  ),
  'fixedposition': ('Feste Position', 'Position fixe'),
  'updateinterval': ('Aktualisierungsintervall', 'Intervalle de mise à jour'),
  'gpsupdateinterval': (
    'GPS-Aktualisierungsintervall',
    'Intervalle de mise à jour GPS',
  ),
  'gpsinterval': (
    'GPS-Aktualisierungsintervall',
    'Intervalle de mise à jour GPS',
  ),
  'positionflags': (
    'Zusätzliche Positionsdaten',
    'Données de position supplémentaires',
  ),
  'gpsreceivegpio': ('GPS-Empfangs-GPIO', 'GPIO de réception GPS'),
  'rxgpio': ('Empfangs-GPIO', 'GPIO de réception'),
  'gpstransmitgpio': ('GPS-Sende-GPIO', 'GPIO d’émission GPS'),
  'txgpio': ('Sende-GPIO', 'GPIO d’émission'),
  'minimumdistance': ('Mindestentfernung', 'Distance minimale'),
  'broadcastsmartminimumdistance': ('Mindestentfernung', 'Distance minimale'),
  'minimuminterval': ('Mindestintervall', 'Intervalle minimal'),
  'broadcastsmartminimumintervalsecs': (
    'Mindestintervall',
    'Intervalle minimal',
  ),
  'gpsengpio': ('GPS-Aktivierungs-GPIO', 'GPIO d’activation GPS'),
  'gpsmode': ('GPS-Modus', 'Mode GPS'),
  'gpsenabled': ('GPS aktivieren', 'Activer le GPS'),
  'gps': ('GPS', 'GPS'),
  'powersaving': ('Energiesparmodus', 'Économie d’énergie'),
  'ispowersaving': ('Energiesparmodus', 'Économie d’énergie'),
  'shutdownonpowerloss': (
    'Abschalten nach Stromverlust',
    'Arrêt après coupure d’alimentation',
  ),
  'onbatteryshutdownaftersecs': (
    'Abschalten nach Stromverlust',
    'Arrêt après coupure d’alimentation',
  ),
  'adcoverride': ('ADC-Korrekturfaktor', 'Facteur de correction ADC'),
  'adcmultiplieroverride': ('ADC-Korrekturfaktor', 'Facteur de correction ADC'),
  'waitforbluetoothduration': (
    'Bluetooth-Wartezeit',
    'Délai d’attente Bluetooth',
  ),
  'waitbluetoothsecs': ('Bluetooth-Wartezeit', 'Délai d’attente Bluetooth'),
  'sdssecs': ('Dauer des Tiefschlafs', 'Durée de sommeil profond'),
  'lssecs': ('Dauer des leichten Schlafs', 'Durée de sommeil léger'),
  'minwakesecs': ('Mindestdauer im Wachzustand', 'Durée minimale d’éveil'),
  'powermonenables': (
    'Aktive Strommesskanäle',
    'Canaux de mesure électrique actifs',
  ),
  'devicebatteryinaaddress': (
    'I²C-Adresse des Batteriesensors',
    'Adresse I²C du capteur de batterie',
  ),
  'wifienabled': ('WLAN aktivieren', 'Activer le Wi-Fi'),
  'ssid': ('WLAN-Name (SSID)', 'Nom du Wi-Fi (SSID)'),
  'wifissid': ('WLAN-Name (SSID)', 'Nom du Wi-Fi (SSID)'),
  'wifipsk': ('WLAN-Passwort', 'Mot de passe Wi-Fi'),
  'password': ('Passwort', 'Mot de passe'),
  'ntpserver': ('NTP-Server', 'Serveur NTP'),
  'ethernetenabled': ('Ethernet aktivieren', 'Activer Ethernet'),
  'ethenabled': ('Ethernet aktivieren', 'Activer Ethernet'),
  'addressmode': ('IP-Adressvergabe', 'Attribution de l’adresse IP'),
  'rsyslogserver': ('Syslog-Server', 'Serveur Syslog'),
  'enabledprotocols': ('Aktive Netzwerkprotokolle', 'Protocoles réseau actifs'),
  'ipv4config': ('IPv4-Konfiguration', 'Configuration IPv4'),
  'ipv6enabled': ('IPv6 aktivieren', 'Activer IPv6'),
  'ip': ('IP-Adresse', 'Adresse IP'),
  'gateway': ('Gateway', 'Passerelle'),
  'subnet': ('Subnetzmaske', 'Masque de sous-réseau'),
  'dns': ('DNS-Server', 'Serveur DNS'),
  'screenonfor': ('Anzeigedauer', 'Durée d’affichage'),
  'screenonsecs': ('Anzeigedauer', 'Durée d’affichage'),
  'carouselinterval': (
    'Intervall des Seitenwechsels',
    'Intervalle de défilement des pages',
  ),
  'autoscreencarouselsecs': (
    'Intervall des Seitenwechsels',
    'Intervalle de défilement des pages',
  ),
  'alwayspointnorth': ('Norden immer oben', 'Nord toujours en haut'),
  'compassnorthtop': ('Norden immer oben', 'Nord toujours en haut'),
  'flipscreen': ('Anzeige umdrehen', 'Retourner l’écran'),
  'displayunits': ('Maßeinheiten', 'Unités de mesure'),
  'units': ('Maßeinheiten', 'Unités de mesure'),
  'oledtype': ('OLED-Typ', 'Type d’OLED'),
  'oled': ('OLED-Typ', 'Type d’OLED'),
  'displaymode': ('Anzeigemodus', 'Mode d’affichage'),
  'boldheading': ('Richtung fett anzeigen', 'Direction en gras'),
  'headingbold': ('Richtung fett anzeigen', 'Direction en gras'),
  'wakescreenontapormotion': (
    'Anzeige durch Bewegung aktivieren',
    'Réveiller l’écran par mouvement',
  ),
  'wakeontapormotion': (
    'Anzeige durch Bewegung aktivieren',
    'Réveiller l’écran par mouvement',
  ),
  'compassorientation': ('Kompassausrichtung', 'Orientation du compas'),
  '12hourclock': ('12-Stunden-Uhr', 'Horloge sur 12 heures'),
  'use12hclock': ('12-Stunden-Uhr', 'Horloge sur 12 heures'),
  'uselongnodename': (
    'Langen Gerätenamen anzeigen',
    'Afficher le nom long du nœud',
  ),
  'enablemessagebubbles': (
    'Nachrichten als Sprechblasen',
    'Messages en bulles',
  ),
  'usepreset': ('Funkprofil verwenden', 'Utiliser un profil radio'),
  'presets': ('Funkprofil', 'Profil radio'),
  'modempreset': ('Funkprofil', 'Profil radio'),
  'preset': ('Funkprofil', 'Profil radio'),
  'bandwidth': ('Bandbreite', 'Bande passante'),
  'spreadfactor': ('Spreizfaktor', 'Facteur d’étalement'),
  'codingrate': ('Kodierungsrate', 'Taux de codage'),
  'region': ('Funkregion', 'Région radio'),
  'hoplimit': ('Maximale Hops', 'Nombre maximal de sauts'),
  'transmitenabled': ('Senden aktivieren', 'Activer l’émission'),
  'txenabled': ('Senden aktivieren', 'Activer l’émission'),
  'transmitpower': ('Sendeleistung', 'Puissance d’émission'),
  'txpower': ('Sendeleistung', 'Puissance d’émission'),
  'frequencyslot': ('Frequenzslot', 'Canal de fréquence'),
  'overridedutycycle': (
    'Duty-Cycle-Grenze überschreiben',
    'Ignorer la limite de cycle d’émission',
  ),
  'rxboostedgain': (
    'Empfangsverstärkung aktivieren',
    'Activer le gain de réception',
  ),
  'sx126xrxboostedgain': (
    'Empfangsverstärkung aktivieren',
    'Activer le gain de réception',
  ),
  'frequencyoverride': (
    'Frequenz manuell festlegen',
    'Définir la fréquence manuellement',
  ),
  'overridefrequency': (
    'Frequenz manuell festlegen',
    'Définir la fréquence manuellement',
  ),
  'frequencyoffset': ('Frequenzkorrektur', 'Correction de fréquence'),
  'pafandisabled': (
    'Verstärkerlüfter deaktivieren',
    'Désactiver le ventilateur de l’amplificateur',
  ),
  'ignoreincoming': (
    'Eingehende Nachrichten ignorieren',
    'Ignorer les messages entrants',
  ),
  'ignoremqtt': ('MQTT-Nachrichten ignorieren', 'Ignorer les messages MQTT'),
  'oktomqtt': (
    'Konfiguration für MQTT freigeben',
    'Partager la configuration via MQTT',
  ),
  'configoktomqtt': (
    'Konfiguration für MQTT freigeben',
    'Partager la configuration via MQTT',
  ),
  'femlnamode': ('FEM-/LNA-Modus', 'Mode FEM / LNA'),
  'bluetoothenabled': ('Bluetooth aktivieren', 'Activer le Bluetooth'),
  'pairingmode': ('Bluetooth-Kopplung', 'Appairage Bluetooth'),
  'fixedpin': ('Feste Bluetooth-PIN', 'PIN Bluetooth fixe'),
  'bluetoothpin': ('Bluetooth-PIN', 'PIN Bluetooth'),
  'publickey': ('Öffentlicher Schlüssel', 'Clé publique'),
  'privatekey': ('Privater Schlüssel', 'Clé privée'),
  'adminkey': ('Admin-Schlüssel', 'Clé d’administration'),
  'manageddevice': ('Verwaltetes Gerät', 'Appareil géré'),
  'ismanaged': ('Verwaltetes Gerät', 'Appareil géré'),
  'serialconsole': ('Serielle Konsole', 'Console série'),
  'debuglogs': ('Diagnoseprotokolle', 'Journaux de diagnostic'),
  'debuglogapienabled': ('Diagnoseprotokolle', 'Journaux de diagnostic'),
  'packetsignaturepolicy': ('Signaturprüfung', 'Vérification des signatures'),
  'adminchannelenabled': (
    'Admin-Kanal aktivieren',
    'Activer le canal d’administration',
  ),
  'mqttenabled': ('MQTT aktivieren', 'Activer MQTT'),
  'address': ('Serveradresse', 'Adresse du serveur'),
  'username': ('Benutzername', 'Nom d’utilisateur'),
  'encryptionenabled': ('Verschlüsselung aktivieren', 'Activer le chiffrement'),
  'tlsenabled': ('TLS aktivieren', 'Activer TLS'),
  'roottopic': ('MQTT-Basistopic', 'Sujet racine MQTT'),
  'root': ('MQTT-Basistopic', 'Sujet racine MQTT'),
  'mqttclientproxy': ('MQTT über das Handy', 'MQTT via le téléphone'),
  'proxytoclientenabled': ('MQTT über das Handy', 'MQTT via le téléphone'),
  'mapreporting': (
    'Kartendaten über MQTT senden',
    'Envoyer la position via MQTT',
  ),
  'mapreportingenabled': (
    'Kartendaten über MQTT senden',
    'Envoyer la position via MQTT',
  ),
  'mapreportsettings': ('Kartenübertragung', 'Transmission de la carte'),
  'mappublishinterval': (
    'Intervall der Kartenübertragung',
    'Intervalle de transmission de la carte',
  ),
  'publishintervalsecs': (
    'Intervall der Kartenübertragung',
    'Intervalle de transmission de la carte',
  ),
  'reportlocation': (
    'Position über MQTT veröffentlichen',
    'Publier la position via MQTT',
  ),
  'shouldreportlocation': (
    'Position über MQTT veröffentlichen',
    'Publier la position via MQTT',
  ),
  'neighborinfoenabled': (
    'Nachbarinformationen aktivieren',
    'Activer les informations des voisins',
  ),
  'transmitoverlora': ('Über LoRa senden', 'Transmettre via LoRa'),
  'detectionsensorenabled': (
    'Erkennungssensor aktivieren',
    'Activer le capteur de détection',
  ),
  'minimumtimebetweendetectionbroadcasts': (
    'Mindestintervall der Erkennung',
    'Intervalle minimal de détection',
  ),
  'minimumbroadcastsecs': (
    'Mindestintervall der Erkennung',
    'Intervalle minimal de détection',
  ),
  'statebroadcastinterval': (
    'Intervall der Statusübertragung',
    'Intervalle d’émission de l’état',
  ),
  'statebroadcastsecs': (
    'Intervall der Statusübertragung',
    'Intervalle d’émission de l’état',
  ),
  'sendbell': ('Klingelsignal mitsenden', 'Envoyer un signal sonore'),
  'name': ('Name', 'Nom'),
  'gpiopintomonitor': ('Überwachter GPIO', 'GPIO surveillé'),
  'monitorpin': ('Überwachter GPIO', 'GPIO surveillé'),
  'triggertype': ('Auslöser', 'Déclencheur'),
  'detectiontriggertype': ('Auslöser', 'Déclencheur'),
  'usespullupresistor': (
    'Pull-up-Widerstand verwenden',
    'Utiliser une résistance de rappel',
  ),
  'usepullup': (
    'Pull-up-Widerstand verwenden',
    'Utiliser une résistance de rappel',
  ),
  'codec2enabled': ('Codec2 aktivieren', 'Activer Codec2'),
  'pttpin': ('Sprechtasten-GPIO', 'GPIO du bouton PTT'),
  'bitrate': ('Bitrate', 'Débit binaire'),
  'i2sws': ('I2S WS', 'I2S WS'),
  'i2ssd': ('I2S SD', 'I2S SD'),
  'i2sdin': ('I2S DIN', 'I2S DIN'),
  'i2ssck': ('I2S SCK', 'I2S SCK'),
  'paxcounterenabled': (
    'Personenzähler aktivieren',
    'Activer le compteur de personnes',
  ),
  'paxcounterupdateinterval': (
    'Intervall des Personenzählers',
    'Intervalle du compteur de personnes',
  ),
  'wifithreshold': ('WLAN-RSSI-Schwelle', 'Seuil RSSI Wi-Fi'),
  'blethreshold': ('BLE-RSSI-Schwelle', 'Seuil RSSI BLE'),
  'minimumpositioninterval': (
    'Mindestintervall eingehender Positionen',
    'Intervalle minimal des positions reçues',
  ),
  'positionminintervalsecs': (
    'Mindestintervall eingehender Positionen',
    'Intervalle minimal des positions reçues',
  ),
  'directnodeinfomaxhops': (
    'Maximale Hops für direkte Geräteinfos',
    'Sauts maximaux pour les informations directes',
  ),
  'nodeinfodirectresponsemaxhops': (
    'Maximale Hops für direkte Geräteinfos',
    'Sauts maximaux pour les informations directes',
  ),
  'ratelimitwindow': (
    'Zeitfenster der Paketbegrenzung',
    'Fenêtre de limitation des paquets',
  ),
  'ratelimitwindowsecs': (
    'Zeitfenster der Paketbegrenzung',
    'Fenêtre de limitation des paquets',
  ),
  'ratelimitmaxpackets': (
    'Maximale Pakete je Zeitfenster',
    'Paquets maximaux par fenêtre',
  ),
  'unknownpacketthreshold': (
    'Schwelle für unbekannte Pakete',
    'Seuil des paquets inconnus',
  ),
  'serialenabled': (
    'Serielle Schnittstelle aktivieren',
    'Activer l’interface série',
  ),
  'echo': ('Gesendete Daten zurückmelden', 'Renvoyer les données émises'),
  'receivedatarxdgpiopin': (
    'Serieller Empfangs-GPIO',
    'GPIO de réception série',
  ),
  'rxd': ('Serieller Empfangs-GPIO', 'GPIO de réception série'),
  'transmitdatatxdgpiopin': ('Serieller Sende-GPIO', 'GPIO d’émission série'),
  'txd': ('Serieller Sende-GPIO', 'GPIO d’émission série'),
  'baud': ('Baudrate', 'Vitesse en bauds'),
  'timeout': ('Zeitlimit', 'Délai maximal'),
  'mode': ('Modus', 'Mode'),
  'serialhalonly': (
    'Nur serielle Hardware verwenden',
    'Utiliser uniquement le matériel série',
  ),
  'overrideconsoleserialport': (
    'Konsolenanschluss ersetzen',
    'Remplacer le port de console',
  ),
  'externalnotificationenabled': (
    'Externe Benachrichtigungen aktivieren',
    'Activer les notifications externes',
  ),
  'gpiooutputduration': ('Dauer des GPIO-Signals', 'Durée du signal GPIO'),
  'outputms': ('Dauer des GPIO-Signals', 'Durée du signal GPIO'),
  'outputpingpio': ('Ausgangs-GPIO', 'GPIO de sortie'),
  'output': ('Ausgangs-GPIO', 'GPIO de sortie'),
  'outputpinvibragpio': ('Vibrations-GPIO', 'GPIO du vibreur'),
  'outputvibra': ('Vibrations-GPIO', 'GPIO du vibreur'),
  'outputpinbuzzergpio': ('Summer-Ausgangs-GPIO', 'GPIO de sortie du buzzer'),
  'outputbuzzer': ('Summer-Ausgangs-GPIO', 'GPIO de sortie du buzzer'),
  'active': ('Ausgang aktiv bei hohem Pegel', 'Sortie active à l’état haut'),
  'alertwhenreceivingamessage': (
    'Signal bei neuer Nachricht',
    'Signal à réception d’un message',
  ),
  'alertmessage': (
    'Signal bei neuer Nachricht',
    'Signal à réception d’un message',
  ),
  'vibramotoralert': (
    'Vibration bei neuer Nachricht',
    'Vibration à réception d’un message',
  ),
  'alertmessagevibra': (
    'Vibration bei neuer Nachricht',
    'Vibration à réception d’un message',
  ),
  'alertgpiobuzzerwhenreceivingamessage': (
    'Summer bei neuer Nachricht',
    'Buzzer à réception d’un message',
  ),
  'alertmessagebuzzer': (
    'Summer bei neuer Nachricht',
    'Buzzer à réception d’un message',
  ),
  'alertwhenreceivingabell': (
    'Signal bei Klingelsignal',
    'Alerte au signal sonore',
  ),
  'alertbell': ('Signal bei Klingelsignal', 'Alerte au signal sonore'),
  'alertgpiovibramotorwhenreceivingabell': (
    'Vibration bei Klingelsignal',
    'Vibration au signal sonore',
  ),
  'alertbellvibra': (
    'Vibration bei Klingelsignal',
    'Vibration au signal sonore',
  ),
  'alertgpiobuzzerwhenreceivingabell': (
    'Summer bei Klingelsignal',
    'Buzzer au signal sonore',
  ),
  'alertbellbuzzer': ('Summer bei Klingelsignal', 'Buzzer au signal sonore'),
  'usepwmbuzzer': ('PWM-Summer verwenden', 'Utiliser un buzzer PWM'),
  'usepwm': ('PWM-Summer verwenden', 'Utiliser un buzzer PWM'),
  'nagtimeout': ('Dauer der Benachrichtigung', 'Durée de la notification'),
  'usei2sasbuzzer': (
    'I2S-Lautsprecher verwenden',
    'Utiliser le haut-parleur I2S',
  ),
  'storeandforwardenabled': (
    'Store & Forward aktivieren',
    'Activer Store & Forward',
  ),
  'sendheartbeat': ('Lebenszeichen senden', 'Envoyer un signal de présence'),
  'heartbeat': ('Lebenszeichen senden', 'Envoyer un signal de présence'),
  'numberofrecords': (
    'Anzahl gespeicherter Nachrichten',
    'Nombre de messages enregistrés',
  ),
  'records': (
    'Anzahl gespeicherter Nachrichten',
    'Nombre de messages enregistrés',
  ),
  'historyreturnmax': (
    'Maximale Nachrichten pro Abruf',
    'Messages maximaux par récupération',
  ),
  'historyreturnwindow': (
    'Zeitraum des Nachrichtenverlaufs',
    'Période de l’historique',
  ),
  'server': ('Als Server verwenden', 'Utiliser comme serveur'),
  'isserver': ('Als Server verwenden', 'Utiliser comme serveur'),
  'rangetestenabled': (
    'Reichweitentest aktivieren',
    'Activer le test de portée',
  ),
  'senderinterval': (
    'Sendeintervall des Tests',
    'Intervalle d’émission du test',
  ),
  'sender': ('Sendeintervall des Tests', 'Intervalle d’émission du test'),
  'save': ('Testergebnisse speichern', 'Enregistrer les résultats du test'),
  'clearonreboot': (
    'Testergebnisse bei Neustart löschen',
    'Effacer les résultats au redémarrage',
  ),
  'devicemetricsinterval': (
    'Intervall der Gerätemesswerte',
    'Intervalle des mesures de l’appareil',
  ),
  'deviceupdateinterval': (
    'Intervall der Gerätemesswerte',
    'Intervalle des mesures de l’appareil',
  ),
  'environmentmetricsinterval': (
    'Intervall der Umweltmesswerte',
    'Intervalle des mesures environnementales',
  ),
  'environmentupdateinterval': (
    'Intervall der Umweltmesswerte',
    'Intervalle des mesures environnementales',
  ),
  'environmentmetricsenabled': (
    'Umweltmesswerte erfassen',
    'Mesurer les données environnementales',
  ),
  'environmentmeasurementenabled': (
    'Umweltmesswerte erfassen',
    'Mesurer les données environnementales',
  ),
  'showondevicescreen': (
    'Umweltmesswerte anzeigen',
    'Afficher les mesures environnementales',
  ),
  'environmentscreenenabled': (
    'Umweltmesswerte anzeigen',
    'Afficher les mesures environnementales',
  ),
  'displayfahrenheit': (
    'Temperatur in Fahrenheit',
    'Température en Fahrenheit',
  ),
  'environmentdisplayfahrenheit': (
    'Temperatur in Fahrenheit',
    'Température en Fahrenheit',
  ),
  'airqualitymetricsenabled': (
    'Luftqualität erfassen',
    'Mesurer la qualité de l’air',
  ),
  'airqualityenabled': ('Luftqualität erfassen', 'Mesurer la qualité de l’air'),
  'airqualitymetricsinterval': (
    'Intervall der Luftqualitätsmessung',
    'Intervalle des mesures de qualité de l’air',
  ),
  'airqualityinterval': (
    'Intervall der Luftqualitätsmessung',
    'Intervalle des mesures de qualité de l’air',
  ),
  'airqualityscreenenabled': (
    'Luftqualität anzeigen',
    'Afficher la qualité de l’air',
  ),
  'powermeasurementenabled': (
    'Strommessung aktivieren',
    'Activer les mesures électriques',
  ),
  'powermetricsinterval': (
    'Intervall der Strommessung',
    'Intervalle des mesures électriques',
  ),
  'powerupdateinterval': (
    'Intervall der Strommessung',
    'Intervalle des mesures électriques',
  ),
  'powerscreen': (
    'Strommesswerte anzeigen',
    'Afficher les mesures électriques',
  ),
  'powerscreenenabled': (
    'Strommesswerte anzeigen',
    'Afficher les mesures électriques',
  ),
  'broadcastdevicemetrics': (
    'Gerätemesswerte über Mesh senden',
    'Transmettre les mesures via le mesh',
  ),
  'devicetelemetryenabled': (
    'Gerätemesswerte über Mesh senden',
    'Transmettre les mesures via le mesh',
  ),
  'healthmeasurementenabled': (
    'Gesundheitsmesswerte erfassen',
    'Mesurer les données de santé',
  ),
  'healthscreenenabled': (
    'Gesundheitsmesswerte anzeigen',
    'Afficher les mesures de santé',
  ),
  'healthupdateinterval': (
    'Intervall der Gesundheitsmesswerte',
    'Intervalle des mesures de santé',
  ),
  'rotary1': ('Drehregler aktivieren', 'Activer l’encodeur rotatif'),
  'rotary1enabled': ('Drehregler aktivieren', 'Activer l’encodeur rotatif'),
  'pina': ('Drehregler-GPIO A', 'GPIO A de l’encodeur'),
  'inputbrokerpina': ('Drehregler-GPIO A', 'GPIO A de l’encodeur'),
  'pinb': ('Drehregler-GPIO B', 'GPIO B de l’encodeur'),
  'inputbrokerpinb': ('Drehregler-GPIO B', 'GPIO B de l’encodeur'),
  'presspin': ('Drehregler-Tasten-GPIO', 'GPIO du bouton de l’encodeur'),
  'inputbrokerpinpress': (
    'Drehregler-Tasten-GPIO',
    'GPIO du bouton de l’encodeur',
  ),
  'clockwiserotaryevent': (
    'Aktion beim Rechtsdrehen',
    'Action en tournant à droite',
  ),
  'inputbrokereventcw': (
    'Aktion beim Rechtsdrehen',
    'Action en tournant à droite',
  ),
  'counterclockwiserotaryevent': (
    'Aktion beim Linksdrehen',
    'Action en tournant à gauche',
  ),
  'inputbrokereventccw': (
    'Aktion beim Linksdrehen',
    'Action en tournant à gauche',
  ),
  'encoderpressevent': ('Aktion beim Drücken', 'Action en appuyant'),
  'inputbrokereventpress': ('Aktion beim Drücken', 'Action en appuyant'),
  'updown1': ('Auf-/Ab-Tasten aktivieren', 'Activer les boutons haut / bas'),
  'updown1enabled': (
    'Auf-/Ab-Tasten aktivieren',
    'Activer les boutons haut / bas',
  ),
  'ledstate': ('LED aktivieren', 'Activer la LED'),
  'current': ('LED-Stromstärke', 'Intensité de la LED'),
  'red': ('Rot', 'Rouge'),
  'green': ('Grün', 'Vert'),
  'blue': ('Blau', 'Bleu'),
  'message': ('Nachricht', 'Message'),
  'messages': ('Nachrichtenvorlagen', 'Messages prédéfinis'),
  'rtttl': ('Klingelton (RTTTL)', 'Sonnerie (RTTTL)'),
  'interval': ('Intervall', 'Intervalle'),
  'team': ('Teamfarbe', 'Couleur de l’équipe'),
  'index': ('Index', 'Index'),
  'id': ('Geräte-ID', 'Identifiant de l’appareil'),
  'longname': ('Gerätename', 'Nom de l’appareil'),
  'shortname': ('Kurzname', 'Nom court'),
  'hwmodel': ('Hardwaremodell', 'Modèle matériel'),
  'islicensed': (
    'Lizenziertes Amateurfunkgerät',
    'Appareil radioamateur sous licence',
  ),
  'ismuted': ('Stummgeschaltet', 'Muet'),
  'psk': ('Kanalschlüssel', 'Clé du canal'),
  'uplinkenabled': ('Zum MQTT-Server senden', 'Transmettre au serveur MQTT'),
  'downlinkenabled': ('Vom MQTT-Server empfangen', 'Recevoir du serveur MQTT'),
  'settings': ('Kanaleinstellungen', 'Paramètres du canal'),
  'modulesettings': (
    'Zusätzliche Kanaloptionen',
    'Options supplémentaires du canal',
  ),
  'positionprecision': ('Positionsgenauigkeit', 'Précision de position'),
  'useaead': ('AEAD-Verschlüsselung verwenden', 'Utiliser le chiffrement AEAD'),
  'channelindex': ('Kanalindex', 'Index du canal'),
  'channel': ('Kanal', 'Canal'),
  'broadcastofferchannel': (
    'Kanalangebot senden',
    'Diffuser une offre de canal',
  ),
  'broadcastofferregion': (
    'Region des Kanalangebots',
    'Région de l’offre de canal',
  ),
  'broadcastofferpreset': (
    'Funkprofil des Kanalangebots',
    'Profil radio de l’offre de canal',
  ),
  'broadcastofferfrequencyslot': (
    'Frequenzslot des Kanalangebots',
    'Fréquence de l’offre de canal',
  ),
  'broadcasttargets': ('Sendeziele', 'Destinations de diffusion'),
  'availablepins': ('Verfügbare GPIOs', 'GPIO disponibles'),
  'gpiopin': ('GPIO', 'GPIO'),
  'type': ('Typ', 'Type'),
  'allowundefinedpinaccess': (
    'Zugriff auf nicht definierte GPIOs',
    'Accès aux GPIO non définis',
  ),
  'flags': ('Optionen', 'Options'),
  'statusmessage': ('Statusnachricht', 'Message d’état'),
  'version': ('Versionsnummer', 'Numéro de version'),
  'screenbrightness': ('Displayhelligkeit', 'Luminosité de l’écran'),
  'screentimeout': ('Display-Zeitlimit', 'Délai d’extinction de l’écran'),
  'screenlock': ('Displaysperre', 'Verrouillage de l’écran'),
  'settingslock': ('Einstellungen sperren', 'Verrouiller les paramètres'),
  'pincode': ('PIN', 'PIN'),
  'theme': ('Farbschema', 'Thème'),
  'alertenabled': ('Akustisches Signal aktivieren', 'Activer le signal sonore'),
  'bannerenabled': (
    'Nachrichtenbanner aktivieren',
    'Activer les bannières de messages',
  ),
  'ringtoneid': ('Klingeltonnummer', 'Numéro de sonnerie'),
  'language': ('Gerätesprache', 'Langue de l’appareil'),
  'nodefilter': ('Gerätefilter', 'Filtre des nœuds'),
  'nodehighlight': ('Geräte hervorheben', 'Mettre les nœuds en évidence'),
  'calibrationdata': ('Kalibrierungsdaten', 'Données d’étalonnage'),
  'mapdata': ('Kartenansicht', 'Vue de la carte'),
  'compassmode': ('Kompassmodus', 'Mode du compas'),
  'screenrgbcolor': ('Displayfarbe (RGB)', 'Couleur de l’écran (RGB)'),
  'isclockfaceanalog': ('Analoge Uhr', 'Horloge analogique'),
  'gpsformat': ('Koordinatenformat', 'Format des coordonnées'),
  'positionswitch': ('Position anzeigen', 'Afficher la position'),
  'telemetryswitch': ('Telemetrie anzeigen', 'Afficher la télémétrie'),
  'publickeyswitch': (
    'Öffentliche Schlüssel anzeigen',
    'Afficher les clés publiques',
  ),
  'chatswitch': ('Chat anzeigen', 'Afficher le chat'),
  'iaqswitch': ('Luftqualität anzeigen', 'Afficher la qualité de l’air'),
  'offlineswitch': ('Offline-Geräte anzeigen', 'Afficher les nœuds hors ligne'),
  'unknownswitch': (
    'Unbekannte Geräte anzeigen',
    'Afficher les nœuds inconnus',
  ),
  'hopsaway': ('Entfernung in Hops', 'Distance en sauts'),
  'home': ('Heimatposition', 'Position d’origine'),
  'nodename': ('Gerätename', 'Nom du nœud'),
  'nodestatus': ('Gerätestatus', 'État du nœud'),
  'style': ('Darstellung', 'Style'),
  'followgps': ('GPS-Position folgen', 'Suivre la position GPS'),
  'latitude': ('Breitengrad', 'Latitude'),
  'longitude': ('Längengrad', 'Longitude'),
  'zoom': ('Zoomstufe', 'Niveau de zoom'),
  'enabled': ('Aktivieren', 'Activer'),
  'automaticallyaddcontacts': (
    'Kontakte automatisch hinzufügen',
    'Ajouter automatiquement les contacts',
  ),
  'shareadvertisementposition': (
    'Position in Geräteankündigungen teilen',
    'Partager la position dans les annonces',
  ),
  'batterytelemetryrequests': (
    'Batterieabfragen erlauben',
    'Autoriser les demandes de batterie',
  ),
  'locationtelemetryrequests': (
    'Positionsabfragen erlauben',
    'Autoriser les demandes de position',
  ),
  'environmenttelemetryrequests': (
    'Umweltabfragen erlauben',
    'Autoriser les demandes environnementales',
  ),
  'additionalacknowledgements': (
    'Zusätzliche Empfangsbestätigungen',
    'Accusés de réception supplémentaires',
  ),
  'rxdelaybase': (
    'Basis der Empfangsverzögerung',
    'Base du délai de réception',
  ),
  'airtimefactor': ('Sendezeitfaktor', 'Facteur de temps d’émission'),
  'overwriteoldestcontactwhenfull': (
    'Ältesten Kontakt bei voller Liste ersetzen',
    'Remplacer le plus ancien contact si la liste est pleine',
  ),
  'companions': (
    'Companion-Geräte hinzufügen',
    'Ajouter les appareils compagnons',
  ),
  'repeaters': ('Repeater hinzufügen', 'Ajouter les répéteurs'),
  'roomservers': ('Raumserver hinzufügen', 'Ajouter les serveurs de salon'),
  'sensors': ('Sensoren hinzufügen', 'Ajouter les capteurs'),
  'maximumadvertisementhops': (
    'Maximale Hops für Geräteankündigungen',
    'Sauts maximaux pour les annonces',
  ),
  'repeatmeshtraffic': (
    'Mesh-Verkehr weiterleiten',
    'Retransmettre le trafic mesh',
  ),
  'scopename': ('Bereichsname', 'Nom de la portée'),
  'scopekeybase64': ('Bereichsschlüssel (Base64)', 'Clé de portée (Base64)'),
};

const _englishOptionLabels = <String, String>{
  'packetsignaturepolicybalanced': 'Balanced',
  'packetsignaturepolicycompatible': 'Compatible',
  'packetsignaturepolicystrict': 'Strict',
  'bauddefault': 'Default',
  'codec2default': 'Default',
  'oledauto': 'Automatic',
  'oledsh1106': 'SH1106',
  'oledsh1107': 'SH1107',
  'oledsh1107128128': 'SH1107 · 128 × 128',
  'oledsh1107rotated': 'SH1107 · rotated',
  'oledssd1306': 'SSD1306',
  'lora24': 'LoRa · 2.4 GHz',
  'eun868': 'EU narrow · 868 MHz',
  'longfast': 'Long Fast',
  'longmoderate': 'Long Moderate',
  'longslow': 'Long Slow',
  'longturbo': 'Long Turbo',
  'mediumfast': 'Medium Fast',
  'mediumslow': 'Medium Slow',
  'mediumturbo': 'Medium Turbo',
  'shortfast': 'Short Fast',
  'shortslow': 'Short Slow',
  'shortturbo': 'Short Turbo',
  'verylongslow': 'Very Long Slow',
};

const _optionLabels = <String, (String, String)>{
  'default': ('Standard', 'Par défaut'),
  'bauddefault': ('Standard', 'Par défaut'),
  'codec2default': ('Standard', 'Par défaut'),
  'enabled': ('Aktiviert', 'Activé'),
  'disabled': ('Deaktiviert', 'Désactivé'),
  'unset': ('Nicht festgelegt', 'Non défini'),
  'none': ('Keine', 'Aucun'),
  'unknown': ('Unbekannt', 'Inconnu'),
  'unused': ('Nicht verwendet', 'Non utilisé'),
  'notpresent': ('Nicht vorhanden', 'Absent'),
  'deny': ('Nicht erlauben', 'Refuser'),
  'selectedcontacts': ('Ausgewählte Kontakte', 'Contacts sélectionnés'),
  'everyone': ('Alle', 'Tout le monde'),
  'client': ('Client', 'Client'),
  'clientbase': ('Client-Basisstation', 'Station de base client'),
  'clienthidden': ('Client ohne Geräteankündigung', 'Client sans annonce'),
  'clientmute': ('Client ohne Weiterleitung', 'Client sans retransmission'),
  'router': ('Router', 'Routeur'),
  'routerclient': ('Router und Client', 'Routeur et client'),
  'routerlate': (
    'Router mit später Weiterleitung',
    'Routeur à retransmission retardée',
  ),
  'repeater': ('Repeater', 'Répéteur'),
  'tracker': ('Positionssender', 'Suivi de position'),
  'sensor': ('Sensor', 'Capteur'),
  'lostandfound': ('Fundgerät', 'Objet perdu'),
  'tak': ('TAK', 'TAK'),
  'taktracker': ('TAK-Positionssender', 'Suivi de position TAK'),
  'all': ('Alle', 'Tous'),
  'allenabled': ('Alle eingeschaltet', 'Tous activés'),
  'allskipdecoding': ('Alle ohne Entschlüsselung', 'Tous sans décodage'),
  'knownonly': ('Nur bekannte Geräte', 'Nœuds connus uniquement'),
  'localonly': ('Nur lokal', 'Local uniquement'),
  'coreportnumsonly': (
    'Nur Kernprotokolle',
    'Protocoles essentiels uniquement',
  ),
  'nobroadcast': ('Keine Rundsendungen', 'Sans diffusion générale'),
  'directmsgonly': ('Nur Direktnachrichten', 'Messages directs uniquement'),
  'notificationsonly': ('Nur Benachrichtigungen', 'Notifications uniquement'),
  'systemonly': ('Nur Systemsignale', 'Signaux système uniquement'),
  'randompin': ('Zufällige PIN', 'PIN aléatoire'),
  'fixedpin': ('Feste PIN', 'PIN fixe'),
  'nopin': ('Ohne PIN', 'Sans PIN'),
  'dhcp': ('Automatisch (DHCP)', 'Automatique (DHCP)'),
  'static': ('Statische IP-Adresse', 'Adresse IP fixe'),
  'metric': ('Metrisch', 'Métrique'),
  'imperial': ('Imperial', 'Impérial'),
  'oledauto': ('Automatisch', 'Automatique'),
  'oledsh1107rotated': ('SH1107 · gedreht', 'SH1107 · pivoté'),
  'color': ('Farbe', 'Couleur'),
  'twocolor': ('Zweifarbig', 'Bicolore'),
  'inverted': ('Invertiert', 'Inversé'),
  'packetsignaturepolicybalanced': ('Ausgewogen', 'Équilibré'),
  'packetsignaturepolicycompatible': ('Kompatibel', 'Compatible'),
  'packetsignaturepolicystrict': ('Streng', 'Strict'),
  'logiclow': ('Niedriger Pegel', 'Niveau bas'),
  'logichigh': ('Hoher Pegel', 'Niveau haut'),
  'fallingedge': ('Fallende Flanke', 'Front descendant'),
  'risingedge': ('Steigende Flanke', 'Front montant'),
  'eitheredgeactivehigh': (
    'Beide Flanken · aktiv bei hohem Pegel',
    'Deux fronts · actif à l’état haut',
  ),
  'eitheredgeactivelow': (
    'Beide Flanken · aktiv bei niedrigem Pegel',
    'Deux fronts · actif à l’état bas',
  ),
  'digitalread': ('Digitaler Eingang', 'Entrée numérique'),
  'digitalwrite': ('Digitaler Ausgang', 'Sortie numérique'),
  'up': ('Nach oben', 'Haut'),
  'down': ('Nach unten', 'Bas'),
  'left': ('Nach links', 'Gauche'),
  'right': ('Nach rechts', 'Droite'),
  'select': ('Auswählen', 'Sélectionner'),
  'back': ('Zurück', 'Retour'),
  'cancel': ('Abbrechen', 'Annuler'),
  'primary': ('Primärkanal', 'Canal principal'),
  'secondary': ('Sekundärkanal', 'Canal secondaire'),
  'scanning': ('Kanalsuche', 'Recherche de canaux'),
  'dark': ('Dunkel', 'Sombre'),
  'light': ('Hell', 'Clair'),
  'dynamic': ('Dynamisch', 'Dynamique'),
  'fixedring': ('Fester Kompassring', 'Anneau du compas fixe'),
  'freezeheading': ('Richtung fixieren', 'Figer la direction'),
  'red': ('Rot', 'Rouge'),
  'green': ('Grün', 'Vert'),
  'blue': ('Blau', 'Bleu'),
  'white': ('Weiß', 'Blanc'),
  'yellow': ('Gelb', 'Jaune'),
  'orange': ('Orange', 'Orange'),
  'magenta': ('Magenta', 'Magenta'),
  'maroon': ('Dunkelrot', 'Bordeaux'),
  'purple': ('Violett', 'Violet'),
  'darkblue': ('Dunkelblau', 'Bleu foncé'),
  'cyan': ('Cyan', 'Cyan'),
  'teal': ('Türkis', 'Turquoise'),
  'darkgreen': ('Dunkelgrün', 'Vert foncé'),
  'brown': ('Braun', 'Marron'),
  'unspecifedcolor': ('Nicht festgelegt', 'Non défini'),
  'unspecifed': ('Nicht festgelegt', 'Non défini'),
  'teammember': ('Teammitglied', 'Membre de l’équipe'),
  'teamlead': ('Teamleitung', 'Chef d’équipe'),
  'medic': ('Sanitäter', 'Secouriste'),
  'forwardobserver': ('Beobachter', 'Observateur'),
  'german': ('Deutsch', 'Allemand'),
  'english': ('Englisch', 'Anglais'),
  'french': ('Französisch', 'Français'),
  'spanish': ('Spanisch', 'Espagnol'),
  'italian': ('Italienisch', 'Italien'),
  'portuguese': ('Portugiesisch', 'Portugais'),
  'dutch': ('Niederländisch', 'Néerlandais'),
  'danish': ('Dänisch', 'Danois'),
  'swedish': ('Schwedisch', 'Suédois'),
  'norwegian': ('Norwegisch', 'Norvégien'),
  'finnish': ('Finnisch', 'Finnois'),
  'polish': ('Polnisch', 'Polonais'),
  'czech': ('Tschechisch', 'Tchèque'),
  'hungarian': ('Ungarisch', 'Hongrois'),
  'greek': ('Griechisch', 'Grec'),
  'russian': ('Russisch', 'Russe'),
  'ukrainian': ('Ukrainisch', 'Ukrainien'),
  'turkish': ('Türkisch', 'Turc'),
  'bulgarian': ('Bulgarisch', 'Bulgare'),
  'slovenian': ('Slowenisch', 'Slovène'),
  'serbian': ('Serbisch', 'Serbe'),
  'azerbaijani': ('Aserbaidschanisch', 'Azéri'),
  'simplifiedchinese': ('Chinesisch · vereinfacht', 'Chinois simplifié'),
  'traditionalchinese': ('Chinesisch · traditionell', 'Chinois traditionnel'),
};

const _fieldDescriptions = <String, (String, String)>{
  'buttongpio': (
    'GPIO-Anschluss der Benutzertaste. Bei passenden Geräten kann die Taste auf einen anderen Anschluss gelegt werden.',
    'Broche GPIO du bouton utilisateur. Les appareils compatibles permettent de modifier cette broche.',
  ),
  'buzzergpio': (
    'GPIO-Anschluss des PWM-Summers.',
    'Broche GPIO du buzzer PWM.',
  ),
  'nodeinfobroadcastinterval': (
    'Zeit zwischen den Geräteankündigungen. Standardmäßig 900 Sekunden.',
    'Délai entre les annonces du nœud. Valeur par défaut : 900 secondes.',
  ),
  'doubletapasbutton': (
    'Ein Doppeltippen auf ein Gerät mit passendem Bewegungssensor zählt als Tastendruck.',
    'Un double appui sur un appareil équipé d’un capteur compatible est traité comme un appui sur le bouton.',
  ),
  'disabletripleclick': (
    'Deaktiviert die Funktion, die durch dreimaliges Drücken der Gerätetaste ausgelöst wird.',
    'Désactive le raccourci déclenché par trois appuis sur le bouton de l’appareil.',
  ),
  'timezone': ('Zeitzone im POSIX-Format.', 'Fuseau horaire au format POSIX.'),
  'ledheartbeat': (
    'Deaktiviert das regelmäßige Blinken der Status-LED. Lade- und GPS-LEDs sind davon ausgenommen.',
    'Désactive le clignotement régulier de la LED d’état. Les LED de charge et de GPS ne sont pas concernées.',
  ),
  'broadcastinterval': (
    'Maximale Zeit zwischen zwei Positionsübertragungen.',
    'Délai maximal entre deux transmissions de position.',
  ),
  'fixedposition': (
    'Das Gerät sendet die zuletzt gespeicherten Koordinaten anstelle einer laufend aktualisierten GPS-Position.',
    'L’appareil transmet les dernières coordonnées enregistrées au lieu d’une position GPS actualisée.',
  ),
  'updateinterval': (
    'Zeit zwischen den Aktualisierungen.',
    'Délai entre les mises à jour.',
  ),
  'positionflags': (
    'Legt fest, welche zusätzlichen Angaben in Positionsnachrichten enthalten sind.',
    'Définit les informations supplémentaires incluses dans les messages de position.',
  ),
  'gpsreceivegpio': (
    'GPIO-Anschluss für den GPS-Empfang (RX).',
    'Broche GPIO de réception GPS (RX).',
  ),
  'gpstransmitgpio': (
    'GPIO-Anschluss für die GPS-Ausgabe (TX).',
    'Broche GPIO d’émission GPS (TX).',
  ),
  'gpsengpio': (
    'GPIO-Anschluss zum Einschalten des GPS-Moduls.',
    'Broche GPIO d’activation du module GPS.',
  ),
  'minimumdistance': (
    'Mindestbewegung, bevor die intelligente Positionsübertragung ausgelöst werden kann.',
    'Déplacement minimal avant qu’une transmission intelligente de position puisse être déclenchée.',
  ),
  'minimuminterval': (
    'Kürzester Abstand zwischen Positionsübertragungen, sobald die Mindestentfernung erreicht ist.',
    'Délai minimal entre les transmissions de position une fois la distance minimale atteinte.',
  ),
  'powersaving': (
    'Versetzt das Gerät möglichst oft in den Schlafmodus. Bei Tracker und Sensor kann auch der Funk schlafen. Für die dauerhafte Verbindung zur Handy-App ist diese Einstellung ungeeignet.',
    'Met l’appareil en veille aussi souvent que possible. En mode suivi ou capteur, la radio peut également dormir. Ce réglage ne convient pas à une connexion continue avec l’application du téléphone.',
  ),
  'shutdownonpowerloss': (
    'Zeit bis zum Abschalten nach Trennung der externen Stromversorgung. Mit 0 deaktiviert.',
    'Délai avant l’arrêt après déconnexion de l’alimentation externe. 0 désactive cette fonction.',
  ),
  'wifienabled': (
    'WLAN auf dem Funkgerät aktivieren. Dabei wird die Bluetooth-Verbindung zur App deaktiviert.',
    'Active le Wi-Fi sur l’appareil radio. La connexion Bluetooth avec l’application est alors désactivée.',
  ),
  'ssid': (
    'Name des WLANs, mit dem sich das Gerät verbinden soll.',
    'Nom du réseau Wi-Fi auquel l’appareil doit se connecter.',
  ),
  'ntpserver': (
    'Serveradresse für den Zeitabgleich. Standardmäßig meshtastic.pool.ntp.org.',
    'Adresse du serveur de synchronisation de l’heure. Par défaut : meshtastic.pool.ntp.org.',
  ),
  'ethernetenabled': (
    'Ethernet aktivieren. Dabei wird die Bluetooth-Verbindung zur App deaktiviert.',
    'Active Ethernet. La connexion Bluetooth avec l’application est alors désactivée.',
  ),
  'enabledprotocols': (
    'Erlaubt das Verteilen von Paketen per UDP im lokalen Netzwerk.',
    'Permet la diffusion de paquets par UDP sur le réseau local.',
  ),
  'screenonfor': (
    'Zeit, die das Display nach einem Tastendruck oder einer eingehenden Nachricht eingeschaltet bleibt.',
    'Durée pendant laquelle l’écran reste allumé après un appui sur le bouton ou un message reçu.',
  ),
  'carouselinterval': (
    'Zeit bis zum automatischen Wechsel auf die nächste Displayseite.',
    'Délai avant le passage automatique à la page suivante de l’écran.',
  ),
  'flipscreen': (
    'Dreht die Anzeige vertikal um.',
    'Retourne l’affichage verticalement.',
  ),
  'displayunits': (
    'Maßeinheiten, die auf dem Gerätedisplay verwendet werden.',
    'Unités de mesure utilisées sur l’écran de l’appareil.',
  ),
  'oledtype': (
    'Ersetzt die automatische Erkennung des OLED-Displays.',
    'Remplace la détection automatique de l’écran OLED.',
  ),
  'displaymode': (
    'Legt das Layout des Gerätedisplays fest.',
    'Définit la disposition de l’écran de l’appareil.',
  ),
  'boldheading': (
    'Zeigt die Richtungsangabe auf dem Display fett an.',
    'Affiche la direction en gras sur l’écran.',
  ),
  'wakescreenontapormotion': (
    'Benötigt einen Bewegungssensor im Funkgerät.',
    'Nécessite un capteur de mouvement dans l’appareil radio.',
  ),
  'compassorientation': (
    'Dreht oder spiegelt die Kompassausgabe passend zur Einbaulage.',
    'Pivote ou inverse l’affichage du compas selon son orientation physique.',
  ),
  '12hourclock': (
    'Zeigt die Uhrzeit im 12-Stunden-Format an.',
    'Affiche l’heure au format 12 heures.',
  ),
  'usepreset': (
    'Verwendet ein Funkprofil anstelle einzelner Werte für Bandbreite, Spreizfaktor und Kodierungsrate.',
    'Utilise un profil radio au lieu de valeurs manuelles pour la bande passante, le facteur d’étalement et le taux de codage.',
  ),
  'spreadfactor': (
    'Bestimmt die Anzahl der LoRa-Chirps pro Symbol als Zweierpotenz.',
    'Détermine le nombre de chirps LoRa par symbole sous forme de puissance de deux.',
  ),
  'region': (
    'Funkregion, in der das Gerät verwendet wird.',
    'Région dans laquelle l’appareil radio est utilisé.',
  ),
  'hoplimit': (
    'Maximale Anzahl an Weiterleitungen einer Nachricht.',
    'Nombre maximal de retransmissions d’un message.',
  ),
  'transmitenabled': (
    'Erlaubt dem LoRa-Funkgerät zu senden. Beim Antennenwechsel kann das Senden hier abgeschaltet werden.',
    'Autorise l’émission LoRa. L’émission peut être désactivée lors du changement d’antenne.',
  ),
  'transmitpower': (
    'Sendeleistung in dBm. Mit 0 verwendet das Gerät die höchste für die Funkregion zulässige Leistung.',
    'Puissance d’émission en dBm. 0 utilise la puissance maximale autorisée pour la région radio.',
  ),
  'frequencyslot': (
    'Die Frequenz ergibt sich aus Funkregion, Profil und Slot. Mit 0 wird der Slot aus dem Namen des Primärkanals berechnet.',
    'La fréquence dépend de la région, du profil et du canal. Avec 0, le canal est calculé à partir du nom du canal principal.',
  ),
  'rxboostedgain': (
    'Aktiviert die erhöhte Empfangsverstärkung bei Geräten mit SX126x-Funkchip.',
    'Active le gain de réception renforcé sur les appareils équipés d’une puce SX126x.',
  ),
  'ignoremqtt': (
    'Ignoriert Nachrichten, die auf ihrem Weg über einen MQTT-Server übertragen wurden.',
    'Ignore les messages qui sont passés par un serveur MQTT.',
  ),
  'bluetoothenabled': (
    'Aktiviert Bluetooth auf dem Funkgerät.',
    'Active le Bluetooth sur l’appareil radio.',
  ),
  'pairingmode': (
    'Legt fest, wie die Bluetooth-Kopplung abgesichert wird.',
    'Définit la protection de l’appairage Bluetooth.',
  ),
  'fixedpin': (
    'PIN für die Bluetooth-Kopplung im Modus mit fester PIN.',
    'PIN d’appairage Bluetooth lorsque le mode PIN fixe est sélectionné.',
  ),
  'publickey': (
    'Öffentlicher Geräteschlüssel für die verschlüsselte Kommunikation mit anderen Geräten.',
    'Clé publique de l’appareil pour les communications chiffrées avec les autres appareils.',
  ),
  'adminkey': (
    'Öffentlicher Schlüssel, dessen Besitzer dieses Gerät administrieren darf.',
    'Clé publique autorisée à administrer cet appareil.',
  ),
  'manageddevice': (
    'Ein Mesh-Administrator verwaltet das Gerät. Der Benutzer kann die Geräteeinstellungen dann nicht mehr ändern.',
    'Un administrateur du mesh gère l’appareil. L’utilisateur ne peut alors plus modifier ses paramètres.',
  ),
  'serialconsole': (
    'Erlaubt den Zugriff auf die serielle Konsole über die Stream-API.',
    'Permet l’accès à la console série via l’API de flux.',
  ),
  'debuglogs': (
    'Erlaubt Diagnoseprotokolle über die serielle Schnittstelle und Bluetooth. Positionsdaten werden in den Bluetooth-Protokollen entfernt.',
    'Permet les journaux de diagnostic via l’interface série et Bluetooth. Les positions sont retirées des journaux Bluetooth.',
  ),
  'mqttenabled': (
    'Aktiviert die Verbindung zu einem MQTT-Server.',
    'Active la connexion à un serveur MQTT.',
  ),
  'address': ('Adresse des MQTT-Servers.', 'Adresse du serveur MQTT.'),
  'username': (
    'Benutzername für die Anmeldung am MQTT-Server.',
    'Nom d’utilisateur pour la connexion au serveur MQTT.',
  ),
  'encryptionenabled': (
    'Überträgt verschlüsselte Pakete zum MQTT-Server.',
    'Transmet les paquets chiffrés au serveur MQTT.',
  ),
  'tlsenabled': (
    'Verschlüsselt die Verbindung zum MQTT-Server mit TLS. Der öffentliche Meshtastic-Server benötigt TLS.',
    'Chiffre la connexion au serveur MQTT avec TLS. Le serveur public Meshtastic exige TLS.',
  ),
  'roottopic': (
    'Basistopic für Nachrichten auf dem MQTT-Server.',
    'Sujet racine des messages sur le serveur MQTT.',
  ),
  'mqttclientproxy': (
    'Verwendet die Internetverbindung des Handys für die MQTT-Verbindung.',
    'Utilise la connexion Internet du téléphone pour se connecter à MQTT.',
  ),
  'mapreporting': (
    'Sendet unverschlüsselte Kartenberichte an den MQTT-Server. Enthalten sind unter anderem Geräte-ID, Namen, ungefährer Standort, Modell und Funkkonfiguration.',
    'Envoie des rapports de carte non chiffrés au serveur MQTT, incluant l’identifiant, les noms, la position approximative, le modèle et la configuration radio.',
  ),
  'mappublishinterval': (
    'Zeit zwischen den Kartenberichten.',
    'Délai entre les rapports de carte.',
  ),
  'reportlocation': (
    'Mit dieser Option wird der unverschlüsselten Übertragung der Standortdaten des Geräts über MQTT zugestimmt.',
    'Cette option autorise la transmission non chiffrée des données de position de l’appareil via MQTT.',
  ),
  'neighborinfoenabled': (
    'Sendet regelmäßig Informationen über direkt empfangene Nachbargeräte.',
    'Transmet régulièrement les informations des nœuds voisins reçus directement.',
  ),
  'transmitoverlora': (
    'Sendet Nachbarinformationen zusätzlich über LoRa. Auf dem Standardkanal ist diese Option nicht verfügbar.',
    'Transmet aussi les informations des voisins par LoRa. Cette option n’est pas disponible sur le canal par défaut.',
  ),
  'detectionsensorenabled': (
    'Aktiviert das Erkennungsmodul. Sender und empfangende Geräte müssen das Modul aktiviert haben.',
    'Active le module de détection. L’émetteur et les appareils récepteurs doivent activer ce module.',
  ),
  'minimumtimebetweendetectionbroadcasts': (
    'Kürzester Abstand zwischen zwei Erkennungsmeldungen.',
    'Délai minimal entre deux messages de détection.',
  ),
  'statebroadcastinterval': (
    'Zeit zwischen Statusmeldungen, auch wenn nichts erkannt wurde.',
    'Délai entre les messages d’état, même sans détection.',
  ),
  'sendbell': (
    'Fügt einer Nachricht das ASCII-Klingelzeichen hinzu, das externe Benachrichtigungen auslösen kann.',
    'Ajoute le caractère de sonnerie ASCII à un message pour déclencher des notifications externes.',
  ),
  'gpiopintomonitor': (
    'GPIO-Anschluss, dessen Zustandsänderungen überwacht werden.',
    'Broche GPIO dont les changements d’état sont surveillés.',
  ),
  'triggertype': (
    'Legt fest, welche Zustandsänderung eine Erkennung auslöst.',
    'Définit le changement d’état qui déclenche une détection.',
  ),
  'usespullupresistor': (
    'Aktiviert den Pull-up-Eingangsmodus. Nur für Anschlüsse verwenden, die einen Pull-up-Widerstand unterstützen.',
    'Active le mode d’entrée avec résistance de rappel. À utiliser uniquement sur les broches compatibles.',
  ),
  'codec2enabled': (
    'Aktiviert die Codec2-Kodierung für Sprachübertragung über das Mesh.',
    'Active le codage Codec2 pour la transmission vocale sur le mesh.',
  ),
  'pttpin': (
    'GPIO-Anschluss der Sprechtaste.',
    'Broche GPIO du bouton de transmission vocale.',
  ),
  'bitrate': (
    'Codec2-Bitrate bei 8 kHz Abtastrate. Eine niedrigere Bitrate benötigt weniger Bandbreite und verringert die Audioqualität.',
    'Débit Codec2 à 8 kHz d’échantillonnage. Un débit plus faible réduit la bande passante utilisée et la qualité audio.',
  ),
  'paxcounterenabled': (
    'Zählt WLAN- und Bluetooth-Geräte als Hinweis auf vorbeikommende Personen. WLAN und Bluetooth des Funkgeräts müssen dafür deaktiviert sein.',
    'Compte les appareils Wi-Fi et Bluetooth pour estimer le passage de personnes. Le Wi-Fi et le Bluetooth de l’appareil radio doivent être désactivés.',
  ),
  'wifithreshold': (
    'RSSI-Schwelle für die Zählung von WLAN-Geräten.',
    'Seuil RSSI pour compter les appareils Wi-Fi.',
  ),
  'blethreshold': (
    'RSSI-Schwelle für die Zählung von Bluetooth-Geräten.',
    'Seuil RSSI pour compter les appareils Bluetooth.',
  ),
  'minimumpositioninterval': (
    'Positionspakete desselben Geräts werden verworfen, wenn sie schneller als dieses Intervall eintreffen.',
    'Les paquets de position du même appareil sont ignorés s’ils arrivent avant la fin de cet intervalle.',
  ),
  'directnodeinfomaxhops': (
    'Geräteinformationen werden nur an Anfragende innerhalb dieser Hop-Anzahl gesendet.',
    'Les informations du nœud ne sont envoyées qu’aux demandeurs situés dans ce nombre de sauts.',
  ),
  'ratelimitwindow': (
    'Zeitfenster, in dem eingehende Pakete für die Begrenzung gezählt werden.',
    'Fenêtre pendant laquelle les paquets reçus sont comptés pour la limitation.',
  ),
  'ratelimitmaxpackets': (
    'Maximale Paketanzahl eines Geräts innerhalb des Zeitfensters.',
    'Nombre maximal de paquets d’un appareil pendant la fenêtre.',
  ),
  'unknownpacketthreshold': (
    'Anzahl unbekannter Pakete pro Zeitfenster, ab der ein Sender verworfen wird.',
    'Nombre de paquets inconnus par fenêtre au-delà duquel un émetteur est rejeté.',
  ),
  'serialenabled': (
    'Aktiviert das Modul für die serielle Kommunikation.',
    'Active le module de communication série.',
  ),
  'echo': (
    'Sendet die von diesem Gerät übertragenen Pakete wieder an das Gerät zurück.',
    'Renvoie à cet appareil les paquets qu’il a transmis.',
  ),
  'receivedatarxdgpiopin': (
    'GPIO-Anschluss für den seriellen Empfang.',
    'Broche GPIO de réception série.',
  ),
  'transmitdatatxdgpiopin': (
    'GPIO-Anschluss für die serielle Ausgabe.',
    'Broche GPIO d’émission série.',
  ),
  'externalnotificationenabled': (
    'Aktiviert Benachrichtigungen über externe Ausgänge.',
    'Active les notifications via les sorties externes.',
  ),
  'gpiooutputduration': (
    'Zeit, die ein GPIO-Ausgang bei einer Benachrichtigung eingeschaltet bleibt.',
    'Durée d’activation d’une sortie GPIO lors d’une notification.',
  ),
  'outputpingpio': (
    'GPIO-Anschluss für Benachrichtigungen. Standardmäßig wird der EXT_NOTIFY_OUT-Anschluss des Geräts verwendet.',
    'Broche GPIO des notifications. La broche EXT_NOTIFY_OUT de l’appareil est utilisée par défaut.',
  ),
  'outputpinvibragpio': (
    'GPIO-Ausgang für den Vibrationsmotor.',
    'Sortie GPIO du moteur de vibration.',
  ),
  'outputpinbuzzergpio': (
    'GPIO-Ausgang für den Summer.',
    'Sortie GPIO du buzzer.',
  ),
  'active': (
    'Aktiv bedeutet hoher GPIO-Pegel. Deaktiviert bedeutet niedriger GPIO-Pegel.',
    'Activé correspond à un niveau GPIO haut. Désactivé correspond à un niveau bas.',
  ),
  'alertwhenreceivingamessage': (
    'Löst bei einer eingehenden Nachricht das externe Signal aus.',
    'Déclenche le signal externe à réception d’un message.',
  ),
  'vibramotoralert': (
    'Löst bei einer eingehenden Nachricht den Vibrationsmotor aus.',
    'Active le vibreur à réception d’un message.',
  ),
  'alertgpiobuzzerwhenreceivingamessage': (
    'Löst bei einer eingehenden Nachricht den Summer aus.',
    'Active le buzzer à réception d’un message.',
  ),
  'alertwhenreceivingabell': (
    'Löst bei Empfang eines ASCII-Klingelzeichens das externe Signal aus.',
    'Déclenche le signal externe à réception d’un caractère de sonnerie ASCII.',
  ),
  'alertgpiovibramotorwhenreceivingabell': (
    'Löst bei Empfang eines ASCII-Klingelzeichens den Vibrationsmotor aus.',
    'Active le vibreur à réception d’un caractère de sonnerie ASCII.',
  ),
  'alertgpiobuzzerwhenreceivingabell': (
    'Löst bei Empfang eines ASCII-Klingelzeichens den Summer aus.',
    'Active le buzzer à réception d’un caractère de sonnerie ASCII.',
  ),
  'usepwmbuzzer': (
    'Spielt Melodien über PWM statt über einen einfachen Ausgang. Verwendet den Summer-GPIO aus den Geräteeinstellungen; Ausgang, Dauer und Aktivpegel werden ignoriert.',
    'Joue les mélodies par PWM plutôt que par une simple sortie. Utilise le GPIO du buzzer des paramètres de l’appareil ; la sortie, la durée et le niveau actif sont ignorés.',
  ),
  'nagtimeout': ('Dauer der Benachrichtigung.', 'Durée de la notification.'),
  'usei2sasbuzzer': (
    'Spielt RTTTL-Melodien über den nativen I2S-Lautsprecher eines kompatiblen Geräts.',
    'Joue les mélodies RTTTL via le haut-parleur I2S intégré d’un appareil compatible.',
  ),
  'storeandforwardenabled': (
    'Aktiviert das Speichern und spätere Weiterleiten von Nachrichten.',
    'Active l’enregistrement et la retransmission ultérieure des messages.',
  ),
  'sendheartbeat': (
    'Sendet regelmäßig ein Lebenszeichen zur Ankündigung des Servers.',
    'Envoie régulièrement un signal pour annoncer la présence du serveur.',
  ),
  'server': (
    'Verwendet dieses Gerät als Store-&-Forward-Server. Benötigt ein ESP32-Gerät mit PSRAM.',
    'Utilise cet appareil comme serveur Store & Forward. Nécessite un appareil ESP32 avec PSRAM.',
  ),
  'rangetestenabled': (
    'Aktiviert das Modul für Reichweitentests.',
    'Active le module de test de portée.',
  ),
  'senderinterval': (
    'Zeit zwischen den Testnachrichten dieses Geräts.',
    'Délai entre les messages de test de cet appareil.',
  ),
  'save': (
    'Speichert Testdetails als CSV. Diese Funktion ist nur auf geeigneten ESP32-Geräten mit Webserver verfügbar.',
    'Enregistre les détails du test au format CSV. Cette fonction est disponible uniquement sur les appareils ESP32 compatibles avec serveur web.',
  ),
  'devicemetricsinterval': (
    'Zeit zwischen den Übertragungen der Gerätemesswerte über das Mesh.',
    'Délai entre les transmissions des mesures de l’appareil via le mesh.',
  ),
  'environmentmetricsinterval': (
    'Zeit zwischen den Übertragungen der Umweltmesswerte über das Mesh.',
    'Délai entre les transmissions des mesures environnementales via le mesh.',
  ),
  'environmentmetricsenabled': (
    'Erfasst Messwerte der angeschlossenen Umweltsensoren.',
    'Collecte les mesures des capteurs environnementaux connectés.',
  ),
  'showondevicescreen': (
    'Zeigt die Umweltmesswerte auf dem Funkgerät an.',
    'Affiche les mesures environnementales sur l’appareil radio.',
  ),
  'displayfahrenheit': (
    'Zeigt Temperaturen in Fahrenheit an.',
    'Affiche les températures en Fahrenheit.',
  ),
  'airqualitymetricsenabled': (
    'Erfasst Messwerte zur Luftqualität.',
    'Collecte les mesures de qualité de l’air.',
  ),
  'airqualitymetricsinterval': (
    'Zeit zwischen den Übertragungen der Luftqualitätsmesswerte.',
    'Délai entre les transmissions des mesures de qualité de l’air.',
  ),
  'powermeasurementenabled': (
    'Erfasst die Messwerte angeschlossener Stromsensoren.',
    'Collecte les mesures des capteurs électriques connectés.',
  ),
  'powermetricsinterval': (
    'Zeit zwischen den Übertragungen der Strommesswerte.',
    'Délai entre les transmissions des mesures électriques.',
  ),
  'powerscreen': (
    'Zeigt Strommesswerte auf dem Funkgerät an.',
    'Affiche les mesures électriques sur l’appareil radio.',
  ),
  'broadcastdevicemetrics': (
    'Sendet Gerätemesswerte an das Mesh. Wenn deaktiviert, gehen die Messwerte nur an direkt verbundene Clients.',
    'Transmet les mesures de l’appareil au mesh. Si désactivé, les mesures sont envoyées uniquement aux clients connectés directement.',
  ),
  'rotary1': (
    'Aktiviert den angeschlossenen Drehregler.',
    'Active l’encodeur rotatif connecté.',
  ),
  'pina': (
    'GPIO-Anschluss A des Drehreglers.',
    'Broche GPIO A de l’encodeur rotatif.',
  ),
  'pinb': (
    'GPIO-Anschluss B des Drehreglers.',
    'Broche GPIO B de l’encodeur rotatif.',
  ),
  'presspin': (
    'GPIO-Anschluss der Taste des Drehreglers.',
    'Broche GPIO du bouton de l’encodeur rotatif.',
  ),
  'clockwiserotaryevent': (
    'Eingabeaktion beim Drehen im Uhrzeigersinn.',
    'Action d’entrée lors d’une rotation dans le sens horaire.',
  ),
  'counterclockwiserotaryevent': (
    'Eingabeaktion beim Drehen gegen den Uhrzeigersinn.',
    'Action d’entrée lors d’une rotation dans le sens antihoraire.',
  ),
  'encoderpressevent': (
    'Eingabeaktion beim Drücken des Drehreglers.',
    'Action d’entrée lors d’un appui sur l’encodeur.',
  ),
  'updown1': (
    'Aktiviert die Eingabe über Auf-, Ab- und Auswahltasten.',
    'Active la saisie via les boutons haut, bas et sélection.',
  ),
  'ledstate': (
    'Schaltet die Umgebungsbeleuchtung ein oder aus.',
    'Active ou désactive l’éclairage ambiant.',
  ),
  'current': (
    'Stromstärke für den LED-Ausgang.',
    'Intensité de la sortie LED.',
  ),
  'red': (
    'Rotanteil der Umgebungsbeleuchtung.',
    'Composante rouge de l’éclairage ambiant.',
  ),
  'green': (
    'Grünanteil der Umgebungsbeleuchtung.',
    'Composante verte de l’éclairage ambiant.',
  ),
  'blue': (
    'Blauanteil der Umgebungsbeleuchtung.',
    'Composante bleue de l’éclairage ambiant.',
  ),
  'message': (
    'Text der regelmäßig gesendeten Beacon-Nachricht.',
    'Texte du message balise envoyé régulièrement.',
  ),
  'interval': (
    'Zeit zwischen den Beacon-Nachrichten.',
    'Délai entre les messages balises.',
  ),
  'team': ('Teamfarbe für TAK.', 'Couleur de l’équipe TAK.'),
  'role': (
    'Rolle des Teammitglieds in TAK.',
    'Rôle du membre de l’équipe TAK.',
  ),
};
