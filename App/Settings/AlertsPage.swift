import SwiftUI
import NotchCore

struct AlertsPage: View {
    @AppStorage(Preferences.Key.alertVolume) private var volume = true
    @AppStorage(Preferences.Key.alertBrightness) private var brightness = true
    @AppStorage(Preferences.Key.alertBrightnessAuto) private var brightnessAuto = false
    @AppStorage(Preferences.Key.alertSongChange) private var songChange = true
    @AppStorage(Preferences.Key.alertCopy) private var copy = false
    @AppStorage(Preferences.Key.alertDuration) private var duration = Preferences.Default.alertDuration
    @AppStorage(Preferences.Key.hideSystemIndicator) private var hideSystem = true
    @AppStorage(Preferences.Key.alertSound) private var sound = false
    @AppStorage(Preferences.Key.focusOnly) private var focusOnly = false

    @State private var trusted = MediaKeyTap.isTrusted
    private let poll = Timer.publish(every: 2, on: .main, in: .common).autoconnect()

    var body: some View {
        SettingsPageLayout(title: "settings.page.alerts") {
            SettingsSection(title: "alerts.section.shown") {
                ToggleRow(title: "alerts.volume", subtitle: "alerts.volume.hint", isOn: $volume)
                RowDivider()
                ToggleRow(title: "alerts.brightness", subtitle: "alerts.brightness.hint", isOn: $brightness)
                RowDivider()
                ToggleRow(title: "alerts.brightnessAuto", subtitle: "alerts.brightnessAuto.hint", isOn: $brightnessAuto)
                RowDivider()
                ToggleRow(title: "alerts.songChange", isOn: $songChange)
                RowDivider()
                ToggleRow(title: "alerts.copy", isOn: $copy)
            }
            SettingsSection(title: "alerts.section.display") {
                SliderRow(title: "alerts.duration", value: $duration, range: 1...5, step: 1) {
                    Text("alerts.seconds \(Int(duration))")
                }
                RowDivider()
                ToggleRow(title: "alerts.hideSystem", subtitle: "alerts.hideSystem.hint", isOn: $hideSystem)
                if hideSystem && !trusted {
                    RowDivider()
                    SettingsRow(title: "alerts.accessibility.needed") {
                        PillButton(title: "alerts.accessibility.grant", kind: .primary) {
                            MediaKeyTap.requestPermission()
                        }
                    }
                }
                RowDivider()
                ToggleRow(title: "alerts.sound", isOn: $sound)
            }
            SettingsSection {
                ToggleRow(title: "alerts.focusOnly", subtitle: "alerts.focusOnly.hint", isOn: $focusOnly)
            }
        }
        .onReceive(poll) { _ in trusted = MediaKeyTap.isTrusted }
    }
}
