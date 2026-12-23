import Foundation
import Carbon.HIToolbox

/// Every stored setting: key, default and (for the notch) typed readers.
/// Settings pages bind to the keys with `@AppStorage`.
enum Preferences {
    enum Key {
        // General
        static let showOnExternal = "general.showOnExternalDisplays"
        static let openOnHover = "general.openOnHover"
        static let openDelay = "general.openDelay"
        static let shortcutKeyCode = "general.shortcut.keyCode"
        static let shortcutModifiers = "general.shortcut.modifiers"
        static let shortcutLabel = "general.shortcut.label"
        static let defaultTab = "general.defaultTab"
        static let backgroundTransparency = "general.backgroundTransparency"
        static let animationStyle = "general.animationStyle"
        static let animationSpeed = "general.animationSpeed"
        static let alertBrightnessAuto = "alerts.brightnessAuto"
        // Home
        static let homeLayout = "home.layout"
        // Music
        static let musicLook = "music.look"
        static let musicDuration = "music.duration"
        static let musicHideOnPause = "music.hideOnPause"
        static let musicTintWave = "music.tintWave"
        // Alerts
        static let alertVolume = "alerts.volume"
        static let alertBrightness = "alerts.brightness"
        static let alertSongChange = "alerts.songChange"
        static let alertCopy = "alerts.copy"
        static let alertDuration = "alerts.duration"
        static let meetingAlert = "calendar.meetingAlert"
        static let hideSystemIndicator = "alerts.hideSystemIndicator"
        static let alertSound = "alerts.sound"
        static let focusOnly = "alerts.focusOnly"
        // Prayer
        static let remind3h = "prayer.remind3h"
        static let remind2h = "prayer.remind2h"
        static let remind1h = "prayer.remind1h"
        static let remindAdhan = "prayer.remindAdhan"
        static let prayerSkip = "prayer.skipRule"
        static let prayerSound = "prayer.sound"
        static let prayerCity = "prayer.city"
        static let prayerMethod = "prayer.method"
        static let prayerRemindersOn = "prayer.remindersOn"
        static let prayerNearAlert = "prayer.nearAlert"
        // Tasks
        static let tasksHomeCount = "tasks.homeCount"
        static let tasksNewSource = "tasks.newSource"
        static let tasksShowCompleted = "tasks.showCompleted"
        static let tasksAlertDue = "tasks.alertDue"
        static let tasksRemindersOn = "tasks.remindersOn"
        static let tasksNotionMapping = "tasks.notionMapping"
        // Claude
        static let claudeAlertWaiting = "claude.alertWaiting"
        static let claudeAlertDone = "claude.alertDone"
        static let claudeAlertError = "claude.alertError"
        static let claudeSound = "claude.sound"
        static let claudeShow5h = "claude.show5h"
        static let claudeShowWeek = "claude.showWeek"
        static let claudeThreshold = "claude.threshold"
        static let claudeTerminal = "claude.terminal"
        // Clipboard
        static let clipHomeCount = "clipboard.homeCount"
        static let clipRetention = "clipboard.retention"
        static let clipPlainText = "clipboard.plainText"
        static let clipHidePasswords = "clipboard.hidePasswords"
        static let clipPasswordSeconds = "clipboard.passwordSeconds"
        static let clipExcludedApps = "clipboard.excludedApps"
        // About
        static let autoUpdate = "about.autoUpdate"
    }

    enum Default {
        static let showOnExternal = true
        static let openOnHover = true
        static let openDelay = 0.2
        static let shortcutKeyCode = kVK_Space
        static let shortcutModifiers = optionKey
        static let shortcutLabel = "⌥ Space"
        static let defaultTab = "home"
        static let backgroundTransparency = 0.2
        static let animationStyle = "smooth"
        static let animationSpeed = 1.0
        static let homeLayout = ""
        static let musicLook = "coverAndWave"
        static let musicDuration = "always"
        static let alertDuration = 2.0
        static let sound = "short"
        static let prayerCity = "aleppo"
        static let prayerMethod = "muslimWorldLeague"
        static let tasksHomeCount = 4
        static let tasksNewSource = "todoist"
        static let claudeThreshold = 80.0
        static let claudeTerminal = "terminal"
        static let clipHomeCount = 3
        static let clipRetention = "week"
        static let clipPasswordSeconds = 60
        static let clipExcludedApps = "[]"
    }

    static func register() {
        UserDefaults.standard.register(defaults: [
            Key.showOnExternal: Default.showOnExternal,
            Key.openOnHover: Default.openOnHover,
            Key.openDelay: Default.openDelay,
            Key.shortcutKeyCode: Default.shortcutKeyCode,
            Key.shortcutModifiers: Default.shortcutModifiers,
            Key.shortcutLabel: Default.shortcutLabel,
            Key.defaultTab: Default.defaultTab,
            Key.backgroundTransparency: Default.backgroundTransparency,
            Key.animationStyle: Default.animationStyle,
            Key.animationSpeed: Default.animationSpeed,
            Key.alertBrightnessAuto: false,
            Key.homeLayout: Default.homeLayout,
            Key.musicLook: Default.musicLook,
            Key.musicDuration: Default.musicDuration,
            Key.musicHideOnPause: true,
            Key.musicTintWave: true,
            Key.alertVolume: true,
            Key.alertBrightness: true,
            Key.alertSongChange: true,
            Key.alertCopy: false,
            Key.alertDuration: Default.alertDuration,
            Key.meetingAlert: true,
            Key.hideSystemIndicator: true,
            Key.alertSound: false,
            Key.focusOnly: false,
            Key.remind3h: true,
            Key.remind2h: true,
            Key.remind1h: true,
            Key.remindAdhan: true,
            Key.prayerSkip: true,
            Key.prayerSound: Default.sound,
            Key.prayerCity: Default.prayerCity,
            Key.prayerMethod: Default.prayerMethod,
            Key.prayerRemindersOn: true,
            Key.prayerNearAlert: true,
            Key.tasksHomeCount: Default.tasksHomeCount,
            Key.tasksNewSource: Default.tasksNewSource,
            Key.tasksShowCompleted: true,
            Key.tasksAlertDue: true,
            Key.tasksRemindersOn: false,
            Key.claudeAlertWaiting: true,
            Key.claudeAlertDone: true,
            Key.claudeAlertError: true,
            Key.claudeSound: Default.sound,
            Key.claudeShow5h: true,
            Key.claudeShowWeek: true,
            Key.claudeThreshold: Default.claudeThreshold,
            Key.claudeTerminal: Default.claudeTerminal,
            Key.clipHomeCount: Default.clipHomeCount,
            Key.clipRetention: Default.clipRetention,
            Key.clipPlainText: false,
            Key.clipHidePasswords: true,
            Key.clipPasswordSeconds: Default.clipPasswordSeconds,
            Key.clipExcludedApps: Default.clipExcludedApps,
            Key.autoUpdate: true,
        ])
    }

    private static var defaults: UserDefaults { .standard }

    // Read by the notch itself.
    static var openOnHover: Bool { defaults.bool(forKey: Key.openOnHover) }
    static var openDelay: Double { min(max(defaults.double(forKey: Key.openDelay), 0), 1) }
    static var showOnExternal: Bool { defaults.bool(forKey: Key.showOnExternal) }
    static var shortcutKeyCode: Int { defaults.integer(forKey: Key.shortcutKeyCode) }
    static var shortcutModifiers: Int { defaults.integer(forKey: Key.shortcutModifiers) }
    static var defaultTab: NotchTab { NotchTab(rawValue: defaults.string(forKey: Key.defaultTab) ?? "") ?? .home }
    static var backgroundTransparency: Double { min(max(defaults.double(forKey: Key.backgroundTransparency), 0), 1) }
}
