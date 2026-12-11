import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    guard let windowScene = scene as? UIWindowScene,
      let appDelegate = UIApplication.shared.delegate as? AppDelegate
    else { return }

    let engine = appDelegate.flutterEngine
    registerSceneLifeCycle(with: engine)
    let controller = FlutterViewController(engine: engine, nibName: nil, bundle: nil)
    window = UIWindow(windowScene: windowScene)
    window?.rootViewController = controller
    window?.makeKeyAndVisible()
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    if let response = connectionOptions.notificationResponse {
      appDelegate.chatNotifications?.handleResponse(response)
    }
  }

  override func sceneDidDisconnect(_ scene: UIScene) {
    super.sceneDidDisconnect(scene)
    if let appDelegate = UIApplication.shared.delegate as? AppDelegate {
      unregisterSceneLifeCycle(with: appDelegate.flutterEngine)
      appDelegate.flutterEngine.viewController = nil
    }
    window = nil
  }
}
