// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get bleDiagnosticsTitle => 'Diagnostic BLE';

  @override
  String get bleDiagnosticsDescription =>
      'Consultez les étapes de connexion et les erreurs techniques. Copiez le diagnostic et envoyez-le à l’assistance.';

  @override
  String get bleDiagnosticsPrivacy =>
      'Les codes PIN, les clés et le contenu des messages ne sont pas enregistrés.';

  @override
  String get bleDiagnosticsEmpty =>
      'Aucune tentative de connexion. Connectez cette radio MeshCore pour enregistrer le diagnostic.';

  @override
  String get bleDiagnosticsCopy => 'Copier le diagnostic';

  @override
  String get bleDiagnosticsCopied => 'Diagnostic BLE copié.';

  @override
  String get appSettings => 'Réglages';

  @override
  String get appLanguage => 'Langue';

  @override
  String get appSystemLanguage => 'Langue du système';

  @override
  String get appLanguageSaveFailed => 'Impossible d’enregistrer la langue.';

  @override
  String get appSourceCode => 'Code source sur GitHub';

  @override
  String get appPrivacyPolicy => 'Politique de confidentialité';

  @override
  String get appTerms => 'Conditions d’utilisation';

  @override
  String get appLinkFailed => 'Le lien n’a pas pu être ouvert.';

  @override
  String get appGpsNavigation =>
      'GPS et position se trouvent dans Appareils → les réglages de l’appareil connecté.';

  @override
  String get chatConversations => 'Conversations';

  @override
  String get chatSearch => 'Rechercher';

  @override
  String get chatSearchMessages => 'Rechercher un message ou un expéditeur';

  @override
  String get chatSearchConversations =>
      'Rechercher un canal, un nom ou un message';

  @override
  String get chatNoSearchResults => 'Aucun résultat';

  @override
  String chatMessagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages',
      one: '1 message',
      zero: 'Aucun message',
    );
    return '$_temp0';
  }

  @override
  String get chatNewConversation => 'Pas encore de messages';

  @override
  String get chatConfirmed => 'Confirmé';

  @override
  String get chatUnconfirmed => 'Non confirmé';

  @override
  String chatSenderCount(String name, int count) {
    return '$name : $count';
  }

  @override
  String get chatClearSearch => 'Fermer la recherche';

  @override
  String chatConversationRadio(String slot) {
    return 'Conversations · $slot';
  }

  @override
  String get chatSavedDirect => 'Discussions privées';

  @override
  String get chatSenderCounts => 'Messages par expéditeur';

  @override
  String get bridgeAlreadyForwarded => 'Déjà relayé par une passerelle.';

  @override
  String get bridgeOtherRelayHeard =>
      'Une autre passerelle a été entendue ; le relais en double a été annulé.';

  @override
  String get bridgePrivateChannelsHint =>
      'La passerelle relie uniquement des canaux privés ayant leur propre clé. Les canaux publics ou non vérifiés ne peuvent pas être sélectionnés.';

  @override
  String get bridgeNoPrivateChannel => 'Aucun canal privé disponible';

  @override
  String get bridgePrivateChannelsRequired =>
      'La passerelle nécessite un canal privé ayant sa propre clé sur chaque appareil.';

  @override
  String get bridgePrivacyChanged =>
      'Le canal est public ou non vérifié ; la passerelle a été arrêtée.';

  @override
  String get bridgeSavedRequiresPrivate =>
      'Passerelle arrêtée : les deux canaux doivent utiliser un chiffrement privé.';

  @override
  String get corePrimaryChannel => 'Canal principal';

  @override
  String coreChannel(int index) {
    return 'Canal $index';
  }

  @override
  String coreSavedChannel(int index) {
    return 'Canal enregistré $index';
  }

  @override
  String get homeConnectedRadios => 'Radios connectées';

  @override
  String get homeAbout => 'À propos de MeshEver';

  @override
  String get homeAboutDescription => 'Meshtastic et MeshCore par Bluetooth.';

  @override
  String get homeDevices => 'Appareils';

  @override
  String get homeNodes => 'Nœuds';

  @override
  String get homeChat => 'Discussion';

  @override
  String get homeBridge => 'Passerelle';

  @override
  String get homeMap => 'Carte';

  @override
  String get homeConnectionsEyebrow => 'VOS CONNEXIONS';

  @override
  String get homeConnectionsTitle => 'Vos radios.\nUne discussion commune.';

  @override
  String get homeConnectionsIntro =>
      'Connectez jusqu’à trois radios Meshtastic ou MeshCore en même temps. Toutes les fonctionnalités sont gratuites.';

  @override
  String get homeBluetoothHint =>
      'Activez le Bluetooth sur votre téléphone et votre radio. Chaque radio occupe un emplacement distinct.';

  @override
  String get homeReadyToConnect => 'Prêt à se connecter';

  @override
  String get homeChannels => 'Canaux';

  @override
  String get homeOpenChat => 'Ouvrir la discussion';

  @override
  String get homeDeviceSettings => 'Paramètres de l’appareil';

  @override
  String get homeDisconnect => 'Déconnecter';

  @override
  String get homeConnectingButton => 'Connexion…';

  @override
  String get homeConnectDevice => 'Connecter un appareil';

  @override
  String get homeReconnect => 'Reconnecter';

  @override
  String get homeStopReconnect => 'Arrêter la reconnexion';

  @override
  String get homeChooseOtherDevice => 'Choisir un autre appareil';

  @override
  String get homeBridgeRestoring => 'Rétablissement de la passerelle';

  @override
  String get homeBridgeOff => 'Passerelle désactivée';

  @override
  String get homeBridgeActive => 'Passerelle active · A ↔ B';

  @override
  String get homeBridgeWaiting => 'En attente des deux radios';

  @override
  String get homeBridgeEyebrow => 'VOTRE PASSERELLE';

  @override
  String get homeBridgeTitle => 'Deux réseaux.\nDans les deux sens.';

  @override
  String get homeBridgeIntro =>
      'Les nouveaux messages sont transférés entre les canaux privés sélectionnés des deux appareils.';

  @override
  String get homeBridgeConnectHint =>
      'Connectez les deux radios pour démarrer la passerelle.';

  @override
  String get homeGoToDevices => 'Voir les appareils';

  @override
  String get homeBridgeEditHint =>
      'Désactivez la passerelle pour changer de canal.';

  @override
  String get homeBridgeBackgroundHint =>
      'La passerelle reste active en arrière-plan et lorsque l’écran est verrouillé. Rouvrez MeshEver après l’avoir fermée manuellement dans le sélecteur d’apps. L’origine est ajoutée aux messages transmis ; les textes trop longs, les messages directs et les messages MQTT ne sont pas transmis.';

  @override
  String get homeBridgeTimeHint =>
      'Le système peut limiter l’exécution en arrière-plan. Les transmissions ignorées ou non confirmées apparaissent dans l’historique ; aucun nouvel envoi automatique n’est effectué.';

  @override
  String get homeDropped => 'Ignoré';

  @override
  String get homeBridgeHistoryEyebrow => 'DERNIÈRES TRANSMISSIONS';

  @override
  String get homeBridgeHistoryEmpty =>
      'Les prochaines transmissions et les messages ignorés apparaîtront ici.';

  @override
  String get homeHandoffComplete => 'Transmis à la radio';

  @override
  String get homeHandoffFailed => 'Échec de la transmission';

  @override
  String get homeNotConnected => 'Non connecté';

  @override
  String get homeChannel => 'Canal';

  @override
  String get homeNoChannelAvailable => 'Aucun canal disponible';

  @override
  String get homeSearchNodes => 'Rechercher un nom ou un identifiant de nœud';

  @override
  String get homeNoMatch => 'Aucun résultat';

  @override
  String get homeNoNodes => 'Aucun nœud pour le moment';

  @override
  String get homeNodeSearchHint =>
      'Essayez un autre nom ou identifiant de nœud.';

  @override
  String get homeKnownNodesHint =>
      'Les nœuds connus de votre radio apparaîtront ici.';

  @override
  String get homeNoChannelYet => 'Aucun canal pour le moment';

  @override
  String get homeDirectMessage => 'Message direct';

  @override
  String get homeBackToChannels => 'Revenir aux canaux';

  @override
  String get homeOfflineHistory =>
      'Historique enregistré · Connectez un appareil pour envoyer';

  @override
  String get homeSavedDirectChats => 'Discussions directes enregistrées';

  @override
  String get homeFirstMessageTitle => 'Prêt pour votre premier message';

  @override
  String get homeSelectSavedChatHint =>
      'Choisissez une discussion pour lire ses messages enregistrés.';

  @override
  String get homeChannelMessagesHint =>
      'Les nouveaux messages du canal sélectionné apparaîtront ici.';

  @override
  String get homeChooseDirectChat => 'Choisir une discussion directe';

  @override
  String get homeMessagePlaceholder => 'Écrire un message…';

  @override
  String get homeDeviceNotConnected => 'Appareil non connecté';

  @override
  String get homeSendMessage => 'Envoyer le message';

  @override
  String get homeChooseRadio => 'Choisir une radio';

  @override
  String get homePairingHint =>
      'Gardez votre radio allumée et à proximité. Le système d’exploitation vous demandera un code PIN si nécessaire.';

  @override
  String get homeScanning => 'Recherche…';

  @override
  String get homeNearbyDevices => 'Appareils à proximité';

  @override
  String get homeScanAgain => 'Rechercher à nouveau';

  @override
  String get homeNoRadioFound => 'Aucune radio trouvée pour le moment';

  @override
  String get homeScanEmptyHint =>
      'Vérifiez que le Bluetooth est activé sur la radio et qu’elle n’est pas déjà connectée à une autre app.';

  @override
  String get homeAlreadyAssigned => 'Déjà affecté à un emplacement';

  @override
  String get homeUnknownProtocol => 'Protocole inconnu';

  @override
  String get homeNodeIdEyebrow => 'IDENTIFIANT DU NŒUD';

  @override
  String get homeYourConnectedRadio => 'Votre radio connectée';

  @override
  String get homePositionEyebrow => 'POSITION';

  @override
  String get homeClose => 'Fermer';

  @override
  String get homeMessageAction => 'Message';

  @override
  String get homeDismissNotice => 'Fermer le message';

  @override
  String get homeRestoringConnection => 'Reconnexion…';

  @override
  String get homeWaitingRadio => 'En attente de la radio…';

  @override
  String get homeConnectedBluetooth => 'Connecté par Bluetooth';

  @override
  String get homeChooseNearbyRadio => 'Choisissez une radio à proximité.';

  @override
  String get homeSavedRadioConnecting => 'Reconnexion à la radio enregistrée.';

  @override
  String get homeAutoReconnectHint =>
      'La reconnexion se fera automatiquement dès que la radio sera accessible.';

  @override
  String get homeSavedRadioHint =>
      'Radio enregistrée. Vous pouvez la reconnecter directement.';

  @override
  String get homeConnectionStarting => 'Connexion en cours…';

  @override
  String get homeDeviceSyncing => 'Synchronisation de l’appareil…';

  @override
  String get homeConnected => 'Connecté';

  @override
  String get homeConnectionError => 'Erreur de connexion';

  @override
  String get homeLastSeenUnknown => 'Dernière détection : inconnue';

  @override
  String get homeLastSeenNow => 'Détecté à l’instant';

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
    return 'Connectez $slot pour voir ses nœuds.';
  }

  @override
  String homeYourRadioId(String id) {
    return 'Votre radio · $id';
  }

  @override
  String homeMessageTo(String name) {
    return 'Envoyer un message à $name';
  }

  @override
  String homeConversationHint(String name) {
    return 'Votre discussion avec $name commence ici.';
  }

  @override
  String homeConnectForMessages(String slot) {
    return 'Connectez $slot pour envoyer et recevoir des messages.';
  }

  @override
  String homeViaRadio(String slot, String protocol) {
    return 'Via $slot · $protocol';
  }

  @override
  String homeByteCount(int count, int limit) {
    return '$count/$limit octets';
  }

  @override
  String homeSavedChatId(String id) {
    return '$id · Discussion enregistrée';
  }

  @override
  String homeLastSeenMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Détecté il y a $count minutes',
      one: 'Détecté il y a $count minute',
    );
    return '$_temp0';
  }

  @override
  String homeLastSeenHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Détecté il y a $count heures',
      one: 'Détecté il y a $count heure',
    );
    return '$_temp0';
  }

  @override
  String homeLastSeenDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Détecté il y a $count jours',
      one: 'Détecté il y a $count jour',
    );
    return '$_temp0';
  }

  @override
  String homeRadioScanDetails(String protocol, int rssi) {
    return '$protocol · $rssi dBm';
  }

  @override
  String homeRadioScanMismatch(String protocol, int rssi) {
    return '$protocol · $rssi dBm\nUn autre protocole est sélectionné';
  }

  @override
  String get homeYou => 'Vous';

  @override
  String get bridgeRoutesIntro =>
      'Choisissez les connexions qui doivent échanger des messages. Chaque passerelle fonctionne dans les deux sens.';

  @override
  String nodeDetailsProtocol(String protocol) {
    return 'Protocole : $protocol';
  }

  @override
  String nodeDetailsRadio(String name) {
    return 'Radio : $name';
  }

  @override
  String nodeDetailsLastSeen(String time) {
    return 'Dernière réception : $time';
  }

  @override
  String get nodeDetailsPositionUnknown =>
      'Aucune position GPS connue pour ce nœud.';

  @override
  String mapDeviceNodeCount(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name · $count nœuds',
      one: '$name · 1 nœud',
    );
    return '$_temp0';
  }

  @override
  String get nodeDetailsUnknownId =>
      'Aucun identifiant de nœud dans ce message.';

  @override
  String get notificationsTitle => 'Notifications de nouveaux messages';

  @override
  String get notificationsSubtitle =>
      'Afficher des notifications avec l’expéditeur et le texte du message.';

  @override
  String get notificationsPermissionDenied =>
      'Les notifications sont désactivées. Autorisez-les pour MeshEver dans les réglages de votre appareil.';

  @override
  String get notificationsBusy => 'Vérification de l’autorisation…';

  @override
  String get notificationsBackgroundHint =>
      'Les notifications apparaissent uniquement lorsque l’app reçoit un nouveau message de la radio connectée.';

  @override
  String get runtimePositionUnsupported =>
      'Meshtastic ne prend pas en charge cette option de position.';

  @override
  String get runtimePositionGpsUnavailable =>
      'Cette radio ne signale aucun GPS disponible.';

  @override
  String get runtimePositionIntervalRange =>
      'Les intervalles de position et la distance minimale doivent être compris entre 0 et 4294967295.';

  @override
  String get runtimePositionAltitudeRange =>
      'L’altitude est en dehors de la plage valide.';

  @override
  String get runtimePositionCoordinatesRequired =>
      'Une position fixe nécessite une latitude et une longitude valides.';

  @override
  String get runtimePositionLocalReadbackMissing =>
      'La position locale n’a pas pu être relue depuis la radio.';

  @override
  String get runtimePositionCheckDisconnected =>
      'La vérification de position a été interrompue par la déconnexion.';

  @override
  String get runtimeMeshCorePositionInvalid =>
      'Coordonnées de position MeshCore non valides.';

  @override
  String get runtimeMeshCorePositionUnsupported =>
      'MeshCore Companion ne permet pas de vérifier ce paramètre de position.';

  @override
  String get runtimeMeshCorePositionCoordinatesRequired =>
      'Une position fixe MeshCore nécessite une latitude et une longitude.';

  @override
  String get runtimeMeshCoreGpsUnavailable =>
      'MeshCore n’a signalé aucun récepteur GPS contrôlable.';

  @override
  String get runtimeMeshCoreFixedPositionGpsOff =>
      'Le GPS de l’appareil doit être désactivé pour utiliser une position fixe MeshCore.';

  @override
  String runtimePositionSettingsUnverified(String error) {
    return 'Les paramètres de position n’ont pas pu être entièrement confirmés ; des modifications peuvent déjà être actives. Veuillez les recharger. $error';
  }

  @override
  String get positionTitle => 'GPS et position';

  @override
  String get positionDraftHelp =>
      'Les modifications prennent effet après leur enregistrement sur la radio.';

  @override
  String get positionGpsEnabled => 'Activer le GPS de la radio';

  @override
  String get positionGpsUnavailable =>
      'La radio ne signale aucun GPS configurable.';

  @override
  String get positionFixed => 'Utiliser une position fixe';

  @override
  String get positionFixedHelp =>
      'Une position fixe remplace les coordonnées GPS actuelles de la radio.';

  @override
  String get positionLatitude => 'Latitude';

  @override
  String get positionLongitude => 'Longitude';

  @override
  String get positionAltitude => 'Altitude en mètres (facultative)';

  @override
  String get positionAltitudeHelp =>
      'Laisser vide pour conserver l’altitude enregistrée.';

  @override
  String get positionSmart => 'Activer Smart Position';

  @override
  String get positionSmartHelp =>
      'La radio tient compte du déplacement et de la distance minimale pour les annonces de position.';

  @override
  String get positionMinimumDistance => 'Distance minimale en mètres';

  @override
  String get positionMinimumInterval => 'Intervalle minimal en secondes';

  @override
  String get positionBroadcastInterval =>
      'Intervalle des annonces de position en secondes';

  @override
  String get positionGpsInterval => 'Intervalle des relevés GPS en secondes';

  @override
  String get positionDefaultHelp =>
      '0 utilise la valeur par défaut de la radio.';

  @override
  String get positionShare => 'Partager la position dans les annonces MeshCore';

  @override
  String get positionShareHelp =>
      'Détermine la présence de la position dans les futures annonces. L’enregistrement n’envoie pas d’annonce.';

  @override
  String get positionSave => 'Enregistrer la position';

  @override
  String get positionSaveBroadcastHelp =>
      'L’enregistrement d’une position Meshtastic fixe peut envoyer immédiatement une annonce de position.';

  @override
  String get positionPhoneTitle => 'Utiliser la position du téléphone';

  @override
  String get positionPhoneHelp =>
      'Relever la position une fois pour préparer une position fixe. Aucun suivi continu ; seul Enregistrer transmet le brouillon à la radio.';

  @override
  String get positionPhoneAccuracy => 'Précision';

  @override
  String get positionApproximate => 'Approximative';

  @override
  String get positionPrecise => 'Précise';

  @override
  String get positionPhoneLoading => 'Recherche de la position du téléphone…';

  @override
  String get positionPhoneApproximateDraft =>
      'Position approximative ajoutée au brouillon. Enregistrer pour la transmettre à la radio.';

  @override
  String get positionPhonePreciseDraft =>
      'Position précise ajoutée au brouillon. Enregistrer pour la transmettre à la radio.';

  @override
  String get positionPhonePermissionDenied =>
      'L’accès à la position n’est pas autorisé. Activez-le pour MeshEver dans les réglages de votre appareil.';

  @override
  String get positionPhoneDisabled =>
      'Le service de localisation du téléphone est désactivé.';

  @override
  String get positionPhonePrecisionDenied =>
      'La position précise n’est pas autorisée. Choisissez Approximative ou autorisez la position exacte dans les réglages de votre appareil.';

  @override
  String get positionPhoneUnavailable =>
      'La position du téléphone n’est pas disponible actuellement. Réessayez.';

  @override
  String get positionPhoneTimeout =>
      'La recherche de position a expiré. Réessayez.';

  @override
  String get positionPhoneUnsupported =>
      'La reprise de position n’est pas disponible sur cet appareil.';

  @override
  String get runtimeReceived => 'Reçu';

  @override
  String get runtimeReceivedMqtt => 'Reçu via MQTT';

  @override
  String get runtimeSettingsConnectionChanged =>
      'La connexion a changé. Rechargez les paramètres.';

  @override
  String get runtimeSettingsDeviceChanged =>
      'L’appareil a changé. Rechargez les paramètres.';

  @override
  String get runtimeConnectForSettings =>
      'Connectez une radio pour accéder aux paramètres.';

  @override
  String get runtimeRadioBusy =>
      'La radio est occupée. Veuillez patienter un instant.';

  @override
  String get runtimeBridgeSavedUnavailable =>
      'Pont arrêté : les appareils ou canaux enregistrés sont indisponibles.';

  @override
  String get runtimeDeviceAlreadyAssigned =>
      'Cette radio est déjà affectée à l’autre emplacement.';

  @override
  String get runtimeRadioNotReady => 'La radio n’est pas encore prête.';

  @override
  String get runtimeHandoffPending => 'Transmission à la radio…';

  @override
  String get runtimeHandoffUnconfirmed => 'Transmission non confirmée';

  @override
  String get runtimeMeshCoreConnectionEnded =>
      'La connexion MeshCore a été interrompue.';

  @override
  String get runtimeBridgeForwardCancelled => 'Transfert par le pont annulé.';

  @override
  String get runtimeMeshCoreResponseTimeout =>
      'MeshCore ne répond pas ; veuillez vous reconnecter.';

  @override
  String get runtimeMeshCoreInvalidLora =>
      'Paramètres LoRa MeshCore non valides.';

  @override
  String get runtimeMeshCoreChannelKeyLength =>
      'Les clés de canal MeshCore doivent contenir 16 octets.';

  @override
  String get runtimeMeshCoreFullPublicKey =>
      'MeshCore nécessite une clé publique complète.';

  @override
  String get runtimeMeshCoreInvalidContact =>
      'Réponse de contact MeshCore non valide.';

  @override
  String get runtimeMeshCoreEmptyResponse => 'Réponse MeshCore vide.';

  @override
  String get runtimeMeshCoreUnexpectedResponse =>
      'Réponse MeshCore incomplète ou inattendue.';

  @override
  String get runtimeMessageEmptyOrNull =>
      'Le message ne doit pas être vide ni contenir de caractères nuls.';

  @override
  String get runtimeMeshCoreNameLength =>
      'Les noms MeshCore ne doivent pas dépasser 31 octets UTF-8 ni contenir de caractères nuls.';

  @override
  String get runtimeTimestampOutOfRange =>
      'L’horodatage est hors de la plage prise en charge par le protocole.';

  @override
  String get runtimeMeshCoreConnectionClosed =>
      'La connexion MeshCore a été fermée.';

  @override
  String get runtimeMeshCoreConnectCancelled =>
      'Tentative de connexion MeshCore annulée.';

  @override
  String get runtimeMeshCoreBluetoothLost =>
      'La connexion Bluetooth à l’appareil MeshCore a été interrompue.';

  @override
  String get runtimeBluetoothServicesChanged =>
      'Les services Bluetooth ont changé. Veuillez vous reconnecter.';

  @override
  String get runtimeMeshCoreServiceMissing =>
      'Cet appareil ne fournit pas de service compagnon MeshCore.';

  @override
  String get runtimeMeshCoreCharacteristicsMissing =>
      'Des caractéristiques Bluetooth MeshCore sont manquantes.';

  @override
  String get runtimeMeshCoreContactsStartIncomplete =>
      'Début de liste de contacts MeshCore incomplet.';

  @override
  String get runtimeMeshCoreContactsEndIncomplete =>
      'Fin de liste de contacts MeshCore incomplète.';

  @override
  String get runtimeMeshCoreUnexpectedChannel =>
      'MeshCore a renvoyé un canal inattendu.';

  @override
  String get runtimeMeshCoreNotReady => 'MeshCore n’est pas encore prêt.';

  @override
  String get runtimeMeshCoreSettingsAlreadyBusy =>
      'Les paramètres MeshCore sont déjà en cours de modification.';

  @override
  String get runtimeSettingsReloadAfterConnectionChange =>
      'La connexion a changé. Veuillez recharger les paramètres.';

  @override
  String get runtimeMeshCoreShortNameUnsupported =>
      'MeshCore ne prend pas en charge un nom court distinct.';

  @override
  String get runtimeMeshCoreInvalidChannel => 'Canal MeshCore non valide.';

  @override
  String get runtimeMeshCoreChannelRolesUnsupported =>
      'MeshCore ne distingue pas les canaux principaux des canaux secondaires.';

  @override
  String get runtimeMeshCoreLoraFields =>
      'MeshCore utilise la fréquence, la bande passante, le SF et le taux de codage.';

  @override
  String get runtimeMeshCoreRepeatUnknown =>
      'MeshCore n’a pas indiqué son mode de répétition actuel ; la modification LoRa a été annulée.';

  @override
  String get runtimeMeshCoreAdminKeysUnsupported =>
      'MeshCore Companion ne fournit pas de liste de clés publiques d’administration.';

  @override
  String get runtimeMeshCoreReadbackMismatch =>
      'MeshCore n’a pas entièrement confirmé la modification. Vérifiez les paramètres relus sur l’appareil.';

  @override
  String get runtimeMeshCoreSettingsVerified =>
      'Enregistré par la radio et relu.';

  @override
  String get runtimeMeshCoreSettingsBusy =>
      'Les paramètres MeshCore sont en cours de modification. Veuillez patienter un instant.';

  @override
  String get runtimeMeshCoreUnknownRecipient =>
      'Le destinataire MeshCore n’est pas un contact connu.';

  @override
  String get runtimeMeshCoreAmbiguousRecipient =>
      'Le préfixe de clé ne permet pas d’identifier le destinataire MeshCore de façon unique.';

  @override
  String get runtimeMeshCoreChannelNotConfigured =>
      'Ce canal MeshCore n’est pas configuré.';

  @override
  String get runtimeMeshCoreSendReceiptIncomplete =>
      'Accusé d’envoi MeshCore incomplet.';

  @override
  String get runtimeMeshCoreHandoffAccepted =>
      'Accepté par la radio ; livraison non confirmée.';

  @override
  String get runtimeMeshCoreStillConnected =>
      'L’appareil MeshCore est toujours connecté en Bluetooth.';

  @override
  String get runtimeDeviceConnectionEnded =>
      'La connexion à l’appareil a été interrompue.';

  @override
  String get runtimeSettingsRequestUnconfirmed =>
      'L’appareil n’a pas confirmé la demande de paramètres.';

  @override
  String get runtimeSettingsSendTimeout =>
      'La commande de paramètres n’a pas pu être transmise à temps.';

  @override
  String get runtimeSettingsRequestEnded =>
      'La demande de paramètres a été interrompue.';

  @override
  String get runtimeSettingsRequestRejected =>
      'L’appareil a refusé la demande de paramètres.';

  @override
  String get runtimeSettingsConnectionLost =>
      'Connexion interrompue pendant la configuration de l’appareil.';

  @override
  String get runtimeMeshtasticConnectForSettings =>
      'Connectez Meshtastic pour accéder aux paramètres.';

  @override
  String get runtimeSettingsRequestBusy =>
      'Une demande de paramètres est déjà en cours.';

  @override
  String get runtimeSettingsOldConnection =>
      'Ces paramètres proviennent d’une connexion précédente. Veuillez les recharger.';

  @override
  String get runtimeMeshtasticReadbackMismatch =>
      'L’appareil a renvoyé des paramètres différents. Veuillez les recharger.';

  @override
  String get runtimeMeshtasticSettingsVerified =>
      'Relu sur l’appareil et confirmé.';

  @override
  String get runtimeSettingsPendingReconnect =>
      'Connexion interrompue après la demande d’enregistrement. L’appareil est peut-être en train de redémarrer. Rechargez les paramètres après la reconnexion pour vérifier la modification.';

  @override
  String get runtimeRadioDisposed => 'La radio a été libérée.';

  @override
  String get runtimeConnectCancelled => 'Tentative de connexion annulée.';

  @override
  String get runtimeBluetoothDisconnected => 'Connexion Bluetooth interrompue.';

  @override
  String get runtimeOwnNodeIdMissing =>
      'L’appareil n’a pas fourni son propre identifiant de nœud.';

  @override
  String get runtimeMeshtasticNotReady => 'Meshtastic n’est pas encore prêt.';

  @override
  String get runtimeChannelInactive =>
      'Ce canal n’est pas actif sur l’appareil.';

  @override
  String get runtimeTransmitDisabled =>
      'L’émission est désactivée dans la configuration radio.';

  @override
  String get runtimeRadioNotSendReady => 'La radio n’est pas prête à émettre.';

  @override
  String get runtimeBluetoothHandoff => 'Transmis à l’appareil par Bluetooth';

  @override
  String get runtimeConfigurationTimeout =>
      'Délai dépassé lors du chargement des données de l’appareil.';

  @override
  String get runtimeBluetoothCleanupIncomplete =>
      'La connexion Bluetooth n’a pas pu être complètement fermée.';

  @override
  String get runtimeConnectionEndedMeanwhile =>
      'La connexion a été interrompue entre-temps.';

  @override
  String get runtimeSettingsCommandCancelled =>
      'Commande de paramètres annulée.';

  @override
  String get runtimeMeshtasticInvalidNodeId =>
      'Identifiant de nœud Meshtastic non valide.';

  @override
  String get runtimePrimaryChannel => 'Canal principal';

  @override
  String get runtimeMeshtasticChannelSlots =>
      'Meshtastic dispose d’emplacements de canal de 0 à 7.';

  @override
  String get runtimeMeshtasticChannelKeyLength =>
      'La clé de canal doit contenir 0, 1, 16 ou 32 octets.';

  @override
  String get runtimeSelectAnotherPrimary =>
      'Sélectionnez d’abord un autre canal comme canal principal.';

  @override
  String get runtimeInvalidRegionPreset =>
      'Région ou préréglage du modem non valide.';

  @override
  String get runtimeInvalidModulation =>
      'Bande passante, facteur d’étalement ou taux de codage non valide.';

  @override
  String get runtimeInvalidFrequencyPowerHop =>
      'Emplacement de fréquence, puissance d’émission ou limite de sauts non valide.';

  @override
  String get runtimeAdminIdentityIncomplete =>
      'L’appareil n’a pas fourni son identité actuelle complète. Les clés d’administration ne peuvent donc pas être modifiées en toute sécurité.';

  @override
  String get runtimeAdminKeyLimits =>
      'Jusqu’à trois clés d’administration de 32 octets chacune sont autorisées.';

  @override
  String get runtimeAdminKeysDuplicate =>
      'Les clés d’administration ne doivent pas contenir de doublons.';

  @override
  String get runtimeManagedDeviceNeedsAdminKey =>
      'Un appareil géré nécessite au moins une clé d’administration.';

  @override
  String get runtimeMeshtasticServicesChanged =>
      'Les services Bluetooth ont changé. Veuillez vous reconnecter.';

  @override
  String get runtimeMeshtasticServiceMissing =>
      'Le service BLE Meshtastic est manquant.';

  @override
  String get runtimeMeshtasticServiceReadWriteMissing =>
      'Le service BLE Meshtastic ne prend pas en charge la lecture ou l’écriture.';

  @override
  String get runtimeBleNotReady => 'Le BLE n’est pas encore prêt.';

  @override
  String get runtimeBlePacketTooLarge => 'Le paquet BLE est trop volumineux.';

  @override
  String get runtimeBluetoothMtuTooSmall =>
      'Le MTU Bluetooth est trop petit pour ce message.';

  @override
  String get runtimeBluetoothConnectionEnded =>
      'La connexion Bluetooth a été interrompue.';

  @override
  String get runtimeBluetoothConnectCancelled =>
      'Tentative de connexion Bluetooth annulée.';

  @override
  String get runtimeBluetoothConnectionMonitorEnded =>
      'La surveillance de la connexion Bluetooth a été interrompue.';

  @override
  String get runtimeBluetoothUnavailableOrDenied =>
      'Le Bluetooth est indisponible ou son utilisation n’est pas autorisée.';

  @override
  String get runtimeBluetoothAdapterMonitorEnded =>
      'La surveillance de l’adaptateur Bluetooth a été interrompue.';

  @override
  String get runtimeSettingsUnsupported =>
      'Les paramètres de l’appareil ne sont pas pris en charge.';

  @override
  String get runtimeBluetoothLeUnsupported =>
      'Le Bluetooth LE n’est pas disponible sur cet appareil.';

  @override
  String get runtimeBluetoothPermissionMissing =>
      'L’autorisation Bluetooth est manquante. Autorisez MeshEver dans les réglages de votre appareil.';

  @override
  String get runtimeBluetoothEnable =>
      'Veuillez activer le Bluetooth dans les réglages de votre appareil.';

  @override
  String get runtimeBluetoothUnavailable =>
      'Le Bluetooth est actuellement indisponible.';

  @override
  String get runtimeBluetoothPermissionTimeout =>
      'L’autorisation Bluetooth n’a pas été finalisée.';

  @override
  String get runtimeIosBackgroundExpired =>
      'Le temps d’exécution en arrière-plan a expiré ; le transfert en attente a été abandonné.';

  @override
  String get runtimeDeviceSelectionChanged =>
      'La sélection des appareils a changé.';

  @override
  String get runtimeStopBridgeBeforeChannelChange =>
      'Arrêtez le pont avant de changer de canal.';

  @override
  String get runtimeChannelSelectionChanged =>
      'La sélection des canaux a changé.';

  @override
  String get runtimeBridgeRequiresDevicesChannels =>
      'Deux appareils connectés et des canaux valides sont nécessaires.';

  @override
  String get runtimeBridgeStopped => 'Pont arrêté.';

  @override
  String get runtimeBluetoothWakeExpired =>
      'Le temps d’éveil Bluetooth a expiré ; le transfert en attente a été abandonné.';

  @override
  String get runtimeBridgeDeviceChanged =>
      'L’appareil connecté a changé ; le pont a été arrêté.';

  @override
  String get runtimeBridgeConnectionChanged =>
      'La connexion a changé ; le transfert en attente a été abandonné.';

  @override
  String get runtimeBridgeReceptionInterrupted =>
      'La réception des messages a été interrompue ; le transfert en attente a été abandonné.';

  @override
  String get runtimeBridgeAlreadyForwarded =>
      'Déjà transféré par un pont MeshEver.';

  @override
  String get runtimeDuplicateMessage => 'Message en double.';

  @override
  String get runtimeBridgeTextTooLong =>
      'Le texte avec l’identifiant du pont est trop long pour la radio de destination.';

  @override
  String get runtimeBridgeQueueFull =>
      'La file d’attente de la radio de destination est pleine.';

  @override
  String get runtimeIosBackgroundDenied =>
      'Le système d’exploitation n’a pas accordé de temps supplémentaire en arrière-plan.';

  @override
  String get runtimeIosNativeMissing =>
      'L’exécution en arrière-plan n’est pas disponible sur cet appareil.';

  @override
  String get runtimeBridgeTextTooLongAfterChange =>
      'Le texte est trop long après le changement de destination.';

  @override
  String get runtimeBridgeForwarding => 'Transfert en cours.';

  @override
  String get runtimeBridgeHandedOff => 'Transmis à la radio de destination.';

  @override
  String get runtimeBridgeEnded => 'Pont désactivé.';

  @override
  String get runtimeHandoffBeforeRestartUnconfirmed =>
      'La transmission avant le redémarrage de l’application n’a pas été confirmée';

  @override
  String runtimeSavedChannel(int channel) {
    return 'Canal enregistré $channel';
  }

  @override
  String runtimeChannel(int channel) {
    return 'Canal $channel';
  }

  @override
  String runtimeReceiveFailed(String error) {
    return 'Échec de la réception des messages : $error';
  }

  @override
  String runtimeChatLoadFailed(String error) {
    return 'Impossible de charger l’historique de discussion : $error';
  }

  @override
  String runtimeChatSaveFailed(String error) {
    return 'Impossible d’enregistrer l’historique de discussion : $error';
  }

  @override
  String runtimeBridgeLoadFailed(String error) {
    return 'Impossible de charger le pont : $error';
  }

  @override
  String runtimeBridgeSaveFailed(String error) {
    return 'Impossible d’enregistrer le pont : $error';
  }

  @override
  String runtimeRadiosLoadFailed(String error) {
    return 'Impossible de charger les radios enregistrées : $error';
  }

  @override
  String runtimeRadiosSaveFailed(String error) {
    return 'Impossible d’enregistrer les radios : $error';
  }

  @override
  String runtimeProtocolChangeFailed(String error) {
    return 'Échec du changement de protocole : $error';
  }

  @override
  String runtimeBluetoothScanStopFailed(String error) {
    return 'Impossible d’arrêter la recherche Bluetooth : $error';
  }

  @override
  String runtimeConnectionFailed(String error) {
    return 'Échec de la connexion : $error';
  }

  @override
  String runtimeDisconnectFailed(String error) {
    return 'Échec de la déconnexion : $error';
  }

  @override
  String runtimeSendUnconfirmed(String error) {
    return 'Envoi non confirmé : $error. Le message a peut-être déjà été transmis. Il ne sera pas renvoyé automatiquement.';
  }

  @override
  String runtimeMeshCoreCommandRejected(String code) {
    return 'MeshCore a refusé la commande (code $code).';
  }

  @override
  String runtimeTxPowerRange(int maximum) {
    return 'La puissance d’émission doit être comprise entre -9 et $maximum dBm.';
  }

  @override
  String runtimeMeshCoreTextLimit(int limit) {
    return 'MeshCore autorise ici un maximum de $limit octets UTF-8.';
  }

  @override
  String runtimeErrorWithCleanupFailure(String error, String cleanupError) {
    return '$error ; impossible de déconnecter le Bluetooth : $cleanupError';
  }

  @override
  String runtimeMeshCoreSettingsUnverified(String error) {
    return 'Les paramètres MeshCore n’ont pas pu être entièrement vérifiés ; les modifications sont peut-être déjà actives. Veuillez recharger. $error';
  }

  @override
  String runtimeBluetoothCommandLimit(int limit) {
    return 'Le Bluetooth autorise actuellement $limit octets par commande ; raccourcissez le message ou reconnectez-vous.';
  }

  @override
  String runtimeBluetoothDisconnectFailed(String error) {
    return 'Impossible de déconnecter le Bluetooth : $error';
  }

  @override
  String runtimeSettingsRejected(String code) {
    return 'Paramètres de l’appareil refusés : $code.';
  }

  @override
  String runtimeTextLength(int limit) {
    return 'Le message doit contenir entre 1 et $limit octets UTF-8.';
  }

  @override
  String runtimeSendFailed(String error) {
    return 'Échec de l’envoi : $error';
  }

  @override
  String runtimePacketRejected(int packetId, int code) {
    return 'L’appareil a refusé le paquet $packetId (code $code).';
  }

  @override
  String runtimeRadioDeliveryFailed(String code) {
    return 'Échec de la livraison radio : $code.';
  }

  @override
  String runtimeBluetoothCleanupFailed(String error) {
    return 'La connexion Bluetooth n’a pas pu être fermée correctement : $error';
  }

  @override
  String runtimeNameLength(String label, int minimum, int maximum) {
    return '$label doit contenir entre $minimum et $maximum octets UTF-8 sans caractères de contrôle.';
  }

  @override
  String runtimeBleCharacteristicMissing(String uuid) {
    return 'La caractéristique BLE $uuid est manquante.';
  }

  @override
  String runtimeBluetoothScanFailed(String error) {
    return 'Échec de la recherche Bluetooth : $error';
  }

  @override
  String runtimeBluetoothStatusFailed(String error) {
    return 'Échec de la récupération de l’état Bluetooth : $error';
  }

  @override
  String runtimeBluetoothWakeExpiredReason(String error) {
    return 'Le temps d’éveil Bluetooth a expiré ; le transfert en attente a été abandonné. $error';
  }

  @override
  String runtimeIosNativeExecutionFailed(String code) {
    return 'Échec de l’exécution en arrière-plan ($code).';
  }

  @override
  String runtimeBackgroundTimeFailed(String error) {
    return 'Échec de l’obtention de temps supplémentaire en arrière-plan : $error';
  }

  @override
  String runtimeHandoffFailed(String error) {
    return 'Échec de la transmission : $error';
  }

  @override
  String runtimePendingHandoffUnconfirmed(String detail) {
    return '$detail La transmission en cours n’a pas été confirmée.';
  }

  @override
  String get runtimeUnknownCode => 'inconnu';

  @override
  String get runtimeNameLabel => 'Nom';

  @override
  String get runtimeShortNameLabel => 'Nom court';

  @override
  String get runtimeChannelNameLabel => 'Nom du canal';

  @override
  String get runtimeLegacyHandoffComplete => 'Transmis à la radio';

  @override
  String get runtimeLegacyRadioAccepted => 'Accepté par la radio';

  @override
  String get runtimeMeshCoreInvalidPathHash =>
      'Identifiant de chemin MeshCore non valide.';

  @override
  String get runtimeMeshCorePathHashUnsupported =>
      'Ce micrologiciel MeshCore ne permet pas de vérifier un identifiant de chemin.';

  @override
  String runtimeNotificationsUpdateFailed(String error) {
    return 'Impossible de mettre à jour les notifications : $error';
  }

  @override
  String runtimeNotificationShowFailed(String error) {
    return 'Impossible d’afficher la notification : $error';
  }

  @override
  String get settingsBindingLost =>
      'L’appareil associé a changé. Ouvrez à nouveau les réglages de l’appareil souhaité.';

  @override
  String get settingsDeviceChanged => 'L’appareil radio a changé.';

  @override
  String get settingsReadPending =>
      'Réglages relus depuis l’appareil. Vérifiez la modification précédemment non confirmée.';

  @override
  String settingsReadFailed(String error) {
    return 'Impossible de charger les réglages : $error';
  }

  @override
  String settingsVerified(String description) {
    return 'Modification confirmée. $description';
  }

  @override
  String settingsPending(String description) {
    return 'Pas encore confirmé. $description Relisez après la reconnexion ; la modification ne sera pas renvoyée automatiquement.';
  }

  @override
  String get settingsSavedNotice =>
      'Modification confirmée. Le pont reste désactivé.';

  @override
  String get settingsPendingNotice =>
      'Transmission pas encore confirmée. Relisez après la reconnexion.';

  @override
  String settingsSaveFailed(String error) {
    return 'Modification non confirmée : $error Relisez les réglages depuis l’appareil avant de réessayer.';
  }

  @override
  String settingsTitle(String slot) {
    return 'Réglages de $slot';
  }

  @override
  String get settingsScopeHelp =>
      'Chaque section est enregistrée séparément. L’enregistrement désactive le pont, qui reste ensuite désactivé.';

  @override
  String get settingsReadAgain => 'Relire depuis l’appareil';

  @override
  String get settingsSaving => 'Vérification de la modification…';

  @override
  String get settingsLoading => 'Lecture des réglages…';

  @override
  String get settingsWrongDevice =>
      'Cette page de réglages n’est plus liée à son appareil.';

  @override
  String get settingsWaiting =>
      'En attente de l’appareil. Les réglages seront relus après la reconnexion.';

  @override
  String get settingsUnsupported => 'Cet appareil ne fournit pas de réglages.';

  @override
  String get settingsDeviceName => 'Nom de l’appareil';

  @override
  String get settingsName => 'Nom';

  @override
  String settingsByteLimit(int max) {
    return 'Jusqu’à $max octets UTF-8';
  }

  @override
  String get settingsShortName => 'Nom court';

  @override
  String get settingsSaveName => 'Enregistrer les noms';

  @override
  String get settingsChannels => 'Canaux';

  @override
  String get settingsChannelSlot => 'Emplacement du canal';

  @override
  String get settingsChannelName => 'Nom du canal';

  @override
  String get settingsChannelRole => 'Rôle du canal';

  @override
  String get settingsRoleDisabled => 'Désactivé';

  @override
  String get settingsRolePrimary => 'Principal';

  @override
  String get settingsRoleSecondary => 'Secondaire';

  @override
  String get settingsChannelEnabled => 'Canal activé';

  @override
  String get settingsChannelKey => 'Clé du canal';

  @override
  String get settingsEncryption => 'Chiffrement';

  @override
  String get settingsEncryptionPublic => 'Clé par défaut';

  @override
  String get settingsEncryptionNone => 'Vide';

  @override
  String get settingsEncryptionExisting => '1 octet';

  @override
  String get settingsEncryption128 => '128 bits';

  @override
  String get settingsEncryption256 => '256 bits';

  @override
  String get settingsKeyHelp =>
      'Copiez les clés sans les modifier entre appareils ou générez-en une nouvelle.';

  @override
  String get settingsKeyNeedsSave =>
      'Nouvelle clé prête. Utilisez « Enregistrer le canal » pour l’envoyer à l’appareil.';

  @override
  String get settingsHideKey => 'Masquer la clé';

  @override
  String get settingsShowKey => 'Afficher la clé';

  @override
  String get settingsGenerateKey => 'Générer une nouvelle clé';

  @override
  String get settingsSaveChannel => 'Enregistrer le canal';

  @override
  String get settingsInvalidKey => 'Saisissez une clé valide.';

  @override
  String get settingsKeyLength =>
      'La clé doit correspondre au chiffrement sélectionné.';

  @override
  String get settingsKey128Required => 'Saisissez une clé de 128 bits valide.';

  @override
  String get settingsLoRa => 'Réglages radio LoRa';

  @override
  String get settingsRegion => 'Région';

  @override
  String get settingsUsePreset => 'Utiliser un préréglage modem';

  @override
  String get settingsPreset => 'Préréglage modem';

  @override
  String get settingsFrequency => 'Fréquence (MHz)';

  @override
  String get settingsBandwidth => 'Bande passante (kHz)';

  @override
  String get settingsBandwidthValues =>
      'Valeurs valides : 20 / 31,25 / 62,5 / 125 / 203,125 / 250 / 406,25 / 500 / 812,5 / 1625';

  @override
  String get settingsSpreadingFactor => 'Facteur d’étalement';

  @override
  String get settingsCodingRate => 'Taux de codage · dénominateur de 4/…';

  @override
  String get settingsTxPower => 'Puissance d’émission (dBm)';

  @override
  String get settingsFrequencySlot => 'Emplacement de fréquence';

  @override
  String get settingsHopLimit => 'Nombre maximal de sauts';

  @override
  String get settingsTxEnabled => 'Émission radio activée';

  @override
  String get settingsSaveLoRa => 'Enregistrer LoRa';

  @override
  String settingsUnknownOption(int value) {
    return 'Inconnu ($value)';
  }

  @override
  String get settingsSelectOption => 'Choisissez une option.';

  @override
  String get settingsPublicKeys => 'Clés publiques';

  @override
  String get settingsOwnPublicKey => 'Clé publique de l’appareil';

  @override
  String get settingsNotReported => 'Non communiqué.';

  @override
  String get settingsAdminKeys => 'Clés publiques d’administration';

  @override
  String get settingsAdminHelp =>
      'Jusqu’à trois clés publiques d’administration de 256 bits. Un champ vide supprime l’entrée.';

  @override
  String get settingsHideAdmins => 'Masquer les clés d’administration';

  @override
  String get settingsShowAdmins => 'Afficher les clés d’administration';

  @override
  String settingsAdminKey(int number) {
    return 'Admin $number';
  }

  @override
  String get settingsAdminKeyInvalid =>
      'Saisissez une clé publique d’administration de 256 bits valide.';

  @override
  String get settingsSaveAdmins => 'Enregistrer les clés d’administration';

  @override
  String get settingsDuplicateAdmins =>
      'Les clés d’administration doivent être différentes.';

  @override
  String get settingsNameRequired => 'Saisissez un nom.';

  @override
  String get settingsControlCharacters =>
      'Les caractères de contrôle ne sont pas autorisés.';

  @override
  String settingsNameTooLong(int max) {
    return 'La limite est de $max octets UTF-8.';
  }

  @override
  String settingsIntegerRange(String min, String max) {
    return 'Saisissez un nombre entier entre $min et $max.';
  }

  @override
  String settingsNumberRange(String min, String max) {
    return 'Saisissez une valeur entre $min et $max.';
  }

  @override
  String get mapTilesError =>
      'Impossible de charger la carte. Vérifiez votre connexion Internet.';

  @override
  String get mapUnavailable => 'La carte est momentanément indisponible.';

  @override
  String get mapNoPositions => 'Aucune position pour le moment';

  @override
  String get mapNoPositionsDescription =>
      'Les nœuds apparaissent ici dès que votre appareil connaît leur position GPS ou fixe.';

  @override
  String get mapIphoneOnly =>
      'Les cartes ne sont pas disponibles sur cet appareil.';

  @override
  String get mapStandard => 'Carte';

  @override
  String get mapSatellite => 'Satellite';

  @override
  String get mapFitAll => 'Afficher tous les nœuds';

  @override
  String mapNodeCount(String slot, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nœuds',
      one: '1 nœud',
    );
    return '$slot · $_temp0';
  }

  @override
  String get settingsPublicKeyHelp =>
      'Les clés par défaut et les clés d’un octet sont connues publiquement.';

  @override
  String get settingsMeshCoreEncryption => 'AES · 128 bits';

  @override
  String get settingsCommunityPreset => 'Préréglage radio communautaire';

  @override
  String get settingsCustomPreset => 'Personnalisé';

  @override
  String get settingsPresetSearch => 'Rechercher un préréglage radio';

  @override
  String get settingsNoPresetMatches => 'Aucun préréglage radio correspondant.';

  @override
  String get settingsCommunityPresetHelp =>
      'Un préréglage remplit la fréquence, la bande passante, le facteur d’étalement et le taux de codage. Utilisez « Enregistrer LoRa » pour envoyer ces valeurs.';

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
  String get settingsClosePresetPicker => 'Fermer';

  @override
  String get settingsPresetUnsupported =>
      'Ce préréglage nécessite un firmware plus récent permettant de configurer la longueur du hachage des chemins.';

  @override
  String chatUnreadCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages non lus',
      one: '1 message non lu',
      zero: 'Aucun message non lu',
    );
    return '$_temp0';
  }

  @override
  String get chatNewMessage => 'Nouveau';

  @override
  String get runtimeUnexpectedError =>
      'Une erreur est survenue. Veuillez réessayer.';

  @override
  String get runtimeDeviceUnreachable =>
      'La radio est inaccessible. Vérifiez qu’elle est allumée et à proximité.';

  @override
  String get runtimeBluetoothPairingFailed =>
      'Le jumelage Bluetooth n’a pas pu aboutir. Reconnectez-vous et vérifiez le code PIN de la radio.';

  @override
  String get runtimeBluetoothFailed =>
      'La connexion Bluetooth n’a pas pu être établie ou maintenue. Veuillez vous reconnecter.';

  @override
  String get runtimeRequestTimedOut =>
      'La réponse a pris trop de temps. Veuillez réessayer.';

  @override
  String get runtimeRecipientUnreachable =>
      'La livraison n’a pas été confirmée. Le destinataire est peut-être inaccessible.';

  @override
  String get runtimeMessageEncryptionFailed =>
      'Le message n’a pas pu être chiffré. Vérifiez les clés du destinataire.';

  @override
  String get runtimeRadioSendWait =>
      'La radio doit patienter avant de pouvoir émettre à nouveau. Veuillez réessayer plus tard.';

  @override
  String get runtimeMessageRejected => 'La radio n’a pas pu livrer le message.';

  @override
  String get runtimeCommandRejected =>
      'La radio a refusé la demande. Veuillez vérifier les paramètres.';

  @override
  String get runtimeBluetoothServiceIncomplete =>
      'La radio ne fournit pas toutes les fonctions Bluetooth requises. Vérifiez son micrologiciel et le protocole sélectionné.';

  @override
  String get runtimeBackgroundUnavailable =>
      'Le transfert en arrière-plan est momentanément indisponible. Ouvrez MeshEver et réessayez.';

  @override
  String get chatReplyAction => 'Répondre';

  @override
  String get chatRetryAction => 'Renvoyer';

  @override
  String get chatCancelReply => 'Annuler la réponse';

  @override
  String chatReplyingTo(String name) {
    return 'Réponse à $name';
  }

  @override
  String get chatOriginalUnavailable => 'Message d’origine indisponible';

  @override
  String get runtimeSendUnconfirmedNoDetails =>
      'Envoi non confirmé. Le message a peut-être déjà été transmis. Il ne sera pas renvoyé automatiquement.';

  @override
  String get runtimeReplyInvalid =>
      'La réponse n’a pas pu être associée à un message. Veuillez sélectionner de nouveau le message.';

  @override
  String get mapPhoneLocation => 'Ma position';

  @override
  String get mapPhoneLocationApproximate => 'Ma position (approximative)';

  @override
  String get mapLocatePhone => 'Afficher la position du téléphone';

  @override
  String get chatSending => 'Envoi en cours…';

  @override
  String get chatSendFailed => 'Échec de l’envoi';

  @override
  String get chatChannelSent =>
      'Envoyé · Aucun accusé de réception pour les canaux';

  @override
  String chatHeardRepeats(int count) {
    return 'Réentendu sur le réseau ($count×)';
  }

  @override
  String get runtimeMeshCoreChannelAccepted =>
      'Accepté par la radio ; les messages de canal n’ont pas d’accusé de réception.';

  @override
  String get runtimeMeshCoreDirectAccepted =>
      'Accepté par la radio ; en attente d’un accusé de réception.';

  @override
  String get homeCancelConnection => 'Annuler la connexion';

  @override
  String get settingsMoreDevice => 'Autres réglages de l’appareil';

  @override
  String get settingsModuleGroups => 'Réglages des modules';

  @override
  String get settingsGroupHelp =>
      'Les valeurs sont lues directement sur l’appareil. Les champs disponibles dépendent du firmware et du matériel. Les modifications peuvent redémarrer l’appareil ou déconnecter le Bluetooth.';

  @override
  String get settingsSaveGroup => 'Enregistrer les modifications';

  @override
  String get settingsNoChanges => 'Aucune modification';

  @override
  String get settingsAddEntry => 'Ajouter une entrée';

  @override
  String get settingsRemoveEntry => 'Supprimer l’entrée';

  @override
  String get settingsListHelp => 'Une valeur par ligne';

  @override
  String get settingsFieldReadOnly => 'Lecture seule';

  @override
  String get settingsInvalidValue => 'Valeur incorrecte';

  @override
  String get settingsGroupUser => 'Utilisateur et identité';

  @override
  String get settingsGroupDevice => 'Appareil et rôle';

  @override
  String get settingsGroupPosition => 'Position et GPS';

  @override
  String get settingsGroupPower => 'Alimentation et économie d’énergie';

  @override
  String get settingsGroupNetwork => 'Réseau et Wi-Fi';

  @override
  String get settingsGroupDisplay => 'Écran';

  @override
  String get settingsGroupLoRa => 'LoRa et radio';

  @override
  String get settingsGroupBluetooth => 'Bluetooth';

  @override
  String get settingsGroupSecurity => 'Sécurité';

  @override
  String get settingsGroupDeviceUi => 'Interface de l’appareil';

  @override
  String get settingsGroupMqtt => 'MQTT';

  @override
  String get settingsGroupSerial => 'Interface série';

  @override
  String get settingsGroupNotification => 'Notification externe';

  @override
  String get settingsGroupStoreForward => 'Store & Forward';

  @override
  String get settingsGroupRangeTest => 'Test de portée';

  @override
  String get settingsGroupTelemetry => 'Télémétrie et capteurs';

  @override
  String get settingsGroupCannedMessages => 'Messages prédéfinis';

  @override
  String get settingsGroupAudio => 'Audio';

  @override
  String get settingsGroupRemoteHardware => 'Broches matérielles';

  @override
  String get settingsGroupNeighborInfo => 'Informations sur les voisins';

  @override
  String get settingsGroupAmbientLighting => 'Éclairage';

  @override
  String get settingsGroupDetectionSensor => 'Capteur de détection';

  @override
  String get settingsGroupPaxcounter => 'Compteur de personnes';

  @override
  String get settingsGroupStatusMessage => 'Message d’état';

  @override
  String get settingsGroupTrafficManagement => 'Gestion du trafic';

  @override
  String get settingsGroupTak => 'TAK';

  @override
  String get settingsGroupMeshBeacon => 'Balise mesh';

  @override
  String get settingsGroupRingtone => 'Sonnerie';

  @override
  String get settingsGroupOtherParams =>
      'Contacts, confidentialité et confirmations';

  @override
  String get settingsGroupTuning => 'Temporisation radio';

  @override
  String get settingsGroupAutoAdd => 'Contacts automatiques';

  @override
  String get settingsGroupCustom => 'Options de l’appareil et des capteurs';

  @override
  String get settingsGroupRepeater => 'Mode répéteur';

  @override
  String get settingsGroupScope => 'Portée de diffusion';

  @override
  String get settingsGroupPin => 'Modifier le PIN Bluetooth';

  @override
  String get settingsPinUnverified =>
      'Le firmware confirme la commande du PIN. Le nouveau PIN ne peut être vérifié qu’à la prochaine association.';

  @override
  String get chatAckTimeout => 'Aucun accusé de réception';

  @override
  String get chatWaitingAck => 'En attente d’un accusé de réception';

  @override
  String get settingsDiscardTitle => 'Abandonner les modifications ?';

  @override
  String get settingsDiscardBody =>
      'Ces modifications n’ont pas encore été envoyées à la radio.';

  @override
  String get settingsDiscard => 'Abandonner';

  @override
  String get settingsKeepEditing => 'Continuer la modification';

  @override
  String get settingsFirmwareUnsupported =>
      'Le firmware connecté ne fournit pas ces réglages.';

  @override
  String get nodeDetailsResetPath => 'Réinitialiser le chemin radio';

  @override
  String get nodeDetailsResetPathDescription =>
      'Le prochain message direct recherchera son chemin radio. Le contact est conservé.';

  @override
  String get nodeDetailsResetPathSuccess =>
      'Chemin radio réinitialisé et vérifié sur l’appareil.';

  @override
  String nodeDetailsResetPathFailed(String error) {
    return 'Réinitialisation non confirmée. Rechargez avant de réessayer. $error';
  }

  @override
  String get runtimeMeshcoreContactsFull =>
      'Le carnet de contacts de l’appareil MeshCore est plein. Les nouveaux contacts n’ont pas été ajoutés.';

  @override
  String get runtimeMeshcoreContactPathUnverified =>
      'Le chemin du contact n’a pas été confirmé. Rechargez le contact.';

  @override
  String get runtimeContactPathUnsupported =>
      'Cet appareil ne permet pas de réinitialiser les chemins des contacts.';

  @override
  String get settingsHelp => 'Aide';

  @override
  String get settingsRefresh => 'Actualiser';

  @override
  String get settingsClose => 'Fermer';

  @override
  String get settingsGroupMessageTexts => 'Textes des messages';

  @override
  String get settingsAdditionalOptions => 'Autres options';

  @override
  String get settingsDeviceGroups => 'Réglages de l’appareil';
}
