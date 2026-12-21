import SwiftUI

/// Card surface: white 9% fill with an inner line of white 8%.
struct CardBackground: ViewModifier {
    var radius: CGFloat = 22

    func body(content: Content) -> some View {
        content.background {
            let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
            shape.fill(Tokens.cardFill)
            shape.strokeBorder(Tokens.cardLine, lineWidth: 1)
        }
    }
}

extension View {
    func cardBackground(radius: CGFloat = 22) -> some View { modifier(CardBackground(radius: radius)) }
}

/// Progress ring used by the usage cards on Home.
struct Ring: View {
    var progress: Double
    var tint: Color
    var lineWidth: CGFloat = 7

    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.14), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
    }
}
