import AppKit
import Observation
import NotchCore

/// One list from every connected source: refresh, cache, optimistic completion, undo.
/// Task titles are never logged.
@MainActor @Observable
final class TaskStore {
    static let shared = TaskStore()

    private(set) var items: [TaskItem] = []
    private(set) var errors: [TaskSourceID: TaskSourceError] = [:]
    private(set) var lastUpdated: Date?
    private(set) var isRefreshing = false
    /// A task just completed; "تراجع" shows for 4 seconds.
    private(set) var undoable: TaskItem?
    /// A failed action, shown briefly.
    private(set) var failure: TaskSourceError?
    var range: TaskRange = .today

    // Stored sources change what the connection state means, so views read this too.
    private(set) var revision = 0

    @ObservationIgnored private var lastRefresh = Date.distantPast
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var dueTimer: Timer?
    @ObservationIgnored private var alerted: Set<String> = []
    @ObservationIgnored private var undoTask: Task<Void, Never>?
    @ObservationIgnored private var failureTask: Task<Void, Never>?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    // MARK: Sources

    var notionMapping: NotionMapping? {
        get {
            UserDefaults.standard.data(forKey: Preferences.Key.tasksNotionMapping)
                .flatMap { try? JSONDecoder().decode(NotionMapping.self, from: $0) }
        }
        set {
            UserDefaults.standard.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: Preferences.Key.tasksNotionMapping)
            changed()
        }
    }

    func isConnected(_ id: TaskSourceID) -> Bool {
        switch id {
        case .todoist: Keychain.exists(TaskAccount.todoist)
        case .notion: Keychain.exists(TaskAccount.notion) && notionMapping != nil
        case .reminders: UserDefaults.standard.bool(forKey: Preferences.Key.tasksRemindersOn) && RemindersSource.authorized
        case .trello: Keychain.exists(TaskAccount.trelloKey) && Keychain.exists(TaskAccount.trelloToken)
        case .msTodo: Keychain.exists(TaskAccount.msRefresh)
        }
    }

    var connected: [TaskSourceID] { TaskSourceID.allCases.filter(isConnected) }

    private func source(_ id: TaskSourceID) -> TaskSource? {
        guard isConnected(id) else { return nil }
        switch id {
        case .todoist: return TodoistSource()
        case .notion: return notionMapping.map { NotionSource(mapping: $0) }
        case .reminders: return RemindersSource()
        case .trello: return TrelloSource()
        case .msTodo: return MicrosoftTodoSource()
        }
    }

    /// Called by the settings page after connecting or disconnecting.
    func changed() {
        revision += 1
        errors = errors.filter { isConnected($0.key) }
        items.removeAll { !isConnected($0.source) }
        save()
        Task { await refresh(force: true) }
    }

    func disconnect(_ id: TaskSourceID) {
        switch id {
        case .todoist: Keychain.delete(TaskAccount.todoist)
        case .notion:
            Keychain.delete(TaskAccount.notion)
            UserDefaults.standard.removeObject(forKey: Preferences.Key.tasksNotionMapping)
        case .reminders: UserDefaults.standard.set(false, forKey: Preferences.Key.tasksRemindersOn)
        case .trello:
            Keychain.delete(TaskAccount.trelloKey); Keychain.delete(TaskAccount.trelloToken)
        case .msTodo:
            Keychain.delete(TaskAccount.msRefresh); MicrosoftAuth.forget()
        }
        changed()
    }

    // MARK: Lifecycle

    func start() {
        load()
        // Every 5 minutes in the background, and after wake.
        timer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.refresh(force: false, maxAge: 240) }
        }
        dueTimer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.checkDue() }
        }
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in await self?.refresh(force: true) }
        })
        Task { await refresh(force: true) }
    }

    /// Refresh on open when older than 60 seconds.
    func refreshIfStale() { Task { await refresh(force: false, maxAge: 60) } }

    func refresh(force: Bool, maxAge: TimeInterval = 0) async {
        guard !isRefreshing, force || AppClock.now.timeIntervalSince(lastRefresh) >= maxAge else { return }
        let sources = connected.compactMap(source)
        guard !sources.isEmpty else { items = []; errors = [:]; return }
        isRefreshing = true
        defer { isRefreshing = false }

        // Each source on its own: one failing source never blocks the others.
        let results = await withTaskGroup(of: (TaskSourceID, Result<[TaskItem], TaskSourceError>).self) { group in
            for source in sources {
                group.addTask {
                    do {
                        var all: [TaskItem] = []
                        for range in TaskRange.allCases { all += try await source.tasks(for: range) }
                        var seen = Set<String>()
                        return (source.id, .success(all.filter { seen.insert($0.key).inserted }))
                    } catch let error as TaskSourceError {
                        return (source.id, .failure(error))
                    } catch {
                        return (source.id, .failure(.failed))
                    }
                }
            }
            var out: [(TaskSourceID, Result<[TaskItem], TaskSourceError>)] = []
            for await r in group { out.append(r) }
            return out
        }

        var next = items.filter { isConnected($0.source) }
        for (id, result) in results {
            switch result {
            case .success(let fresh):
                next.removeAll { $0.source == id }
                next += fresh
                errors[id] = nil
            case .failure(let error):
                errors[id] = error      // the cached items of this source stay
            }
        }
        items = next
        if results.contains(where: { if case .success = $0.1 { true } else { false } }) { lastUpdated = AppClock.now }
        lastRefresh = AppClock.now
        save()
    }

    // MARK: Views

    var visible: [TaskItem] {
        let show = UserDefaults.standard.bool(forKey: Preferences.Key.tasksShowCompleted)
        return TaskLogic.filter(items, range: range, now: AppClock.now, calendar: .current, showCompleted: show)
    }

    /// Unfinished first, then by time: what Home shows.
    func home(count: Int) -> [TaskItem] {
        let today = TaskLogic.sorted(items.filter { TaskLogic.range(of: $0, now: AppClock.now, calendar: .current) == .today }, calendar: .current)
        return Array(today.prefix(count))
    }

    // MARK: Actions

    func toggle(_ task: TaskItem) {
        let done = !task.isCompleted
        replace(task.key) { $0.isCompleted = done }
        guard let src = source(task.source) else { return }
        Task {
            do {
                try await src.setCompleted(task.id, done)
                if done { offerUndo(task) }
                // Closing a recurring task moves it to its next date.
                await refresh(force: true)
            } catch {
                replace(task.key) { $0.isCompleted = !done }
                fail(error as? TaskSourceError ?? .failed)
            }
        }
    }

    func undo() {
        guard let task = undoable else { return }
        undoTask?.cancel(); undoable = nil
        replace(task.key) { $0.isCompleted = false }
        guard let src = source(task.source) else { return }
        Task {
            do { try await src.setCompleted(task.id, false); await refresh(force: true) }
            catch { replace(task.key) { $0.isCompleted = true }; fail(error as? TaskSourceError ?? .failed) }
        }
    }

    func create(_ draft: TaskDraft, in id: TaskSourceID) async -> Bool {
        guard let src = source(id) else { fail(.notConfigured); return false }
        do {
            let item = try await src.create(draft)
            items.append(item)
            save()
            await refresh(force: true)
            return true
        } catch {
            fail(error as? TaskSourceError ?? .failed)
            return false
        }
    }

    private func replace(_ key: String, _ change: (inout TaskItem) -> Void) {
        guard let index = items.firstIndex(where: { $0.key == key }) else { return }
        change(&items[index])
        save()
    }

    private func offerUndo(_ task: TaskItem) {
        undoable = task
        undoTask?.cancel()
        undoTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { self?.undoable = nil }
        }
    }

    private func fail(_ error: TaskSourceError) {
        failure = error
        failureTask?.cancel()
        failureTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { self?.failure = nil }
        }
    }

    // MARK: Due alert

    private func checkDue() {
        guard UserDefaults.standard.bool(forKey: Preferences.Key.tasksAlertDue) else { return }
        let now = AppClock.now
        for task in items where !task.isCompleted {
            guard case let .dateTime(date)? = task.due, !alerted.contains(task.key),
                  date <= now, now.timeIntervalSince(date) < 90 else { continue }
            alerted.insert(task.key)
            AlertCenter.shared.post(AlertItem(id: "task.due.\(task.key)", payload: .taskDue(title: task.title),
                                              expiresAt: now.addingTimeInterval(10 * AlertCenter.durationScale)))
        }
    }

    // MARK: Cache

    private struct Cache: Codable { var items: [TaskItem]; var updated: Date? }

    private var cacheURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(Bundle.main.bundleIdentifier ?? "app", isDirectory: true)
            .appendingPathComponent("Tasks", isDirectory: true).appendingPathComponent("cache.json")
    }

    private func load() {
        guard let data = try? Data(contentsOf: cacheURL), let cache = try? JSONDecoder().decode(Cache.self, from: data) else { return }
        items = cache.items.filter { isConnected($0.source) }
        lastUpdated = cache.updated
    }

    private func save() {
        let url = cacheURL
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true,
                                                 attributes: [.posixPermissions: 0o700])
        guard let data = try? JSONEncoder().encode(Cache(items: items, updated: lastUpdated)) else { return }
        try? data.write(to: url, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}
