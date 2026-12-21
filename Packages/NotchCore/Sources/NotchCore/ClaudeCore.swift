import Foundation

// MARK: - Events written by the helper

public enum ClaudeEventKind: String, Codable, Sendable {
    case sessionStart, working, waiting, done, failed, idle, end, usage
}

public struct ClaudeUsageWindow: Codable, Equatable, Sendable {
    public var percent: Double
    /// Unix seconds.
    public var resetsAt: Double?
    public init(percent: Double, resetsAt: Double? = nil) { self.percent = percent; self.resetsAt = resetsAt }
}

/// The only things the helper keeps. Prompts, assistant text, tool input and
/// transcript paths never get this far.
public struct ClaudeEvent: Codable, Equatable, Sendable {
    public var kind: ClaudeEventKind
    public var sessionID: String
    /// Last part of the working folder.
    public var project: String?
    public var time: Double
    public var fiveHour: ClaudeUsageWindow?
    public var sevenDay: ClaudeUsageWindow?

    public init(kind: ClaudeEventKind, sessionID: String, project: String? = nil, time: Double,
                fiveHour: ClaudeUsageWindow? = nil, sevenDay: ClaudeUsageWindow? = nil) {
        self.kind = kind; self.sessionID = sessionID; self.project = project; self.time = time
        self.fiveHour = fiveHour; self.sevenDay = sevenDay
    }
}

public enum ClaudeHookInput {
    static let waitingTypes: Set<String> = ["permission_prompt", "elicitation_dialog", "agent_needs_input"]

    private static func project(_ object: [String: Any]) -> String? {
        guard let cwd = object["cwd"] as? String, !cwd.isEmpty else { return nil }
        let name = URL(fileURLWithPath: cwd).lastPathComponent
        return name.isEmpty || name == "/" ? nil : name
    }

    /// A hook event from Claude Code's stdin JSON. Returns nil for events we ignore.
    public static func hookEvent(from stdin: Data, now: Date = Date()) -> ClaudeEvent? {
        guard let object = try? JSONSerialization.jsonObject(with: stdin) as? [String: Any],
              let name = object["hook_event_name"] as? String,
              let session = object["session_id"] as? String, !session.isEmpty else { return nil }
        let kind: ClaudeEventKind
        switch name {
        case "SessionStart": kind = .sessionStart
        case "UserPromptSubmit", "PostToolUse": kind = .working
        case "Notification":
            guard let type = object["notification_type"] as? String, waitingTypes.contains(type) else { return nil }
            kind = .waiting
        case "Stop": kind = .done
        case "StopFailure": kind = .failed
        case "Interrupt": kind = .idle
        case "SessionEnd": kind = .end
        default: return nil
        }
        return ClaudeEvent(kind: kind, sessionID: session, project: project(object), time: now.timeIntervalSince1970)
    }

    /// The status line JSON: only the rate-limit numbers are kept.
    public static func usageEvent(from stdin: Data, now: Date = Date()) -> ClaudeEvent? {
        guard let object = try? JSONSerialization.jsonObject(with: stdin) as? [String: Any],
              let limits = object["rate_limits"] as? [String: Any] else { return nil }
        func window(_ key: String) -> ClaudeUsageWindow? {
            guard let w = limits[key] as? [String: Any], let pct = (w["used_percentage"] as? NSNumber)?.doubleValue else { return nil }
            return ClaudeUsageWindow(percent: pct, resetsAt: (w["resets_at"] as? NSNumber)?.doubleValue)
        }
        let five = window("five_hour"), week = window("seven_day")
        guard five != nil || week != nil else { return nil }
        return ClaudeEvent(kind: .usage, sessionID: (object["session_id"] as? String) ?? "", project: nil,
                           time: now.timeIntervalSince1970, fiveHour: five, sevenDay: week)
    }
}

// MARK: - Sessions

public enum ClaudeState: String, Sendable {
    case known, working, waiting, done, failed, idle
}

public struct ClaudeSession: Identifiable, Equatable, Sendable {
    public let id: String
    public var project: String
    public var state: ClaudeState
    public var since: Date
    public var lastSeen: Date
}

public struct ClaudeTransition: Equatable, Sendable {
    public var session: ClaudeSession
    public var from: ClaudeState?
}

public struct ClaudeSessionBook: Sendable {
    public private(set) var sessions: [String: ClaudeSession] = [:]
    public init() {}

    /// Applies one event; events must come in time order.
    @discardableResult
    public mutating func apply(_ event: ClaudeEvent) -> ClaudeTransition? {
        let time = Date(timeIntervalSince1970: event.time)
        switch event.kind {
        case .usage: return nil
        case .end:
            sessions[event.sessionID] = nil
            return nil
        default: break
        }
        let target: ClaudeState = switch event.kind {
        case .sessionStart: .known
        case .working: .working
        case .waiting: .waiting
        case .done: .done
        case .failed: .failed
        default: .idle
        }
        var session = sessions[event.sessionID]
            ?? ClaudeSession(id: event.sessionID, project: event.project ?? "", state: .known, since: time, lastSeen: time)
        let isNew = sessions[event.sessionID] == nil
        if let project = event.project, !project.isEmpty { session.project = project }
        session.lastSeen = max(session.lastSeen, time)
        var transition: ClaudeTransition?
        // A start event never overrides what the session is already doing.
        if event.kind == .sessionStart, !isNew {
            sessions[event.sessionID] = session
            return nil
        }
        if session.state != target || isNew {
            let from = isNew ? nil : session.state
            session.state = target
            session.since = time
            transition = ClaudeTransition(session: session, from: from)
        }
        sessions[event.sessionID] = session
        return transition
    }

    /// Sessions silent for 24 hours disappear.
    @discardableResult
    public mutating func prune(now: Date, silence: TimeInterval = 24 * 3600) -> [ClaudeSession] {
        let gone = sessions.values.filter { now.timeIntervalSince($0.lastSeen) > silence }
        for s in gone { sessions[s.id] = nil }
        return gone
    }

    /// Waiting first, then working, then the most recent.
    public var ordered: [ClaudeSession] {
        func rank(_ s: ClaudeSession) -> Int {
            switch s.state { case .waiting: 0; case .working: 1; case .failed: 2; case .done: 3; default: 4 }
        }
        return sessions.values.sorted { (rank($0), -$0.lastSeen.timeIntervalSince1970) < (rank($1), -$1.lastSeen.timeIntervalSince1970) }
    }
}

// MARK: - Usage

public struct ClaudeUsage: Equatable, Sendable {
    public var fiveHour: ClaudeUsageWindow?
    public var sevenDay: ClaudeUsageWindow?
    public var updated: Date?
    public init() {}

    public mutating func apply(_ event: ClaudeEvent) {
        guard event.kind == .usage else { return }
        // Either window can be missing; a missing one keeps its older value.
        if let w = event.fiveHour { fiveHour = w }
        if let w = event.sevenDay { sevenDay = w }
        updated = Date(timeIntervalSince1970: event.time)
    }

    public struct Reading: Equatable, Sendable {
        public var percent: Double
        /// The window has reset since the last data: 0% is an estimate.
        public var estimated: Bool
    }

    public static func reading(_ window: ClaudeUsageWindow?, now: Date) -> Reading? {
        guard let window else { return nil }
        if let reset = window.resetsAt, reset <= now.timeIntervalSince1970 { return Reading(percent: 0, estimated: true) }
        return Reading(percent: min(max(window.percent, 0), 100), estimated: false)
    }
}

// MARK: - Connecting to Claude Code's settings file

public enum ClaudeConnectError: Error, Equatable, Sendable {
    /// The file is not valid JSON (or not an object). It is never overwritten.
    case invalidJSON
}

public struct ClaudeConnectPlan: Sendable {
    public var before: String
    public var after: String
    public var newData: Data
    /// The status line that was there, to run as a wrapper and to restore.
    public var previousStatusLine: [String: String]?
    public var alreadyConnected: Bool
}

/// Pure functions over the settings JSON, so tests can use a temporary folder.
public enum ClaudeSettings {
    static let hookEvents: [(name: String, matcher: String?)] = [
        ("SessionStart", nil), ("UserPromptSubmit", nil),
        ("Notification", "permission_prompt|elicitation_dialog|agent_needs_input"),
        ("PostToolUse", nil), ("Stop", nil), ("StopFailure", nil), ("Interrupt", nil), ("SessionEnd", nil),
    ]

    public static func hookCommand(helper: String) -> String { "\(shellQuote(helper)) hook" }
    public static func statusCommand(helper: String) -> String { "\(shellQuote(helper)) statusline" }

    static func shellQuote(_ path: String) -> String { "'" + path.replacingOccurrences(of: "'", with: "'\\''") + "'" }

    static func parse(_ data: Data?) throws -> [String: Any] {
        guard let data, !data.isEmpty else { return [:] }
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw ClaudeConnectError.invalidJSON }
        return object
    }

    static func serialize(_ object: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
    }

    private static func isOurs(_ command: String?, helper: String) -> Bool {
        guard let command else { return false }
        return command.contains(helper)
    }

    private static func handlers(in group: [String: Any]) -> [[String: Any]] { group["hooks"] as? [[String: Any]] ?? [] }

    /// The parts of the file this app touches, as readable JSON.
    static func relevant(_ object: [String: Any]) -> String {
        var subset: [String: Any] = [:]
        if let hooks = object["hooks"] as? [String: Any] {
            let ours = hookEvents.map(\.name)
            let picked = hooks.filter { ours.contains($0.key) }
            if !picked.isEmpty { subset["hooks"] = picked }
        }
        if let status = object["statusLine"] { subset["statusLine"] = status }
        guard !subset.isEmpty, let data = try? serialize(subset) else { return "{ }" }
        return String(decoding: data, as: UTF8.self)
    }

    public static func plan(settings data: Data?, helper: String) throws -> ClaudeConnectPlan {
        var object = try parse(data)
        let before = relevant(object)
        var hooks = object["hooks"] as? [String: Any] ?? [:]
        var already = true
        for (name, matcher) in hookEvents {
            var groups = hooks[name] as? [[String: Any]] ?? []
            let has = groups.contains { handlers(in: $0).contains { isOurs($0["command"] as? String, helper: helper) } }
            if has { continue }
            already = false
            var group: [String: Any] = ["hooks": [["type": "command", "command": hookCommand(helper: helper), "async": true]]]
            if let matcher { group["matcher"] = matcher }
            groups.append(group)
            hooks[name] = groups
        }
        object["hooks"] = hooks

        var previous: [String: String]?
        let status = object["statusLine"] as? [String: Any]
        if isOurs(status?["command"] as? String, helper: helper) {
            // Already wrapped; keep whatever was saved earlier.
        } else {
            already = false
            if let status, let command = status["command"] as? String {
                previous = ["command": command]
                for key in ["padding", "refreshInterval"] { if let value = status[key] { previous?[key] = "\(value)" } }
            }
            var replacement: [String: Any] = ["type": "command", "command": statusCommand(helper: helper)]
            for key in ["padding", "refreshInterval"] { if let value = status?[key] { replacement[key] = value } }
            object["statusLine"] = replacement
        }
        return ClaudeConnectPlan(before: before, after: relevant(object), newData: try serialize(object),
                                 previousStatusLine: previous, alreadyConnected: already)
    }

    /// Removes only our entries and restores the previous status line.
    public static func disconnect(settings data: Data?, helper: String, previousStatusLine: [String: String]?) throws -> Data {
        var object = try parse(data)
        if var hooks = object["hooks"] as? [String: Any] {
            for (name, value) in hooks {
                guard var groups = value as? [[String: Any]] else { continue }
                groups = groups.compactMap { group in
                    var group = group
                    let kept = handlers(in: group).filter { !isOurs($0["command"] as? String, helper: helper) }
                    if kept.isEmpty { return nil }
                    group["hooks"] = kept
                    return group
                }
                hooks[name] = groups.isEmpty ? nil : groups
            }
            object["hooks"] = hooks.isEmpty ? nil : hooks
        }
        if let status = object["statusLine"] as? [String: Any], isOurs(status["command"] as? String, helper: helper) {
            if let previous = previousStatusLine, let command = previous["command"] {
                var restored: [String: Any] = ["type": "command", "command": command]
                for key in ["padding", "refreshInterval"] {
                    if let text = previous[key], let number = Int(text) { restored[key] = number }
                }
                object["statusLine"] = restored
            } else {
                object["statusLine"] = nil
            }
        }
        return try serialize(object)
    }

    public static func isConnected(settings data: Data?, helper: String) -> Bool {
        guard let object = try? parse(data) else { return false }
        let hooks = object["hooks"] as? [String: Any] ?? [:]
        return hooks.values.contains { value in
            (value as? [[String: Any]])?.contains { handlers(in: $0).contains { isOurs($0["command"] as? String, helper: helper) } } ?? false
        }
    }

    /// Backs up, then writes atomically. Returns the backup URL. Nothing is
    /// written if the file cannot be read as JSON.
    @discardableResult
    public static func write(_ data: Data, to url: URL, backupStamp: String) throws -> URL? {
        let fm = FileManager.default
        var backup: URL?
        if fm.fileExists(atPath: url.path) {
            let target = url.deletingLastPathComponent().appendingPathComponent(url.lastPathComponent + ".backup-" + backupStamp)
            try fm.copyItem(at: url, to: target)
            backup = target
        } else {
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        }
        try data.write(to: url, options: .atomic)
        return backup
    }
}
