import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    window?.rootViewController?.view.backgroundColor = launchBackground
  }

  /// The system fades the launch screen out over the view of Flutter, which is black until the first picture has
  /// reached the screen. With the background of the launch screen nothing flashes.
  private var launchBackground: UIColor {
    UIColor { traits in
      UIImage(named: "LaunchBackground", in: nil, compatibleWith: traits).map(UIColor.init(patternImage:))
        ?? .systemBackground
    }
  }
}
