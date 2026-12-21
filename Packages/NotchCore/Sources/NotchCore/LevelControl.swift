import Foundation

public enum LevelKind: String, Sendable, Equatable { case volume, brightness }

public enum MediaKey: Int, Sendable {
    case soundUp = 0, soundDown = 1, brightnessUp = 2, brightnessDown = 3, mute = 7

    public var kind: LevelKind {
        switch self {
        case .soundUp, .soundDown, .mute: .volume
        case .brightnessUp, .brightnessDown: .brightness
        }
    }
}

/// Pure rules for hardware keys: 16 steps, or 64 with ⇧⌥ held.
public enum LevelControl {
    public static func step(fine: Bool) -> Double { fine ? 1.0 / 64 : 1.0 / 16 }

    /// The new level after a key. Levels snap to the step grid, as the system does.
    public static func next(from level: Double, key: MediaKey, fine: Bool) -> Double {
        let step = step(fine: fine)
        let position = level / step
        let index: Double
        switch key {
        case .soundUp, .brightnessUp: index = (position + 1e-9).rounded(.down) + 1
        case .soundDown, .brightnessDown: index = (position - 1e-9).rounded(.up) - 1
        case .mute: return level
        }
        return min(max((index * step * 1e6).rounded() / 1e6, 0), 1)
    }

    /// Whole percent for the indicator number, as in Alerts.png.
    public static func percent(_ level: Double) -> Int { Int((min(max(level, 0), 1) * 100).rounded()) }
}
