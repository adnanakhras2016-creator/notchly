import SwiftUI
import NotchCore

struct ClaudePage: View {
    @AppStorage(Preferences.Key.claudeAlertWaiting) private var alertWaiting = true
    @AppStorage(Preferences.Key.claudeAlertDone) private var alertDone = true
    @AppStorage(Preferences.Key.claudeAlertError) private var alertError = true
    @AppStorage(Preferences.Key.claudeSound) private var sound = Preferences.Default.sound
    @AppStorage(Preferences.Key.claudeShow5h) private var show5h = true
    @AppStorage(Preferences.Key.claudeShowWeek) private var showWeek = true
    @AppStorage(Preferences.Key.claudeThreshold) private var threshold = Preferences.Default.claudeThreshold
    @AppStorage(Preferences.Key.claudeTerminal) private var terminal = Preferences.Default.claudeTerminal

    private let store = ClaudeStore.shared
    @State private var pending: PendingConnect?
    @State private var failure: LocalizedStringKey?

    var body: some View {
        SettingsPageLayout(title: "settings.page.claude") {
            SettingsSection(title: "claude.section.connection") {
                SettingsRow(title: store.connected ? "claude.connected" : "claude.notConnected",
                            subtitle: "claude.connection.hint") {
                    if store.connected {
                        PillButton(title: "claude.disconnect", kind: .destructive, action: disconnect)
                    } else {
                        PillButton(title: "claude.connect", kind: .primary, action: prepare)
                    }
                }
                if let failure {
                    RowDivider()
                    Text(failure).font(.system(size: 13)).foregroundStyle(Tokens.orange)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 10)
                }
            }
            SettingsSection(title: "claude.section.alerts") {
                ToggleRow(title: "claude.alertWaiting", isOn: $alertWaiting)
                RowDivider()
                ToggleRow(title: "claude.alertDone", isOn: $alertDone)
                RowDivider()
                ToggleRow(title: "claude.alertError", isOn: $alertError)
                RowDivider()
                PickerRow(title: "claude.sound", selection: $sound, options: alertSoundOptions)
            }
            SettingsSection(title: "claude.section.usage") {
                ToggleRow(title: "claude.show5h", isOn: $show5h)
                RowDivider()
                ToggleRow(title: "claude.showWeek", isOn: $showWeek)
                RowDivider()
                SliderRow(title: "claude.threshold", value: $threshold, range: 50...100, step: 5) {
                    Text("general.percent \(Int(threshold))")
                }
            }
            SettingsSection {
                PickerRow(title: "claude.terminal", selection: $terminal, options: [
                    PillOption(value: "terminal", title: "Terminal"),
                    PillOption(value: "iterm", title: "iTerm"),
                    PillOption(value: "ghostty", title: "Ghostty"),
                    PillOption(value: "warp", title: "Warp"),
                ])
            }
        }
        .sheet(item: $pending) { item in
            ConnectSheet(plan: item.plan) { failure = $0 }
        }
        .onAppear { store.refreshConnection() }
    }

    private func prepare() {
        failure = nil
        do { pending = PendingConnect(plan: try store.prepareConnect()) }
        catch ClaudeStore.ConnectFailure.invalidJSON { failure = "claude.error.invalid" }
        catch { failure = "claude.error.other" }
    }

    private func disconnect() {
        failure = nil
        do { try store.disconnect() }
        catch ClaudeStore.ConnectFailure.invalidJSON { failure = "claude.error.invalid" }
        catch { failure = "claude.error.other" }
    }
}

private struct PendingConnect: Identifiable {
    let id = UUID()
    let plan: ClaudeConnectPlan
}

/// Shows exactly what will change, then waits for the user to confirm.
private struct ConnectSheet: View {
    let plan: ClaudeConnectPlan
    let onFailure: (LocalizedStringKey) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SheetFrame(title: "claude.sheet.title") {
            Text("claude.sheet.hint").font(.system(size: 13)).foregroundStyle(Tokens.secondaryText)
            block("claude.sheet.before", plan.before)
            block("claude.sheet.after", plan.after)
            HStack {
                PillButton(title: "claude.sheet.confirm", kind: .primary, action: confirm)
                PillButton(title: "common.cancel") { dismiss() }
            }
        }
        .frame(width: 520)
    }

    private func block(_ title: LocalizedStringKey, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 12, weight: .medium)).foregroundStyle(Tokens.secondaryText)
            ScrollView {
                Text(verbatim: text)
                    .font(.system(size: 11, design: .monospaced))
                    .environment(\.layoutDirection, .leftToRight)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .frame(height: 110).padding(8)
            .background(RoundedRectangle(cornerRadius: 10).fill(Tokens.cardFill))
        }
    }

    private func confirm() {
        do { try ClaudeStore.shared.commitConnect(plan); dismiss() }
        catch ClaudeStore.ConnectFailure.invalidJSON { dismiss(); onFailure("claude.error.invalid") }
        catch ClaudeStore.ConnectFailure.changed { dismiss(); onFailure("claude.error.changed") }
        catch { dismiss(); onFailure("claude.error.other") }
    }
}
