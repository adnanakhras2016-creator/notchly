import SwiftUI

enum NotchTab: String, CaseIterable, Identifiable {
    case home, music, prayer, tasks, claude, calendar, clipboard

    var id: String { rawValue }

    var titleKey: LocalizedStringKey { LocalizedStringKey("tab." + rawValue) }

    var symbol: String {
        switch self {
        case .home: "house.fill"
        case .music: "music.note"
        case .prayer: "moon"
        case .tasks: "checkmark.square"
        case .claude: "terminal"
        case .calendar: "calendar"
        case .clipboard: "list.clipboard"
        }
    }
}
