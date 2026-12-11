import Foundation

enum ChatNotificationPermission {
  case undetermined, denied, allowed
}

/// Keeps permission prompting independent of the notification delivery path.
/// All callbacks run on the main queue; dependencies also support host tests.
final class ChatNotificationAuthorization {
  private let hasAttempted: () -> Bool
  private let recordAttempt: () -> Void
  private let isActive: () -> Bool
  private let read: (@escaping (ChatNotificationPermission) -> Void) -> Void
  private let request: (@escaping () -> Void) -> Void
  private let changed: (ChatNotificationPermission) -> Void
  private var started = false
  private var requesting = false
  private var revision = 0

  init(
    hasAttempted: @escaping () -> Bool,
    recordAttempt: @escaping () -> Void,
    isActive: @escaping () -> Bool,
    read: @escaping (@escaping (ChatNotificationPermission) -> Void) -> Void,
    request: @escaping (@escaping () -> Void) -> Void,
    changed: @escaping (ChatNotificationPermission) -> Void
  ) {
    self.hasAttempted = hasAttempted
    self.recordAttempt = recordAttempt
    self.isActive = isActive
    self.read = read
    self.request = request
    self.changed = changed
  }

  func initialize(_ completion: @escaping (ChatNotificationPermission) -> Void) {
    started = true
    refresh(completion)
  }

  func becameActive() {
    if started { refresh() }
  }

  func refresh(_ completion: ((ChatNotificationPermission) -> Void)? = nil) {
    revision += 1
    let current = revision
    read { [weak self] permission in
      guard let self else { return }
      if current == self.revision { self.changed(permission) }
      completion?(permission)
      guard current == self.revision, self.started else { return }
      if permission != .undetermined {
        // Existing system decisions also count as a completed first-use flow.
        self.recordAttempt()
        return
      }
      guard self.isActive(), !self.requesting, !self.hasAttempted() else { return }
      // Persist before opening the OS dialog, including denial or process loss.
      self.recordAttempt()
      self.requesting = true
      self.revision += 1
      self.request { [weak self] in
        guard let self else { return }
        self.requesting = false
        self.refresh()
      }
    }
  }
}

#if canImport(Flutter) && canImport(UIKit)
import CryptoKit
import Flutter
import UIKit
import UserNotifications

/// Local alerts for BLE traffic already received by Dart. No push registration
/// or independent background execution is created by this service.
final class ChatNotifications: NSObject, UNUserNotificationCenterDelegate {
  private let center = UNUserNotificationCenter.current()
  private let defaults = UserDefaults.standard
  private let enabledKey = "meshever.notifications.enabled"
  private let authorizationAttemptedKey = "meshever.notifications.authorizationAttempted.v1"
  private let deliveredKey = "meshever.notifications.recentIDs"
  private let identifierPrefix = "meshever.chat."
  private let channel: FlutterMethodChannel
  private var pendingOpen: [String: Any]?
  private var dartReady = false
  private var openingIDs = Set<String>()
  private var inFlightIDs = Set<String>()
  private var recentIDs: [String]
  private var automaticInitialized = false
  private var activationObservers: [NSObjectProtocol] = []
  private lazy var authorization = ChatNotificationAuthorization(
    hasAttempted: { [weak self] in
      guard let self else { return true }
      return self.defaults.bool(forKey: self.authorizationAttemptedKey)
    },
    recordAttempt: { [weak self] in
      guard let self else { return }
      self.defaults.set(true, forKey: self.authorizationAttemptedKey)
    },
    isActive: {
      let app = UIApplication.shared
      return app.connectedScenes.contains { $0.activationState == .foregroundActive } ||
        (app.connectedScenes.isEmpty && app.applicationState == .active)
    },
    read: { [weak self] completion in
      self?.center.getNotificationSettings { settings in
        DispatchQueue.main.async {
          let permission: ChatNotificationPermission
          switch settings.authorizationStatus {
          case .authorized, .provisional, .ephemeral: permission = .allowed
          case .notDetermined: permission = .undetermined
          default: permission = .denied
          }
          completion(permission)
        }
      }
    },
    request: { [weak self] completion in
      self?.center.requestAuthorization(options: [.alert, .sound]) { _, _ in
        DispatchQueue.main.async { completion() }
      }
    },
    changed: { [weak self] permission in
      guard let self else { return }
      self.channel.invokeMethod("stateChanged", arguments: self.state(permission))
    }
  )

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(
      name: "app.meshever/chat_notifications", binaryMessenger: messenger
    )
    recentIDs = UserDefaults.standard.stringArray(forKey: "meshever.notifications.recentIDs") ?? []
    super.init()
    center.delegate = self
    for name in [UIApplication.didBecomeActiveNotification, UIScene.didActivateNotification] {
      activationObservers.append(NotificationCenter.default.addObserver(
        forName: name, object: nil, queue: .main
      ) { [weak self] _ in self?.authorization.becameActive() })
    }
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { result(nil); return }
      switch call.method {
      case "initialize":
        if !self.automaticInitialized {
          self.automaticInitialized = true
          // The old in-app opt-in switch has been removed. Existing OS grants
          // now enable delivery too; authorization remains the final gate.
          self.defaults.set(true, forKey: self.enabledKey)
        }
        self.authorization.initialize { result(self.state($0)) }
      case "getState": self.getState(result)
      case "setEnabled":
        guard let enabled = call.arguments as? Bool else {
          result(FlutterError(code: "invalid_arguments", message: nil, details: nil))
          return
        }
        self.setEnabled(enabled, result: result)
      case "show": self.show(call.arguments, result: result)
      case "takePendingOpen":
        self.dartReady = true
        let target = self.pendingOpen
        self.pendingOpen = nil
        result(target)
      default: result(FlutterMethodNotImplemented)
      }
    }
  }

  deinit {
    for observer in activationObservers { NotificationCenter.default.removeObserver(observer) }
  }

  private func state(_ permission: ChatNotificationPermission) -> [String: Bool] {
    [
      "enabled": defaults.bool(forKey: enabledKey) && permission == .allowed,
      "permissionDenied": permission == .denied
    ]
  }

  private func getState(_ result: @escaping FlutterResult) {
    authorization.refresh { result(self.state($0)) }
  }

  private func setEnabled(_ enabled: Bool, result: @escaping FlutterResult) {
    if !enabled {
      defaults.set(false, forKey: enabledKey)
      // This app creates only chat notifications. Disable also clears alerts
      // already scheduled, so an in-flight Dart callback cannot leave one behind.
      center.removeAllPendingNotificationRequests()
      center.removeAllDeliveredNotifications()
      getState(result)
      return
    }
    // Kept for existing Dart callers; repeated calls cannot reopen the prompt.
    defaults.set(true, forKey: enabledKey)
    authorization.initialize { result(self.state($0)) }
  }

  private func show(_ arguments: Any?, result: @escaping FlutterResult) {
    guard defaults.bool(forKey: enabledKey) else { result(nil); return }
    guard let arguments = arguments as? [String: Any],
      let messageID = arguments["id"] as? String,
      let text = arguments["text"] as? String,
      let sender = arguments["sender"] as? String,
      let radioName = arguments["radioName"] as? String,
      let target = arguments["target"] as? [String: Any],
      target["deviceId"] is String, target["protocol"] is String,
      target["channel"] is NSNumber
    else {
      result(FlutterError(code: "invalid_arguments", message: nil, details: nil))
      return
    }
    let digest = SHA256.hash(data: Data(messageID.utf8))
      .map { String(format: "%02x", $0) }.joined()
    let identifier = identifierPrefix + digest
    guard !recentIDs.contains(identifier), !inFlightIDs.contains(identifier) else {
      result(nil)
      return
    }
    inFlightIDs.insert(identifier)
    let content = UNMutableNotificationContent()
    content.title = NSLocalizedString("notification.new_message", comment: "Incoming mesh chat")
    content.subtitle = "\(sender) · \(radioName)"
    content.body = text
    content.sound = .default
    content.userInfo = target
    let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
    center.add(request) { [weak self] error in
      DispatchQueue.main.async {
        guard let self else { result(nil); return }
        self.inFlightIDs.remove(identifier)
        if error != nil {
          result(FlutterError(code: "notification_failed", message: nil, details: nil))
          return
        }
        self.recentIDs.append(identifier)
        self.recentIDs = Array(self.recentIDs.suffix(1000))
        self.defaults.set(self.recentIDs, forKey: self.deliveredKey)
        if !self.defaults.bool(forKey: self.enabledKey) {
          self.center.removePendingNotificationRequests(withIdentifiers: [identifier])
          self.center.removeDeliveredNotifications(withIdentifiers: [identifier])
        }
        result(nil)
      }
    }
  }

  func handleResponse(_ response: UNNotificationResponse) {
    guard response.actionIdentifier == UNNotificationDefaultActionIdentifier,
      response.notification.request.identifier.hasPrefix(identifierPrefix),
      openingIDs.insert(response.notification.request.identifier).inserted
    else { return }
    let target = response.notification.request.content.userInfo
    guard let protocolName = target["protocol"] as? String,
      let deviceID = target["deviceId"] as? String,
      let channelIndex = target["channel"] as? NSNumber
    else { return }
    var payload: [String: Any] = [
      "protocol": protocolName, "deviceId": deviceID, "channel": channelIndex
    ]
    if let peerID = target["peerId"] as? String { payload["peerId"] = peerID }
    if let peerName = target["peerName"] as? String { payload["peerName"] = peerName }
    if dartReady {
      channel.invokeMethod("opened", arguments: payload)
    } else {
      pendingOpen = payload
    }
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    guard defaults.bool(forKey: enabledKey),
      notification.request.identifier.hasPrefix(identifierPrefix)
    else { completionHandler([]); return }
    if #available(iOS 14.0, *) {
      completionHandler([.banner, .list, .sound])
    } else {
      completionHandler([.alert, .sound])
    }
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    DispatchQueue.main.async { [weak self] in
      self?.handleResponse(response)
      completionHandler()
    }
  }
}
#endif
