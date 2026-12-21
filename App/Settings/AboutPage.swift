import SwiftUI
import AppKit

enum ProjectLinks {
    static let behance = URL(string: "https://behance.net/adnanakhras")!
    static let instagram = URL(string: "https://instagram.com/adnanakhras_design")!
    static let linkedin = URL(string: "https://linkedin.com/in/adnan-akhras")!
}

extension Bundle {
    /// The app's name comes from the bundle, which comes from APP_NAME.
    var appName: String {
        (infoDictionary?["CFBundleDisplayName"] as? String)
            ?? (infoDictionary?["CFBundleName"] as? String) ?? ""
    }
    var appVersion: String { (infoDictionary?["CFBundleShortVersionString"] as? String) ?? "" }
}

struct AboutPage: View {
    @AppStorage(Preferences.Key.autoUpdate) private var autoUpdate = true

    var body: some View {
        SettingsPageLayout(title: "settings.page.about") {
            HStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: Bundle.main.appName)
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(Tokens.text)
                    Text("about.version \(Bundle.main.appVersion)")
                        .font(.system(size: 14))
                        .foregroundStyle(Tokens.secondaryText)
                    Text("about.tagline")
                        .font(.system(size: 14))
                        .foregroundStyle(Tokens.secondaryText)
                }
                Spacer(minLength: 0)
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 112, height: 112)
                    .accessibilityHidden(true)
            }
            SettingsSection(title: "about.section.project") {
                SettingsRow(title: "about.credit") {
                    Text(verbatim: "Adnan Akhras").foregroundStyle(Tokens.secondaryText)
                }
                RowDivider()
                SettingsRow(title: "about.requirements") {
                    Text("about.requirements.value").foregroundStyle(Tokens.secondaryText)
                }
                RowDivider()
                ToggleRow(title: "about.autoUpdate", isOn: $autoUpdate)
            }
            SettingsSection(title: "about.section.contact") {
                LinkRow(name: "Behance", shown: "behance.net/adnanakhras", url: ProjectLinks.behance)
                RowDivider()
                LinkRow(name: "Instagram", shown: "@adnanakhras_design", url: ProjectLinks.instagram)
                RowDivider()
                LinkRow(name: "LinkedIn", shown: "in/adnan-akhras", url: ProjectLinks.linkedin)
            }
            HStack {
                Text("about.copyright \(Calendar.current.component(.year, from: Date()))")
                    .font(.system(size: 13))
                    .foregroundStyle(Tokens.secondaryText)
                Spacer()
                // Sparkle arrives with the release milestone.
                PillButton(title: "about.checkUpdates") {}
                    .disabled(true)
                    .opacity(0.5)
            }
            .padding(.horizontal, 4)
        }
    }
}

private struct LinkRow: View {
    let name: String
    let shown: String
    let url: URL

    var body: some View {
        Button { NSWorkspace.shared.open(url) } label: {
            HStack {
                Text(verbatim: name).font(.system(size: 14)).foregroundStyle(Tokens.text)
                Spacer()
                Text(verbatim: shown)
                    .font(.system(size: 14))
                    .foregroundStyle(Tokens.secondaryText)
                    .environment(\.layoutDirection, .leftToRight)
            }
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: name))
    }
}
