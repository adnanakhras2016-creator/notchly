import SwiftUI
import AppKit
import NotchCore

struct TasksPage: View {
    @AppStorage(Preferences.Key.tasksHomeCount) private var homeCount = Preferences.Default.tasksHomeCount
    @AppStorage(Preferences.Key.tasksNewSource) private var newSource = Preferences.Default.tasksNewSource
    @AppStorage(Preferences.Key.tasksShowCompleted) private var showCompleted = true
    @AppStorage(Preferences.Key.tasksAlertDue) private var alertDue = true

    var body: some View {
        SettingsPageLayout(title: "settings.page.tasks") {
            SettingsSection(title: "tasks.section.sources") {
                SourceRow(id: .todoist, letter: "T", hint: "tasks.todoist.hint")
                RowDivider()
                SourceRow(id: .notion, letter: "N", hint: "tasks.notion.hint")
                RowDivider()
                SourceRow(id: .reminders, letter: "ت", hint: "tasks.reminders.hint")
                RowDivider()
                SourceRow(id: .trello, letter: "Tr", hint: "tasks.trello.hint")
                RowDivider()
                SourceRow(id: .msTodo, letter: "M", hint: "tasks.msTodo.hint")
                RowDivider()
                SourceRow(id: nil, letter: "G", hint: nil)
            }
            SettingsSection(title: "tasks.section.display") {
                PickerRow(title: "tasks.homeCount", selection: $homeCount, options: (1...6).map {
                    PillOption(value: $0, title: LocalizedStringKey("\($0)"))
                })
                RowDivider()
                PickerRow(title: "tasks.newSource", selection: $newSource, options: [
                    PillOption(value: "todoist", title: "Todoist"),
                    PillOption(value: "notion", title: "Notion"),
                    PillOption(value: "reminders", title: "tasks.reminders"),
                    PillOption(value: "msTodo", title: "Microsoft To Do"),
                ])
                RowDivider()
                ToggleRow(title: "tasks.showCompleted", isOn: $showCompleted)
            }
            SettingsSection {
                ToggleRow(title: "tasks.alertDue", isOn: $alertDue)
            }
        }
    }
}

/// One task source: connect, reconnect or disconnect.
private struct SourceRow: View {
    let id: TaskSourceID?
    let letter: String
    let hint: LocalizedStringKey?
    private let store = TaskStore.shared
    @State private var sheet = false

    private var connected: Bool { id.map(store.isConnected) ?? false }
    private var expired: Bool { id.map { store.errors[$0] == .unauthorized } ?? false }

    var body: some View {
        _ = store.revision
        return HStack(spacing: 12) {
            Text(verbatim: letter)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Tokens.text)
                .frame(width: 30, height: 30)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Tokens.controlFill))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                if let id { Text(id.displayName).font(.system(size: 14)).foregroundStyle(Tokens.text) }
                else { Text(verbatim: "Google Tasks").font(.system(size: 14)).foregroundStyle(Tokens.text) }
                if expired {
                    Text("tasks.expired.short").font(.system(size: 12)).foregroundStyle(Tokens.orange)
                } else if connected {
                    Text("tasks.connected").font(.system(size: 12)).foregroundStyle(Tokens.green)
                } else if let hint {
                    Text(hint).font(.system(size: 12)).foregroundStyle(Tokens.secondaryText)
                }
            }
            Spacer(minLength: 12)
            if let id {
                if connected {
                    if id == .notion { PillButton(title: "tasks.columns") { sheet = true } }
                    PillButton(title: "tasks.disconnect", kind: .destructive) { store.disconnect(id) }
                }
                if !connected || expired {
                    PillButton(title: expired ? "tasks.reconnect" : "tasks.connect", kind: .primary) { connect(id) }
                }
            } else {
                Text("tasks.comingSoon").font(.system(size: 13)).foregroundStyle(Tokens.secondaryText)
            }
        }
        .padding(.vertical, 8)
        .frame(minHeight: 52)
        .accessibilityElement(children: .contain)
        .sheet(isPresented: $sheet) {
            switch id {
            case .todoist: TodoistSheet()
            case .notion: NotionSheet()
            case .trello: TrelloSheet()
            case .msTodo: MicrosoftSheet()
            default: EmptyView()
            }
        }
    }

    private func connect(_ id: TaskSourceID) {
        switch id {
        case .reminders:
            Task {
                if await RemindersSource.request() {
                    UserDefaults.standard.set(true, forKey: Preferences.Key.tasksRemindersOn)
                    store.changed()
                } else if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Reminders") {
                    NSWorkspace.shared.open(url)
                }
            }
        default: sheet = true
        }
    }
}

struct SheetFrame<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title).font(.system(size: 16, weight: .semibold))
            content
        }
        .padding(24)
        .frame(width: 420)
        .environment(\.layoutDirection, AppLanguage.direction)
        .preferredColorScheme(.dark)
    }
}

private func errorText(_ error: TaskSourceError?) -> LocalizedStringKey? {
    switch error {
    case nil: nil
    case .unauthorized: "tasks.sheet.error.rejected"
    case .offline: "tasks.error.offline"
    default: "tasks.sheet.error.failed"
    }
}

private struct TodoistSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var token = ""
    @State private var error: TaskSourceError?
    @State private var busy = false

    var body: some View {
        SheetFrame(title: "tasks.todoist.sheet.title") {
            Text("tasks.todoist.sheet.hint").font(.system(size: 13)).foregroundStyle(Tokens.secondaryText)
            SecureField("tasks.token", text: $token).textFieldStyle(.roundedBorder)
            if let text = errorText(error) { Text(text).font(.system(size: 13)).foregroundStyle(Tokens.orange) }
            HStack {
                PillButton(title: "tasks.connect", kind: .primary, action: save).disabled(token.isEmpty || busy)
                PillButton(title: "common.cancel") { dismiss() }
            }
        }
    }

    private func save() {
        let value = token.trimmingCharacters(in: .whitespacesAndNewlines)
        busy = true
        Task {
            do {
                try await TodoistSource.verify(token: value)
                Keychain.write(value, account: TaskAccount.todoist)
                TaskStore.shared.changed()
                dismiss()
            } catch { self.error = error as? TaskSourceError ?? .failed }
            busy = false
        }
    }
}

private struct NotionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var token = Keychain.read(TaskAccount.notion) ?? ""
    @State private var source = ""
    @State private var schema: NotionSchema?
    @State private var mapping: NotionMapping?
    @State private var error: TaskSourceError?
    @State private var busy = false

    var body: some View {
        SheetFrame(title: "tasks.notion.sheet.title") {
            if let schema, let mapping {
                columns(schema, mapping)
            } else {
                Text("tasks.notion.sheet.hint").font(.system(size: 13)).foregroundStyle(Tokens.secondaryText)
                SecureField("tasks.token", text: $token).textFieldStyle(.roundedBorder)
                TextField("tasks.notion.source", text: $source).textFieldStyle(.roundedBorder)
                if let text = errorText(error) { Text(text).font(.system(size: 13)).foregroundStyle(Tokens.orange) }
                HStack {
                    PillButton(title: "tasks.notion.find", kind: .primary, action: find).disabled(token.isEmpty || source.isEmpty || busy)
                    PillButton(title: "common.cancel") { dismiss() }
                }
            }
        }
        .onAppear {
            // Editing columns of an existing connection.
            if let existing = TaskStore.shared.notionMapping, !token.isEmpty {
                source = existing.dataSourceID
                find()
            }
        }
    }

    @ViewBuilder private func columns(_ schema: NotionSchema, _ mapping: NotionMapping) -> some View {
        let titles = schema.properties.filter { $0.type == "title" }.map(\.name)
        let dates = schema.properties.filter { $0.type == "date" }.map(\.name)
        let doneColumns = schema.properties.filter { $0.type == "status" || $0.type == "checkbox" }
        let status = doneColumns.first { $0.name == mapping.doneProperty && $0.type == "status" }
        Text(verbatim: schema.title).font(.system(size: 13)).foregroundStyle(Tokens.secondaryText)
        picker("tasks.notion.titleColumn", value: binding(\.titleProperty), options: titles)
        picker("tasks.notion.dateColumn", value: optional(\.dateProperty), options: dates)
        picker("tasks.notion.doneColumn", value: Binding(
            get: { mapping.doneProperty ?? "" },
            set: { name in
                guard var m = self.mapping else { return }
                m.doneProperty = name.isEmpty ? nil : name
                let column = doneColumns.first { $0.name == name }
                m.doneIsCheckbox = column?.type == "checkbox"
                if let column, column.type == "status" {
                    m.doneValue = column.doneOptions.first ?? column.options.last
                    m.openValue = column.options.first { $0 != m.doneValue }
                }
                self.mapping = m
            }), options: doneColumns.map(\.name))
        if let status {
            picker("tasks.notion.doneValue", value: optional(\.doneValue), options: status.options)
            picker("tasks.notion.openValue", value: optional(\.openValue), options: status.options)
        }
        HStack {
            PillButton(title: "common.done", kind: .primary) {
                TaskStore.shared.notionMapping = self.mapping
                dismiss()
            }
            PillButton(title: "common.cancel") { dismiss() }
        }
    }

    private func picker(_ title: LocalizedStringKey, value: Binding<String>, options: [String]) -> some View {
        HStack {
            Text(title).font(.system(size: 13))
            Spacer()
            Picker("", selection: value) {
                if title == "tasks.notion.dateColumn" || title == "tasks.notion.doneColumn" { Text("tasks.notion.none").tag("") }
                ForEach(options, id: \.self) { Text(verbatim: $0).tag($0) }
            }
            .labelsHidden().frame(width: 200)
        }
    }

    private func binding(_ path: WritableKeyPath<NotionMapping, String>) -> Binding<String> {
        Binding(get: { mapping?[keyPath: path] ?? "" }, set: { mapping?[keyPath: path] = $0 })
    }

    private func optional(_ path: WritableKeyPath<NotionMapping, String?>) -> Binding<String> {
        Binding(get: { mapping?[keyPath: path] ?? "" }, set: { mapping?[keyPath: path] = $0.isEmpty ? nil : $0 })
    }

    private func find() {
        busy = true
        let value = token.trimmingCharacters(in: .whitespacesAndNewlines)
        Task {
            do {
                let found = try await NotionSource.discover(token: value, input: source)
                let existing = TaskStore.shared.notionMapping
                Keychain.write(value, account: TaskAccount.notion)
                schema = found.schema
                mapping = (existing?.dataSourceID == found.id ? existing : nil) ?? NotionParser.guess(dataSourceID: found.id, schema: found.schema)
                if mapping == nil { error = .failed; schema = nil }
            } catch { self.error = error as? TaskSourceError ?? .failed }
            busy = false
        }
    }
}

private struct TrelloSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var key = ""
    @State private var token = ""
    @State private var error: TaskSourceError?
    @State private var busy = false

    var body: some View {
        SheetFrame(title: "tasks.trello.sheet.title") {
            Text("tasks.trello.sheet.hint").font(.system(size: 13)).foregroundStyle(Tokens.secondaryText)
            Button("tasks.trello.open") { if let url = URL(string: "https://trello.com/app-key") { NSWorkspace.shared.open(url) } }
            TextField("tasks.trello.key", text: $key).textFieldStyle(.roundedBorder)
            SecureField("tasks.token", text: $token).textFieldStyle(.roundedBorder)
            if let text = errorText(error) { Text(text).font(.system(size: 13)).foregroundStyle(Tokens.orange) }
            HStack {
                PillButton(title: "tasks.connect", kind: .primary, action: save).disabled(key.isEmpty || token.isEmpty || busy)
                PillButton(title: "common.cancel") { dismiss() }
            }
        }
    }

    private func save() {
        let k = key.trimmingCharacters(in: .whitespacesAndNewlines), t = token.trimmingCharacters(in: .whitespacesAndNewlines)
        busy = true
        Task {
            do {
                try await TrelloSource.verify(key: k, token: t)
                Keychain.write(k, account: TaskAccount.trelloKey)
                Keychain.write(t, account: TaskAccount.trelloToken)
                TaskStore.shared.changed()
                dismiss()
            } catch { self.error = error as? TaskSourceError ?? .failed }
            busy = false
        }
    }
}

private struct MicrosoftSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var client = Keychain.read(TaskAccount.msClient) ?? ""
    @State private var code: MicrosoftAuth.DeviceCode?
    @State private var error: TaskSourceError?
    @State private var busy = false
    @State private var waiting: Task<Void, Never>?

    var body: some View {
        SheetFrame(title: "tasks.ms.sheet.title") {
            if let code {
                Text("tasks.ms.sheet.code").font(.system(size: 13)).foregroundStyle(Tokens.secondaryText)
                Text(verbatim: code.userCode).font(.system(size: 28, weight: .bold, design: .monospaced)).textSelection(.enabled)
                PillButton(title: "tasks.ms.openPage", kind: .primary) {
                    if let url = URL(string: code.url) { NSWorkspace.shared.open(url) }
                }
                ProgressView().controlSize(.small)
            } else {
                Text("tasks.ms.sheet.hint").font(.system(size: 13)).foregroundStyle(Tokens.secondaryText)
                TextField("tasks.ms.client", text: $client).textFieldStyle(.roundedBorder)
            }
            if let text = errorText(error) { Text(text).font(.system(size: 13)).foregroundStyle(Tokens.orange) }
            HStack {
                if code == nil {
                    PillButton(title: "tasks.connect", kind: .primary, action: begin).disabled(client.isEmpty || busy)
                }
                PillButton(title: "common.cancel") { waiting?.cancel(); dismiss() }
            }
        }
    }

    private func begin() {
        let id = client.trimmingCharacters(in: .whitespacesAndNewlines)
        busy = true; error = nil
        waiting = Task {
            do {
                let started = try await MicrosoftAuth.begin(clientID: id)
                code = started
                try await MicrosoftAuth.finish(started, clientID: id)
                TaskStore.shared.changed()
                dismiss()
            } catch is CancellationError {
            } catch { self.error = error as? TaskSourceError ?? .failed; code = nil }
            busy = false
        }
    }
}
