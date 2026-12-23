import SwiftUI
import AppKit
import EventKit
import NotchCore

/// "الربط": every outside service in one place. Tasks have their own page;
/// this page links to it and covers calendar, meetings, mail, chat, design and time.
struct ServicesPage: View {
    @AppStorage(Preferences.Key.meetingAlert) private var meetingAlert = true
    private let calendar = CalendarStore.shared

    var body: some View {
        SettingsPageLayout(title: "settings.page.services") {
            SettingsSection(title: "services.section.calendar") {
                SettingsRow(title: "services.googleCalendar", subtitle: "services.googleCalendar.hint") {
                    PillButton(title: "services.addAccount") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.Internet-Accounts-Settings.extension") { NSWorkspace.shared.open(url) }
                    }
                }
                RowDivider()
                ToggleRow(title: "services.meetings", subtitle: "services.meetings.hint", isOn: $meetingAlert)
            }
            SettingsSection(title: "services.section.tasks") {
                SettingsRow(title: "services.tasksMoved", subtitle: "services.tasksMoved.hint") {
                    PillButton(title: "services.openTasks") {
                        NotificationCenter.default.post(name: .openSettingsPage, object: SettingsPage.tasks)
                    }
                }
            }
            SettingsSection(title: "services.section.messages") {
                ServiceRow(service: .gmail, name: "Gmail", hint: "services.gmail.hint", kind: .gmail)
                RowDivider()
                ServiceRow(service: .slack, name: "Slack", hint: "services.slack.hint", kind: .slack)
                RowDivider()
                ServiceRow(service: .figma, name: "Figma", hint: "services.figma.hint", kind: .figma)
            }
            SettingsSection(title: "services.section.time") {
                ServiceRow(service: .toggl, name: "Toggl", hint: "services.toggl.hint", kind: nil)
                TogglControl()
            }
        }
    }
}

private struct ServiceRow: View {
    let service: ServicesStore.Service
    let name: String
    let hint: LocalizedStringKey
    let kind: ServiceKind?
    private let store = ServicesStore.shared
    @State private var sheet = false
    @AppStorage private var alertOn: Bool

    init(service: ServicesStore.Service, name: String, hint: LocalizedStringKey, kind: ServiceKind?) {
        self.service = service; self.name = name; self.hint = hint; self.kind = kind
        _alertOn = AppStorage(wrappedValue: true, "services.alert.\(service.rawValue)")
    }

    var body: some View {
        _ = store.revision
        let connected = store.isConnected(service)
        return VStack(spacing: 0) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: name).font(.system(size: 14)).foregroundStyle(Tokens.text)
                    status(connected)
                }
                Spacer(minLength: 12)
                if connected {
                    PillButton(title: "tasks.disconnect", kind: .destructive) { store.disconnect(service) }
                } else {
                    PillButton(title: "tasks.connect", kind: .primary) { sheet = true }
                }
            }
            .padding(.vertical, 10)
            .frame(minHeight: 52)
            if connected, kind != nil {
                ToggleRow(title: "services.alertToggle", isOn: $alertOn)
            }
        }
        .sheet(isPresented: $sheet) { ServiceSheet(service: service, name: name) }
    }

    @ViewBuilder private func status(_ connected: Bool) -> some View {
        if connected, store.errors.contains(service) {
            Text("services.error").font(.system(size: 12)).foregroundStyle(Tokens.orange)
        } else if connected, let kind, let n = store.counts[kind] {
            Text("services.count \(n)").font(.system(size: 12)).foregroundStyle(Tokens.green)
        } else if connected {
            Text("tasks.connected").font(.system(size: 12)).foregroundStyle(Tokens.green)
        } else {
            Text(hint).font(.system(size: 12)).foregroundStyle(Tokens.secondaryText)
        }
    }
}

/// Current Toggl timer with start and stop.
private struct TogglControl: View {
    private let store = ServicesStore.shared
    @State private var title = ""

    var body: some View {
        if store.isConnected(.toggl) {
            RowDivider()
            SettingsRow(title: store.timer == nil ? "services.toggl.idle" : "services.toggl.running") {
                HStack(spacing: 10) {
                    if let timer = store.timer {
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            let s = Int(context.date.timeIntervalSince(timer.start))
                            Text(verbatim: String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60))
                                .monospacedDigit().foregroundStyle(Tokens.text)
                        }
                        Text(verbatim: timer.title).foregroundStyle(Tokens.secondaryText).lineLimit(1)
                    } else {
                        TextField("services.toggl.what", text: $title).textFieldStyle(.roundedBorder).frame(width: 190)
                    }
                    PillButton(title: store.timer == nil ? "services.toggl.start" : "services.toggl.stop",
                               kind: store.timer == nil ? .primary : .destructive) {
                        store.toggleTimer(title: title); title = ""
                    }
                }
            }
        }
    }
}

private struct ServiceSheet: View {
    let service: ServicesStore.Service
    let name: String
    @Environment(\.dismiss) private var dismiss
    @State private var first = ""
    @State private var second = ""
    @State private var files = UserDefaults.standard.string(forKey: "figma.files") ?? ""

    var body: some View {
        SheetFrame(title: LocalizedStringKey("services.sheet.title." + service.rawValue)) {
            Text(LocalizedStringKey("services.sheet.hint." + service.rawValue)).font(.system(size: 13)).foregroundStyle(Tokens.secondaryText)
            if service == .gmail {
                TextField("services.gmail.address", text: $first).textFieldStyle(.roundedBorder)
                SecureField("services.gmail.password", text: $second).textFieldStyle(.roundedBorder)
            } else {
                SecureField("tasks.token", text: $first).textFieldStyle(.roundedBorder)
            }
            if service == .figma {
                TextField("services.figma.files", text: $files, axis: .vertical).lineLimit(3...5).textFieldStyle(.roundedBorder)
            }
            HStack {
                PillButton(title: "tasks.connect", kind: .primary) {
                    let clean = { (s: String) in s.trimmingCharacters(in: .whitespacesAndNewlines) }
                    if service == .figma { UserDefaults.standard.set(files, forKey: "figma.files") }
                    ServicesStore.shared.connect(service, secrets: service == .gmail ? [clean(first), clean(second)] : [clean(first)])
                    dismiss()
                }
                .disabled(first.isEmpty || (service == .gmail && second.isEmpty))
                PillButton(title: "common.cancel") { dismiss() }
            }
        }
    }
}
