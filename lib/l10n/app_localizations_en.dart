// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get bleDiagnosticsTitle => 'BLE diagnostics';

  @override
  String get bleDiagnosticsDescription =>
      'View connection steps and technical errors here. Copy the diagnostics and send them to support.';

  @override
  String get bleDiagnosticsPrivacy =>
      'PINs, keys and message contents are not recorded.';

  @override
  String get bleDiagnosticsEmpty =>
      'No connection attempt yet. Start a connection to this MeshCore radio to record diagnostics.';

  @override
  String get bleDiagnosticsCopy => 'Copy diagnostics';

  @override
  String get bleDiagnosticsCopied => 'BLE diagnostics copied.';

  @override
  String get appSettings => 'Settings';

  @override
  String get appLanguage => 'Language';

  @override
  String get appSystemLanguage => 'System language';

  @override
  String get appLanguageSaveFailed => 'Could not save the language.';

  @override
  String get appSourceCode => 'Source code on GitHub';

  @override
  String get appPrivacyPolicy => 'Privacy policy';

  @override
  String get appTerms => 'Terms of use';

  @override
  String get appLinkFailed => 'The link could not be opened.';

  @override
  String get appGpsNavigation =>
      'Find GPS & position under Devices → the connected radio’s settings button.';

  @override
  String get chatConversations => 'Conversations';

  @override
  String get chatSearch => 'Search';

  @override
  String get chatSearchMessages => 'Search messages or senders';

  @override
  String get chatSearchConversations => 'Search channels, names or messages';

  @override
  String get chatNoSearchResults => 'No results';

  @override
  String chatMessagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages',
      one: '1 message',
      zero: 'No messages',
    );
    return '$_temp0';
  }

  @override
  String get chatNewConversation => 'No messages yet';

  @override
  String get chatConfirmed => 'Confirmed';

  @override
  String get chatUnconfirmed => 'Unconfirmed';

  @override
  String chatSenderCount(String name, int count) {
    return '$name: $count';
  }

  @override
  String get chatClearSearch => 'Close search';

  @override
  String chatConversationRadio(String slot) {
    return 'Conversations · $slot';
  }

  @override
  String get chatSavedDirect => 'Direct chats';

  @override
  String get chatSenderCounts => 'Messages by sender';

  @override
  String get bridgeAlreadyForwarded => 'Already forwarded by a bridge.';

  @override
  String get bridgeOtherRelayHeard =>
      'Another bridge was heard; duplicate forwarding cancelled.';

  @override
  String get bridgePrivateChannelsHint =>
      'The bridge connects only private channels with their own key. Public and unverified channels cannot be selected.';

  @override
  String get bridgeNoPrivateChannel => 'No private channel available';

  @override
  String get bridgePrivateChannelsRequired =>
      'The bridge requires a private channel with its own key on both devices.';

  @override
  String get bridgePrivacyChanged =>
      'The channel is public or unverified; the bridge has stopped.';

  @override
  String get bridgeSavedRequiresPrivate =>
      'Bridge stopped: both channels must use private encryption.';

  @override
  String get corePrimaryChannel => 'Primary Channel';

  @override
  String coreChannel(int index) {
    return 'Channel $index';
  }

  @override
  String coreSavedChannel(int index) {
    return 'Saved channel $index';
  }

  @override
  String get homeConnectedRadios => 'Connected radios';

  @override
  String get homeAbout => 'About MeshEver';

  @override
  String get homeAboutDescription => 'Meshtastic and MeshCore over Bluetooth.';

  @override
  String get homeDevices => 'Devices';

  @override
  String get homeNodes => 'Nodes';

  @override
  String get homeChat => 'Chat';

  @override
  String get homeBridge => 'Bridge';

  @override
  String get homeMap => 'Map';

  @override
  String get homeConnectionsEyebrow => 'YOUR CONNECTIONS';

  @override
  String get homeConnectionsTitle => 'Your radios.\nOne shared chat.';

  @override
  String get homeConnectionsIntro =>
      'Connect up to three Meshtastic or MeshCore radios at the same time. All features are free.';

  @override
  String get homeBluetoothHint =>
      'Enable Bluetooth on your phone and radio. Each radio uses its own slot.';

  @override
  String get homeReadyToConnect => 'Ready to connect';

  @override
  String get homeChannels => 'Channels';

  @override
  String get homeOpenChat => 'Open chat';

  @override
  String get homeDeviceSettings => 'Device settings';

  @override
  String get homeDisconnect => 'Disconnect';

  @override
  String get homeConnectingButton => 'Connecting…';

  @override
  String get homeConnectDevice => 'Connect device';

  @override
  String get homeReconnect => 'Reconnect';

  @override
  String get homeStopReconnect => 'Stop reconnecting';

  @override
  String get homeChooseOtherDevice => 'Choose another device';

  @override
  String get homeBridgeRestoring => 'Restoring bridge';

  @override
  String get homeBridgeOff => 'Bridge off';

  @override
  String get homeBridgeActive => 'Bridge active · A ↔ B';

  @override
  String get homeBridgeWaiting => 'Waiting for both radios';

  @override
  String get homeBridgeEyebrow => 'YOUR BRIDGE';

  @override
  String get homeBridgeTitle => 'Two networks.\nBoth directions.';

  @override
  String get homeBridgeIntro =>
      'New messages are forwarded between the selected private channels on both radios.';

  @override
  String get homeBridgeConnectHint =>
      'Connect both radios to start the bridge.';

  @override
  String get homeGoToDevices => 'Go to devices';

  @override
  String get homeBridgeEditHint => 'Turn off the bridge to change channels.';

  @override
  String get homeBridgeBackgroundHint =>
      'The bridge remains active in the background and while the screen is locked. Reopen MeshEver after closing it manually in the app switcher. The source is added to forwarded messages; oversized texts, direct messages and MQTT messages are not forwarded.';

  @override
  String get homeBridgeTimeHint =>
      'The operating system may limit background execution. Skipped and unconfirmed handoffs appear in the history; they are not resent automatically.';

  @override
  String get homeDropped => 'Skipped';

  @override
  String get homeBridgeHistoryEyebrow => 'RECENT FORWARDS';

  @override
  String get homeBridgeHistoryEmpty =>
      'New forwards and skipped messages will appear here.';

  @override
  String get homeHandoffComplete => 'Handed to radio';

  @override
  String get homeHandoffFailed => 'Handoff failed';

  @override
  String get homeNotConnected => 'Not connected';

  @override
  String get homeChannel => 'Channel';

  @override
  String get homeNoChannelAvailable => 'No channel available';

  @override
  String get homeSearchNodes => 'Search name or node ID';

  @override
  String get homeNoMatch => 'No results';

  @override
  String get homeNoNodes => 'No nodes yet';

  @override
  String get homeNodeSearchHint => 'Try another name or node ID.';

  @override
  String get homeKnownNodesHint =>
      'Nodes known to your radio will appear here.';

  @override
  String get homeNoChannelYet => 'No channel yet';

  @override
  String get homeDirectMessage => 'Direct message';

  @override
  String get homeBackToChannels => 'Back to channels';

  @override
  String get homeOfflineHistory => 'Saved history · Connect a device to send';

  @override
  String get homeSavedDirectChats => 'Saved direct chats';

  @override
  String get homeFirstMessageTitle => 'Ready for your first message';

  @override
  String get homeSelectSavedChatHint =>
      'Choose a conversation to read its saved messages.';

  @override
  String get homeChannelMessagesHint =>
      'New messages on the selected channel will appear here.';

  @override
  String get homeChooseDirectChat => 'Choose a direct chat';

  @override
  String get homeMessagePlaceholder => 'Write a message…';

  @override
  String get homeDeviceNotConnected => 'Device not connected';

  @override
  String get homeSendMessage => 'Send message';

  @override
  String get homeChooseRadio => 'Choose a radio';

  @override
  String get homePairingHint =>
      'Keep your radio switched on and nearby. The operating system will ask for a PIN if needed.';

  @override
  String get homeScanning => 'Scanning…';

  @override
  String get homeNearbyDevices => 'Nearby devices';

  @override
  String get homeScanAgain => 'Scan again';

  @override
  String get homeNoRadioFound => 'No radio found yet';

  @override
  String get homeScanEmptyHint =>
      'Check that Bluetooth is enabled on the radio and that it is not already connected to another app.';

  @override
  String get homeAlreadyAssigned => 'Already assigned to a slot';

  @override
  String get homeUnknownProtocol => 'Unknown protocol';

  @override
  String get homeNodeIdEyebrow => 'NODE ID';

  @override
  String get homeYourConnectedRadio => 'Your connected radio';

  @override
  String get homePositionEyebrow => 'POSITION';

  @override
  String get homeClose => 'Close';

  @override
  String get homeMessageAction => 'Message';

  @override
  String get homeDismissNotice => 'Dismiss notice';

  @override
  String get homeRestoringConnection => 'Reconnecting…';

  @override
  String get homeWaitingRadio => 'Waiting for radio…';

  @override
  String get homeConnectedBluetooth => 'Connected over Bluetooth';

  @override
  String get homeChooseNearbyRadio => 'Choose a radio nearby.';

  @override
  String get homeSavedRadioConnecting => 'Reconnecting to the saved radio.';

  @override
  String get homeAutoReconnectHint =>
      'Will reconnect automatically when the radio is available.';

  @override
  String get homeSavedRadioHint => 'Saved radio. You can reconnect directly.';

  @override
  String get homeConnectionStarting => 'Connecting…';

  @override
  String get homeDeviceSyncing => 'Synchronizing device…';

  @override
  String get homeConnected => 'Connected';

  @override
  String get homeConnectionError => 'Connection error';

  @override
  String get homeLastSeenUnknown => 'Last seen: unknown';

  @override
  String get homeLastSeenNow => 'Seen just now';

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
    return 'Connect $slot to see its nodes.';
  }

  @override
  String homeYourRadioId(String id) {
    return 'Your radio · $id';
  }

  @override
  String homeMessageTo(String name) {
    return 'Message $name';
  }

  @override
  String homeConversationHint(String name) {
    return 'Your conversation with $name starts here.';
  }

  @override
  String homeConnectForMessages(String slot) {
    return 'Connect $slot to send and receive messages.';
  }

  @override
  String homeViaRadio(String slot, String protocol) {
    return 'Via $slot · $protocol';
  }

  @override
  String homeByteCount(int count, int limit) {
    return '$count/$limit bytes';
  }

  @override
  String homeSavedChatId(String id) {
    return '$id · Saved chat';
  }

  @override
  String homeLastSeenMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Seen $count minutes ago',
      one: 'Seen $count minute ago',
    );
    return '$_temp0';
  }

  @override
  String homeLastSeenHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Seen $count hours ago',
      one: 'Seen $count hour ago',
    );
    return '$_temp0';
  }

  @override
  String homeLastSeenDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Seen $count days ago',
      one: 'Seen $count day ago',
    );
    return '$_temp0';
  }

  @override
  String homeRadioScanDetails(String protocol, int rssi) {
    return '$protocol · $rssi dBm';
  }

  @override
  String homeRadioScanMismatch(String protocol, int rssi) {
    return '$protocol · $rssi dBm\nA different protocol is selected';
  }

  @override
  String get homeYou => 'You';

  @override
  String get bridgeRoutesIntro =>
      'Choose the connections that should exchange messages. Each bridge works in both directions.';

  @override
  String nodeDetailsProtocol(String protocol) {
    return 'Protocol: $protocol';
  }

  @override
  String nodeDetailsRadio(String name) {
    return 'Radio: $name';
  }

  @override
  String nodeDetailsLastSeen(String time) {
    return 'Last seen: $time';
  }

  @override
  String get nodeDetailsPositionUnknown =>
      'No GPS position is known for this node.';

  @override
  String mapDeviceNodeCount(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name · $count nodes',
      one: '$name · 1 node',
    );
    return '$_temp0';
  }

  @override
  String get nodeDetailsUnknownId => 'No node ID in this message.';

  @override
  String get notificationsTitle => 'New message notifications';

  @override
  String get notificationsSubtitle =>
      'Show notifications with the sender and message text.';

  @override
  String get notificationsPermissionDenied =>
      'Notifications are disabled. Allow them for MeshEver in your device settings.';

  @override
  String get notificationsBusy => 'Checking permission…';

  @override
  String get notificationsBackgroundHint =>
      'Notifications appear only when the app receives a new message from the connected radio.';

  @override
  String get runtimePositionUnsupported =>
      'Meshtastic does not support this position option.';

  @override
  String get runtimePositionGpsUnavailable =>
      'This radio reports no available GPS.';

  @override
  String get runtimePositionIntervalRange =>
      'Position intervals and minimum distance must be between 0 and 4294967295.';

  @override
  String get runtimePositionAltitudeRange =>
      'The altitude is outside the valid range.';

  @override
  String get runtimePositionCoordinatesRequired =>
      'A fixed position requires valid latitude and longitude.';

  @override
  String get runtimePositionLocalReadbackMissing =>
      'The local position could not be read back from the radio.';

  @override
  String get runtimePositionCheckDisconnected =>
      'The position check ended because the connection was lost.';

  @override
  String get runtimeMeshCorePositionInvalid =>
      'Invalid MeshCore position coordinates.';

  @override
  String get runtimeMeshCorePositionUnsupported =>
      'MeshCore Companion cannot verify this position setting.';

  @override
  String get runtimeMeshCorePositionCoordinatesRequired =>
      'A fixed MeshCore position requires latitude and longitude.';

  @override
  String get runtimeMeshCoreGpsUnavailable =>
      'MeshCore did not report a controllable GPS receiver.';

  @override
  String get runtimeMeshCoreFixedPositionGpsOff =>
      'Device GPS must be off to use a fixed MeshCore position.';

  @override
  String runtimePositionSettingsUnverified(String error) {
    return 'Position settings could not be fully confirmed; changes may already be active. Please reload. $error';
  }

  @override
  String get positionTitle => 'GPS & position';

  @override
  String get positionDraftHelp =>
      'Changes take effect after you save them to the radio.';

  @override
  String get positionGpsEnabled => 'Enable radio GPS';

  @override
  String get positionGpsUnavailable =>
      'The radio does not report a configurable GPS.';

  @override
  String get positionFixed => 'Use a fixed position';

  @override
  String get positionFixedHelp =>
      'A fixed position replaces live radio GPS coordinates.';

  @override
  String get positionLatitude => 'Latitude';

  @override
  String get positionLongitude => 'Longitude';

  @override
  String get positionAltitude => 'Altitude in metres (optional)';

  @override
  String get positionAltitudeHelp =>
      'Leave blank to retain the saved altitude.';

  @override
  String get positionSmart => 'Enable Smart Position';

  @override
  String get positionSmartHelp =>
      'The radio considers movement and minimum distance when sending position reports.';

  @override
  String get positionMinimumDistance => 'Minimum distance in metres';

  @override
  String get positionMinimumInterval => 'Minimum interval in seconds';

  @override
  String get positionBroadcastInterval =>
      'Position broadcast interval in seconds';

  @override
  String get positionGpsInterval => 'GPS update interval in seconds';

  @override
  String get positionDefaultHelp => '0 uses the radio default.';

  @override
  String get positionShare => 'Share position in MeshCore adverts';

  @override
  String get positionShareHelp =>
      'Controls location in future adverts. Saving does not send an advert.';

  @override
  String get positionSave => 'Save position';

  @override
  String get positionSaveBroadcastHelp =>
      'Saving a fixed Meshtastic position may immediately send a position report.';

  @override
  String get positionPhoneTitle => 'Use phone position';

  @override
  String get positionPhoneHelp =>
      'Request once and use as a fixed-position draft. No continuous tracking; only Save transfers the draft to the radio.';

  @override
  String get positionPhoneAccuracy => 'Accuracy';

  @override
  String get positionApproximate => 'Approximate';

  @override
  String get positionPrecise => 'Precise';

  @override
  String get positionPhoneLoading => 'Requesting phone position…';

  @override
  String get positionPhoneApproximateDraft =>
      'Approximate position added to the draft. Save to transfer it to the radio.';

  @override
  String get positionPhonePreciseDraft =>
      'Precise position added to the draft. Save to transfer it to the radio.';

  @override
  String get positionPhonePermissionDenied =>
      'Location access is not allowed. Enable it for MeshEver in your device settings.';

  @override
  String get positionPhoneDisabled => 'Phone Location Services are disabled.';

  @override
  String get positionPhonePrecisionDenied =>
      'Precise location is not allowed. Choose Approximate or enable Precise Location in your device settings.';

  @override
  String get positionPhoneUnavailable =>
      'The phone position is currently unavailable. Please try again.';

  @override
  String get positionPhoneTimeout =>
      'The location request timed out. Please try again.';

  @override
  String get positionPhoneUnsupported =>
      'Using the phone position is unavailable on this device.';

  @override
  String get runtimeReceived => 'Received';

  @override
  String get runtimeReceivedMqtt => 'Received via MQTT';

  @override
  String get runtimeSettingsConnectionChanged =>
      'Connection changed. Reload settings.';

  @override
  String get runtimeSettingsDeviceChanged => 'Device changed. Reload settings.';

  @override
  String get runtimeConnectForSettings => 'Connect a radio to access settings.';

  @override
  String get runtimeRadioBusy => 'The radio is busy. Please wait a moment.';

  @override
  String get runtimeBridgeSavedUnavailable =>
      'Bridge stopped: the saved devices or channels are unavailable.';

  @override
  String get runtimeDeviceAlreadyAssigned =>
      'This radio is already assigned to the other slot.';

  @override
  String get runtimeRadioNotReady => 'The radio is not ready yet.';

  @override
  String get runtimeHandoffPending => 'Handing off to the radio…';

  @override
  String get runtimeHandoffUnconfirmed => 'Handoff unconfirmed';

  @override
  String get runtimeMeshCoreConnectionEnded =>
      'The MeshCore connection has ended.';

  @override
  String get runtimeBridgeForwardCancelled => 'Bridge forwarding cancelled.';

  @override
  String get runtimeMeshCoreResponseTimeout =>
      'MeshCore is not responding; please reconnect.';

  @override
  String get runtimeMeshCoreInvalidLora => 'Invalid MeshCore LoRa settings.';

  @override
  String get runtimeMeshCoreChannelKeyLength =>
      'MeshCore channel keys must be 16 bytes long.';

  @override
  String get runtimeMeshCoreFullPublicKey =>
      'MeshCore requires a complete public key.';

  @override
  String get runtimeMeshCoreInvalidContact =>
      'Invalid MeshCore contact response.';

  @override
  String get runtimeMeshCoreEmptyResponse => 'Empty MeshCore response.';

  @override
  String get runtimeMeshCoreUnexpectedResponse =>
      'Incomplete or unexpected MeshCore response.';

  @override
  String get runtimeMessageEmptyOrNull =>
      'The message must not be empty or contain null characters.';

  @override
  String get runtimeMeshCoreNameLength =>
      'MeshCore names must contain at most 31 UTF-8 bytes and no null characters.';

  @override
  String get runtimeTimestampOutOfRange =>
      'The timestamp is outside the protocol’s supported range.';

  @override
  String get runtimeMeshCoreConnectionClosed =>
      'The MeshCore connection was closed.';

  @override
  String get runtimeMeshCoreConnectCancelled =>
      'MeshCore connection attempt cancelled.';

  @override
  String get runtimeMeshCoreBluetoothLost =>
      'Bluetooth connection to the MeshCore device was lost.';

  @override
  String get runtimeBluetoothServicesChanged =>
      'Bluetooth services changed. Please reconnect.';

  @override
  String get runtimeMeshCoreServiceMissing =>
      'This device does not provide a MeshCore companion service.';

  @override
  String get runtimeMeshCoreCharacteristicsMissing =>
      'MeshCore Bluetooth characteristics are missing.';

  @override
  String get runtimeMeshCoreContactsStartIncomplete =>
      'Incomplete start of the MeshCore contact list.';

  @override
  String get runtimeMeshCoreContactsEndIncomplete =>
      'Incomplete end of the MeshCore contact list.';

  @override
  String get runtimeMeshCoreUnexpectedChannel =>
      'MeshCore returned an unexpected channel.';

  @override
  String get runtimeMeshCoreNotReady => 'MeshCore is not ready yet.';

  @override
  String get runtimeMeshCoreSettingsAlreadyBusy =>
      'MeshCore settings are already being updated.';

  @override
  String get runtimeSettingsReloadAfterConnectionChange =>
      'The connection has changed. Please reload settings.';

  @override
  String get runtimeMeshCoreShortNameUnsupported =>
      'MeshCore does not support a separate short name.';

  @override
  String get runtimeMeshCoreInvalidChannel => 'Invalid MeshCore channel.';

  @override
  String get runtimeMeshCoreChannelRolesUnsupported =>
      'MeshCore does not distinguish between primary and secondary channels.';

  @override
  String get runtimeMeshCoreLoraFields =>
      'MeshCore uses frequency, bandwidth, SF and coding rate.';

  @override
  String get runtimeMeshCoreRepeatUnknown =>
      'MeshCore did not report its current repeat mode; the LoRa change was cancelled.';

  @override
  String get runtimeMeshCoreAdminKeysUnsupported =>
      'MeshCore Companion does not provide an admin public-key list.';

  @override
  String get runtimeMeshCoreReadbackMismatch =>
      'MeshCore did not fully confirm the change. Please check the settings read back from the device.';

  @override
  String get runtimeMeshCoreSettingsVerified =>
      'Saved by the radio and read back.';

  @override
  String get runtimeMeshCoreSettingsBusy =>
      'MeshCore settings are being updated. Please wait a moment.';

  @override
  String get runtimeMeshCoreUnknownRecipient =>
      'The MeshCore recipient is not a known contact.';

  @override
  String get runtimeMeshCoreAmbiguousRecipient =>
      'The MeshCore recipient cannot be uniquely identified by its key prefix.';

  @override
  String get runtimeMeshCoreChannelNotConfigured =>
      'This MeshCore channel is not configured.';

  @override
  String get runtimeMeshCoreSendReceiptIncomplete =>
      'Incomplete MeshCore send acknowledgement.';

  @override
  String get runtimeMeshCoreHandoffAccepted =>
      'Accepted by the radio; delivery unconfirmed.';

  @override
  String get runtimeMeshCoreStillConnected =>
      'The MeshCore device is still connected over Bluetooth.';

  @override
  String get runtimeDeviceConnectionEnded => 'The device connection has ended.';

  @override
  String get runtimeSettingsRequestUnconfirmed =>
      'The device did not confirm the settings request.';

  @override
  String get runtimeSettingsSendTimeout =>
      'The settings command could not be transmitted in time.';

  @override
  String get runtimeSettingsRequestEnded => 'The settings request has ended.';

  @override
  String get runtimeSettingsRequestRejected =>
      'The device rejected the settings request.';

  @override
  String get runtimeSettingsConnectionLost =>
      'Connection lost while updating device settings.';

  @override
  String get runtimeMeshtasticConnectForSettings =>
      'Connect Meshtastic to access settings.';

  @override
  String get runtimeSettingsRequestBusy =>
      'A settings request is already in progress.';

  @override
  String get runtimeSettingsOldConnection =>
      'These settings belong to an earlier connection. Please reload.';

  @override
  String get runtimeMeshtasticReadbackMismatch =>
      'The device returned different settings. Please reload.';

  @override
  String get runtimeMeshtasticSettingsVerified =>
      'Read back from the device and confirmed.';

  @override
  String get runtimeSettingsPendingReconnect =>
      'Connection lost after the save request. The device may be restarting. Reload after reconnecting to verify the change.';

  @override
  String get runtimeRadioDisposed => 'The radio has been released.';

  @override
  String get runtimeConnectCancelled => 'Connection attempt cancelled.';

  @override
  String get runtimeBluetoothDisconnected => 'Bluetooth connection lost.';

  @override
  String get runtimeOwnNodeIdMissing =>
      'The device did not provide its own node ID.';

  @override
  String get runtimeMeshtasticNotReady => 'Meshtastic is not ready yet.';

  @override
  String get runtimeChannelInactive =>
      'This channel is not active on the device.';

  @override
  String get runtimeTransmitDisabled =>
      'Transmission is disabled in the radio configuration.';

  @override
  String get runtimeRadioNotSendReady => 'The radio is not ready to transmit.';

  @override
  String get runtimeBluetoothHandoff =>
      'Handed off to the device over Bluetooth';

  @override
  String get runtimeConfigurationTimeout =>
      'Timed out while loading device data.';

  @override
  String get runtimeBluetoothCleanupIncomplete =>
      'The Bluetooth connection could not be fully closed.';

  @override
  String get runtimeConnectionEndedMeanwhile =>
      'The connection ended in the meantime.';

  @override
  String get runtimeSettingsCommandCancelled => 'Settings command cancelled.';

  @override
  String get runtimeMeshtasticInvalidNodeId => 'Invalid Meshtastic node ID.';

  @override
  String get runtimePrimaryChannel => 'Primary channel';

  @override
  String get runtimeMeshtasticChannelSlots =>
      'Meshtastic has channel slots 0 through 7.';

  @override
  String get runtimeMeshtasticChannelKeyLength =>
      'The channel key must contain 0, 1, 16 or 32 bytes.';

  @override
  String get runtimeSelectAnotherPrimary =>
      'First select another channel as the primary channel.';

  @override
  String get runtimeInvalidRegionPreset => 'Invalid region or modem preset.';

  @override
  String get runtimeInvalidModulation =>
      'Invalid bandwidth, spreading factor or coding rate.';

  @override
  String get runtimeInvalidFrequencyPowerHop =>
      'Invalid frequency slot, transmit power or hop limit.';

  @override
  String get runtimeAdminIdentityIncomplete =>
      'The device has not provided its complete existing identity. Admin keys cannot be safely changed.';

  @override
  String get runtimeAdminKeyLimits =>
      'Up to three admin keys of 32 bytes each are allowed.';

  @override
  String get runtimeAdminKeysDuplicate =>
      'Admin keys must not contain duplicates.';

  @override
  String get runtimeManagedDeviceNeedsAdminKey =>
      'A managed device needs at least one admin key.';

  @override
  String get runtimeMeshtasticServicesChanged =>
      'The Bluetooth services changed. Please reconnect.';

  @override
  String get runtimeMeshtasticServiceMissing =>
      'Meshtastic BLE service is missing.';

  @override
  String get runtimeMeshtasticServiceReadWriteMissing =>
      'The Meshtastic BLE service does not support reading or writing.';

  @override
  String get runtimeBleNotReady => 'BLE is not ready yet.';

  @override
  String get runtimeBlePacketTooLarge => 'The BLE packet is too large.';

  @override
  String get runtimeBluetoothMtuTooSmall =>
      'The Bluetooth MTU is too small for this message.';

  @override
  String get runtimeBluetoothConnectionEnded =>
      'The Bluetooth connection has ended.';

  @override
  String get runtimeBluetoothConnectCancelled =>
      'Bluetooth connection attempt cancelled.';

  @override
  String get runtimeBluetoothConnectionMonitorEnded =>
      'Bluetooth connection monitoring ended.';

  @override
  String get runtimeBluetoothUnavailableOrDenied =>
      'Bluetooth is unavailable or permission was denied.';

  @override
  String get runtimeBluetoothAdapterMonitorEnded =>
      'Bluetooth adapter monitoring ended.';

  @override
  String get runtimeSettingsUnsupported => 'Device settings are not supported.';

  @override
  String get runtimeBluetoothLeUnsupported =>
      'Bluetooth LE is not available on this device.';

  @override
  String get runtimeBluetoothPermissionMissing =>
      'Bluetooth permission is missing. Allow MeshEver in your device settings.';

  @override
  String get runtimeBluetoothEnable =>
      'Please enable Bluetooth in your device settings.';

  @override
  String get runtimeBluetoothUnavailable =>
      'Bluetooth is currently unavailable.';

  @override
  String get runtimeBluetoothPermissionTimeout =>
      'Bluetooth authorisation was not completed.';

  @override
  String get runtimeIosBackgroundExpired =>
      'Background time expired; pending forwarding was discarded.';

  @override
  String get runtimeDeviceSelectionChanged => 'Device selection changed.';

  @override
  String get runtimeStopBridgeBeforeChannelChange =>
      'Stop the bridge before changing channels.';

  @override
  String get runtimeChannelSelectionChanged => 'Channel selection changed.';

  @override
  String get runtimeBridgeRequiresDevicesChannels =>
      'Two connected devices and valid channels are required.';

  @override
  String get runtimeBridgeStopped => 'Bridge stopped.';

  @override
  String get runtimeBluetoothWakeExpired =>
      'Bluetooth wake time expired; pending forwarding was discarded.';

  @override
  String get runtimeBridgeDeviceChanged =>
      'Connected device changed; bridge stopped.';

  @override
  String get runtimeBridgeConnectionChanged =>
      'Connection changed; pending forwarding was discarded.';

  @override
  String get runtimeBridgeReceptionInterrupted =>
      'Message reception interrupted; pending forwarding was discarded.';

  @override
  String get runtimeBridgeAlreadyForwarded =>
      'Already forwarded through a MeshEver bridge.';

  @override
  String get runtimeDuplicateMessage => 'Duplicate message.';

  @override
  String get runtimeBridgeTextTooLong =>
      'Text with the bridge marker is too long for the destination radio.';

  @override
  String get runtimeBridgeQueueFull => 'The destination radio’s queue is full.';

  @override
  String get runtimeIosBackgroundDenied =>
      'The operating system did not grant additional background time.';

  @override
  String get runtimeIosNativeMissing =>
      'Background execution is unavailable on this device.';

  @override
  String get runtimeBridgeTextTooLongAfterChange =>
      'The text is too long after the destination changed.';

  @override
  String get runtimeBridgeForwarding => 'Forwarding.';

  @override
  String get runtimeBridgeHandedOff => 'Handed off to the destination radio.';

  @override
  String get runtimeBridgeEnded => 'Bridge ended.';

  @override
  String get runtimeHandoffBeforeRestartUnconfirmed =>
      'Handoff before app restart was not confirmed';

  @override
  String runtimeSavedChannel(int channel) {
    return 'Saved channel $channel';
  }

  @override
  String runtimeChannel(int channel) {
    return 'Channel $channel';
  }

  @override
  String runtimeReceiveFailed(String error) {
    return 'Message reception failed: $error';
  }

  @override
  String runtimeChatLoadFailed(String error) {
    return 'Could not load chat history: $error';
  }

  @override
  String runtimeChatSaveFailed(String error) {
    return 'Could not save chat history: $error';
  }

  @override
  String runtimeBridgeLoadFailed(String error) {
    return 'Could not load the bridge: $error';
  }

  @override
  String runtimeBridgeSaveFailed(String error) {
    return 'Could not save the bridge: $error';
  }

  @override
  String runtimeRadiosLoadFailed(String error) {
    return 'Could not load saved radios: $error';
  }

  @override
  String runtimeRadiosSaveFailed(String error) {
    return 'Could not save radios: $error';
  }

  @override
  String runtimeProtocolChangeFailed(String error) {
    return 'Protocol change failed: $error';
  }

  @override
  String runtimeBluetoothScanStopFailed(String error) {
    return 'Could not stop Bluetooth scanning: $error';
  }

  @override
  String runtimeConnectionFailed(String error) {
    return 'Connection failed: $error';
  }

  @override
  String runtimeDisconnectFailed(String error) {
    return 'Disconnection failed: $error';
  }

  @override
  String runtimeSendUnconfirmed(String error) {
    return 'Send not confirmed: $error. The message may already have been handed off. It will not be resent automatically.';
  }

  @override
  String runtimeMeshCoreCommandRejected(String code) {
    return 'MeshCore rejected the command (code $code).';
  }

  @override
  String runtimeTxPowerRange(int maximum) {
    return 'Transmit power must be between -9 and $maximum dBm.';
  }

  @override
  String runtimeMeshCoreTextLimit(int limit) {
    return 'MeshCore allows at most $limit UTF-8 bytes here.';
  }

  @override
  String runtimeErrorWithCleanupFailure(String error, String cleanupError) {
    return '$error; could not disconnect Bluetooth: $cleanupError';
  }

  @override
  String runtimeMeshCoreSettingsUnverified(String error) {
    return 'MeshCore settings could not be fully verified; changes may already be active. Please reload. $error';
  }

  @override
  String runtimeBluetoothCommandLimit(int limit) {
    return 'Bluetooth currently allows $limit bytes per command; shorten the message or reconnect.';
  }

  @override
  String runtimeBluetoothDisconnectFailed(String error) {
    return 'Could not disconnect Bluetooth: $error';
  }

  @override
  String runtimeSettingsRejected(String code) {
    return 'Device settings rejected: $code.';
  }

  @override
  String runtimeTextLength(int limit) {
    return 'The message must contain 1–$limit UTF-8 bytes.';
  }

  @override
  String runtimeSendFailed(String error) {
    return 'Send failed: $error';
  }

  @override
  String runtimePacketRejected(int packetId, int code) {
    return 'The device rejected packet $packetId (code $code).';
  }

  @override
  String runtimeRadioDeliveryFailed(String code) {
    return 'Radio delivery failed: $code.';
  }

  @override
  String runtimeBluetoothCleanupFailed(String error) {
    return 'Bluetooth could not be disconnected cleanly: $error';
  }

  @override
  String runtimeNameLength(String label, int minimum, int maximum) {
    return '$label must contain $minimum–$maximum UTF-8 bytes without control characters.';
  }

  @override
  String runtimeBleCharacteristicMissing(String uuid) {
    return 'BLE characteristic $uuid is missing.';
  }

  @override
  String runtimeBluetoothScanFailed(String error) {
    return 'Bluetooth scan failed: $error';
  }

  @override
  String runtimeBluetoothStatusFailed(String error) {
    return 'Bluetooth status failed: $error';
  }

  @override
  String runtimeBluetoothWakeExpiredReason(String error) {
    return 'Bluetooth wake time expired; pending forwarding was discarded. $error';
  }

  @override
  String runtimeIosNativeExecutionFailed(String code) {
    return 'Background execution failed ($code).';
  }

  @override
  String runtimeBackgroundTimeFailed(String error) {
    return 'Additional background time failed: $error';
  }

  @override
  String runtimeHandoffFailed(String error) {
    return 'Handoff failed: $error';
  }

  @override
  String runtimePendingHandoffUnconfirmed(String detail) {
    return '$detail The current handoff was not confirmed.';
  }

  @override
  String get runtimeUnknownCode => 'unknown';

  @override
  String get runtimeNameLabel => 'Name';

  @override
  String get runtimeShortNameLabel => 'Short name';

  @override
  String get runtimeChannelNameLabel => 'Channel name';

  @override
  String get runtimeLegacyHandoffComplete => 'Handed off to the radio';

  @override
  String get runtimeLegacyRadioAccepted => 'Accepted by the radio';

  @override
  String get runtimeMeshCoreInvalidPathHash =>
      'Invalid MeshCore path identifier.';

  @override
  String get runtimeMeshCorePathHashUnsupported =>
      'This MeshCore firmware does not support a verifiable path identifier.';

  @override
  String runtimeNotificationsUpdateFailed(String error) {
    return 'Notifications could not be updated: $error';
  }

  @override
  String runtimeNotificationShowFailed(String error) {
    return 'The notification could not be shown: $error';
  }

  @override
  String get settingsBindingLost =>
      'The assigned device has changed. Open the settings for the device you want to edit again.';

  @override
  String get settingsDeviceChanged => 'The radio has changed.';

  @override
  String get settingsReadPending =>
      'Settings read from the radio again. Check the previously unconfirmed change.';

  @override
  String settingsReadFailed(String error) {
    return 'Could not load settings: $error';
  }

  @override
  String settingsVerified(String description) {
    return 'Change confirmed. $description';
  }

  @override
  String settingsPending(String description) {
    return 'Not confirmed yet. $description Read again after reconnecting; the change will not be resent automatically.';
  }

  @override
  String get settingsSavedNotice => 'Change confirmed. The bridge remains off.';

  @override
  String get settingsPendingNotice =>
      'Handoff not confirmed yet. Read again after reconnecting.';

  @override
  String settingsSaveFailed(String error) {
    return 'Change not confirmed: $error Read from the radio again before trying again.';
  }

  @override
  String settingsTitle(String slot) {
    return '$slot settings';
  }

  @override
  String get settingsScopeHelp =>
      'Each section is saved separately. Saving switches the bridge off, and it stays off afterwards.';

  @override
  String get settingsReadAgain => 'Read from radio again';

  @override
  String get settingsSaving => 'Checking change…';

  @override
  String get settingsLoading => 'Reading settings…';

  @override
  String get settingsWrongDevice =>
      'This settings page is no longer connected to its radio.';

  @override
  String get settingsWaiting =>
      'Waiting for the radio. Settings will be read again after reconnecting.';

  @override
  String get settingsUnsupported => 'This radio does not provide settings.';

  @override
  String get settingsDeviceName => 'Device name';

  @override
  String get settingsName => 'Name';

  @override
  String settingsByteLimit(int max) {
    return 'Up to $max UTF-8 bytes';
  }

  @override
  String get settingsShortName => 'Short name';

  @override
  String get settingsSaveName => 'Save names';

  @override
  String get settingsChannels => 'Channels';

  @override
  String get settingsChannelSlot => 'Channel slot';

  @override
  String get settingsChannelName => 'Channel name';

  @override
  String get settingsChannelRole => 'Channel role';

  @override
  String get settingsRoleDisabled => 'Disabled';

  @override
  String get settingsRolePrimary => 'Primary';

  @override
  String get settingsRoleSecondary => 'Secondary';

  @override
  String get settingsChannelEnabled => 'Channel enabled';

  @override
  String get settingsChannelKey => 'Channel key';

  @override
  String get settingsEncryption => 'Encryption';

  @override
  String get settingsEncryptionPublic => 'Default key';

  @override
  String get settingsEncryptionNone => 'Empty';

  @override
  String get settingsEncryptionExisting => '1 byte';

  @override
  String get settingsEncryption128 => '128 bit';

  @override
  String get settingsEncryption256 => '256 bit';

  @override
  String get settingsKeyHelp =>
      'Copy keys unchanged between radios, or generate a new one.';

  @override
  String get settingsKeyNeedsSave =>
      'New key ready. Use “Save channel” to send it to the radio.';

  @override
  String get settingsHideKey => 'Hide key';

  @override
  String get settingsShowKey => 'Show key';

  @override
  String get settingsGenerateKey => 'Generate new key';

  @override
  String get settingsSaveChannel => 'Save channel';

  @override
  String get settingsInvalidKey => 'Enter a valid key.';

  @override
  String get settingsKeyLength => 'The key must match the selected encryption.';

  @override
  String get settingsKey128Required => 'Enter a valid 128-bit key.';

  @override
  String get settingsLoRa => 'LoRa radio settings';

  @override
  String get settingsRegion => 'Region';

  @override
  String get settingsUsePreset => 'Use modem preset';

  @override
  String get settingsPreset => 'Modem preset';

  @override
  String get settingsFrequency => 'Frequency (MHz)';

  @override
  String get settingsBandwidth => 'Bandwidth (kHz)';

  @override
  String get settingsBandwidthValues =>
      'Valid: 20 / 31.25 / 62.5 / 125 / 203.125 / 250 / 406.25 / 500 / 812.5 / 1625';

  @override
  String get settingsSpreadingFactor => 'Spreading factor';

  @override
  String get settingsCodingRate => 'Coding rate · denominator of 4/…';

  @override
  String get settingsTxPower => 'Transmit power (dBm)';

  @override
  String get settingsFrequencySlot => 'Frequency slot';

  @override
  String get settingsHopLimit => 'Hop limit';

  @override
  String get settingsTxEnabled => 'Radio transmission enabled';

  @override
  String get settingsSaveLoRa => 'Save LoRa';

  @override
  String settingsUnknownOption(int value) {
    return 'Unknown ($value)';
  }

  @override
  String get settingsSelectOption => 'Choose an option.';

  @override
  String get settingsPublicKeys => 'Public keys';

  @override
  String get settingsOwnPublicKey => 'Own public key';

  @override
  String get settingsNotReported => 'Not reported.';

  @override
  String get settingsAdminKeys => 'Admin public keys';

  @override
  String get settingsAdminHelp =>
      'Up to three 256-bit admin public keys. An empty field removes that entry.';

  @override
  String get settingsHideAdmins => 'Hide admin keys';

  @override
  String get settingsShowAdmins => 'Show admin keys';

  @override
  String settingsAdminKey(int number) {
    return 'Admin $number';
  }

  @override
  String get settingsAdminKeyInvalid =>
      'Enter a valid 256-bit admin public key.';

  @override
  String get settingsSaveAdmins => 'Save admin keys';

  @override
  String get settingsDuplicateAdmins => 'Admin keys must be unique.';

  @override
  String get settingsNameRequired => 'Enter a name.';

  @override
  String get settingsControlCharacters => 'Control characters are not allowed.';

  @override
  String settingsNameTooLong(int max) {
    return 'No more than $max UTF-8 bytes allowed.';
  }

  @override
  String settingsIntegerRange(String min, String max) {
    return 'Enter a whole number between $min and $max.';
  }

  @override
  String settingsNumberRange(String min, String max) {
    return 'Enter a value between $min and $max.';
  }

  @override
  String get mapTilesError =>
      'Map tiles could not be loaded. Check your internet connection.';

  @override
  String get mapUnavailable => 'The map is currently unavailable.';

  @override
  String get mapNoPositions => 'No positions yet';

  @override
  String get mapNoPositionsDescription =>
      'Nodes appear here once your radio knows their GPS or fixed position.';

  @override
  String get mapIphoneOnly => 'Maps are unavailable on this device.';

  @override
  String get mapStandard => 'Map';

  @override
  String get mapSatellite => 'Satellite';

  @override
  String get mapFitAll => 'Show all nodes';

  @override
  String mapNodeCount(String slot, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nodes',
      one: '1 node',
    );
    return '$slot · $_temp0';
  }

  @override
  String get settingsPublicKeyHelp =>
      'Default and 1-byte keys are publicly known.';

  @override
  String get settingsMeshCoreEncryption => 'AES · 128 bit';

  @override
  String get settingsCommunityPreset => 'Community radio preset';

  @override
  String get settingsCustomPreset => 'Custom';

  @override
  String get settingsPresetSearch => 'Search radio presets';

  @override
  String get settingsNoPresetMatches => 'No matching radio presets.';

  @override
  String get settingsCommunityPresetHelp =>
      'A radio preset fills in frequency, bandwidth, spreading factor and coding rate. Use “Save LoRa” to send these values to the radio.';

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
  String get settingsClosePresetPicker => 'Close';

  @override
  String get settingsPresetUnsupported =>
      'This radio preset requires newer firmware with configurable path hash length.';

  @override
  String chatUnreadCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unread messages',
      one: '1 unread message',
      zero: 'No unread messages',
    );
    return '$_temp0';
  }

  @override
  String get chatNewMessage => 'New';

  @override
  String get runtimeUnexpectedError =>
      'Something went wrong. Please try again.';

  @override
  String get runtimeDeviceUnreachable =>
      'The radio is out of reach. Check that it is switched on and nearby.';

  @override
  String get runtimeBluetoothPairingFailed =>
      'Bluetooth pairing could not be completed. Reconnect and check the PIN on the radio.';

  @override
  String get runtimeBluetoothFailed =>
      'The Bluetooth connection could not be established or maintained. Please reconnect.';

  @override
  String get runtimeRequestTimedOut =>
      'The response took too long. Please try again.';

  @override
  String get runtimeRecipientUnreachable =>
      'Delivery was not confirmed. The recipient may be out of reach.';

  @override
  String get runtimeMessageEncryptionFailed =>
      'The message could not be encrypted. Check the recipient’s keys.';

  @override
  String get runtimeRadioSendWait =>
      'The radio needs to wait before sending again. Please try later.';

  @override
  String get runtimeMessageRejected =>
      'The radio could not deliver the message.';

  @override
  String get runtimeCommandRejected =>
      'The radio rejected the request. Please check the settings.';

  @override
  String get runtimeBluetoothServiceIncomplete =>
      'The radio does not provide all required Bluetooth features. Check its firmware and the selected protocol.';

  @override
  String get runtimeBackgroundUnavailable =>
      'Background forwarding is currently unavailable. Open MeshEver and try again.';

  @override
  String get chatReplyAction => 'Reply';

  @override
  String get chatRetryAction => 'Send again';

  @override
  String get chatCancelReply => 'Cancel reply';

  @override
  String chatReplyingTo(String name) {
    return 'Reply to $name';
  }

  @override
  String get chatOriginalUnavailable => 'Original message unavailable';

  @override
  String get runtimeSendUnconfirmedNoDetails =>
      'Send not confirmed. The message may already have been handed off. It will not be resent automatically.';

  @override
  String get runtimeReplyInvalid =>
      'The reply could not be linked to a message. Please select the message again.';

  @override
  String get mapPhoneLocation => 'My location';

  @override
  String get mapPhoneLocationApproximate => 'My location (approximate)';

  @override
  String get mapLocatePhone => 'Show my phone location';

  @override
  String get chatSending => 'Sending…';

  @override
  String get chatSendFailed => 'Sending failed';

  @override
  String get chatChannelSent =>
      'Sent · Channel messages have no delivery receipt';

  @override
  String chatHeardRepeats(int count) {
    return 'Heard back on the mesh ($count×)';
  }

  @override
  String get runtimeMeshCoreChannelAccepted =>
      'Accepted by the radio; channel messages have no recipient acknowledgement.';

  @override
  String get runtimeMeshCoreDirectAccepted =>
      'Accepted by the radio; waiting for recipient acknowledgement.';

  @override
  String get homeCancelConnection => 'Cancel connection attempt';

  @override
  String get settingsMoreDevice => 'More device settings';

  @override
  String get settingsModuleGroups => 'Module settings';

  @override
  String get settingsGroupHelp =>
      'Values are read directly from the device. Available fields depend on firmware and hardware. Changes may restart the device or disconnect Bluetooth.';

  @override
  String get settingsSaveGroup => 'Save changes';

  @override
  String get settingsNoChanges => 'No changes';

  @override
  String get settingsAddEntry => 'Add entry';

  @override
  String get settingsRemoveEntry => 'Remove entry';

  @override
  String get settingsListHelp => 'One value per line';

  @override
  String get settingsFieldReadOnly => 'Read only';

  @override
  String get settingsInvalidValue => 'Invalid value';

  @override
  String get settingsGroupUser => 'User and device identity';

  @override
  String get settingsGroupDevice => 'Device and role';

  @override
  String get settingsGroupPosition => 'Position and GPS';

  @override
  String get settingsGroupPower => 'Power and power saving';

  @override
  String get settingsGroupNetwork => 'Network and Wi-Fi';

  @override
  String get settingsGroupDisplay => 'Display';

  @override
  String get settingsGroupLoRa => 'LoRa and radio';

  @override
  String get settingsGroupBluetooth => 'Bluetooth';

  @override
  String get settingsGroupSecurity => 'Security';

  @override
  String get settingsGroupDeviceUi => 'Device interface';

  @override
  String get settingsGroupMqtt => 'MQTT';

  @override
  String get settingsGroupSerial => 'Serial interface';

  @override
  String get settingsGroupNotification => 'External notification';

  @override
  String get settingsGroupStoreForward => 'Store & Forward';

  @override
  String get settingsGroupRangeTest => 'Range test';

  @override
  String get settingsGroupTelemetry => 'Telemetry and sensors';

  @override
  String get settingsGroupCannedMessages => 'Canned messages';

  @override
  String get settingsGroupAudio => 'Audio';

  @override
  String get settingsGroupRemoteHardware => 'Hardware pins';

  @override
  String get settingsGroupNeighborInfo => 'Neighbor information';

  @override
  String get settingsGroupAmbientLighting => 'Lighting';

  @override
  String get settingsGroupDetectionSensor => 'Detection sensor';

  @override
  String get settingsGroupPaxcounter => 'Paxcounter';

  @override
  String get settingsGroupStatusMessage => 'Status message';

  @override
  String get settingsGroupTrafficManagement => 'Traffic management';

  @override
  String get settingsGroupTak => 'TAK';

  @override
  String get settingsGroupMeshBeacon => 'Mesh beacon';

  @override
  String get settingsGroupRingtone => 'Ringtone';

  @override
  String get settingsGroupOtherParams =>
      'Contacts, privacy and acknowledgements';

  @override
  String get settingsGroupTuning => 'Radio timing';

  @override
  String get settingsGroupAutoAdd => 'Automatic contacts';

  @override
  String get settingsGroupCustom => 'Device and sensor options';

  @override
  String get settingsGroupRepeater => 'Repeater mode';

  @override
  String get settingsGroupScope => 'Flood scope';

  @override
  String get settingsGroupPin => 'Change Bluetooth PIN';

  @override
  String get settingsPinUnverified =>
      'Firmware acknowledges the PIN command. The new PIN can only be checked when pairing again.';

  @override
  String get chatAckTimeout => 'No recipient acknowledgement';

  @override
  String get chatWaitingAck => 'Waiting for recipient acknowledgement';

  @override
  String get settingsDiscardTitle => 'Discard changes?';

  @override
  String get settingsDiscardBody =>
      'These changes have not been sent to the radio yet.';

  @override
  String get settingsDiscard => 'Discard';

  @override
  String get settingsKeepEditing => 'Keep editing';

  @override
  String get settingsFirmwareUnsupported =>
      'The connected firmware does not expose these settings.';

  @override
  String get nodeDetailsResetPath => 'Reset radio path';

  @override
  String get nodeDetailsResetPathDescription =>
      'The next direct message will discover its radio path again. The contact is kept.';

  @override
  String get nodeDetailsResetPathSuccess =>
      'Radio path reset and verified on the device.';

  @override
  String nodeDetailsResetPathFailed(String error) {
    return 'Reset not confirmed. Reload before trying again. $error';
  }

  @override
  String get runtimeMeshcoreContactsFull =>
      'The MeshCore device contact storage is full. New contacts were not added.';

  @override
  String get runtimeMeshcoreContactPathUnverified =>
      'The contact path was not confirmed. Reload the contact.';

  @override
  String get runtimeContactPathUnsupported =>
      'This device does not support resetting contact paths.';

  @override
  String get settingsHelp => 'Help';

  @override
  String get settingsRefresh => 'Refresh';

  @override
  String get settingsClose => 'Close';

  @override
  String get settingsGroupMessageTexts => 'Message texts';

  @override
  String get settingsAdditionalOptions => 'More options';

  @override
  String get settingsDeviceGroups => 'Device settings';
}
