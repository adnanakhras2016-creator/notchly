import SwiftUI

/// Eight opening styles, a looping mini notch that plays the chosen one,
/// and a button that plays it on the real notch.
struct AnimationSection: View {
    @AppStorage(Preferences.Key.animationStyle) private var raw = Preferences.Default.animationStyle
    @AppStorage(Preferences.Key.animationSpeed) private var speed = Preferences.Default.animationSpeed
    private var style: NotchAnimationStyle { NotchAnimationStyle(rawValue: raw) ?? .fallback }

    var body: some View {
        SettingsSection(title: "general.section.animation") {
            VStack(spacing: 14) {
                MiniNotchPreview(style: style, speed: speed).frame(height: 96)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                    ForEach(NotchAnimationStyle.allCases) { item in
                        Button { raw = item.rawValue } label: {
                            Text(item.titleKey)
                                .font(.system(size: 13, weight: item == style ? .semibold : .regular))
                                .foregroundStyle(Tokens.text)
                                .frame(maxWidth: .infinity, minHeight: 32)
                                .background(Capsule().fill(item == style ? Tokens.blue.opacity(0.55) : Tokens.controlFill))
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(item == style ? .isSelected : [])
                    }
                }
                SliderRow(title: "general.animation.speed", value: $speed, range: 0.5...3, step: 0.1) {
                    Text(verbatim: String(format: "%.1f×", speed))
                }
                HStack {
                    Text("general.animation.hint").font(.system(size: 12)).foregroundStyle(Tokens.secondaryText)
                    Spacer(minLength: 12)
                    PillButton(title: "general.animation.try") { NotchManager.shared.previewOpenClose() }
                }
            }
            .padding(.vertical, 14)
        }
    }
}

/// A small notch that opens and closes forever with the chosen style.
private struct MiniNotchPreview: View {
    let style: NotchAnimationStyle
    let speed: Double
    @State private var open = false

    var body: some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.06))
            UnevenRoundedRectangle(bottomLeadingRadius: open ? 26 : 9, bottomTrailingRadius: open ? 26 : 9, style: .continuous)
                .fill(Color.black)
                .overlay(
                    UnevenRoundedRectangle(bottomLeadingRadius: open ? 26 : 9, bottomTrailingRadius: open ? 26 : 9, style: .continuous)
                        .stroke(Color.white.opacity(0.25), lineWidth: 1)
                )
                .frame(width: open ? 300 : 96, height: open ? 78 : 16)
                .overlay(alignment: .center) {
                    HStack(spacing: 10) {
                        ForEach(0..<4, id: \.self) { _ in Circle().fill(Color.white.opacity(0.35)).frame(width: 14, height: 14) }
                    }
                    .opacity(open ? 1 : 0)
                    .animation(.easeOut(duration: 0.18), value: open)
                }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .task(id: "\(style.rawValue)-\(speed)") {
            open = false
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                withAnimation(style.open) { open = true }
                try? await Task.sleep(for: .milliseconds(1500))
                withAnimation(style.close) { open = false }
                try? await Task.sleep(for: .milliseconds(1100))
            }
        }
        .accessibilityHidden(true)
    }
}
