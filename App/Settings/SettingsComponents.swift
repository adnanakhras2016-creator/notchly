import SwiftUI

/// Small grey heading above a group.
struct SettingsSection<Content: View>: View {
    var title: LocalizedStringKey?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Tokens.secondaryText)
                    .padding(.horizontal, 4)
            }
            VStack(spacing: 0) { content }
                .padding(.horizontal, 16)
                .cardBackground(radius: 20)
        }
    }
}

struct RowDivider: View {
    var body: some View { Rectangle().fill(Tokens.cardLine).frame(height: 1) }
}

/// Title (and optional subtitle) on the leading side, a control on the trailing side.
struct SettingsRow<Trailing: View>: View {
    let title: LocalizedStringKey
    var subtitle: LocalizedStringKey?
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 14)).foregroundStyle(Tokens.text)
                if let subtitle {
                    Text(subtitle).font(.system(size: 12)).foregroundStyle(Tokens.secondaryText)
                }
            }
            Spacer(minLength: 12)
            trailing
        }
        .padding(.vertical, 10)
        .frame(minHeight: 48)
        .accessibilityElement(children: .contain)
    }
}

struct ToggleRow: View {
    let title: LocalizedStringKey
    var subtitle: LocalizedStringKey?
    @Binding var isOn: Bool

    var body: some View {
        SettingsRow(title: title, subtitle: subtitle) {
            Toggle(isOn: $isOn) { Text(title) }
                .labelsHidden()
                .toggleStyle(NotchToggleStyle())
                .accessibilityLabel(Text(title))
        }
    }
}

/// Slider row: control first, value to its left, as drawn.
struct SliderRow<Value: View>: View {
    let title: LocalizedStringKey
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 0
    @ViewBuilder var valueLabel: Value

    var body: some View {
        SettingsRow(title: title) {
            HStack(spacing: 14) {
                NotchSlider(value: $value, range: range, step: step)
                    .accessibilityLabel(Text(title))
                valueLabel
                    .font(.system(size: 13))
                    .monospacedDigit()
                    .foregroundStyle(Tokens.secondaryText)
                    .frame(minWidth: 52, alignment: .trailing)
            }
        }
    }
}

struct PickerRow<Value: Hashable>: View {
    let title: LocalizedStringKey
    var subtitle: LocalizedStringKey?
    @Binding var selection: Value
    let options: [PillOption<Value>]

    var body: some View {
        SettingsRow(title: title, subtitle: subtitle) {
            PillPicker(selection: $selection, options: options)
                .accessibilityLabel(Text(title))
        }
    }
}

/// Page container: big title, then the sections.
struct SettingsPageLayout<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text(title)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Tokens.text)
                    .accessibilityAddTraits(.isHeader)
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 28)
            .padding(.vertical, 28)
        }
        .scrollIndicators(.hidden)
    }
}

/// Colored rounded square with a symbol, used in the sidebar and Home list.
struct IconTile: View {
    let symbol: String
    let color: Color
    var size: CGFloat = 26

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.5, weight: .medium))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous).fill(color))
            .accessibilityHidden(true)
    }
}
