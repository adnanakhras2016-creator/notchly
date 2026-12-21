import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

/// Design tokens from PROJECT.md section 5.
enum Tokens {
    static let text = Color.white
    static let secondaryText = Color(hex: 0xC3C3C8)
    static let cardFill = Color.white.opacity(0.09)
    static let cardLine = Color.white.opacity(0.08)
    static let controlFill = Color.white.opacity(0.16)
    static let divider = Color.white.opacity(0.14)
    static let orange = Color(hex: 0xFF9F0A)
    static let green = Color(hex: 0x30D158)
    static let red = Color(hex: 0xD9342B)
    static let blue = Color(hex: 0x3B94FF)
    static let cyan = Color(hex: 0x64D2FF)
    static let solidPanel = Color(hex: 0x101014)

    /// One spring for size and corner radius together.
    static let spring = Animation.spring(response: 0.42, dampingFraction: 0.88)
    static let reducedMotion = Animation.easeOut(duration: 0.15)
    static let contentFadeIn = Animation.easeOut(duration: 0.2).delay(0.1)
    static let contentFadeOut = Animation.easeIn(duration: 0.1)

    static let tabButtonSize: CGFloat = 34
    static let topBarTop: CGFloat = 7
}
