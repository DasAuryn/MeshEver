import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  // BLE restoration can launch the process without creating a UI scene. Keep
  // one engine alive independently of the window so the same Dart radio
  // sessions handle restored Bluetooth events and the subsequently opened UI.
  lazy var flutterEngine = FlutterEngine(
    name: "meshever",
    project: nil,
    allowHeadlessExecution: true
  )

  private(set) var chatNotifications: ChatNotifications?

  private var phoneLocation: PhoneLocation?

  private var backgroundChannel: FlutterMethodChannel?
  private var backgroundLease: BackgroundLease?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    flutterEngine.run()
    GeneratedPluginRegistrant.register(with: flutterEngine)
    if let registrar = flutterEngine.registrar(forPlugin: "MeshEverNodeMap") {
      registrar.register(
        NodeMapViewFactory(messenger: registrar.messenger()),
        withId: "app.meshever/node_map",
        gestureRecognizersBlockingPolicy: FlutterPlatformViewGestureRecognizersBlockingPolicyWaitUntilTouchesEnded
      )
    }
    configureBackgroundChannel()
    let launched = super.application(application, didFinishLaunchingWithOptions: launchOptions)
    chatNotifications = ChatNotifications(messenger: flutterEngine.binaryMessenger)
    phoneLocation = PhoneLocation(messenger: flutterEngine.binaryMessenger)
    return launched
  }

  private func configureBackgroundChannel() {
    let channel = FlutterMethodChannel(
      name: "app.meshever/background",
      binaryMessenger: flutterEngine.binaryMessenger
    )
    backgroundChannel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(false)
        return
      }
      switch call.method {
      case "begin":
        result(self.beginBackgroundExecution())
      case "end":
        self.endBackgroundExecution()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func beginBackgroundExecution() -> Bool {
    if backgroundLease != nil { return true }
    let lease = BackgroundLease()
    backgroundLease = lease
    lease.identifier = UIApplication.shared.beginBackgroundTask(
      withName: "MeshEver message forwarding"
    ) { [weak self, weak lease] in
      guard let self, let lease, self.backgroundLease === lease else { return }
      lease.expired = true
      self.endBackgroundExecution()
      self.backgroundChannel?.invokeMethod("expired", arguments: nil)
    }

    // UIKit can refuse the assertion or call its expiration handler while the
    // request is being made. Never retain such a task as an active lease.
    if lease.expired {
      if lease.identifier != .invalid {
        UIApplication.shared.endBackgroundTask(lease.identifier)
        lease.identifier = .invalid
      }
      return false
    }
    if lease.identifier == .invalid {
      backgroundLease = nil
      return false
    }
    return true
  }

  private func endBackgroundExecution() {
    guard let lease = backgroundLease else { return }
    backgroundLease = nil
    if lease.identifier != .invalid {
      UIApplication.shared.endBackgroundTask(lease.identifier)
      lease.identifier = .invalid
    }
  }
}

private final class BackgroundLease {
  var identifier: UIBackgroundTaskIdentifier = .invalid
  var expired = false
}
