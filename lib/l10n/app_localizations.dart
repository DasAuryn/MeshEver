import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('de'),
    Locale('fr'),
  ];

  /// No description provided for @bleDiagnosticsTitle.
  ///
  /// In en, this message translates to:
  /// **'BLE diagnostics'**
  String get bleDiagnosticsTitle;

  /// No description provided for @bleDiagnosticsDescription.
  ///
  /// In en, this message translates to:
  /// **'View connection steps and technical errors here. Copy the diagnostics and send them to support.'**
  String get bleDiagnosticsDescription;

  /// No description provided for @bleDiagnosticsPrivacy.
  ///
  /// In en, this message translates to:
  /// **'PINs, keys and message contents are not recorded.'**
  String get bleDiagnosticsPrivacy;

  /// No description provided for @bleDiagnosticsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No connection attempt yet. Start a connection to this MeshCore radio to record diagnostics.'**
  String get bleDiagnosticsEmpty;

  /// No description provided for @bleDiagnosticsCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy diagnostics'**
  String get bleDiagnosticsCopy;

  /// No description provided for @bleDiagnosticsCopied.
  ///
  /// In en, this message translates to:
  /// **'BLE diagnostics copied.'**
  String get bleDiagnosticsCopied;

  /// No description provided for @appSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get appSettings;

  /// No description provided for @appLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get appLanguage;

  /// No description provided for @appSystemLanguage.
  ///
  /// In en, this message translates to:
  /// **'System language'**
  String get appSystemLanguage;

  /// No description provided for @appLanguageSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the language.'**
  String get appLanguageSaveFailed;

  /// No description provided for @appSourceCode.
  ///
  /// In en, this message translates to:
  /// **'Source code on GitHub'**
  String get appSourceCode;

  /// No description provided for @appPrivacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get appPrivacyPolicy;

  /// No description provided for @appTerms.
  ///
  /// In en, this message translates to:
  /// **'Terms of use'**
  String get appTerms;

  /// No description provided for @appLinkFailed.
  ///
  /// In en, this message translates to:
  /// **'The link could not be opened.'**
  String get appLinkFailed;

  /// No description provided for @appGpsNavigation.
  ///
  /// In en, this message translates to:
  /// **'Find GPS & position under Devices → the connected radio’s settings button.'**
  String get appGpsNavigation;

  /// No description provided for @chatConversations.
  ///
  /// In en, this message translates to:
  /// **'Conversations'**
  String get chatConversations;

  /// No description provided for @chatSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get chatSearch;

  /// No description provided for @chatSearchMessages.
  ///
  /// In en, this message translates to:
  /// **'Search messages or senders'**
  String get chatSearchMessages;

  /// No description provided for @chatSearchConversations.
  ///
  /// In en, this message translates to:
  /// **'Search channels, names or messages'**
  String get chatSearchConversations;

  /// No description provided for @chatNoSearchResults.
  ///
  /// In en, this message translates to:
  /// **'No results'**
  String get chatNoSearchResults;

  /// No description provided for @chatMessagesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No messages} =1{1 message} other{{count} messages}}'**
  String chatMessagesCount(int count);

  /// No description provided for @chatNewConversation.
  ///
  /// In en, this message translates to:
  /// **'No messages yet'**
  String get chatNewConversation;

  /// No description provided for @chatConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get chatConfirmed;

  /// No description provided for @chatUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'Unconfirmed'**
  String get chatUnconfirmed;

  /// No description provided for @chatSenderCount.
  ///
  /// In en, this message translates to:
  /// **'{name}: {count}'**
  String chatSenderCount(String name, int count);

  /// No description provided for @chatClearSearch.
  ///
  /// In en, this message translates to:
  /// **'Close search'**
  String get chatClearSearch;

  /// No description provided for @chatConversationRadio.
  ///
  /// In en, this message translates to:
  /// **'Conversations · {slot}'**
  String chatConversationRadio(String slot);

  /// No description provided for @chatSavedDirect.
  ///
  /// In en, this message translates to:
  /// **'Direct chats'**
  String get chatSavedDirect;

  /// No description provided for @chatSenderCounts.
  ///
  /// In en, this message translates to:
  /// **'Messages by sender'**
  String get chatSenderCounts;

  /// No description provided for @bridgeAlreadyForwarded.
  ///
  /// In en, this message translates to:
  /// **'Already forwarded by a bridge.'**
  String get bridgeAlreadyForwarded;

  /// No description provided for @bridgeOtherRelayHeard.
  ///
  /// In en, this message translates to:
  /// **'Another bridge was heard; duplicate forwarding cancelled.'**
  String get bridgeOtherRelayHeard;

  /// No description provided for @bridgePrivateChannelsHint.
  ///
  /// In en, this message translates to:
  /// **'The bridge connects only private channels with their own key. Public and unverified channels cannot be selected.'**
  String get bridgePrivateChannelsHint;

  /// No description provided for @bridgeNoPrivateChannel.
  ///
  /// In en, this message translates to:
  /// **'No private channel available'**
  String get bridgeNoPrivateChannel;

  /// No description provided for @bridgePrivateChannelsRequired.
  ///
  /// In en, this message translates to:
  /// **'The bridge requires a private channel with its own key on both devices.'**
  String get bridgePrivateChannelsRequired;

  /// No description provided for @bridgePrivacyChanged.
  ///
  /// In en, this message translates to:
  /// **'The channel is public or unverified; the bridge has stopped.'**
  String get bridgePrivacyChanged;

  /// No description provided for @bridgeSavedRequiresPrivate.
  ///
  /// In en, this message translates to:
  /// **'Bridge stopped: both channels must use private encryption.'**
  String get bridgeSavedRequiresPrivate;

  /// No description provided for @corePrimaryChannel.
  ///
  /// In en, this message translates to:
  /// **'Primary Channel'**
  String get corePrimaryChannel;

  /// No description provided for @coreChannel.
  ///
  /// In en, this message translates to:
  /// **'Channel {index}'**
  String coreChannel(int index);

  /// No description provided for @coreSavedChannel.
  ///
  /// In en, this message translates to:
  /// **'Saved channel {index}'**
  String coreSavedChannel(int index);

  /// No description provided for @homeConnectedRadios.
  ///
  /// In en, this message translates to:
  /// **'Connected radios'**
  String get homeConnectedRadios;

  /// No description provided for @homeAbout.
  ///
  /// In en, this message translates to:
  /// **'About MeshEver'**
  String get homeAbout;

  /// No description provided for @homeAboutDescription.
  ///
  /// In en, this message translates to:
  /// **'Meshtastic and MeshCore over Bluetooth.'**
  String get homeAboutDescription;

  /// No description provided for @homeDevices.
  ///
  /// In en, this message translates to:
  /// **'Devices'**
  String get homeDevices;

  /// No description provided for @homeNodes.
  ///
  /// In en, this message translates to:
  /// **'Nodes'**
  String get homeNodes;

  /// No description provided for @homeChat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get homeChat;

  /// No description provided for @homeBridge.
  ///
  /// In en, this message translates to:
  /// **'Bridge'**
  String get homeBridge;

  /// No description provided for @homeMap.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get homeMap;

  /// No description provided for @homeConnectionsEyebrow.
  ///
  /// In en, this message translates to:
  /// **'YOUR CONNECTIONS'**
  String get homeConnectionsEyebrow;

  /// No description provided for @homeConnectionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Your radios.\nOne shared chat.'**
  String get homeConnectionsTitle;

  /// No description provided for @homeConnectionsIntro.
  ///
  /// In en, this message translates to:
  /// **'Connect up to three Meshtastic or MeshCore radios at the same time. All features are free.'**
  String get homeConnectionsIntro;

  /// No description provided for @homeBluetoothHint.
  ///
  /// In en, this message translates to:
  /// **'Enable Bluetooth on your phone and radio. Each radio uses its own slot.'**
  String get homeBluetoothHint;

  /// No description provided for @homeReadyToConnect.
  ///
  /// In en, this message translates to:
  /// **'Ready to connect'**
  String get homeReadyToConnect;

  /// No description provided for @homeChannels.
  ///
  /// In en, this message translates to:
  /// **'Channels'**
  String get homeChannels;

  /// No description provided for @homeOpenChat.
  ///
  /// In en, this message translates to:
  /// **'Open chat'**
  String get homeOpenChat;

  /// No description provided for @homeDeviceSettings.
  ///
  /// In en, this message translates to:
  /// **'Device settings'**
  String get homeDeviceSettings;

  /// No description provided for @homeDisconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get homeDisconnect;

  /// No description provided for @homeConnectingButton.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get homeConnectingButton;

  /// No description provided for @homeConnectDevice.
  ///
  /// In en, this message translates to:
  /// **'Connect device'**
  String get homeConnectDevice;

  /// No description provided for @homeReconnect.
  ///
  /// In en, this message translates to:
  /// **'Reconnect'**
  String get homeReconnect;

  /// No description provided for @homeStopReconnect.
  ///
  /// In en, this message translates to:
  /// **'Stop reconnecting'**
  String get homeStopReconnect;

  /// No description provided for @homeChooseOtherDevice.
  ///
  /// In en, this message translates to:
  /// **'Choose another device'**
  String get homeChooseOtherDevice;

  /// No description provided for @homeBridgeRestoring.
  ///
  /// In en, this message translates to:
  /// **'Restoring bridge'**
  String get homeBridgeRestoring;

  /// No description provided for @homeBridgeOff.
  ///
  /// In en, this message translates to:
  /// **'Bridge off'**
  String get homeBridgeOff;

  /// No description provided for @homeBridgeActive.
  ///
  /// In en, this message translates to:
  /// **'Bridge active · A ↔ B'**
  String get homeBridgeActive;

  /// No description provided for @homeBridgeWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for both radios'**
  String get homeBridgeWaiting;

  /// No description provided for @homeBridgeEyebrow.
  ///
  /// In en, this message translates to:
  /// **'YOUR BRIDGE'**
  String get homeBridgeEyebrow;

  /// No description provided for @homeBridgeTitle.
  ///
  /// In en, this message translates to:
  /// **'Two networks.\nBoth directions.'**
  String get homeBridgeTitle;

  /// No description provided for @homeBridgeIntro.
  ///
  /// In en, this message translates to:
  /// **'New messages are forwarded between the selected private channels on both radios.'**
  String get homeBridgeIntro;

  /// No description provided for @homeBridgeConnectHint.
  ///
  /// In en, this message translates to:
  /// **'Connect both radios to start the bridge.'**
  String get homeBridgeConnectHint;

  /// No description provided for @homeGoToDevices.
  ///
  /// In en, this message translates to:
  /// **'Go to devices'**
  String get homeGoToDevices;

  /// No description provided for @homeBridgeEditHint.
  ///
  /// In en, this message translates to:
  /// **'Turn off the bridge to change channels.'**
  String get homeBridgeEditHint;

  /// No description provided for @homeBridgeBackgroundHint.
  ///
  /// In en, this message translates to:
  /// **'The bridge remains active in the background and while the screen is locked. Reopen MeshEver after closing it manually in the app switcher. The source is added to forwarded messages; oversized texts, direct messages and MQTT messages are not forwarded.'**
  String get homeBridgeBackgroundHint;

  /// No description provided for @homeBridgeTimeHint.
  ///
  /// In en, this message translates to:
  /// **'The operating system may limit background execution. Skipped and unconfirmed handoffs appear in the history; they are not resent automatically.'**
  String get homeBridgeTimeHint;

  /// No description provided for @homeDropped.
  ///
  /// In en, this message translates to:
  /// **'Skipped'**
  String get homeDropped;

  /// No description provided for @homeBridgeHistoryEyebrow.
  ///
  /// In en, this message translates to:
  /// **'RECENT FORWARDS'**
  String get homeBridgeHistoryEyebrow;

  /// No description provided for @homeBridgeHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'New forwards and skipped messages will appear here.'**
  String get homeBridgeHistoryEmpty;

  /// No description provided for @homeHandoffComplete.
  ///
  /// In en, this message translates to:
  /// **'Handed to radio'**
  String get homeHandoffComplete;

  /// No description provided for @homeHandoffFailed.
  ///
  /// In en, this message translates to:
  /// **'Handoff failed'**
  String get homeHandoffFailed;

  /// No description provided for @homeNotConnected.
  ///
  /// In en, this message translates to:
  /// **'Not connected'**
  String get homeNotConnected;

  /// No description provided for @homeChannel.
  ///
  /// In en, this message translates to:
  /// **'Channel'**
  String get homeChannel;

  /// No description provided for @homeNoChannelAvailable.
  ///
  /// In en, this message translates to:
  /// **'No channel available'**
  String get homeNoChannelAvailable;

  /// No description provided for @homeSearchNodes.
  ///
  /// In en, this message translates to:
  /// **'Search name or node ID'**
  String get homeSearchNodes;

  /// No description provided for @homeNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No results'**
  String get homeNoMatch;

  /// No description provided for @homeNoNodes.
  ///
  /// In en, this message translates to:
  /// **'No nodes yet'**
  String get homeNoNodes;

  /// No description provided for @homeNodeSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Try another name or node ID.'**
  String get homeNodeSearchHint;

  /// No description provided for @homeKnownNodesHint.
  ///
  /// In en, this message translates to:
  /// **'Nodes known to your radio will appear here.'**
  String get homeKnownNodesHint;

  /// No description provided for @homeNoChannelYet.
  ///
  /// In en, this message translates to:
  /// **'No channel yet'**
  String get homeNoChannelYet;

  /// No description provided for @homeDirectMessage.
  ///
  /// In en, this message translates to:
  /// **'Direct message'**
  String get homeDirectMessage;

  /// No description provided for @homeBackToChannels.
  ///
  /// In en, this message translates to:
  /// **'Back to channels'**
  String get homeBackToChannels;

  /// No description provided for @homeOfflineHistory.
  ///
  /// In en, this message translates to:
  /// **'Saved history · Connect a device to send'**
  String get homeOfflineHistory;

  /// No description provided for @homeSavedDirectChats.
  ///
  /// In en, this message translates to:
  /// **'Saved direct chats'**
  String get homeSavedDirectChats;

  /// No description provided for @homeFirstMessageTitle.
  ///
  /// In en, this message translates to:
  /// **'Ready for your first message'**
  String get homeFirstMessageTitle;

  /// No description provided for @homeSelectSavedChatHint.
  ///
  /// In en, this message translates to:
  /// **'Choose a conversation to read its saved messages.'**
  String get homeSelectSavedChatHint;

  /// No description provided for @homeChannelMessagesHint.
  ///
  /// In en, this message translates to:
  /// **'New messages on the selected channel will appear here.'**
  String get homeChannelMessagesHint;

  /// No description provided for @homeChooseDirectChat.
  ///
  /// In en, this message translates to:
  /// **'Choose a direct chat'**
  String get homeChooseDirectChat;

  /// No description provided for @homeMessagePlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Write a message…'**
  String get homeMessagePlaceholder;

  /// No description provided for @homeDeviceNotConnected.
  ///
  /// In en, this message translates to:
  /// **'Device not connected'**
  String get homeDeviceNotConnected;

  /// No description provided for @homeSendMessage.
  ///
  /// In en, this message translates to:
  /// **'Send message'**
  String get homeSendMessage;

  /// No description provided for @homeChooseRadio.
  ///
  /// In en, this message translates to:
  /// **'Choose a radio'**
  String get homeChooseRadio;

  /// No description provided for @homePairingHint.
  ///
  /// In en, this message translates to:
  /// **'Keep your radio switched on and nearby. The operating system will ask for a PIN if needed.'**
  String get homePairingHint;

  /// No description provided for @homeScanning.
  ///
  /// In en, this message translates to:
  /// **'Scanning…'**
  String get homeScanning;

  /// No description provided for @homeNearbyDevices.
  ///
  /// In en, this message translates to:
  /// **'Nearby devices'**
  String get homeNearbyDevices;

  /// No description provided for @homeScanAgain.
  ///
  /// In en, this message translates to:
  /// **'Scan again'**
  String get homeScanAgain;

  /// No description provided for @homeNoRadioFound.
  ///
  /// In en, this message translates to:
  /// **'No radio found yet'**
  String get homeNoRadioFound;

  /// No description provided for @homeScanEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Check that Bluetooth is enabled on the radio and that it is not already connected to another app.'**
  String get homeScanEmptyHint;

  /// No description provided for @homeAlreadyAssigned.
  ///
  /// In en, this message translates to:
  /// **'Already assigned to a slot'**
  String get homeAlreadyAssigned;

  /// No description provided for @homeUnknownProtocol.
  ///
  /// In en, this message translates to:
  /// **'Unknown protocol'**
  String get homeUnknownProtocol;

  /// No description provided for @homeNodeIdEyebrow.
  ///
  /// In en, this message translates to:
  /// **'NODE ID'**
  String get homeNodeIdEyebrow;

  /// No description provided for @homeYourConnectedRadio.
  ///
  /// In en, this message translates to:
  /// **'Your connected radio'**
  String get homeYourConnectedRadio;

  /// No description provided for @homePositionEyebrow.
  ///
  /// In en, this message translates to:
  /// **'POSITION'**
  String get homePositionEyebrow;

  /// No description provided for @homeClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get homeClose;

  /// No description provided for @homeMessageAction.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get homeMessageAction;

  /// No description provided for @homeDismissNotice.
  ///
  /// In en, this message translates to:
  /// **'Dismiss notice'**
  String get homeDismissNotice;

  /// No description provided for @homeRestoringConnection.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting…'**
  String get homeRestoringConnection;

  /// No description provided for @homeWaitingRadio.
  ///
  /// In en, this message translates to:
  /// **'Waiting for radio…'**
  String get homeWaitingRadio;

  /// No description provided for @homeConnectedBluetooth.
  ///
  /// In en, this message translates to:
  /// **'Connected over Bluetooth'**
  String get homeConnectedBluetooth;

  /// No description provided for @homeChooseNearbyRadio.
  ///
  /// In en, this message translates to:
  /// **'Choose a radio nearby.'**
  String get homeChooseNearbyRadio;

  /// No description provided for @homeSavedRadioConnecting.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting to the saved radio.'**
  String get homeSavedRadioConnecting;

  /// No description provided for @homeAutoReconnectHint.
  ///
  /// In en, this message translates to:
  /// **'Will reconnect automatically when the radio is available.'**
  String get homeAutoReconnectHint;

  /// No description provided for @homeSavedRadioHint.
  ///
  /// In en, this message translates to:
  /// **'Saved radio. You can reconnect directly.'**
  String get homeSavedRadioHint;

  /// No description provided for @homeConnectionStarting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get homeConnectionStarting;

  /// No description provided for @homeDeviceSyncing.
  ///
  /// In en, this message translates to:
  /// **'Synchronizing device…'**
  String get homeDeviceSyncing;

  /// No description provided for @homeConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get homeConnected;

  /// No description provided for @homeConnectionError.
  ///
  /// In en, this message translates to:
  /// **'Connection error'**
  String get homeConnectionError;

  /// No description provided for @homeLastSeenUnknown.
  ///
  /// In en, this message translates to:
  /// **'Last seen: unknown'**
  String get homeLastSeenUnknown;

  /// No description provided for @homeLastSeenNow.
  ///
  /// In en, this message translates to:
  /// **'Seen just now'**
  String get homeLastSeenNow;

  /// No description provided for @homeDeviceSlot.
  ///
  /// In en, this message translates to:
  /// **'{slot}'**
  String homeDeviceSlot(String slot);

  /// No description provided for @homeDeviceProtocol.
  ///
  /// In en, this message translates to:
  /// **'{slot} · {protocol}'**
  String homeDeviceProtocol(String slot, String protocol);

  /// No description provided for @homeScannerEyebrow.
  ///
  /// In en, this message translates to:
  /// **'{slot} · {protocol}'**
  String homeScannerEyebrow(String slot, String protocol);

  /// No description provided for @homeConnectForNodes.
  ///
  /// In en, this message translates to:
  /// **'Connect {slot} to see its nodes.'**
  String homeConnectForNodes(String slot);

  /// No description provided for @homeYourRadioId.
  ///
  /// In en, this message translates to:
  /// **'Your radio · {id}'**
  String homeYourRadioId(String id);

  /// No description provided for @homeMessageTo.
  ///
  /// In en, this message translates to:
  /// **'Message {name}'**
  String homeMessageTo(String name);

  /// No description provided for @homeConversationHint.
  ///
  /// In en, this message translates to:
  /// **'Your conversation with {name} starts here.'**
  String homeConversationHint(String name);

  /// No description provided for @homeConnectForMessages.
  ///
  /// In en, this message translates to:
  /// **'Connect {slot} to send and receive messages.'**
  String homeConnectForMessages(String slot);

  /// No description provided for @homeViaRadio.
  ///
  /// In en, this message translates to:
  /// **'Via {slot} · {protocol}'**
  String homeViaRadio(String slot, String protocol);

  /// No description provided for @homeByteCount.
  ///
  /// In en, this message translates to:
  /// **'{count}/{limit} bytes'**
  String homeByteCount(int count, int limit);

  /// No description provided for @homeSavedChatId.
  ///
  /// In en, this message translates to:
  /// **'{id} · Saved chat'**
  String homeSavedChatId(String id);

  /// No description provided for @homeLastSeenMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one {Seen {count} minute ago} other {Seen {count} minutes ago}}'**
  String homeLastSeenMinutes(int count);

  /// No description provided for @homeLastSeenHours.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one {Seen {count} hour ago} other {Seen {count} hours ago}}'**
  String homeLastSeenHours(int count);

  /// No description provided for @homeLastSeenDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one {Seen {count} day ago} other {Seen {count} days ago}}'**
  String homeLastSeenDays(int count);

  /// No description provided for @homeRadioScanDetails.
  ///
  /// In en, this message translates to:
  /// **'{protocol} · {rssi} dBm'**
  String homeRadioScanDetails(String protocol, int rssi);

  /// No description provided for @homeRadioScanMismatch.
  ///
  /// In en, this message translates to:
  /// **'{protocol} · {rssi} dBm\nA different protocol is selected'**
  String homeRadioScanMismatch(String protocol, int rssi);

  /// No description provided for @homeYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get homeYou;

  /// No description provided for @bridgeRoutesIntro.
  ///
  /// In en, this message translates to:
  /// **'Choose the connections that should exchange messages. Each bridge works in both directions.'**
  String get bridgeRoutesIntro;

  /// No description provided for @nodeDetailsProtocol.
  ///
  /// In en, this message translates to:
  /// **'Protocol: {protocol}'**
  String nodeDetailsProtocol(String protocol);

  /// No description provided for @nodeDetailsRadio.
  ///
  /// In en, this message translates to:
  /// **'Radio: {name}'**
  String nodeDetailsRadio(String name);

  /// No description provided for @nodeDetailsLastSeen.
  ///
  /// In en, this message translates to:
  /// **'Last seen: {time}'**
  String nodeDetailsLastSeen(String time);

  /// No description provided for @nodeDetailsPositionUnknown.
  ///
  /// In en, this message translates to:
  /// **'No GPS position is known for this node.'**
  String get nodeDetailsPositionUnknown;

  /// No description provided for @mapDeviceNodeCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{name} · 1 node} other{{name} · {count} nodes}}'**
  String mapDeviceNodeCount(String name, int count);

  /// No description provided for @nodeDetailsUnknownId.
  ///
  /// In en, this message translates to:
  /// **'No node ID in this message.'**
  String get nodeDetailsUnknownId;

  /// No description provided for @notificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'New message notifications'**
  String get notificationsTitle;

  /// No description provided for @notificationsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show notifications with the sender and message text.'**
  String get notificationsSubtitle;

  /// No description provided for @notificationsPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Notifications are disabled. Allow them for MeshEver in your device settings.'**
  String get notificationsPermissionDenied;

  /// No description provided for @notificationsBusy.
  ///
  /// In en, this message translates to:
  /// **'Checking permission…'**
  String get notificationsBusy;

  /// No description provided for @notificationsBackgroundHint.
  ///
  /// In en, this message translates to:
  /// **'Notifications appear only when the app receives a new message from the connected radio.'**
  String get notificationsBackgroundHint;

  /// No description provided for @runtimePositionUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Meshtastic does not support this position option.'**
  String get runtimePositionUnsupported;

  /// No description provided for @runtimePositionGpsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This radio reports no available GPS.'**
  String get runtimePositionGpsUnavailable;

  /// No description provided for @runtimePositionIntervalRange.
  ///
  /// In en, this message translates to:
  /// **'Position intervals and minimum distance must be between 0 and 4294967295.'**
  String get runtimePositionIntervalRange;

  /// No description provided for @runtimePositionAltitudeRange.
  ///
  /// In en, this message translates to:
  /// **'The altitude is outside the valid range.'**
  String get runtimePositionAltitudeRange;

  /// No description provided for @runtimePositionCoordinatesRequired.
  ///
  /// In en, this message translates to:
  /// **'A fixed position requires valid latitude and longitude.'**
  String get runtimePositionCoordinatesRequired;

  /// No description provided for @runtimePositionLocalReadbackMissing.
  ///
  /// In en, this message translates to:
  /// **'The local position could not be read back from the radio.'**
  String get runtimePositionLocalReadbackMissing;

  /// No description provided for @runtimePositionCheckDisconnected.
  ///
  /// In en, this message translates to:
  /// **'The position check ended because the connection was lost.'**
  String get runtimePositionCheckDisconnected;

  /// No description provided for @runtimeMeshCorePositionInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid MeshCore position coordinates.'**
  String get runtimeMeshCorePositionInvalid;

  /// No description provided for @runtimeMeshCorePositionUnsupported.
  ///
  /// In en, this message translates to:
  /// **'MeshCore Companion cannot verify this position setting.'**
  String get runtimeMeshCorePositionUnsupported;

  /// No description provided for @runtimeMeshCorePositionCoordinatesRequired.
  ///
  /// In en, this message translates to:
  /// **'A fixed MeshCore position requires latitude and longitude.'**
  String get runtimeMeshCorePositionCoordinatesRequired;

  /// No description provided for @runtimeMeshCoreGpsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'MeshCore did not report a controllable GPS receiver.'**
  String get runtimeMeshCoreGpsUnavailable;

  /// No description provided for @runtimeMeshCoreFixedPositionGpsOff.
  ///
  /// In en, this message translates to:
  /// **'Device GPS must be off to use a fixed MeshCore position.'**
  String get runtimeMeshCoreFixedPositionGpsOff;

  /// No description provided for @runtimePositionSettingsUnverified.
  ///
  /// In en, this message translates to:
  /// **'Position settings could not be fully confirmed; changes may already be active. Please reload. {error}'**
  String runtimePositionSettingsUnverified(String error);

  /// No description provided for @positionTitle.
  ///
  /// In en, this message translates to:
  /// **'GPS & position'**
  String get positionTitle;

  /// No description provided for @positionDraftHelp.
  ///
  /// In en, this message translates to:
  /// **'Changes take effect after you save them to the radio.'**
  String get positionDraftHelp;

  /// No description provided for @positionGpsEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enable radio GPS'**
  String get positionGpsEnabled;

  /// No description provided for @positionGpsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The radio does not report a configurable GPS.'**
  String get positionGpsUnavailable;

  /// No description provided for @positionFixed.
  ///
  /// In en, this message translates to:
  /// **'Use a fixed position'**
  String get positionFixed;

  /// No description provided for @positionFixedHelp.
  ///
  /// In en, this message translates to:
  /// **'A fixed position replaces live radio GPS coordinates.'**
  String get positionFixedHelp;

  /// No description provided for @positionLatitude.
  ///
  /// In en, this message translates to:
  /// **'Latitude'**
  String get positionLatitude;

  /// No description provided for @positionLongitude.
  ///
  /// In en, this message translates to:
  /// **'Longitude'**
  String get positionLongitude;

  /// No description provided for @positionAltitude.
  ///
  /// In en, this message translates to:
  /// **'Altitude in metres (optional)'**
  String get positionAltitude;

  /// No description provided for @positionAltitudeHelp.
  ///
  /// In en, this message translates to:
  /// **'Leave blank to retain the saved altitude.'**
  String get positionAltitudeHelp;

  /// No description provided for @positionSmart.
  ///
  /// In en, this message translates to:
  /// **'Enable Smart Position'**
  String get positionSmart;

  /// No description provided for @positionSmartHelp.
  ///
  /// In en, this message translates to:
  /// **'The radio considers movement and minimum distance when sending position reports.'**
  String get positionSmartHelp;

  /// No description provided for @positionMinimumDistance.
  ///
  /// In en, this message translates to:
  /// **'Minimum distance in metres'**
  String get positionMinimumDistance;

  /// No description provided for @positionMinimumInterval.
  ///
  /// In en, this message translates to:
  /// **'Minimum interval in seconds'**
  String get positionMinimumInterval;

  /// No description provided for @positionBroadcastInterval.
  ///
  /// In en, this message translates to:
  /// **'Position broadcast interval in seconds'**
  String get positionBroadcastInterval;

  /// No description provided for @positionGpsInterval.
  ///
  /// In en, this message translates to:
  /// **'GPS update interval in seconds'**
  String get positionGpsInterval;

  /// No description provided for @positionDefaultHelp.
  ///
  /// In en, this message translates to:
  /// **'0 uses the radio default.'**
  String get positionDefaultHelp;

  /// No description provided for @positionShare.
  ///
  /// In en, this message translates to:
  /// **'Share position in MeshCore adverts'**
  String get positionShare;

  /// No description provided for @positionShareHelp.
  ///
  /// In en, this message translates to:
  /// **'Controls location in future adverts. Saving does not send an advert.'**
  String get positionShareHelp;

  /// No description provided for @positionSave.
  ///
  /// In en, this message translates to:
  /// **'Save position'**
  String get positionSave;

  /// No description provided for @positionSaveBroadcastHelp.
  ///
  /// In en, this message translates to:
  /// **'Saving a fixed Meshtastic position may immediately send a position report.'**
  String get positionSaveBroadcastHelp;

  /// No description provided for @positionPhoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Use phone position'**
  String get positionPhoneTitle;

  /// No description provided for @positionPhoneHelp.
  ///
  /// In en, this message translates to:
  /// **'Request once and use as a fixed-position draft. No continuous tracking; only Save transfers the draft to the radio.'**
  String get positionPhoneHelp;

  /// No description provided for @positionPhoneAccuracy.
  ///
  /// In en, this message translates to:
  /// **'Accuracy'**
  String get positionPhoneAccuracy;

  /// No description provided for @positionApproximate.
  ///
  /// In en, this message translates to:
  /// **'Approximate'**
  String get positionApproximate;

  /// No description provided for @positionPrecise.
  ///
  /// In en, this message translates to:
  /// **'Precise'**
  String get positionPrecise;

  /// No description provided for @positionPhoneLoading.
  ///
  /// In en, this message translates to:
  /// **'Requesting phone position…'**
  String get positionPhoneLoading;

  /// No description provided for @positionPhoneApproximateDraft.
  ///
  /// In en, this message translates to:
  /// **'Approximate position added to the draft. Save to transfer it to the radio.'**
  String get positionPhoneApproximateDraft;

  /// No description provided for @positionPhonePreciseDraft.
  ///
  /// In en, this message translates to:
  /// **'Precise position added to the draft. Save to transfer it to the radio.'**
  String get positionPhonePreciseDraft;

  /// No description provided for @positionPhonePermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Location access is not allowed. Enable it for MeshEver in your device settings.'**
  String get positionPhonePermissionDenied;

  /// No description provided for @positionPhoneDisabled.
  ///
  /// In en, this message translates to:
  /// **'Phone Location Services are disabled.'**
  String get positionPhoneDisabled;

  /// No description provided for @positionPhonePrecisionDenied.
  ///
  /// In en, this message translates to:
  /// **'Precise location is not allowed. Choose Approximate or enable Precise Location in your device settings.'**
  String get positionPhonePrecisionDenied;

  /// No description provided for @positionPhoneUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The phone position is currently unavailable. Please try again.'**
  String get positionPhoneUnavailable;

  /// No description provided for @positionPhoneTimeout.
  ///
  /// In en, this message translates to:
  /// **'The location request timed out. Please try again.'**
  String get positionPhoneTimeout;

  /// No description provided for @positionPhoneUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Using the phone position is unavailable on this device.'**
  String get positionPhoneUnsupported;

  /// No description provided for @runtimeReceived.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get runtimeReceived;

  /// No description provided for @runtimeReceivedMqtt.
  ///
  /// In en, this message translates to:
  /// **'Received via MQTT'**
  String get runtimeReceivedMqtt;

  /// No description provided for @runtimeSettingsConnectionChanged.
  ///
  /// In en, this message translates to:
  /// **'Connection changed. Reload settings.'**
  String get runtimeSettingsConnectionChanged;

  /// No description provided for @runtimeSettingsDeviceChanged.
  ///
  /// In en, this message translates to:
  /// **'Device changed. Reload settings.'**
  String get runtimeSettingsDeviceChanged;

  /// No description provided for @runtimeConnectForSettings.
  ///
  /// In en, this message translates to:
  /// **'Connect a radio to access settings.'**
  String get runtimeConnectForSettings;

  /// No description provided for @runtimeRadioBusy.
  ///
  /// In en, this message translates to:
  /// **'The radio is busy. Please wait a moment.'**
  String get runtimeRadioBusy;

  /// No description provided for @runtimeBridgeSavedUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Bridge stopped: the saved devices or channels are unavailable.'**
  String get runtimeBridgeSavedUnavailable;

  /// No description provided for @runtimeDeviceAlreadyAssigned.
  ///
  /// In en, this message translates to:
  /// **'This radio is already assigned to the other slot.'**
  String get runtimeDeviceAlreadyAssigned;

  /// No description provided for @runtimeRadioNotReady.
  ///
  /// In en, this message translates to:
  /// **'The radio is not ready yet.'**
  String get runtimeRadioNotReady;

  /// No description provided for @runtimeHandoffPending.
  ///
  /// In en, this message translates to:
  /// **'Handing off to the radio…'**
  String get runtimeHandoffPending;

  /// No description provided for @runtimeHandoffUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'Handoff unconfirmed'**
  String get runtimeHandoffUnconfirmed;

  /// No description provided for @runtimeMeshCoreConnectionEnded.
  ///
  /// In en, this message translates to:
  /// **'The MeshCore connection has ended.'**
  String get runtimeMeshCoreConnectionEnded;

  /// No description provided for @runtimeBridgeForwardCancelled.
  ///
  /// In en, this message translates to:
  /// **'Bridge forwarding cancelled.'**
  String get runtimeBridgeForwardCancelled;

  /// No description provided for @runtimeMeshCoreResponseTimeout.
  ///
  /// In en, this message translates to:
  /// **'MeshCore is not responding; please reconnect.'**
  String get runtimeMeshCoreResponseTimeout;

  /// No description provided for @runtimeMeshCoreInvalidLora.
  ///
  /// In en, this message translates to:
  /// **'Invalid MeshCore LoRa settings.'**
  String get runtimeMeshCoreInvalidLora;

  /// No description provided for @runtimeMeshCoreChannelKeyLength.
  ///
  /// In en, this message translates to:
  /// **'MeshCore channel keys must be 16 bytes long.'**
  String get runtimeMeshCoreChannelKeyLength;

  /// No description provided for @runtimeMeshCoreFullPublicKey.
  ///
  /// In en, this message translates to:
  /// **'MeshCore requires a complete public key.'**
  String get runtimeMeshCoreFullPublicKey;

  /// No description provided for @runtimeMeshCoreInvalidContact.
  ///
  /// In en, this message translates to:
  /// **'Invalid MeshCore contact response.'**
  String get runtimeMeshCoreInvalidContact;

  /// No description provided for @runtimeMeshCoreEmptyResponse.
  ///
  /// In en, this message translates to:
  /// **'Empty MeshCore response.'**
  String get runtimeMeshCoreEmptyResponse;

  /// No description provided for @runtimeMeshCoreUnexpectedResponse.
  ///
  /// In en, this message translates to:
  /// **'Incomplete or unexpected MeshCore response.'**
  String get runtimeMeshCoreUnexpectedResponse;

  /// No description provided for @runtimeMessageEmptyOrNull.
  ///
  /// In en, this message translates to:
  /// **'The message must not be empty or contain null characters.'**
  String get runtimeMessageEmptyOrNull;

  /// No description provided for @runtimeMeshCoreNameLength.
  ///
  /// In en, this message translates to:
  /// **'MeshCore names must contain at most 31 UTF-8 bytes and no null characters.'**
  String get runtimeMeshCoreNameLength;

  /// No description provided for @runtimeTimestampOutOfRange.
  ///
  /// In en, this message translates to:
  /// **'The timestamp is outside the protocol’s supported range.'**
  String get runtimeTimestampOutOfRange;

  /// No description provided for @runtimeMeshCoreConnectionClosed.
  ///
  /// In en, this message translates to:
  /// **'The MeshCore connection was closed.'**
  String get runtimeMeshCoreConnectionClosed;

  /// No description provided for @runtimeMeshCoreConnectCancelled.
  ///
  /// In en, this message translates to:
  /// **'MeshCore connection attempt cancelled.'**
  String get runtimeMeshCoreConnectCancelled;

  /// No description provided for @runtimeMeshCoreBluetoothLost.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth connection to the MeshCore device was lost.'**
  String get runtimeMeshCoreBluetoothLost;

  /// No description provided for @runtimeBluetoothServicesChanged.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth services changed. Please reconnect.'**
  String get runtimeBluetoothServicesChanged;

  /// No description provided for @runtimeMeshCoreServiceMissing.
  ///
  /// In en, this message translates to:
  /// **'This device does not provide a MeshCore companion service.'**
  String get runtimeMeshCoreServiceMissing;

  /// No description provided for @runtimeMeshCoreCharacteristicsMissing.
  ///
  /// In en, this message translates to:
  /// **'MeshCore Bluetooth characteristics are missing.'**
  String get runtimeMeshCoreCharacteristicsMissing;

  /// No description provided for @runtimeMeshCoreContactsStartIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Incomplete start of the MeshCore contact list.'**
  String get runtimeMeshCoreContactsStartIncomplete;

  /// No description provided for @runtimeMeshCoreContactsEndIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Incomplete end of the MeshCore contact list.'**
  String get runtimeMeshCoreContactsEndIncomplete;

  /// No description provided for @runtimeMeshCoreUnexpectedChannel.
  ///
  /// In en, this message translates to:
  /// **'MeshCore returned an unexpected channel.'**
  String get runtimeMeshCoreUnexpectedChannel;

  /// No description provided for @runtimeMeshCoreNotReady.
  ///
  /// In en, this message translates to:
  /// **'MeshCore is not ready yet.'**
  String get runtimeMeshCoreNotReady;

  /// No description provided for @runtimeMeshCoreSettingsAlreadyBusy.
  ///
  /// In en, this message translates to:
  /// **'MeshCore settings are already being updated.'**
  String get runtimeMeshCoreSettingsAlreadyBusy;

  /// No description provided for @runtimeSettingsReloadAfterConnectionChange.
  ///
  /// In en, this message translates to:
  /// **'The connection has changed. Please reload settings.'**
  String get runtimeSettingsReloadAfterConnectionChange;

  /// No description provided for @runtimeMeshCoreShortNameUnsupported.
  ///
  /// In en, this message translates to:
  /// **'MeshCore does not support a separate short name.'**
  String get runtimeMeshCoreShortNameUnsupported;

  /// No description provided for @runtimeMeshCoreInvalidChannel.
  ///
  /// In en, this message translates to:
  /// **'Invalid MeshCore channel.'**
  String get runtimeMeshCoreInvalidChannel;

  /// No description provided for @runtimeMeshCoreChannelRolesUnsupported.
  ///
  /// In en, this message translates to:
  /// **'MeshCore does not distinguish between primary and secondary channels.'**
  String get runtimeMeshCoreChannelRolesUnsupported;

  /// No description provided for @runtimeMeshCoreLoraFields.
  ///
  /// In en, this message translates to:
  /// **'MeshCore uses frequency, bandwidth, SF and coding rate.'**
  String get runtimeMeshCoreLoraFields;

  /// No description provided for @runtimeMeshCoreRepeatUnknown.
  ///
  /// In en, this message translates to:
  /// **'MeshCore did not report its current repeat mode; the LoRa change was cancelled.'**
  String get runtimeMeshCoreRepeatUnknown;

  /// No description provided for @runtimeMeshCoreAdminKeysUnsupported.
  ///
  /// In en, this message translates to:
  /// **'MeshCore Companion does not provide an admin public-key list.'**
  String get runtimeMeshCoreAdminKeysUnsupported;

  /// No description provided for @runtimeMeshCoreReadbackMismatch.
  ///
  /// In en, this message translates to:
  /// **'MeshCore did not fully confirm the change. Please check the settings read back from the device.'**
  String get runtimeMeshCoreReadbackMismatch;

  /// No description provided for @runtimeMeshCoreSettingsVerified.
  ///
  /// In en, this message translates to:
  /// **'Saved by the radio and read back.'**
  String get runtimeMeshCoreSettingsVerified;

  /// No description provided for @runtimeMeshCoreSettingsBusy.
  ///
  /// In en, this message translates to:
  /// **'MeshCore settings are being updated. Please wait a moment.'**
  String get runtimeMeshCoreSettingsBusy;

  /// No description provided for @runtimeMeshCoreUnknownRecipient.
  ///
  /// In en, this message translates to:
  /// **'The MeshCore recipient is not a known contact.'**
  String get runtimeMeshCoreUnknownRecipient;

  /// No description provided for @runtimeMeshCoreAmbiguousRecipient.
  ///
  /// In en, this message translates to:
  /// **'The MeshCore recipient cannot be uniquely identified by its key prefix.'**
  String get runtimeMeshCoreAmbiguousRecipient;

  /// No description provided for @runtimeMeshCoreChannelNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'This MeshCore channel is not configured.'**
  String get runtimeMeshCoreChannelNotConfigured;

  /// No description provided for @runtimeMeshCoreSendReceiptIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Incomplete MeshCore send acknowledgement.'**
  String get runtimeMeshCoreSendReceiptIncomplete;

  /// No description provided for @runtimeMeshCoreHandoffAccepted.
  ///
  /// In en, this message translates to:
  /// **'Accepted by the radio; delivery unconfirmed.'**
  String get runtimeMeshCoreHandoffAccepted;

  /// No description provided for @runtimeMeshCoreStillConnected.
  ///
  /// In en, this message translates to:
  /// **'The MeshCore device is still connected over Bluetooth.'**
  String get runtimeMeshCoreStillConnected;

  /// No description provided for @runtimeDeviceConnectionEnded.
  ///
  /// In en, this message translates to:
  /// **'The device connection has ended.'**
  String get runtimeDeviceConnectionEnded;

  /// No description provided for @runtimeSettingsRequestUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'The device did not confirm the settings request.'**
  String get runtimeSettingsRequestUnconfirmed;

  /// No description provided for @runtimeSettingsSendTimeout.
  ///
  /// In en, this message translates to:
  /// **'The settings command could not be transmitted in time.'**
  String get runtimeSettingsSendTimeout;

  /// No description provided for @runtimeSettingsRequestEnded.
  ///
  /// In en, this message translates to:
  /// **'The settings request has ended.'**
  String get runtimeSettingsRequestEnded;

  /// No description provided for @runtimeSettingsRequestRejected.
  ///
  /// In en, this message translates to:
  /// **'The device rejected the settings request.'**
  String get runtimeSettingsRequestRejected;

  /// No description provided for @runtimeSettingsConnectionLost.
  ///
  /// In en, this message translates to:
  /// **'Connection lost while updating device settings.'**
  String get runtimeSettingsConnectionLost;

  /// No description provided for @runtimeMeshtasticConnectForSettings.
  ///
  /// In en, this message translates to:
  /// **'Connect Meshtastic to access settings.'**
  String get runtimeMeshtasticConnectForSettings;

  /// No description provided for @runtimeSettingsRequestBusy.
  ///
  /// In en, this message translates to:
  /// **'A settings request is already in progress.'**
  String get runtimeSettingsRequestBusy;

  /// No description provided for @runtimeSettingsOldConnection.
  ///
  /// In en, this message translates to:
  /// **'These settings belong to an earlier connection. Please reload.'**
  String get runtimeSettingsOldConnection;

  /// No description provided for @runtimeMeshtasticReadbackMismatch.
  ///
  /// In en, this message translates to:
  /// **'The device returned different settings. Please reload.'**
  String get runtimeMeshtasticReadbackMismatch;

  /// No description provided for @runtimeMeshtasticSettingsVerified.
  ///
  /// In en, this message translates to:
  /// **'Read back from the device and confirmed.'**
  String get runtimeMeshtasticSettingsVerified;

  /// No description provided for @runtimeSettingsPendingReconnect.
  ///
  /// In en, this message translates to:
  /// **'Connection lost after the save request. The device may be restarting. Reload after reconnecting to verify the change.'**
  String get runtimeSettingsPendingReconnect;

  /// No description provided for @runtimeRadioDisposed.
  ///
  /// In en, this message translates to:
  /// **'The radio has been released.'**
  String get runtimeRadioDisposed;

  /// No description provided for @runtimeConnectCancelled.
  ///
  /// In en, this message translates to:
  /// **'Connection attempt cancelled.'**
  String get runtimeConnectCancelled;

  /// No description provided for @runtimeBluetoothDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth connection lost.'**
  String get runtimeBluetoothDisconnected;

  /// No description provided for @runtimeOwnNodeIdMissing.
  ///
  /// In en, this message translates to:
  /// **'The device did not provide its own node ID.'**
  String get runtimeOwnNodeIdMissing;

  /// No description provided for @runtimeMeshtasticNotReady.
  ///
  /// In en, this message translates to:
  /// **'Meshtastic is not ready yet.'**
  String get runtimeMeshtasticNotReady;

  /// No description provided for @runtimeChannelInactive.
  ///
  /// In en, this message translates to:
  /// **'This channel is not active on the device.'**
  String get runtimeChannelInactive;

  /// No description provided for @runtimeTransmitDisabled.
  ///
  /// In en, this message translates to:
  /// **'Transmission is disabled in the radio configuration.'**
  String get runtimeTransmitDisabled;

  /// No description provided for @runtimeRadioNotSendReady.
  ///
  /// In en, this message translates to:
  /// **'The radio is not ready to transmit.'**
  String get runtimeRadioNotSendReady;

  /// No description provided for @runtimeBluetoothHandoff.
  ///
  /// In en, this message translates to:
  /// **'Handed off to the device over Bluetooth'**
  String get runtimeBluetoothHandoff;

  /// No description provided for @runtimeConfigurationTimeout.
  ///
  /// In en, this message translates to:
  /// **'Timed out while loading device data.'**
  String get runtimeConfigurationTimeout;

  /// No description provided for @runtimeBluetoothCleanupIncomplete.
  ///
  /// In en, this message translates to:
  /// **'The Bluetooth connection could not be fully closed.'**
  String get runtimeBluetoothCleanupIncomplete;

  /// No description provided for @runtimeConnectionEndedMeanwhile.
  ///
  /// In en, this message translates to:
  /// **'The connection ended in the meantime.'**
  String get runtimeConnectionEndedMeanwhile;

  /// No description provided for @runtimeSettingsCommandCancelled.
  ///
  /// In en, this message translates to:
  /// **'Settings command cancelled.'**
  String get runtimeSettingsCommandCancelled;

  /// No description provided for @runtimeMeshtasticInvalidNodeId.
  ///
  /// In en, this message translates to:
  /// **'Invalid Meshtastic node ID.'**
  String get runtimeMeshtasticInvalidNodeId;

  /// No description provided for @runtimePrimaryChannel.
  ///
  /// In en, this message translates to:
  /// **'Primary channel'**
  String get runtimePrimaryChannel;

  /// No description provided for @runtimeMeshtasticChannelSlots.
  ///
  /// In en, this message translates to:
  /// **'Meshtastic has channel slots 0 through 7.'**
  String get runtimeMeshtasticChannelSlots;

  /// No description provided for @runtimeMeshtasticChannelKeyLength.
  ///
  /// In en, this message translates to:
  /// **'The channel key must contain 0, 1, 16 or 32 bytes.'**
  String get runtimeMeshtasticChannelKeyLength;

  /// No description provided for @runtimeSelectAnotherPrimary.
  ///
  /// In en, this message translates to:
  /// **'First select another channel as the primary channel.'**
  String get runtimeSelectAnotherPrimary;

  /// No description provided for @runtimeInvalidRegionPreset.
  ///
  /// In en, this message translates to:
  /// **'Invalid region or modem preset.'**
  String get runtimeInvalidRegionPreset;

  /// No description provided for @runtimeInvalidModulation.
  ///
  /// In en, this message translates to:
  /// **'Invalid bandwidth, spreading factor or coding rate.'**
  String get runtimeInvalidModulation;

  /// No description provided for @runtimeInvalidFrequencyPowerHop.
  ///
  /// In en, this message translates to:
  /// **'Invalid frequency slot, transmit power or hop limit.'**
  String get runtimeInvalidFrequencyPowerHop;

  /// No description provided for @runtimeAdminIdentityIncomplete.
  ///
  /// In en, this message translates to:
  /// **'The device has not provided its complete existing identity. Admin keys cannot be safely changed.'**
  String get runtimeAdminIdentityIncomplete;

  /// No description provided for @runtimeAdminKeyLimits.
  ///
  /// In en, this message translates to:
  /// **'Up to three admin keys of 32 bytes each are allowed.'**
  String get runtimeAdminKeyLimits;

  /// No description provided for @runtimeAdminKeysDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Admin keys must not contain duplicates.'**
  String get runtimeAdminKeysDuplicate;

  /// No description provided for @runtimeManagedDeviceNeedsAdminKey.
  ///
  /// In en, this message translates to:
  /// **'A managed device needs at least one admin key.'**
  String get runtimeManagedDeviceNeedsAdminKey;

  /// No description provided for @runtimeMeshtasticServicesChanged.
  ///
  /// In en, this message translates to:
  /// **'The Bluetooth services changed. Please reconnect.'**
  String get runtimeMeshtasticServicesChanged;

  /// No description provided for @runtimeMeshtasticServiceMissing.
  ///
  /// In en, this message translates to:
  /// **'Meshtastic BLE service is missing.'**
  String get runtimeMeshtasticServiceMissing;

  /// No description provided for @runtimeMeshtasticServiceReadWriteMissing.
  ///
  /// In en, this message translates to:
  /// **'The Meshtastic BLE service does not support reading or writing.'**
  String get runtimeMeshtasticServiceReadWriteMissing;

  /// No description provided for @runtimeBleNotReady.
  ///
  /// In en, this message translates to:
  /// **'BLE is not ready yet.'**
  String get runtimeBleNotReady;

  /// No description provided for @runtimeBlePacketTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The BLE packet is too large.'**
  String get runtimeBlePacketTooLarge;

  /// No description provided for @runtimeBluetoothMtuTooSmall.
  ///
  /// In en, this message translates to:
  /// **'The Bluetooth MTU is too small for this message.'**
  String get runtimeBluetoothMtuTooSmall;

  /// No description provided for @runtimeBluetoothConnectionEnded.
  ///
  /// In en, this message translates to:
  /// **'The Bluetooth connection has ended.'**
  String get runtimeBluetoothConnectionEnded;

  /// No description provided for @runtimeBluetoothConnectCancelled.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth connection attempt cancelled.'**
  String get runtimeBluetoothConnectCancelled;

  /// No description provided for @runtimeBluetoothConnectionMonitorEnded.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth connection monitoring ended.'**
  String get runtimeBluetoothConnectionMonitorEnded;

  /// No description provided for @runtimeBluetoothUnavailableOrDenied.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth is unavailable or permission was denied.'**
  String get runtimeBluetoothUnavailableOrDenied;

  /// No description provided for @runtimeBluetoothAdapterMonitorEnded.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth adapter monitoring ended.'**
  String get runtimeBluetoothAdapterMonitorEnded;

  /// No description provided for @runtimeSettingsUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Device settings are not supported.'**
  String get runtimeSettingsUnsupported;

  /// No description provided for @runtimeBluetoothLeUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth LE is not available on this device.'**
  String get runtimeBluetoothLeUnsupported;

  /// No description provided for @runtimeBluetoothPermissionMissing.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth permission is missing. Allow MeshEver in your device settings.'**
  String get runtimeBluetoothPermissionMissing;

  /// No description provided for @runtimeBluetoothEnable.
  ///
  /// In en, this message translates to:
  /// **'Please enable Bluetooth in your device settings.'**
  String get runtimeBluetoothEnable;

  /// No description provided for @runtimeBluetoothUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth is currently unavailable.'**
  String get runtimeBluetoothUnavailable;

  /// No description provided for @runtimeBluetoothPermissionTimeout.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth authorisation was not completed.'**
  String get runtimeBluetoothPermissionTimeout;

  /// No description provided for @runtimeIosBackgroundExpired.
  ///
  /// In en, this message translates to:
  /// **'Background time expired; pending forwarding was discarded.'**
  String get runtimeIosBackgroundExpired;

  /// No description provided for @runtimeDeviceSelectionChanged.
  ///
  /// In en, this message translates to:
  /// **'Device selection changed.'**
  String get runtimeDeviceSelectionChanged;

  /// No description provided for @runtimeStopBridgeBeforeChannelChange.
  ///
  /// In en, this message translates to:
  /// **'Stop the bridge before changing channels.'**
  String get runtimeStopBridgeBeforeChannelChange;

  /// No description provided for @runtimeChannelSelectionChanged.
  ///
  /// In en, this message translates to:
  /// **'Channel selection changed.'**
  String get runtimeChannelSelectionChanged;

  /// No description provided for @runtimeBridgeRequiresDevicesChannels.
  ///
  /// In en, this message translates to:
  /// **'Two connected devices and valid channels are required.'**
  String get runtimeBridgeRequiresDevicesChannels;

  /// No description provided for @runtimeBridgeStopped.
  ///
  /// In en, this message translates to:
  /// **'Bridge stopped.'**
  String get runtimeBridgeStopped;

  /// No description provided for @runtimeBluetoothWakeExpired.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth wake time expired; pending forwarding was discarded.'**
  String get runtimeBluetoothWakeExpired;

  /// No description provided for @runtimeBridgeDeviceChanged.
  ///
  /// In en, this message translates to:
  /// **'Connected device changed; bridge stopped.'**
  String get runtimeBridgeDeviceChanged;

  /// No description provided for @runtimeBridgeConnectionChanged.
  ///
  /// In en, this message translates to:
  /// **'Connection changed; pending forwarding was discarded.'**
  String get runtimeBridgeConnectionChanged;

  /// No description provided for @runtimeBridgeReceptionInterrupted.
  ///
  /// In en, this message translates to:
  /// **'Message reception interrupted; pending forwarding was discarded.'**
  String get runtimeBridgeReceptionInterrupted;

  /// No description provided for @runtimeBridgeAlreadyForwarded.
  ///
  /// In en, this message translates to:
  /// **'Already forwarded through a MeshEver bridge.'**
  String get runtimeBridgeAlreadyForwarded;

  /// No description provided for @runtimeDuplicateMessage.
  ///
  /// In en, this message translates to:
  /// **'Duplicate message.'**
  String get runtimeDuplicateMessage;

  /// No description provided for @runtimeBridgeTextTooLong.
  ///
  /// In en, this message translates to:
  /// **'Text with the bridge marker is too long for the destination radio.'**
  String get runtimeBridgeTextTooLong;

  /// No description provided for @runtimeBridgeQueueFull.
  ///
  /// In en, this message translates to:
  /// **'The destination radio’s queue is full.'**
  String get runtimeBridgeQueueFull;

  /// No description provided for @runtimeIosBackgroundDenied.
  ///
  /// In en, this message translates to:
  /// **'The operating system did not grant additional background time.'**
  String get runtimeIosBackgroundDenied;

  /// No description provided for @runtimeIosNativeMissing.
  ///
  /// In en, this message translates to:
  /// **'Background execution is unavailable on this device.'**
  String get runtimeIosNativeMissing;

  /// No description provided for @runtimeBridgeTextTooLongAfterChange.
  ///
  /// In en, this message translates to:
  /// **'The text is too long after the destination changed.'**
  String get runtimeBridgeTextTooLongAfterChange;

  /// No description provided for @runtimeBridgeForwarding.
  ///
  /// In en, this message translates to:
  /// **'Forwarding.'**
  String get runtimeBridgeForwarding;

  /// No description provided for @runtimeBridgeHandedOff.
  ///
  /// In en, this message translates to:
  /// **'Handed off to the destination radio.'**
  String get runtimeBridgeHandedOff;

  /// No description provided for @runtimeBridgeEnded.
  ///
  /// In en, this message translates to:
  /// **'Bridge ended.'**
  String get runtimeBridgeEnded;

  /// No description provided for @runtimeHandoffBeforeRestartUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'Handoff before app restart was not confirmed'**
  String get runtimeHandoffBeforeRestartUnconfirmed;

  /// No description provided for @runtimeSavedChannel.
  ///
  /// In en, this message translates to:
  /// **'Saved channel {channel}'**
  String runtimeSavedChannel(int channel);

  /// No description provided for @runtimeChannel.
  ///
  /// In en, this message translates to:
  /// **'Channel {channel}'**
  String runtimeChannel(int channel);

  /// No description provided for @runtimeReceiveFailed.
  ///
  /// In en, this message translates to:
  /// **'Message reception failed: {error}'**
  String runtimeReceiveFailed(String error);

  /// No description provided for @runtimeChatLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load chat history: {error}'**
  String runtimeChatLoadFailed(String error);

  /// No description provided for @runtimeChatSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save chat history: {error}'**
  String runtimeChatSaveFailed(String error);

  /// No description provided for @runtimeBridgeLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the bridge: {error}'**
  String runtimeBridgeLoadFailed(String error);

  /// No description provided for @runtimeBridgeSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the bridge: {error}'**
  String runtimeBridgeSaveFailed(String error);

  /// No description provided for @runtimeRadiosLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load saved radios: {error}'**
  String runtimeRadiosLoadFailed(String error);

  /// No description provided for @runtimeRadiosSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save radios: {error}'**
  String runtimeRadiosSaveFailed(String error);

  /// No description provided for @runtimeProtocolChangeFailed.
  ///
  /// In en, this message translates to:
  /// **'Protocol change failed: {error}'**
  String runtimeProtocolChangeFailed(String error);

  /// No description provided for @runtimeBluetoothScanStopFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not stop Bluetooth scanning: {error}'**
  String runtimeBluetoothScanStopFailed(String error);

  /// No description provided for @runtimeConnectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Connection failed: {error}'**
  String runtimeConnectionFailed(String error);

  /// No description provided for @runtimeDisconnectFailed.
  ///
  /// In en, this message translates to:
  /// **'Disconnection failed: {error}'**
  String runtimeDisconnectFailed(String error);

  /// No description provided for @runtimeSendUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'Send not confirmed: {error}. The message may already have been handed off. It will not be resent automatically.'**
  String runtimeSendUnconfirmed(String error);

  /// No description provided for @runtimeMeshCoreCommandRejected.
  ///
  /// In en, this message translates to:
  /// **'MeshCore rejected the command (code {code}).'**
  String runtimeMeshCoreCommandRejected(String code);

  /// No description provided for @runtimeTxPowerRange.
  ///
  /// In en, this message translates to:
  /// **'Transmit power must be between -9 and {maximum} dBm.'**
  String runtimeTxPowerRange(int maximum);

  /// No description provided for @runtimeMeshCoreTextLimit.
  ///
  /// In en, this message translates to:
  /// **'MeshCore allows at most {limit} UTF-8 bytes here.'**
  String runtimeMeshCoreTextLimit(int limit);

  /// No description provided for @runtimeErrorWithCleanupFailure.
  ///
  /// In en, this message translates to:
  /// **'{error}; could not disconnect Bluetooth: {cleanupError}'**
  String runtimeErrorWithCleanupFailure(String error, String cleanupError);

  /// No description provided for @runtimeMeshCoreSettingsUnverified.
  ///
  /// In en, this message translates to:
  /// **'MeshCore settings could not be fully verified; changes may already be active. Please reload. {error}'**
  String runtimeMeshCoreSettingsUnverified(String error);

  /// No description provided for @runtimeBluetoothCommandLimit.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth currently allows {limit} bytes per command; shorten the message or reconnect.'**
  String runtimeBluetoothCommandLimit(int limit);

  /// No description provided for @runtimeBluetoothDisconnectFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not disconnect Bluetooth: {error}'**
  String runtimeBluetoothDisconnectFailed(String error);

  /// No description provided for @runtimeSettingsRejected.
  ///
  /// In en, this message translates to:
  /// **'Device settings rejected: {code}.'**
  String runtimeSettingsRejected(String code);

  /// No description provided for @runtimeTextLength.
  ///
  /// In en, this message translates to:
  /// **'The message must contain 1–{limit} UTF-8 bytes.'**
  String runtimeTextLength(int limit);

  /// No description provided for @runtimeSendFailed.
  ///
  /// In en, this message translates to:
  /// **'Send failed: {error}'**
  String runtimeSendFailed(String error);

  /// No description provided for @runtimePacketRejected.
  ///
  /// In en, this message translates to:
  /// **'The device rejected packet {packetId} (code {code}).'**
  String runtimePacketRejected(int packetId, int code);

  /// No description provided for @runtimeRadioDeliveryFailed.
  ///
  /// In en, this message translates to:
  /// **'Radio delivery failed: {code}.'**
  String runtimeRadioDeliveryFailed(String code);

  /// No description provided for @runtimeBluetoothCleanupFailed.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth could not be disconnected cleanly: {error}'**
  String runtimeBluetoothCleanupFailed(String error);

  /// No description provided for @runtimeNameLength.
  ///
  /// In en, this message translates to:
  /// **'{label} must contain {minimum}–{maximum} UTF-8 bytes without control characters.'**
  String runtimeNameLength(String label, int minimum, int maximum);

  /// No description provided for @runtimeBleCharacteristicMissing.
  ///
  /// In en, this message translates to:
  /// **'BLE characteristic {uuid} is missing.'**
  String runtimeBleCharacteristicMissing(String uuid);

  /// No description provided for @runtimeBluetoothScanFailed.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth scan failed: {error}'**
  String runtimeBluetoothScanFailed(String error);

  /// No description provided for @runtimeBluetoothStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth status failed: {error}'**
  String runtimeBluetoothStatusFailed(String error);

  /// No description provided for @runtimeBluetoothWakeExpiredReason.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth wake time expired; pending forwarding was discarded. {error}'**
  String runtimeBluetoothWakeExpiredReason(String error);

  /// No description provided for @runtimeIosNativeExecutionFailed.
  ///
  /// In en, this message translates to:
  /// **'Background execution failed ({code}).'**
  String runtimeIosNativeExecutionFailed(String code);

  /// No description provided for @runtimeBackgroundTimeFailed.
  ///
  /// In en, this message translates to:
  /// **'Additional background time failed: {error}'**
  String runtimeBackgroundTimeFailed(String error);

  /// No description provided for @runtimeHandoffFailed.
  ///
  /// In en, this message translates to:
  /// **'Handoff failed: {error}'**
  String runtimeHandoffFailed(String error);

  /// No description provided for @runtimePendingHandoffUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'{detail} The current handoff was not confirmed.'**
  String runtimePendingHandoffUnconfirmed(String detail);

  /// No description provided for @runtimeUnknownCode.
  ///
  /// In en, this message translates to:
  /// **'unknown'**
  String get runtimeUnknownCode;

  /// No description provided for @runtimeNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get runtimeNameLabel;

  /// No description provided for @runtimeShortNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Short name'**
  String get runtimeShortNameLabel;

  /// No description provided for @runtimeChannelNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Channel name'**
  String get runtimeChannelNameLabel;

  /// No description provided for @runtimeLegacyHandoffComplete.
  ///
  /// In en, this message translates to:
  /// **'Handed off to the radio'**
  String get runtimeLegacyHandoffComplete;

  /// No description provided for @runtimeLegacyRadioAccepted.
  ///
  /// In en, this message translates to:
  /// **'Accepted by the radio'**
  String get runtimeLegacyRadioAccepted;

  /// No description provided for @runtimeMeshCoreInvalidPathHash.
  ///
  /// In en, this message translates to:
  /// **'Invalid MeshCore path identifier.'**
  String get runtimeMeshCoreInvalidPathHash;

  /// No description provided for @runtimeMeshCorePathHashUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This MeshCore firmware does not support a verifiable path identifier.'**
  String get runtimeMeshCorePathHashUnsupported;

  /// No description provided for @runtimeNotificationsUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Notifications could not be updated: {error}'**
  String runtimeNotificationsUpdateFailed(String error);

  /// No description provided for @runtimeNotificationShowFailed.
  ///
  /// In en, this message translates to:
  /// **'The notification could not be shown: {error}'**
  String runtimeNotificationShowFailed(String error);

  /// No description provided for @settingsBindingLost.
  ///
  /// In en, this message translates to:
  /// **'The assigned device has changed. Open the settings for the device you want to edit again.'**
  String get settingsBindingLost;

  /// No description provided for @settingsDeviceChanged.
  ///
  /// In en, this message translates to:
  /// **'The radio has changed.'**
  String get settingsDeviceChanged;

  /// No description provided for @settingsReadPending.
  ///
  /// In en, this message translates to:
  /// **'Settings read from the radio again. Check the previously unconfirmed change.'**
  String get settingsReadPending;

  /// No description provided for @settingsReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load settings: {error}'**
  String settingsReadFailed(String error);

  /// No description provided for @settingsVerified.
  ///
  /// In en, this message translates to:
  /// **'Change confirmed. {description}'**
  String settingsVerified(String description);

  /// No description provided for @settingsPending.
  ///
  /// In en, this message translates to:
  /// **'Not confirmed yet. {description} Read again after reconnecting; the change will not be resent automatically.'**
  String settingsPending(String description);

  /// No description provided for @settingsSavedNotice.
  ///
  /// In en, this message translates to:
  /// **'Change confirmed. The bridge remains off.'**
  String get settingsSavedNotice;

  /// No description provided for @settingsPendingNotice.
  ///
  /// In en, this message translates to:
  /// **'Handoff not confirmed yet. Read again after reconnecting.'**
  String get settingsPendingNotice;

  /// No description provided for @settingsSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Change not confirmed: {error} Read from the radio again before trying again.'**
  String settingsSaveFailed(String error);

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'{slot} settings'**
  String settingsTitle(String slot);

  /// No description provided for @settingsScopeHelp.
  ///
  /// In en, this message translates to:
  /// **'Each section is saved separately. Saving switches the bridge off, and it stays off afterwards.'**
  String get settingsScopeHelp;

  /// No description provided for @settingsReadAgain.
  ///
  /// In en, this message translates to:
  /// **'Read from radio again'**
  String get settingsReadAgain;

  /// No description provided for @settingsSaving.
  ///
  /// In en, this message translates to:
  /// **'Checking change…'**
  String get settingsSaving;

  /// No description provided for @settingsLoading.
  ///
  /// In en, this message translates to:
  /// **'Reading settings…'**
  String get settingsLoading;

  /// No description provided for @settingsWrongDevice.
  ///
  /// In en, this message translates to:
  /// **'This settings page is no longer connected to its radio.'**
  String get settingsWrongDevice;

  /// No description provided for @settingsWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the radio. Settings will be read again after reconnecting.'**
  String get settingsWaiting;

  /// No description provided for @settingsUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This radio does not provide settings.'**
  String get settingsUnsupported;

  /// No description provided for @settingsDeviceName.
  ///
  /// In en, this message translates to:
  /// **'Device name'**
  String get settingsDeviceName;

  /// No description provided for @settingsName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get settingsName;

  /// No description provided for @settingsByteLimit.
  ///
  /// In en, this message translates to:
  /// **'Up to {max} UTF-8 bytes'**
  String settingsByteLimit(int max);

  /// No description provided for @settingsShortName.
  ///
  /// In en, this message translates to:
  /// **'Short name'**
  String get settingsShortName;

  /// No description provided for @settingsSaveName.
  ///
  /// In en, this message translates to:
  /// **'Save names'**
  String get settingsSaveName;

  /// No description provided for @settingsChannels.
  ///
  /// In en, this message translates to:
  /// **'Channels'**
  String get settingsChannels;

  /// No description provided for @settingsChannelSlot.
  ///
  /// In en, this message translates to:
  /// **'Channel slot'**
  String get settingsChannelSlot;

  /// No description provided for @settingsChannelName.
  ///
  /// In en, this message translates to:
  /// **'Channel name'**
  String get settingsChannelName;

  /// No description provided for @settingsChannelRole.
  ///
  /// In en, this message translates to:
  /// **'Channel role'**
  String get settingsChannelRole;

  /// No description provided for @settingsRoleDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get settingsRoleDisabled;

  /// No description provided for @settingsRolePrimary.
  ///
  /// In en, this message translates to:
  /// **'Primary'**
  String get settingsRolePrimary;

  /// No description provided for @settingsRoleSecondary.
  ///
  /// In en, this message translates to:
  /// **'Secondary'**
  String get settingsRoleSecondary;

  /// No description provided for @settingsChannelEnabled.
  ///
  /// In en, this message translates to:
  /// **'Channel enabled'**
  String get settingsChannelEnabled;

  /// No description provided for @settingsChannelKey.
  ///
  /// In en, this message translates to:
  /// **'Channel key'**
  String get settingsChannelKey;

  /// No description provided for @settingsEncryption.
  ///
  /// In en, this message translates to:
  /// **'Encryption'**
  String get settingsEncryption;

  /// No description provided for @settingsEncryptionPublic.
  ///
  /// In en, this message translates to:
  /// **'Default key'**
  String get settingsEncryptionPublic;

  /// No description provided for @settingsEncryptionNone.
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get settingsEncryptionNone;

  /// No description provided for @settingsEncryptionExisting.
  ///
  /// In en, this message translates to:
  /// **'1 byte'**
  String get settingsEncryptionExisting;

  /// No description provided for @settingsEncryption128.
  ///
  /// In en, this message translates to:
  /// **'128 bit'**
  String get settingsEncryption128;

  /// No description provided for @settingsEncryption256.
  ///
  /// In en, this message translates to:
  /// **'256 bit'**
  String get settingsEncryption256;

  /// No description provided for @settingsKeyHelp.
  ///
  /// In en, this message translates to:
  /// **'Copy keys unchanged between radios, or generate a new one.'**
  String get settingsKeyHelp;

  /// No description provided for @settingsKeyNeedsSave.
  ///
  /// In en, this message translates to:
  /// **'New key ready. Use “Save channel” to send it to the radio.'**
  String get settingsKeyNeedsSave;

  /// No description provided for @settingsHideKey.
  ///
  /// In en, this message translates to:
  /// **'Hide key'**
  String get settingsHideKey;

  /// No description provided for @settingsShowKey.
  ///
  /// In en, this message translates to:
  /// **'Show key'**
  String get settingsShowKey;

  /// No description provided for @settingsGenerateKey.
  ///
  /// In en, this message translates to:
  /// **'Generate new key'**
  String get settingsGenerateKey;

  /// No description provided for @settingsSaveChannel.
  ///
  /// In en, this message translates to:
  /// **'Save channel'**
  String get settingsSaveChannel;

  /// No description provided for @settingsInvalidKey.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid key.'**
  String get settingsInvalidKey;

  /// No description provided for @settingsKeyLength.
  ///
  /// In en, this message translates to:
  /// **'The key must match the selected encryption.'**
  String get settingsKeyLength;

  /// No description provided for @settingsKey128Required.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid 128-bit key.'**
  String get settingsKey128Required;

  /// No description provided for @settingsLoRa.
  ///
  /// In en, this message translates to:
  /// **'LoRa radio settings'**
  String get settingsLoRa;

  /// No description provided for @settingsRegion.
  ///
  /// In en, this message translates to:
  /// **'Region'**
  String get settingsRegion;

  /// No description provided for @settingsUsePreset.
  ///
  /// In en, this message translates to:
  /// **'Use modem preset'**
  String get settingsUsePreset;

  /// No description provided for @settingsPreset.
  ///
  /// In en, this message translates to:
  /// **'Modem preset'**
  String get settingsPreset;

  /// No description provided for @settingsFrequency.
  ///
  /// In en, this message translates to:
  /// **'Frequency (MHz)'**
  String get settingsFrequency;

  /// No description provided for @settingsBandwidth.
  ///
  /// In en, this message translates to:
  /// **'Bandwidth (kHz)'**
  String get settingsBandwidth;

  /// No description provided for @settingsBandwidthValues.
  ///
  /// In en, this message translates to:
  /// **'Valid: 20 / 31.25 / 62.5 / 125 / 203.125 / 250 / 406.25 / 500 / 812.5 / 1625'**
  String get settingsBandwidthValues;

  /// No description provided for @settingsSpreadingFactor.
  ///
  /// In en, this message translates to:
  /// **'Spreading factor'**
  String get settingsSpreadingFactor;

  /// No description provided for @settingsCodingRate.
  ///
  /// In en, this message translates to:
  /// **'Coding rate · denominator of 4/…'**
  String get settingsCodingRate;

  /// No description provided for @settingsTxPower.
  ///
  /// In en, this message translates to:
  /// **'Transmit power (dBm)'**
  String get settingsTxPower;

  /// No description provided for @settingsFrequencySlot.
  ///
  /// In en, this message translates to:
  /// **'Frequency slot'**
  String get settingsFrequencySlot;

  /// No description provided for @settingsHopLimit.
  ///
  /// In en, this message translates to:
  /// **'Hop limit'**
  String get settingsHopLimit;

  /// No description provided for @settingsTxEnabled.
  ///
  /// In en, this message translates to:
  /// **'Radio transmission enabled'**
  String get settingsTxEnabled;

  /// No description provided for @settingsSaveLoRa.
  ///
  /// In en, this message translates to:
  /// **'Save LoRa'**
  String get settingsSaveLoRa;

  /// No description provided for @settingsUnknownOption.
  ///
  /// In en, this message translates to:
  /// **'Unknown ({value})'**
  String settingsUnknownOption(int value);

  /// No description provided for @settingsSelectOption.
  ///
  /// In en, this message translates to:
  /// **'Choose an option.'**
  String get settingsSelectOption;

  /// No description provided for @settingsPublicKeys.
  ///
  /// In en, this message translates to:
  /// **'Public keys'**
  String get settingsPublicKeys;

  /// No description provided for @settingsOwnPublicKey.
  ///
  /// In en, this message translates to:
  /// **'Own public key'**
  String get settingsOwnPublicKey;

  /// No description provided for @settingsNotReported.
  ///
  /// In en, this message translates to:
  /// **'Not reported.'**
  String get settingsNotReported;

  /// No description provided for @settingsAdminKeys.
  ///
  /// In en, this message translates to:
  /// **'Admin public keys'**
  String get settingsAdminKeys;

  /// No description provided for @settingsAdminHelp.
  ///
  /// In en, this message translates to:
  /// **'Up to three 256-bit admin public keys. An empty field removes that entry.'**
  String get settingsAdminHelp;

  /// No description provided for @settingsHideAdmins.
  ///
  /// In en, this message translates to:
  /// **'Hide admin keys'**
  String get settingsHideAdmins;

  /// No description provided for @settingsShowAdmins.
  ///
  /// In en, this message translates to:
  /// **'Show admin keys'**
  String get settingsShowAdmins;

  /// No description provided for @settingsAdminKey.
  ///
  /// In en, this message translates to:
  /// **'Admin {number}'**
  String settingsAdminKey(int number);

  /// No description provided for @settingsAdminKeyInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid 256-bit admin public key.'**
  String get settingsAdminKeyInvalid;

  /// No description provided for @settingsSaveAdmins.
  ///
  /// In en, this message translates to:
  /// **'Save admin keys'**
  String get settingsSaveAdmins;

  /// No description provided for @settingsDuplicateAdmins.
  ///
  /// In en, this message translates to:
  /// **'Admin keys must be unique.'**
  String get settingsDuplicateAdmins;

  /// No description provided for @settingsNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a name.'**
  String get settingsNameRequired;

  /// No description provided for @settingsControlCharacters.
  ///
  /// In en, this message translates to:
  /// **'Control characters are not allowed.'**
  String get settingsControlCharacters;

  /// No description provided for @settingsNameTooLong.
  ///
  /// In en, this message translates to:
  /// **'No more than {max} UTF-8 bytes allowed.'**
  String settingsNameTooLong(int max);

  /// No description provided for @settingsIntegerRange.
  ///
  /// In en, this message translates to:
  /// **'Enter a whole number between {min} and {max}.'**
  String settingsIntegerRange(String min, String max);

  /// No description provided for @settingsNumberRange.
  ///
  /// In en, this message translates to:
  /// **'Enter a value between {min} and {max}.'**
  String settingsNumberRange(String min, String max);

  /// No description provided for @mapTilesError.
  ///
  /// In en, this message translates to:
  /// **'Map tiles could not be loaded. Check your internet connection.'**
  String get mapTilesError;

  /// No description provided for @mapUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The map is currently unavailable.'**
  String get mapUnavailable;

  /// No description provided for @mapNoPositions.
  ///
  /// In en, this message translates to:
  /// **'No positions yet'**
  String get mapNoPositions;

  /// No description provided for @mapNoPositionsDescription.
  ///
  /// In en, this message translates to:
  /// **'Nodes appear here once your radio knows their GPS or fixed position.'**
  String get mapNoPositionsDescription;

  /// No description provided for @mapIphoneOnly.
  ///
  /// In en, this message translates to:
  /// **'Maps are unavailable on this device.'**
  String get mapIphoneOnly;

  /// No description provided for @mapStandard.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get mapStandard;

  /// No description provided for @mapSatellite.
  ///
  /// In en, this message translates to:
  /// **'Satellite'**
  String get mapSatellite;

  /// No description provided for @mapFitAll.
  ///
  /// In en, this message translates to:
  /// **'Show all nodes'**
  String get mapFitAll;

  /// No description provided for @mapNodeCount.
  ///
  /// In en, this message translates to:
  /// **'{slot} · {count, plural, one {1 node} other {{count} nodes}}'**
  String mapNodeCount(String slot, int count);

  /// No description provided for @settingsPublicKeyHelp.
  ///
  /// In en, this message translates to:
  /// **'Default and 1-byte keys are publicly known.'**
  String get settingsPublicKeyHelp;

  /// No description provided for @settingsMeshCoreEncryption.
  ///
  /// In en, this message translates to:
  /// **'AES · 128 bit'**
  String get settingsMeshCoreEncryption;

  /// No description provided for @settingsCommunityPreset.
  ///
  /// In en, this message translates to:
  /// **'Community radio preset'**
  String get settingsCommunityPreset;

  /// No description provided for @settingsCustomPreset.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get settingsCustomPreset;

  /// No description provided for @settingsPresetSearch.
  ///
  /// In en, this message translates to:
  /// **'Search radio presets'**
  String get settingsPresetSearch;

  /// No description provided for @settingsNoPresetMatches.
  ///
  /// In en, this message translates to:
  /// **'No matching radio presets.'**
  String get settingsNoPresetMatches;

  /// No description provided for @settingsCommunityPresetHelp.
  ///
  /// In en, this message translates to:
  /// **'A radio preset fills in frequency, bandwidth, spreading factor and coding rate. Use “Save LoRa” to send these values to the radio.'**
  String get settingsCommunityPresetHelp;

  /// No description provided for @settingsPresetParameters.
  ///
  /// In en, this message translates to:
  /// **'{frequency} MHz · {bandwidth} kHz · SF {sf} · CR 4/{cr}'**
  String settingsPresetParameters(
    String frequency,
    String bandwidth,
    String sf,
    String cr,
  );

  /// No description provided for @settingsClosePresetPicker.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get settingsClosePresetPicker;

  /// No description provided for @settingsPresetUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This radio preset requires newer firmware with configurable path hash length.'**
  String get settingsPresetUnsupported;

  /// No description provided for @chatUnreadCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No unread messages} =1{1 unread message} other{{count} unread messages}}'**
  String chatUnreadCount(int count);

  /// No description provided for @chatNewMessage.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get chatNewMessage;

  /// No description provided for @runtimeUnexpectedError.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get runtimeUnexpectedError;

  /// No description provided for @runtimeDeviceUnreachable.
  ///
  /// In en, this message translates to:
  /// **'The radio is out of reach. Check that it is switched on and nearby.'**
  String get runtimeDeviceUnreachable;

  /// No description provided for @runtimeBluetoothPairingFailed.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth pairing could not be completed. Reconnect and check the PIN on the radio.'**
  String get runtimeBluetoothPairingFailed;

  /// No description provided for @runtimeBluetoothFailed.
  ///
  /// In en, this message translates to:
  /// **'The Bluetooth connection could not be established or maintained. Please reconnect.'**
  String get runtimeBluetoothFailed;

  /// No description provided for @runtimeRequestTimedOut.
  ///
  /// In en, this message translates to:
  /// **'The response took too long. Please try again.'**
  String get runtimeRequestTimedOut;

  /// No description provided for @runtimeRecipientUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Delivery was not confirmed. The recipient may be out of reach.'**
  String get runtimeRecipientUnreachable;

  /// No description provided for @runtimeMessageEncryptionFailed.
  ///
  /// In en, this message translates to:
  /// **'The message could not be encrypted. Check the recipient’s keys.'**
  String get runtimeMessageEncryptionFailed;

  /// No description provided for @runtimeRadioSendWait.
  ///
  /// In en, this message translates to:
  /// **'The radio needs to wait before sending again. Please try later.'**
  String get runtimeRadioSendWait;

  /// No description provided for @runtimeMessageRejected.
  ///
  /// In en, this message translates to:
  /// **'The radio could not deliver the message.'**
  String get runtimeMessageRejected;

  /// No description provided for @runtimeCommandRejected.
  ///
  /// In en, this message translates to:
  /// **'The radio rejected the request. Please check the settings.'**
  String get runtimeCommandRejected;

  /// No description provided for @runtimeBluetoothServiceIncomplete.
  ///
  /// In en, this message translates to:
  /// **'The radio does not provide all required Bluetooth features. Check its firmware and the selected protocol.'**
  String get runtimeBluetoothServiceIncomplete;

  /// No description provided for @runtimeBackgroundUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Background forwarding is currently unavailable. Open MeshEver and try again.'**
  String get runtimeBackgroundUnavailable;

  /// No description provided for @chatReplyAction.
  ///
  /// In en, this message translates to:
  /// **'Reply'**
  String get chatReplyAction;

  /// No description provided for @chatRetryAction.
  ///
  /// In en, this message translates to:
  /// **'Send again'**
  String get chatRetryAction;

  /// No description provided for @chatCancelReply.
  ///
  /// In en, this message translates to:
  /// **'Cancel reply'**
  String get chatCancelReply;

  /// No description provided for @chatReplyingTo.
  ///
  /// In en, this message translates to:
  /// **'Reply to {name}'**
  String chatReplyingTo(String name);

  /// No description provided for @chatOriginalUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Original message unavailable'**
  String get chatOriginalUnavailable;

  /// No description provided for @runtimeSendUnconfirmedNoDetails.
  ///
  /// In en, this message translates to:
  /// **'Send not confirmed. The message may already have been handed off. It will not be resent automatically.'**
  String get runtimeSendUnconfirmedNoDetails;

  /// No description provided for @runtimeReplyInvalid.
  ///
  /// In en, this message translates to:
  /// **'The reply could not be linked to a message. Please select the message again.'**
  String get runtimeReplyInvalid;

  /// No description provided for @mapPhoneLocation.
  ///
  /// In en, this message translates to:
  /// **'My location'**
  String get mapPhoneLocation;

  /// No description provided for @mapPhoneLocationApproximate.
  ///
  /// In en, this message translates to:
  /// **'My location (approximate)'**
  String get mapPhoneLocationApproximate;

  /// No description provided for @mapLocatePhone.
  ///
  /// In en, this message translates to:
  /// **'Show my phone location'**
  String get mapLocatePhone;

  /// No description provided for @chatSending.
  ///
  /// In en, this message translates to:
  /// **'Sending…'**
  String get chatSending;

  /// No description provided for @chatSendFailed.
  ///
  /// In en, this message translates to:
  /// **'Sending failed'**
  String get chatSendFailed;

  /// No description provided for @chatChannelSent.
  ///
  /// In en, this message translates to:
  /// **'Sent · Channel messages have no delivery receipt'**
  String get chatChannelSent;

  /// No description provided for @chatHeardRepeats.
  ///
  /// In en, this message translates to:
  /// **'Heard back on the mesh ({count}×)'**
  String chatHeardRepeats(int count);

  /// No description provided for @runtimeMeshCoreChannelAccepted.
  ///
  /// In en, this message translates to:
  /// **'Accepted by the radio; channel messages have no recipient acknowledgement.'**
  String get runtimeMeshCoreChannelAccepted;

  /// No description provided for @runtimeMeshCoreDirectAccepted.
  ///
  /// In en, this message translates to:
  /// **'Accepted by the radio; waiting for recipient acknowledgement.'**
  String get runtimeMeshCoreDirectAccepted;

  /// No description provided for @homeCancelConnection.
  ///
  /// In en, this message translates to:
  /// **'Cancel connection attempt'**
  String get homeCancelConnection;

  /// No description provided for @settingsMoreDevice.
  ///
  /// In en, this message translates to:
  /// **'More device settings'**
  String get settingsMoreDevice;

  /// No description provided for @settingsModuleGroups.
  ///
  /// In en, this message translates to:
  /// **'Module settings'**
  String get settingsModuleGroups;

  /// No description provided for @settingsGroupHelp.
  ///
  /// In en, this message translates to:
  /// **'Values are read directly from the device. Available fields depend on firmware and hardware. Changes may restart the device or disconnect Bluetooth.'**
  String get settingsGroupHelp;

  /// No description provided for @settingsSaveGroup.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get settingsSaveGroup;

  /// No description provided for @settingsNoChanges.
  ///
  /// In en, this message translates to:
  /// **'No changes'**
  String get settingsNoChanges;

  /// No description provided for @settingsAddEntry.
  ///
  /// In en, this message translates to:
  /// **'Add entry'**
  String get settingsAddEntry;

  /// No description provided for @settingsRemoveEntry.
  ///
  /// In en, this message translates to:
  /// **'Remove entry'**
  String get settingsRemoveEntry;

  /// No description provided for @settingsListHelp.
  ///
  /// In en, this message translates to:
  /// **'One value per line'**
  String get settingsListHelp;

  /// No description provided for @settingsFieldReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Read only'**
  String get settingsFieldReadOnly;

  /// No description provided for @settingsInvalidValue.
  ///
  /// In en, this message translates to:
  /// **'Invalid value'**
  String get settingsInvalidValue;

  /// No description provided for @settingsGroupUser.
  ///
  /// In en, this message translates to:
  /// **'User and device identity'**
  String get settingsGroupUser;

  /// No description provided for @settingsGroupDevice.
  ///
  /// In en, this message translates to:
  /// **'Device and role'**
  String get settingsGroupDevice;

  /// No description provided for @settingsGroupPosition.
  ///
  /// In en, this message translates to:
  /// **'Position and GPS'**
  String get settingsGroupPosition;

  /// No description provided for @settingsGroupPower.
  ///
  /// In en, this message translates to:
  /// **'Power and power saving'**
  String get settingsGroupPower;

  /// No description provided for @settingsGroupNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network and Wi-Fi'**
  String get settingsGroupNetwork;

  /// No description provided for @settingsGroupDisplay.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get settingsGroupDisplay;

  /// No description provided for @settingsGroupLoRa.
  ///
  /// In en, this message translates to:
  /// **'LoRa and radio'**
  String get settingsGroupLoRa;

  /// No description provided for @settingsGroupBluetooth.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth'**
  String get settingsGroupBluetooth;

  /// No description provided for @settingsGroupSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get settingsGroupSecurity;

  /// No description provided for @settingsGroupDeviceUi.
  ///
  /// In en, this message translates to:
  /// **'Device interface'**
  String get settingsGroupDeviceUi;

  /// No description provided for @settingsGroupMqtt.
  ///
  /// In en, this message translates to:
  /// **'MQTT'**
  String get settingsGroupMqtt;

  /// No description provided for @settingsGroupSerial.
  ///
  /// In en, this message translates to:
  /// **'Serial interface'**
  String get settingsGroupSerial;

  /// No description provided for @settingsGroupNotification.
  ///
  /// In en, this message translates to:
  /// **'External notification'**
  String get settingsGroupNotification;

  /// No description provided for @settingsGroupStoreForward.
  ///
  /// In en, this message translates to:
  /// **'Store & Forward'**
  String get settingsGroupStoreForward;

  /// No description provided for @settingsGroupRangeTest.
  ///
  /// In en, this message translates to:
  /// **'Range test'**
  String get settingsGroupRangeTest;

  /// No description provided for @settingsGroupTelemetry.
  ///
  /// In en, this message translates to:
  /// **'Telemetry and sensors'**
  String get settingsGroupTelemetry;

  /// No description provided for @settingsGroupCannedMessages.
  ///
  /// In en, this message translates to:
  /// **'Canned messages'**
  String get settingsGroupCannedMessages;

  /// No description provided for @settingsGroupAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get settingsGroupAudio;

  /// No description provided for @settingsGroupRemoteHardware.
  ///
  /// In en, this message translates to:
  /// **'Hardware pins'**
  String get settingsGroupRemoteHardware;

  /// No description provided for @settingsGroupNeighborInfo.
  ///
  /// In en, this message translates to:
  /// **'Neighbor information'**
  String get settingsGroupNeighborInfo;

  /// No description provided for @settingsGroupAmbientLighting.
  ///
  /// In en, this message translates to:
  /// **'Lighting'**
  String get settingsGroupAmbientLighting;

  /// No description provided for @settingsGroupDetectionSensor.
  ///
  /// In en, this message translates to:
  /// **'Detection sensor'**
  String get settingsGroupDetectionSensor;

  /// No description provided for @settingsGroupPaxcounter.
  ///
  /// In en, this message translates to:
  /// **'Paxcounter'**
  String get settingsGroupPaxcounter;

  /// No description provided for @settingsGroupStatusMessage.
  ///
  /// In en, this message translates to:
  /// **'Status message'**
  String get settingsGroupStatusMessage;

  /// No description provided for @settingsGroupTrafficManagement.
  ///
  /// In en, this message translates to:
  /// **'Traffic management'**
  String get settingsGroupTrafficManagement;

  /// No description provided for @settingsGroupTak.
  ///
  /// In en, this message translates to:
  /// **'TAK'**
  String get settingsGroupTak;

  /// No description provided for @settingsGroupMeshBeacon.
  ///
  /// In en, this message translates to:
  /// **'Mesh beacon'**
  String get settingsGroupMeshBeacon;

  /// No description provided for @settingsGroupRingtone.
  ///
  /// In en, this message translates to:
  /// **'Ringtone'**
  String get settingsGroupRingtone;

  /// No description provided for @settingsGroupOtherParams.
  ///
  /// In en, this message translates to:
  /// **'Contacts, privacy and acknowledgements'**
  String get settingsGroupOtherParams;

  /// No description provided for @settingsGroupTuning.
  ///
  /// In en, this message translates to:
  /// **'Radio timing'**
  String get settingsGroupTuning;

  /// No description provided for @settingsGroupAutoAdd.
  ///
  /// In en, this message translates to:
  /// **'Automatic contacts'**
  String get settingsGroupAutoAdd;

  /// No description provided for @settingsGroupCustom.
  ///
  /// In en, this message translates to:
  /// **'Device and sensor options'**
  String get settingsGroupCustom;

  /// No description provided for @settingsGroupRepeater.
  ///
  /// In en, this message translates to:
  /// **'Repeater mode'**
  String get settingsGroupRepeater;

  /// No description provided for @settingsGroupScope.
  ///
  /// In en, this message translates to:
  /// **'Flood scope'**
  String get settingsGroupScope;

  /// No description provided for @settingsGroupPin.
  ///
  /// In en, this message translates to:
  /// **'Change Bluetooth PIN'**
  String get settingsGroupPin;

  /// No description provided for @settingsPinUnverified.
  ///
  /// In en, this message translates to:
  /// **'Firmware acknowledges the PIN command. The new PIN can only be checked when pairing again.'**
  String get settingsPinUnverified;

  /// No description provided for @chatAckTimeout.
  ///
  /// In en, this message translates to:
  /// **'No recipient acknowledgement'**
  String get chatAckTimeout;

  /// No description provided for @chatWaitingAck.
  ///
  /// In en, this message translates to:
  /// **'Waiting for recipient acknowledgement'**
  String get chatWaitingAck;

  /// No description provided for @settingsDiscardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard changes?'**
  String get settingsDiscardTitle;

  /// No description provided for @settingsDiscardBody.
  ///
  /// In en, this message translates to:
  /// **'These changes have not been sent to the radio yet.'**
  String get settingsDiscardBody;

  /// No description provided for @settingsDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get settingsDiscard;

  /// No description provided for @settingsKeepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get settingsKeepEditing;

  /// No description provided for @settingsFirmwareUnsupported.
  ///
  /// In en, this message translates to:
  /// **'The connected firmware does not expose these settings.'**
  String get settingsFirmwareUnsupported;

  /// No description provided for @nodeDetailsResetPath.
  ///
  /// In en, this message translates to:
  /// **'Reset radio path'**
  String get nodeDetailsResetPath;

  /// No description provided for @nodeDetailsResetPathDescription.
  ///
  /// In en, this message translates to:
  /// **'The next direct message will discover its radio path again. The contact is kept.'**
  String get nodeDetailsResetPathDescription;

  /// No description provided for @nodeDetailsResetPathSuccess.
  ///
  /// In en, this message translates to:
  /// **'Radio path reset and verified on the device.'**
  String get nodeDetailsResetPathSuccess;

  /// No description provided for @nodeDetailsResetPathFailed.
  ///
  /// In en, this message translates to:
  /// **'Reset not confirmed. Reload before trying again. {error}'**
  String nodeDetailsResetPathFailed(String error);

  /// No description provided for @runtimeMeshcoreContactsFull.
  ///
  /// In en, this message translates to:
  /// **'The MeshCore device contact storage is full. New contacts were not added.'**
  String get runtimeMeshcoreContactsFull;

  /// No description provided for @runtimeMeshcoreContactPathUnverified.
  ///
  /// In en, this message translates to:
  /// **'The contact path was not confirmed. Reload the contact.'**
  String get runtimeMeshcoreContactPathUnverified;

  /// No description provided for @runtimeContactPathUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This device does not support resetting contact paths.'**
  String get runtimeContactPathUnsupported;

  /// No description provided for @settingsHelp.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get settingsHelp;

  /// No description provided for @settingsRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get settingsRefresh;

  /// No description provided for @settingsClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get settingsClose;

  /// No description provided for @settingsGroupMessageTexts.
  ///
  /// In en, this message translates to:
  /// **'Message texts'**
  String get settingsGroupMessageTexts;

  /// No description provided for @settingsAdditionalOptions.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get settingsAdditionalOptions;

  /// No description provided for @settingsDeviceGroups.
  ///
  /// In en, this message translates to:
  /// **'Device settings'**
  String get settingsDeviceGroups;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
