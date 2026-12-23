import Foundation

public enum ServiceKind: String, Sendable, Equatable, CaseIterable { case gmail, slack, figma }

/// What a closed-notch alert says. More cases arrive with later milestones.
public enum AlertPayload: Equatable, Sendable {
    /// `offsetMinutes` is 180, 120, 60 or 0 (the call to prayer itself).
    case prayerReminder(prayer: PrayerName, offsetMinutes: Int)
    /// Within 15 minutes of a prayer; the minutes are computed when drawn.
    case prayerNear(prayer: PrayerName, at: Date)
    /// Music is playing; what is drawn depends on the chosen look.
    case musicPlaying
    /// A task has come due.
    case taskDue(title: String)
    /// Claude Code waits for the user's approval; lasts until resolved.
    case claudeWaiting(project: String)
    /// Claude Code finished or stopped.
    case claudeFinished(project: String, failed: Bool)
    /// Usage passed the chosen threshold.
    case claudeUsage(percent: Int)
    /// Something was copied. Only the kind (and a color's hex) is kept, never the content.
    case copied(kind: ClipKind, colorHex: String?)
    /// New items waiting in a connected service (mail, chat, design comments).
    case service(kind: ServiceKind, count: Int)
    /// A meeting with a join link starts within a minute.
    case meetingSoon(title: String, at: Date)
    /// Volume or brightness changed; `muted` only for volume.
    case level(kind: LevelKind, value: Double, muted: Bool)

    /// Lower wins. Numbers follow the table in PROJECT.md section 6.
    public var priority: Int {
        switch self {
        case .prayerReminder: 3
        case .prayerNear: 7
        case .musicPlaying: 8
        case .taskDue: 4
        case .claudeWaiting: 2
        case .claudeFinished, .claudeUsage: 5
        case .copied: 6
        case .level: 1
        case .service: 5
        case .meetingSoon: 4
        }
    }
}

public struct AlertItem: Equatable, Sendable, Identifiable {
    public let id: String
    public let payload: AlertPayload
    /// nil means it stays until it is removed.
    public let expiresAt: Date?

    public init(id: String, payload: AlertPayload, expiresAt: Date?) {
        self.id = id
        self.payload = payload
        self.expiresAt = expiresAt
    }
}

/// One queue; the highest-priority live item is the one drawn. When it ends
/// the next one returns. Ties go to the newest.
public struct AlertQueue: Sendable {
    private var items: [AlertItem] = []

    public init() {}

    public mutating func post(_ item: AlertItem) {
        items.removeAll { $0.id == item.id }
        items.append(item)
    }

    public mutating func remove(id: String) {
        items.removeAll { $0.id == id }
    }

    /// Drops expired items and returns the one to draw.
    public mutating func current(at now: Date) -> AlertItem? {
        items.removeAll { ($0.expiresAt ?? .distantFuture) <= now }
        var best: AlertItem?
        for item in items where best == nil || item.payload.priority <= best!.payload.priority {
            best = item
        }
        return best
    }

    /// The earliest moment the drawn item can change by itself.
    public func nextExpiry() -> Date? {
        items.compactMap(\.expiresAt).min()
    }
}
