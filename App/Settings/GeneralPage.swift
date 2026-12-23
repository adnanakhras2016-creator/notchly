import SwiftUI

struct GeneralPage: View {
    @AppStorage(Preferences.Key.showOnExternal) private var showOnExternal = Preferences.Default.showOnExternal
    @AppStorage(Preferences.Key.openOnHover) private var openOnHover = Preferences.Default.openOnHover
    @AppStorage(Preferences.Key.openDelay) private var openDelay = Preferences.Default.openDelay
    @AppStorage(Preferences.Key.defaultTab) private var defaultTab = Preferences.Default.defaultTab
    @AppStorage(Preferences.Key.backgroundTransparency) private var transparency = Preferences.Default.backgroundTransparency
    @State private var launchAtLogin = LaunchAtLogin.isEnabled

    @State private var language = AppLanguage.code

    var body: some View {
        SettingsPageLayout(title: "settings.page.general") {
            SettingsSection(title: "general.section.startup") {
                ToggleRow(
                    title: "general.launchAtLogin",
                    isOn: Binding(get: { launchAtLogin }, set: { launchAtLogin = LaunchAtLogin.set($0) })
                )
                RowDivider()
                ToggleRow(title: "general.showOnExternal", subtitle: "general.showOnExternal.hint", isOn: $showOnExternal)
            }
            SettingsSection(title: "general.section.opening") {
                ToggleRow(title: "general.openOnHover", isOn: $openOnHover)
                RowDivider()
                SliderRow(title: "general.openDelay", value: $openDelay, range: 0...1, step: 0.05) {
                    Text("general.seconds \(openDelay.formatted(.number.precision(.fractionLength(0...2))))")
                }
                RowDivider()
                SettingsRow(title: "general.shortcut", subtitle: shortcutHint) {
                    ShortcutRecorder()
                }
                RowDivider()
                PickerRow(title: "general.defaultTab", selection: $defaultTab, options: NotchTab.allCases.map {
                    PillOption(value: $0.rawValue, title: $0.titleKey)
                })
            }
            AnimationSection()
            SettingsSection(title: "general.section.appearance") {
                SliderRow(title: "general.transparency", value: $transparency, range: 0...1, step: 0.05) {
                    Text("general.percent \(Int((transparency * 100).rounded()))")
                }
                RowDivider()
                PickerRow(title: "general.language", subtitle: "general.language.restart",
                          selection: Binding(get: { language }, set: { language = $0; AppLanguage.set($0) }), options: [
                    PillOption(value: "ar", title: "general.language.arabic"),
                    PillOption(value: "en", title: "general.language.english"),
                ])
            }
        }
    }

    private var shortcutHint: LocalizedStringKey? {
        NotchManager.shared.shortcutAvailable ? nil : "general.shortcut.taken"
    }
}
