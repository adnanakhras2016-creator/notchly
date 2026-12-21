import SwiftUI
import AppKit

struct ClipboardPage: View {
    @AppStorage(Preferences.Key.clipHomeCount) private var homeCount = Preferences.Default.clipHomeCount
    @AppStorage(Preferences.Key.clipRetention) private var retention = Preferences.Default.clipRetention
    @AppStorage(Preferences.Key.clipPlainText) private var plainText = false
    @AppStorage(Preferences.Key.clipHidePasswords) private var hidePasswords = true
    @AppStorage(Preferences.Key.clipPasswordSeconds) private var passwordSeconds = Preferences.Default.clipPasswordSeconds
    @AppStorage(Preferences.Key.clipExcludedApps) private var excludedJSON = Preferences.Default.clipExcludedApps
    @State private var showExcluded = false
    @State private var confirmClear = false

    private var excluded: [String] {
        (try? JSONDecoder().decode([String].self, from: Data(excludedJSON.utf8))) ?? []
    }

    var body: some View {
        SettingsPageLayout(title: "settings.page.clipboard") {
            SettingsSection(title: "clipboard.section.history") {
                PickerRow(title: "clipboard.homeCount", selection: $homeCount, options: (1...5).map {
                    PillOption(value: $0, title: LocalizedStringKey("\($0)"))
                })
                RowDivider()
                PickerRow(title: "clipboard.retention", selection: $retention, options: [
                    PillOption(value: "day", title: "clipboard.retention.day"),
                    PillOption(value: "week", title: "clipboard.retention.week"),
                    PillOption(value: "month", title: "clipboard.retention.month"),
                ])
                RowDivider()
                ToggleRow(title: "clipboard.plainText", subtitle: "clipboard.plainText.hint", isOn: $plainText)
            }
            SettingsSection(title: "clipboard.section.privacy") {
                ToggleRow(title: "clipboard.hidePasswords", isOn: $hidePasswords)
                RowDivider()
                PickerRow(title: "clipboard.passwordSeconds", selection: $passwordSeconds, options: [
                    PillOption(value: 30, title: "clipboard.seconds.30"),
                    PillOption(value: 60, title: "clipboard.seconds.60"),
                    PillOption(value: 300, title: "clipboard.seconds.300"),
                ])
                RowDivider()
                SettingsRow(title: "clipboard.excluded") {
                    Button { showExcluded = true } label: {
                        HStack(spacing: 8) {
                            Text("clipboard.excluded.count \(excluded.count)").font(.system(size: 13))
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(Tokens.secondaryText)
                        }
                        .foregroundStyle(Tokens.text)
                        .padding(.horizontal, 12)
                        .frame(height: 30)
                        .background(Capsule().fill(Tokens.controlFill))
                    }
                    .buttonStyle(.plain)
                }
            }
            SettingsSection {
                SettingsRow(title: "clipboard.clear", subtitle: "clipboard.clear.hint") {
                    PillButton(title: "clipboard.clear.button", kind: .destructive) { confirmClear = true }
                }
            }
        }
        .sheet(isPresented: $showExcluded) {
            ExcludedAppsSheet(json: $excludedJSON)
        }
        .confirmationDialog(Text("clipboard.clear.confirm"), isPresented: $confirmClear, titleVisibility: .visible) {
            Button("clipboard.clear.button", role: .destructive) { ClipboardStore.shared.clearAll() }
            Button("common.cancel", role: .cancel) {}
        } message: {
            Text("clipboard.clear.hint")
        }
    }
}

/// Apps whose copies are never saved. Stored as bundle identifiers.
private struct ExcludedAppsSheet: View {
    @Binding var json: String
    @Environment(\.dismiss) private var dismiss

    private var ids: [String] { (try? JSONDecoder().decode([String].self, from: Data(json.utf8))) ?? [] }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("clipboard.excluded").font(.system(size: 16, weight: .semibold))
            if ids.isEmpty {
                Text("clipboard.excluded.empty").font(.system(size: 13)).foregroundStyle(Tokens.secondaryText)
            } else {
                ForEach(ids, id: \.self) { id in
                    HStack {
                        Text(verbatim: id).font(.system(size: 13)).environment(\.layoutDirection, .leftToRight)
                        Spacer()
                        Button { save(ids.filter { $0 != id }) } label: {
                            Image(systemName: "minus.circle.fill").foregroundStyle(Tokens.secondaryText)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("clipboard.excluded.remove"))
                    }
                }
            }
            HStack {
                PillButton(title: "clipboard.excluded.add", action: addApp)
                Spacer()
                PillButton(title: "common.done", kind: .primary) { dismiss() }
            }
        }
        .padding(24)
        .frame(width: 380)
        .environment(\.layoutDirection, AppLanguage.direction)
        .preferredColorScheme(.dark)
    }

    private func addApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url,
              let id = Bundle(url: url)?.bundleIdentifier, !ids.contains(id) else { return }
        save(ids + [id])
    }

    private func save(_ list: [String]) {
        json = (try? String(data: JSONEncoder().encode(list), encoding: .utf8)) ?? "[]"
    }
}
