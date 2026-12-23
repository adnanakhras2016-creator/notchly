import SwiftUI

/// Green when on, grey when off. In right-to-left layout "on" puts the knob on the left.
struct NotchToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        let on = configuration.isOn
        Button { configuration.isOn.toggle() } label: {
            ZStack(alignment: on ? .trailing : .leading) {
                Capsule().fill(on ? Tokens.green : Tokens.controlFill)
                Circle()
                    .fill(.white)
                    .frame(width: 24, height: 24)
                    .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
                    .padding(2)
            }
            .frame(width: 54, height: 28)
            .animation(.spring(response: 0.25, dampingFraction: 0.85), value: on)
        }
        .buttonStyle(.plain)
        .accessibilityValue(Text(on ? "a11y.on" : "a11y.off"))
    }
}

/// Thin slider. The minimum sits at the leading edge, so in right-to-left it is on the right.
struct NotchSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 0
    @Environment(\.layoutDirection) private var direction

    private let knob: CGFloat = 24

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let travel = max(width - knob, 1)
            let fraction = (value - range.lowerBound) / (range.upperBound - range.lowerBound)
            let rtl = direction == .rightToLeft
            // Drawn left to right on screen; in right-to-left the minimum sits on the right.
            ZStack(alignment: rtl ? .trailing : .leading) {
                Capsule().fill(Color.white.opacity(0.22)).frame(height: 4)
                Capsule().fill(Tokens.blue).frame(width: fraction * travel + knob / 2, height: 4)
                Circle()
                    .fill(.white)
                    .frame(width: knob, height: knob)
                    .shadow(color: .black.opacity(0.3), radius: 3, y: 1)
                    .offset(x: (rtl ? -1 : 1) * fraction * travel)
            }
            .environment(\.layoutDirection, .leftToRight)
            .animation(.easeOut(duration: 0.12), value: value)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .highPriorityGesture(DragGesture(minimumDistance: 0).onChanged { drag in
                update(travel: travel, width: width, locationX: drag.location.x)
            })
        }
        .frame(width: 190, height: 36)
        .accessibilityElement()
        .accessibilityValue(Text(verbatim: String(format: "%g", value)))
        .accessibilityAdjustableAction { direction in
            let delta = step > 0 ? step : (range.upperBound - range.lowerBound) / 10
            switch direction {
            case .increment: value = min(value + delta, range.upperBound)
            case .decrement: value = max(value - delta, range.lowerBound)
            @unknown default: break
            }
        }
    }

    private func update(travel: CGFloat, width: CGFloat, locationX: CGFloat) {
        // Physical x to a 0...1 fraction measured from the leading edge.
        var f = (locationX - knob / 2) / travel
        if direction == .rightToLeft { f = (width - locationX - knob / 2) / travel }
        f = min(max(f, 0), 1)
        var v = range.lowerBound + f * (range.upperBound - range.lowerBound)
        if step > 0 { v = (v / step).rounded() * step }
        value = min(max(v, range.lowerBound), range.upperBound)
    }
}

struct PillOption<Value: Hashable> {
    let value: Value
    let title: LocalizedStringKey
}

/// Menu that looks like a small pill with up/down chevrons.
struct PillPicker<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [PillOption<Value>]

    var body: some View {
        Menu {
            ForEach(options.indices, id: \.self) { index in
                let option = options[index]
                Button {
                    selection = option.value
                } label: {
                    if option.value == selection {
                        Label(option.title, systemImage: "checkmark")
                    } else {
                        Text(option.title)
                    }
                }
            }
        } label: {
            HStack(spacing: 8) {
                Text(options.first { $0.value == selection }?.title ?? "")
                    .font(.system(size: 13))
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(Tokens.secondaryText)
            }
            .foregroundStyle(Tokens.text)
            .padding(.horizontal, 12)
            .frame(height: 30)
            .background(Capsule().fill(Tokens.controlFill))
            .contentShape(Capsule())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
    }
}

enum PillButtonKind { case normal, primary, destructive }

struct PillButton: View {
    let title: LocalizedStringKey
    var kind: PillButtonKind = .normal
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(kind == .destructive ? Color(hex: 0xFF7A70) : Tokens.text)
                .padding(.horizontal, 16)
                .frame(height: 30)
                .background(Capsule().fill(kind == .primary ? Color(hex: 0x1E6FE0) : Tokens.controlFill))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
