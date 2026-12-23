import SwiftUI

/// The eight ways the notch can open and close. The choice is stored in
/// `Preferences.Key.animationStyle` and read each time the notch moves.
enum NotchAnimationStyle: String, CaseIterable, Identifiable {
    case smooth, bouncy, quick, soft, elastic, snappy, calm, liquid

    var id: String { rawValue }
    static let fallback = NotchAnimationStyle.smooth

    static var current: NotchAnimationStyle {
        NotchAnimationStyle(rawValue: UserDefaults.standard.string(forKey: Preferences.Key.animationStyle) ?? "") ?? .fallback
    }

    var titleKey: LocalizedStringKey { LocalizedStringKey("anim." + rawValue) }

    /// 0.5 (slow) to 3 (fast); 1 is the style as designed.
    static var speed: Double {
        let v = UserDefaults.standard.double(forKey: Preferences.Key.animationSpeed)
        return v > 0 ? min(max(v, 0.5), 3) : 1
    }

    var open: Animation { base(opening: true).speed(Self.speed) }
    var close: Animation { base(opening: false).speed(Self.speed) }

    private func base(opening: Bool) -> Animation { opening ? openBase : closeBase }

    private var openBase: Animation {
        switch self {
        case .smooth: .spring(response: 0.5, dampingFraction: 0.92)
        case .bouncy: .spring(response: 0.45, dampingFraction: 0.62)
        case .quick: .easeOut(duration: 0.16)
        case .soft: .easeInOut(duration: 0.4)
        case .elastic: .spring(response: 0.6, dampingFraction: 0.5)
        case .snappy: .snappy(duration: 0.28)
        case .calm: .easeInOut(duration: 0.65)
        case .liquid: .spring(response: 0.7, dampingFraction: 0.72, blendDuration: 0.2)
        }
    }

    /// Closing is a little quicker and never overshoots as much.
    private var closeBase: Animation {
        switch self {
        case .smooth: .spring(response: 0.42, dampingFraction: 0.95)
        case .bouncy: .spring(response: 0.4, dampingFraction: 0.8)
        case .quick: .easeIn(duration: 0.14)
        case .soft: .easeInOut(duration: 0.34)
        case .elastic: .spring(response: 0.45, dampingFraction: 0.75)
        case .snappy: .snappy(duration: 0.22)
        case .calm: .easeInOut(duration: 0.5)
        case .liquid: .spring(response: 0.55, dampingFraction: 0.85)
        }
    }
}
