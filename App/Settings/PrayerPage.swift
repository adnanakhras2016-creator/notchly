import SwiftUI
import NotchCore

/// Short tone and "none" are shared by Prayer and Claude alerts.
var alertSoundOptions: [PillOption<String>] {
    [
        PillOption(value: "short", title: "sound.short"),
        PillOption(value: "none", title: "sound.none"),
    ]
}

struct PrayerPage: View {
    @AppStorage(Preferences.Key.remind3h) private var remind3h = true
    @AppStorage(Preferences.Key.remind2h) private var remind2h = true
    @AppStorage(Preferences.Key.remind1h) private var remind1h = true
    @AppStorage(Preferences.Key.remindAdhan) private var remindAdhan = true
    @AppStorage(Preferences.Key.prayerNearAlert) private var nearAlert = true
    @AppStorage(Preferences.Key.prayerSkip) private var skip = true
    @AppStorage(Preferences.Key.prayerSound) private var sound = Preferences.Default.sound
    @AppStorage(Preferences.Key.prayerCity) private var city = Preferences.Default.prayerCity
    @AppStorage(Preferences.Key.prayerMethod) private var method = Preferences.Default.prayerMethod

    private let methods = ["muslimWorldLeague", "egyptian", "karachi", "ummAlQura", "dubai", "qatar", "kuwait", "turkey", "northAmerica"]

    var body: some View {
        SettingsPageLayout(title: "settings.page.prayer") {
            SettingsSection(title: "prayer.section.reminders") {
                ToggleRow(title: "prayer.remind3h", isOn: $remind3h)
                RowDivider()
                ToggleRow(title: "prayer.remind2h", isOn: $remind2h)
                RowDivider()
                ToggleRow(title: "prayer.remind1h", isOn: $remind1h)
                RowDivider()
                ToggleRow(title: "prayer.remindAdhan", isOn: $remindAdhan)
                RowDivider()
                ToggleRow(title: "prayer.nearAlert", subtitle: "prayer.nearAlert.hint", isOn: $nearAlert)
            }
            SettingsSection {
                ToggleRow(title: "prayer.skip", subtitle: "prayer.skip.hint", isOn: $skip)
                RowDivider()
                PickerRow(title: "prayer.sound", selection: $sound, options: alertSoundOptions)
            }
            SettingsSection(title: "prayer.section.adjust") {
                AdjustRow(title: "prayer.name.fajr", key: "prayer.adjust.fajr")
                RowDivider()
                AdjustRow(title: "prayer.name.dhuhr", key: "prayer.adjust.dhuhr")
                RowDivider()
                AdjustRow(title: "prayer.name.asr", key: "prayer.adjust.asr")
                RowDivider()
                AdjustRow(title: "prayer.name.maghrib", key: "prayer.adjust.maghrib")
                RowDivider()
                AdjustRow(title: "prayer.name.isha", key: "prayer.adjust.isha")
            }
            SettingsSection(title: "prayer.section.calculation") {
                PickerRow(title: "prayer.city", selection: $city, options: CityCatalog.all.map {
                    PillOption(value: $0.id, title: LocalizedStringKey("city." + $0.id))
                })
                RowDivider()
                PickerRow(title: "prayer.method", selection: $method, options: methods.map {
                    PillOption(value: $0, title: LocalizedStringKey("prayer.method." + $0))
                })
            }
        }
    }
}

/// Whole-minute adjustment for one prayer, to match the local timetable.
private struct AdjustRow: View {
    let title: LocalizedStringKey
    let key: String
    @AppStorage private var minutes: Int

    init(title: LocalizedStringKey, key: String) {
        self.title = title
        self.key = key
        _minutes = AppStorage(wrappedValue: 0, key)
    }

    var body: some View {
        SettingsRow(title: title) {
            HStack(spacing: 10) {
                stepButton("minus") { minutes = max(minutes - 1, -30) }
                Text("prayer.adjust.minutes \(minutes)")
                    .font(.system(size: 13)).monospacedDigit()
                    .foregroundStyle(Tokens.secondaryText)
                    .frame(minWidth: 70)
                stepButton("plus") { minutes = min(minutes + 1, 30) }
            }
        }
    }

    private func stepButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Tokens.text)
                .frame(width: 28, height: 28)
                .background(Circle().fill(Tokens.controlFill))
        }
        .buttonStyle(.plain)
    }
}
