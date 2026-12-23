import SwiftUI

enum SettingsPage: String, CaseIterable, Identifiable {
    case general, home, music, alerts, prayer, tasks, services, claude, clipboard, about

    var id: String { rawValue }
    var titleKey: LocalizedStringKey { LocalizedStringKey("settings.page." + rawValue) }

    var symbol: String {
        switch self {
        case .general: "gearshape"
        case .home: "house"
        case .music: "music.note"
        case .alerts: "bell"
        case .prayer: "moon"
        case .tasks: "checkmark.square"
        case .services: "link"
        case .claude: "terminal"
        case .clipboard: "list.clipboard"
        case .about: "info.circle"
        }
    }

    var color: Color {
        switch self {
        case .general: Color(hex: 0x6E6E78)
        case .home: Color(hex: 0x0A6CE0)
        case .music: Color(hex: 0xC2307A)
        case .alerts: Color(hex: 0xD9342B)
        case .prayer: Color(hex: 0x1F8A4C)
        case .tasks: Color(hex: 0x12808F)
        case .services: Color(hex: 0x2E8BC0)
        case .claude: Color(hex: 0xC8643C)
        case .clipboard: Color(hex: 0x7C4DCC)
        case .about: Color(hex: 0x4757D6)
        }
    }
}
