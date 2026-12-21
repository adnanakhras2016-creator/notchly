import CoreGraphics

/// Geometry of the notch shape: `width` and `height` describe the body,
/// `ear` is the outward flare at the top corners, `radius` the bottom curve.
public struct NotchShapeSpec: Equatable, Sendable {
    public var width: CGFloat
    public var height: CGFloat
    public var radius: CGFloat
    public var ear: CGFloat

    public init(width: CGFloat, height: CGFloat, radius: CGFloat, ear: CGFloat) {
        self.width = width
        self.height = height
        self.radius = radius
        self.ear = ear
    }

    /// Full width including both ears.
    public var totalWidth: CGFloat { width + 2 * ear }
}

/// Sizes from PROJECT.md section 4. Pure math, no UI.
public enum NotchSizing {
    public static let virtualNotch = CGSize(width: 200, height: 34)
    public static let closedEar: CGFloat = 14
    public static let openEar: CGFloat = 20
    public static let liveSide: CGFloat = 104
    public static let wideLiveSide: CGFloat = 136
    /// One open size for every tab, so switching tabs never resizes the card.
    public static let homeSize = CGSize(width: 1220, height: 268)
    public static let tabSize = CGSize(width: 740, height: 268)
    public static let homeRadius: CGFloat = 46
    public static let tabRadius: CGFloat = 40
    public static let screenMargin: CGFloat = 80

    /// Closed and idle: the shape's full width equals the hardware notch,
    /// so it disappears into it.
    public static func closedIdle(hardware: CGSize) -> NotchShapeSpec {
        NotchShapeSpec(
            width: max(hardware.width - 2 * closedEar, 0),
            height: hardware.height,
            radius: 12,
            ear: closedEar
        )
    }

    /// Closed with a live state: the notch plus `side` points on each side.
    public static func closedLive(hardware: CGSize, side: CGFloat = liveSide) -> NotchShapeSpec {
        NotchShapeSpec(
            width: max(hardware.width + 2 * side - 2 * closedEar, 0),
            height: hardware.height,
            radius: 18,
            ear: closedEar
        )
    }

    /// Open panel. Home never exceeds the screen width minus 80 pt.
    public static func open(home: Bool, screenWidth: CGFloat) -> NotchShapeSpec {
        let size = homeSize
        let limit = max(screenWidth - screenMargin, 0)
        return NotchShapeSpec(
            width: min(size.width, limit),
            height: size.height,
            radius: homeRadius,
            ear: openEar
        )
    }
}
