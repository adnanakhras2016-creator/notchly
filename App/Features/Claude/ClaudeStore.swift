import AppKit
import Observation
import NotchCore

/// Claude Code sessions and usage, from the files the helper writes.
/// Prompts, tool input and transcripts never reach this app.
@MainActor @Observable
final class ClaudeStore {
    static let shared = ClaudeStore()

    private(set) var book = ClaudeSessionBook()
    private(set) var usage = ClaudeUsage()
    private(set) var connected = false

    var sessions: [ClaudeSession] { book.ordered }

    @ObservationIgnored private var watcher: DispatchSourceFileSystemObject?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var alertedWindows: Set<String> = []

    // MARK: Paths

    /// Named after the app, taken from the bundle so the name lives in one place.
    private var supportFolder: URL {
        let name = (Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String) ?? Bundle.main.bundleIdentifier ?? "app"
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent(name, isDirectory: true)
    }
    private var eventsFolder: URL { supportFolder.appendingPathComponent("events", isDirectory: true) }
    private var helperURL: URL { supportFolder.appendingPathComponent("bin/claude-hook") }
    private var previousStatusFile: URL { supportFolder.appendingPathComponent("previous-statusline.json") }
    /// Claude Code's own file. Only the Connect and Disconnect actions touch it.
    private var settingsURL: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/settings.json")
    }

    // MARK: Lifecycle

    /// Usage survives a restart: Claude Code only sends it while a session runs.
    private static let usageKey = "claude.lastUsage"
    private func saveUsage() {
        let saved = SavedUsage(five: usage.fiveHour, week: usage.sevenDay, updated: usage.updated?.timeIntervalSince1970)
        if let data = try? JSONEncoder().encode(saved) { UserDefaults.standard.set(data, forKey: Self.usageKey) }
    }
    private func loadUsage() {
        guard let data = UserDefaults.standard.data(forKey: Self.usageKey),
              let saved = try? JSONDecoder().decode(SavedUsage.self, from: data) else { return }
        usage.fiveHour = saved.five
        usage.sevenDay = saved.week
        usage.updated = saved.updated.map { Date(timeIntervalSince1970: $0) }
    }
    private struct SavedUsage: Codable {
        var five: ClaudeUsageWindow?
        var week: ClaudeUsageWindow?
        var updated: Double?
    }

    func start() {
        loadUsage()
        try? FileManager.default.createDirectory(at: eventsFolder, withIntermediateDirectories: true,
                                                 attributes: [.posixPermissions: 0o700])
        refreshConnection()
        processEvents()
        watch()
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    func stop() { watcher?.cancel(); timer?.invalidate() }

    private func watch() {
        let fd = open(eventsFolder.path, O_EVTONLY)
        guard fd >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: .write, queue: .main)
        source.setEventHandler { [weak self] in Task { @MainActor in self?.processEvents() } }
        source.setCancelHandler { close(fd) }
        source.resume()
        watcher = source
    }

    private var tickCount = 0
    private func tick() {
        // The folder watcher is the fast path; this catches anything it missed.
        processEvents()
        tickCount += 1
        if tickCount % 30 == 0 {
            book.prune(now: AppClock.now)
            refreshConnection()
        }
    }

    // MARK: Events

    private func processEvents() {
        let fm = FileManager.default
        guard let names = try? fm.contentsOfDirectory(atPath: eventsFolder.path) else { return }
        var batch: [ClaudeEvent] = []
        for name in names where name.hasSuffix(".json") && !name.hasPrefix(".") {
            let url = eventsFolder.appendingPathComponent(name)
            if let data = try? Data(contentsOf: url), let event = try? JSONDecoder().decode(ClaudeEvent.self, from: data) {
                batch.append(event)
            }
            try? fm.removeItem(at: url)
        }
        guard !batch.isEmpty else { return }
        for event in batch.sorted(by: { $0.time < $1.time }) { apply(event) }
    }

    private func apply(_ event: ClaudeEvent) {
        // Old events replayed after launch update state but never raise alerts.
        let live = AppClock.now.timeIntervalSince1970 - event.time < 30
        if event.kind == .usage {
            usage.apply(event)
            saveUsage()
            checkUsageAlert(live: live)
            return
        }
        let before = book.sessions[event.sessionID]
        let transition = book.apply(event)
        // Anything but waiting clears a waiting alert, so a denied permission cannot leave it stuck.
        if before?.state == .waiting, book.sessions[event.sessionID]?.state != .waiting {
            AlertCenter.shared.remove(id: "claude.waiting.\(event.sessionID)")
        }
        guard live, let transition else { return }
        let defaults = UserDefaults.standard
        let project = transition.session.project
        switch transition.session.state {
        case .waiting where defaults.bool(forKey: Preferences.Key.claudeAlertWaiting):
            AlertCenter.shared.post(AlertItem(id: "claude.waiting.\(event.sessionID)", payload: .claudeWaiting(project: project), expiresAt: nil))
            sound()
        case .done where defaults.bool(forKey: Preferences.Key.claudeAlertDone):
            finished(project: project, failed: false, id: event.sessionID)
        case .failed where defaults.bool(forKey: Preferences.Key.claudeAlertError):
            finished(project: project, failed: true, id: event.sessionID)
        default: break
        }
    }

    private func finished(project: String, failed: Bool, id: String) {
        AlertCenter.shared.post(AlertItem(id: "claude.finished.\(id)", payload: .claudeFinished(project: project, failed: failed),
                                          expiresAt: AppClock.now.addingTimeInterval(5 * AlertCenter.durationScale)))
        sound()
    }

    private func sound() {
        if UserDefaults.standard.string(forKey: Preferences.Key.claudeSound) != "none" { NSSound(named: "Tink")?.play() }
    }

    /// Once per window when usage passes the chosen threshold.
    private func checkUsageAlert(live: Bool) {
        let threshold = UserDefaults.standard.double(forKey: Preferences.Key.claudeThreshold)
        for (key, window, enabled) in [("five", usage.fiveHour, UserDefaults.standard.bool(forKey: Preferences.Key.claudeShow5h)),
                                       ("week", usage.sevenDay, UserDefaults.standard.bool(forKey: Preferences.Key.claudeShowWeek))] {
            guard enabled, let window, window.percent >= threshold else { continue }
            let id = "\(key):\(Int(window.resetsAt ?? 0))"
            guard alertedWindows.insert(id).inserted, live else { continue }
            AlertCenter.shared.post(AlertItem(id: "claude.usage.\(key)", payload: .claudeUsage(percent: Int(window.percent.rounded())),
                                              expiresAt: AppClock.now.addingTimeInterval(5 * AlertCenter.durationScale)))
        }
    }

    // MARK: Connect

    enum ConnectFailure: Error { case invalidJSON, changed, other }

    func refreshConnection() {
        let data = try? Data(contentsOf: settingsURL)
        connected = ClaudeSettings.isConnected(settings: data, helper: helperURL.path)
    }

    /// Step 1 and 2: read the file and build the readable before and after. Writes nothing.
    func prepareConnect() throws -> ClaudeConnectPlan {
        let data = try? Data(contentsOf: settingsURL)
        do { return try ClaudeSettings.plan(settings: data, helper: helperURL.path) }
        catch ClaudeConnectError.invalidJSON { throw ConnectFailure.invalidJSON }
    }

    /// Step 3, only after the user confirmed what `prepareConnect` showed.
    func commitConnect(_ shown: ClaudeConnectPlan) throws {
        let data = try? Data(contentsOf: settingsURL)
        let plan: ClaudeConnectPlan
        do { plan = try ClaudeSettings.plan(settings: data, helper: helperURL.path) }
        catch { throw ConnectFailure.invalidJSON }
        // The file changed while the sheet was open: show it again instead of writing something unseen.
        guard plan.after == shown.after else { throw ConnectFailure.changed }
        do {
            try installHelper()
            if let previous = plan.previousStatusLine, let saved = try? JSONSerialization.data(withJSONObject: previous) {
                try saved.write(to: previousStatusFile, options: .atomic)
                try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: previousStatusFile.path)
            }
            try ClaudeSettings.write(plan.newData, to: settingsURL, backupStamp: Self.stamp())
        } catch { throw ConnectFailure.other }
        refreshConnection()
    }

    /// Removes only our entries and restores the previous status line.
    func disconnect() throws {
        let data = try? Data(contentsOf: settingsURL)
        let previous = (try? Data(contentsOf: previousStatusFile))
            .flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: String] }
        do {
            let result = try ClaudeSettings.disconnect(settings: data, helper: helperURL.path, previousStatusLine: previous)
            try ClaudeSettings.write(result, to: settingsURL, backupStamp: Self.stamp())
            try? FileManager.default.removeItem(at: previousStatusFile)
        } catch ClaudeConnectError.invalidJSON { throw ConnectFailure.invalidJSON }
        catch { throw ConnectFailure.other }
        refreshConnection()
    }

    private func installHelper() throws {
        guard let bundled = Bundle.main.url(forResource: "claude-hook", withExtension: nil) else { throw ConnectFailure.other }
        let fm = FileManager.default
        try fm.createDirectory(at: helperURL.deletingLastPathComponent(), withIntermediateDirectories: true,
                               attributes: [.posixPermissions: 0o700])
        try? fm.removeItem(at: helperURL)
        try fm.copyItem(at: bundled, to: helperURL)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: helperURL.path)
    }

    private static func stamp() -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyyMMdd-HHmmss"
        return f.string(from: Date())
    }

    // MARK: Open session

    /// Brings the chosen terminal forward. A specific window cannot be promised.
    func openSession() {
        let ids = ["terminal": "com.apple.Terminal", "iterm": "com.googlecode.iterm2",
                   "ghostty": "com.mitchellh.ghostty", "warp": "dev.warp.Warp-Stable"]
        let pick = UserDefaults.standard.string(forKey: Preferences.Key.claudeTerminal) ?? Preferences.Default.claudeTerminal
        guard let id = ids[pick], let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }
}
