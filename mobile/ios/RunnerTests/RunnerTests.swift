import Testing
import UIKit

@MainActor
struct RunnerTests {
  /// The system fades the launch screen out over the view of Flutter. Without a background that view is black until the
  /// first picture has reached the screen, which was seen as a dark flash at the start.
  @Test(arguments: [UIUserInterfaceStyle.light, .dark])
  func theFirstViewHasTheBackgroundOfTheLaunchScreen(style: UIUserInterfaceStyle) throws {
    let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
    let view = try #require(scene.windows.first?.rootViewController?.view)
    let traits = UITraitCollection(userInterfaceStyle: style)
    let launch = try #require(UIImage(named: "LaunchBackground", in: nil, compatibleWith: traits))
    let background = try #require(view.backgroundColor?.resolvedColor(with: traits))
    #expect(pixel { launch.draw(in: $0) } == pixel { background.setFill(); UIRectFill($0) })
  }

  private func pixel(_ draw: (CGRect) -> Void) -> [UInt8] {
    var bytes = [UInt8](repeating: 0, count: 4)
    let area = CGRect(x: 0, y: 0, width: 1, height: 1)
    let context = CGContext(
      data: &bytes, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    UIGraphicsPushContext(context)
    draw(area)
    UIGraphicsPopContext()
    return bytes
  }
}
