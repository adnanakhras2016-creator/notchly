import SwiftUI
import NotchCore

extension HomeSectionID {
    var titleKey: LocalizedStringKey { LocalizedStringKey("home.section." + rawValue) }

    var symbol: String {
        switch self {
        case .music: "music.note"
        case .prayer: "moon"
        case .tasks: "checkmark.square"
        case .claude: "terminal"
        case .calendar: "calendar"
        case .clipboard: "list.clipboard"
        }
    }

    var color: Color {
        switch self {
        case .music: Color(hex: 0xD9342B)
        case .prayer: Color(hex: 0x1F8A4C)
        case .tasks: Color(hex: 0x12808F)
        case .claude: Color(hex: 0xC8643C)
        case .calendar: Color(hex: 0x6E6E78)
        case .clipboard: Color(hex: 0x7C4DCC)
        }
    }
}

struct HomePage: View {
    @AppStorage(Preferences.Key.homeLayout) private var stored = Preferences.Default.homeLayout

    private var layout: HomeLayout { HomeLayout(encoded: stored) }

    var body: some View {
        SettingsPageLayout(title: "settings.page.home") {
            VStack(alignment: .leading, spacing: 8) {
                Text("home.section.preview")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Tokens.secondaryText)
                    .padding(.horizontal, 4)
                preview
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("home.section.list")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Tokens.secondaryText)
                    .padding(.horizontal, 4)
                sectionList
            }
        }
    }

    /// Black strip: the visible sections as they will sit on Home.
    private var preview: some View {
        HStack(spacing: 0) {
            ForEach(layout.visible, id: \.self) { section in
                VStack(spacing: 8) {
                    Image(systemName: section.symbol).font(.system(size: 14))
                    Text(section.titleKey).font(.system(size: 12)).lineLimit(1)
                }
                .foregroundStyle(Tokens.text)
                .frame(maxWidth: .infinity)
                if section != layout.visible.last {
                    Rectangle().fill(Tokens.divider).frame(width: 1, height: 52)
                }
            }
        }
        .frame(height: 104)
        .background(Color.black, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var sectionList: some View {
        List {
            ForEach(layout.order, id: \.self) { section in
                HStack(spacing: 12) {
                    IconTile(symbol: section.symbol, color: section.color)
                    Text(section.titleKey).font(.system(size: 14)).foregroundStyle(Tokens.text)
                    Spacer(minLength: 12)
                    Image(systemName: "line.3.horizontal")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.secondaryText)
                        .accessibilityHidden(true)
                    Toggle(isOn: Binding(
                        get: { layout.isVisible(section) },
                        set: { newValue in
                            var next = layout
                            next.setVisible(section, newValue)
                            stored = next.encoded
                        }
                    )) { Text(section.titleKey) }
                        .labelsHidden()
                        .toggleStyle(NotchToggleStyle())
                }
                .frame(minHeight: 48)
                .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
                .listRowBackground(Color.clear)
                .listRowSeparatorTint(Tokens.cardLine)
                .accessibilityElement(children: .contain)
            }
            .onMove { source, destination in
                var next = layout
                next.move(fromOffsets: source, toOffset: destination)
                stored = next.encoded
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollDisabled(true)
        .frame(height: CGFloat(layout.order.count) * 49)
        .cardBackground(radius: 20)
    }
}
