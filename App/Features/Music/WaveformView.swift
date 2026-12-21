import SwiftUI

/// Decorative bars. They do not analyze sound: they move while music plays
/// and rest when it is paused or Reduce Motion is on.
struct WaveformView: View {
    var playing: Bool
    var tint: Color = Tokens.orange
    var height: CGFloat = 26
    var barWidth: CGFloat = 3.5
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let rest: [CGFloat] = [0.35, 0.7, 1.0, 0.6, 0.3]
    private let speeds: [Double] = [2.1, 2.9, 1.7, 3.3, 2.5]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: !playing || reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: barWidth * 0.6) {
                ForEach(0..<5, id: \.self) { i in
                    let moving = playing && !reduceMotion
                    let factor = moving ? 0.35 + 0.65 * abs(sin(t * speeds[i] + Double(i))) : rest[i]
                    Capsule()
                        .fill(tint)
                        .frame(width: barWidth, height: max(height * factor, barWidth))
                }
            }
            .frame(height: height)
        }
        .accessibilityHidden(true)
    }
}
