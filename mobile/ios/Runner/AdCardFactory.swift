import GoogleMobileAds
import UIKit
import google_mobile_ads

/// Draws an ad in the library: its label, its icon and title, its text, and what it leads to. The network only counts
/// an ad in a view of its own, so Flutter cannot draw it. Colours and measures come from there: see card_look.dart.
final class AdCardFactory: NSObject, FLTNativeAdFactory {
  static let name = "ad_card"

  func createNativeAd(_ ad: NativeAd, customOptions: [AnyHashable: Any]? = nil) -> NativeAdView? {
    guard let look = customOptions.map(Look.init) else { return nil }
    let label = text(look.text("label"), look, size: "labelSize", color: "pencil")
    let title = text(ad.headline, look, size: "titleSize", color: "ink")
    let body = text(ad.body, look, size: "bodySize", color: "pencil", lines: Int(look.number("bodyLines")))
    let action = text(ad.callToAction, look, size: "actionSize", color: "pen", weight: look.weight("actionWeight"))
    action.heightAnchor.constraint(greaterThanOrEqualToConstant: look.number("action")).isActive = true

    let head = UIStackView(arrangedSubviews: [title])
    head.alignment = .center
    head.spacing = look.number("iconGap")
    head.heightAnchor.constraint(greaterThanOrEqualToConstant: look.number("icon")).isActive = true
    let icon = ad.icon?.image.map(UIImageView.init(image:))
    if let icon {
      icon.contentMode = .scaleAspectFit
      icon.widthAnchor.constraint(equalToConstant: look.number("icon")).isActive = true
      icon.heightAnchor.constraint(equalTo: icon.widthAnchor).isActive = true
      head.insertArrangedSubview(icon, at: 0)
    }

    let column = UIStackView(arrangedSubviews: [label, head, body, action])
    column.axis = .vertical
    // Only the words can be touched, not the empty room beside them.
    column.alignment = .leading
    column.spacing = look.number("gap")
    column.setCustomSpacing(0, after: body)
    column.translatesAutoresizingMaskIntoConstraints = false

    let view = NativeAdView()
    view.backgroundColor = look.color("paper")
    view.addSubview(column)
    NSLayoutConstraint.activate([
      column.topAnchor.constraint(equalTo: view.topAnchor),
      column.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      column.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor),
    ])
    view.headlineView = title
    view.bodyView = body
    view.callToActionView = action
    view.iconView = icon
    view.nativeAd = ad
    return view
  }

  /// The letters do not grow with the settings of the phone: Flutter has already made them as large as the reader wants.
  private func text(
    _ words: String?, _ look: Look, size: String, color: String, weight: UIFont.Weight = .regular, lines: Int = 1
  ) -> UILabel {
    let label = UILabel()
    label.text = words
    label.font = .systemFont(ofSize: look.number(size), weight: weight)
    label.textColor = look.color(color)
    label.numberOfLines = lines
    return label
  }
}

private struct Look {
  let options: [AnyHashable: Any]

  func text(_ name: String) -> String { options[name] as? String ?? "" }

  func number(_ name: String) -> CGFloat { CGFloat((options[name] as? NSNumber)?.doubleValue ?? 0) }

  /// UIKit names the weights that Flutter counts: 400 is regular, 600 is semibold.
  func weight(_ name: String) -> UIFont.Weight {
    switch number(name) {
    case ..<500: .regular
    case ..<600: .medium
    case ..<700: .semibold
    default: .bold
    }
  }

  func color(_ name: String) -> UIColor {
    let argb = (options[name] as? NSNumber)?.uint32Value ?? 0
    func part(_ shift: UInt32) -> CGFloat { CGFloat((argb >> shift) & 0xFF) / 255 }
    return UIColor(red: part(16), green: part(8), blue: part(0), alpha: part(24))
  }
}
