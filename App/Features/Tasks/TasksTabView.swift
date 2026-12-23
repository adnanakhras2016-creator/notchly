import SwiftUI
import NotchCore

extension TaskSourceID {
    var displayName: LocalizedStringKey {
        switch self {
        case .todoist: "Todoist"
        case .notion: "Notion"
        case .reminders: "tasks.reminders"
        case .trello: "Trello"
        case .msTodo: "Microsoft To Do"
        }
    }
    var plainName: String {
        switch self {
        case .todoist: "Todoist"
        case .notion: "Notion"
        case .reminders: Formatting.string("tasks.reminders")
        case .trello: "Trello"
        case .msTodo: "Microsoft To Do"
        }
    }
    /// Trello cards belong to a board and list, so new cards are made in Trello itself.
    var canCreate: Bool { self != .trello }
    var dotColor: Color {
        switch self {
        case .todoist: Color(hex: 0xFF6B5E)
        case .notion: Color.white
        case .reminders: Tokens.blue
        case .trello: Color(hex: 0x4C9AFF)
        case .msTodo: Color(hex: 0x6C8CFF)
        }
    }
}

/// Tasks tab, as in Tasks.png: filters and "new task" on top, one row per task.
struct TasksTabView: View {
    let state: NotchState
    @Bindable private var store = TaskStore.shared
    @State private var adding = false

    private let ranges: [(TaskRange, LocalizedStringKey)] = [
        (.today, "tasks.range.today"), (.upcoming, "tasks.range.upcoming"), (.overdue, "tasks.range.overdue"),
    ]

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                if adding {
                    NewTaskForm(state: state) { adding = false }
                } else {
                    header.frame(height: 32).padding(.top, 14)
                    list.padding(.top, 8)
                }
            }
            overlay.padding(.bottom, 6)
        }
        .frame(width: 740, height: 227, alignment: .top)
        .environment(\.layoutDirection, AppLanguage.direction)
        .onAppear { store.refreshIfStale() }
        .onDisappear { adding = false }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 8) {
            ForEach(ranges, id: \.0) { range, title in
                let selected = store.range == range
                Button { store.range = range } label: {
                    Text(title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(selected ? Color.black : Tokens.text)
                        .padding(.horizontal, 14).frame(height: 32)
                        .background(Capsule().fill(selected ? Color.white : Tokens.controlFill))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
            Spacer(minLength: 8)
            if let stale { Text(stale).font(.system(size: 12)).foregroundStyle(Tokens.secondaryText) }
            if !store.connected.isEmpty {
                Button { adding = true } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "plus").font(.system(size: 13, weight: .semibold))
                        Text("tasks.new").font(.system(size: 14, weight: .semibold))
                    }
                    .foregroundStyle(Tokens.text)
                    .padding(.horizontal, 16).frame(height: 32)
                    .background(Capsule().fill(Tokens.controlFill))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 25)
    }

    /// "آخر تحديث قبل …" while a source cannot be reached.
    private var stale: String? {
        guard store.errors.values.contains(.offline) || store.errors.values.contains(.failed), let updated = store.lastUpdated else { return nil }
        let minutes = max(Int(AppClock.now.timeIntervalSince(updated) / 60), 0)
        let template = Formatting.string(minutes < 1 ? "tasks.updated.now" : "tasks.updated.ago")
        return minutes < 1 ? template : String(format: template, Formatting.duration(minutes: minutes))
    }

    // MARK: List

    @ViewBuilder private var list: some View {
        let expired = store.errors.filter { $0.value == .unauthorized }.keys.sorted { $0.rawValue < $1.rawValue }
        if store.connected.isEmpty {
            message("tasks.none", hint: "tasks.none.hint", button: ("tasks.openSettings", { SettingsWindowController.shared.show() }))
        } else {
            VStack(spacing: 6) {
                ForEach(expired, id: \.self) { id in
                    HStack {
                        Text("tasks.expired \(id.plainName)").font(.system(size: 13)).foregroundStyle(Tokens.orange)
                        Spacer()
                        Button("tasks.reconnect") { SettingsWindowController.shared.show() }
                            .buttonStyle(.plain).font(.system(size: 13, weight: .semibold)).foregroundStyle(Tokens.text)
                    }
                    .padding(.horizontal, 12).frame(height: 26)
                    .background(Capsule().fill(Tokens.orange.opacity(0.16)))
                }
                let rows = store.visible
                if rows.isEmpty {
                    if expired.isEmpty { message("tasks.empty", hint: nil, button: nil) }
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 6) {
                            ForEach(rows) { TaskRow(task: $0) }
                        }
                    }
                }
            }
            .padding(.horizontal, 25)
        }
    }

    private func message(_ title: LocalizedStringKey, hint: LocalizedStringKey?, button: (LocalizedStringKey, () -> Void)?) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "checkmark.circle").font(.system(size: 26, weight: .light)).foregroundStyle(Tokens.secondaryText)
            Text(title).font(.system(size: 14, weight: .semibold)).foregroundStyle(Tokens.text)
            if let hint { Text(hint).font(.system(size: 13)).foregroundStyle(Tokens.secondaryText) }
            if let button { PillButton(title: button.0, kind: .primary, action: button.1) }
        }
        .frame(maxWidth: .infinity, minHeight: 120)
    }

    // MARK: Undo and failure

    @ViewBuilder private var overlay: some View {
        if store.undoable != nil {
            HStack(spacing: 14) {
                Text("tasks.completed").font(.system(size: 13)).foregroundStyle(Tokens.text)
                Button("tasks.undo") { store.undo() }
                    .buttonStyle(.plain).font(.system(size: 13, weight: .semibold)).foregroundStyle(Tokens.blue)
            }
            .padding(.horizontal, 16).frame(height: 32)
            .background(Capsule().fill(Color(hex: 0x2A2A30)))
            .transition(.opacity)
        } else if let failure = store.failure {
            Text(failure == .unauthorized ? "tasks.error.expired" : failure == .offline ? "tasks.error.offline" : "tasks.error.failed")
                .font(.system(size: 13)).foregroundStyle(Tokens.text)
                .padding(.horizontal, 16).frame(height: 32)
                .background(Capsule().fill(Tokens.red.opacity(0.85)))
        }
    }
}

private struct TaskRow: View {
    let task: TaskItem
    private let store = TaskStore.shared

    var body: some View {
        HStack(spacing: 12) {
            Button { store.toggle(task) } label: {
                ZStack {
                    if task.isCompleted {
                        Circle().fill(Tokens.green)
                        Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
                    } else {
                        Circle().strokeBorder(Color.white.opacity(0.55), lineWidth: 1.5)
                    }
                }
                .frame(width: 22, height: 22)
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(task.isCompleted ? "tasks.markOpen" : "tasks.markDone"))

            Text(verbatim: task.title)
                .font(.system(size: 15, weight: .semibold))
                .strikethrough(task.isCompleted)
                .foregroundStyle(task.isCompleted ? Tokens.secondaryText : Tokens.text)
                .lineLimit(1)
            Spacer(minLength: 8)
            HStack(spacing: 6) {
                if let project = task.project { Text(verbatim: project) }
                Circle().fill(task.source.dotColor).frame(width: 7, height: 7)
                Text(task.source.displayName)
            }
            .font(.system(size: 13)).foregroundStyle(Tokens.secondaryText).lineLimit(1)
            .frame(width: 190, alignment: .trailing)
            trailing.font(.system(size: 14)).monospacedDigit().frame(width: 84, alignment: .leading)
        }
        .padding(.horizontal, 14)
        .frame(height: 33)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Tokens.cardFill))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Tokens.cardLine, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var trailing: some View {
        if task.isCompleted {
            Text("tasks.doneLabel").foregroundStyle(Tokens.secondaryText)
        } else if let due = task.due {
            TimelineView(.periodic(from: .now, by: 30)) { context in
                let late = isSoon(due, now: AppClock.shifted(context.date))
                Text(verbatim: label(due)).foregroundStyle(late ? Tokens.orange : Tokens.text)
            }
        }
    }

    private func isSoon(_ due: TaskDue, now: Date) -> Bool {
        if case let .dateTime(date) = due { return date.timeIntervalSince(now) < 3600 }
        return false
    }

    private func label(_ due: TaskDue) -> String {
        let cal = Calendar.current
        let day = due.dayStart(in: cal)
        var parts: [String] = []
        if day != cal.startOfDay(for: AppClock.now) {
            let c = cal.dateComponents([.day, .month], from: day)
            parts.append("\(c.day ?? 0) \(Formatting.month(c.month ?? 1))")
        }
        if case let .dateTime(date) = due { parts.append(Formatting.time(date, in: .current)) }
        return parts.joined(separator: " ")
    }
}

/// One title field and a date: no natural-language parsing.
private struct NewTaskForm: View {
    let state: NotchState
    let close: () -> Void
    private let store = TaskStore.shared
    @AppStorage(Preferences.Key.tasksNewSource) private var preferred = Preferences.Default.tasksNewSource
    @State private var title = ""
    @State private var source: TaskSourceID = .todoist
    @State private var hasDate = true
    @State private var hasTime = false
    @State private var date = Date()
    @State private var saving = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .trailing, spacing: 14) {
            TextField("tasks.new.title", text: $title)
                .textFieldStyle(.plain).font(.system(size: 17, weight: .semibold))
                .focused($focused)
                .padding(.horizontal, 16).frame(height: 44)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Tokens.controlFill))
                .onSubmit(submit)
            HStack(spacing: 14) {
                Picker("tasks.new.source", selection: $source) {
                    ForEach(store.connected.filter(\.canCreate), id: \.self) { Text($0.displayName).tag($0) }
                }
                .labelsHidden().frame(width: 150)
                Toggle("tasks.new.hasDate", isOn: $hasDate).toggleStyle(.switch)
                if hasDate {
                    DatePicker("", selection: $date, displayedComponents: hasTime ? [.date, .hourAndMinute] : [.date])
                        .labelsHidden().environment(\.locale, Formatting.locale)
                    Toggle("tasks.new.hasTime", isOn: $hasTime).toggleStyle(.switch)
                }
                Spacer()
            }
            .font(.system(size: 13)).foregroundStyle(Tokens.text)
            HStack(spacing: 10) {
                PillButton(title: "tasks.new.add", kind: .primary, action: submit)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty || saving)
                PillButton(title: "common.cancel", action: close)
                Spacer()
            }
        }
        .padding(.horizontal, 25).padding(.top, 20)
        .onAppear {
            let usable = store.connected.filter(\.canCreate)
            source = usable.contains(where: { $0.rawValue == preferred }) ? TaskSourceID(rawValue: preferred)! : (usable.first ?? .todoist)
            state.isBusy = true
            state.onKeyboardRequest?(true)
            DispatchQueue.main.async { focused = true }
        }
        .onDisappear {
            state.isBusy = false
            state.onKeyboardRequest?(false)
        }
        .onExitCommand(perform: close)
    }

    private func submit() {
        let text = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !saving else { return }
        saving = true
        var due: TaskDue?
        if hasDate {
            if hasTime { due = .dateTime(date) }
            else { let c = Calendar.current.dateComponents([.year, .month, .day], from: date); due = .date(year: c.year!, month: c.month!, day: c.day!) }
        }
        Task {
            let ok = await store.create(TaskDraft(title: text, due: due), in: source)
            saving = false
            if ok { close() }
        }
    }
}
