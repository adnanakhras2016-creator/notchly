import Foundation

/// Command ids understood by the Now Playing adapter (`send <id>`).
public enum MediaCommandID {
    public static let play = 0
    public static let pause = 1
    public static let togglePlayPause = 2
    public static let nextTrack = 4
    public static let previousTrack = 5
}

public struct MediaCommand: Equatable, Sendable {
    public let id: Int
    public let enabled: Bool
}

public struct NowPlayingInfo: Equatable, Sendable {
    public var title: String
    public var artist: String?
    public var album: String?
    /// The app that plays: the parent app when a helper process plays (browsers).
    public var bundleID: String
    public var playing: Bool
    public var duration: TimeInterval?
    /// Elapsed time at `timestamp`.
    public var elapsed: TimeInterval
    public var timestamp: Date?
    public var rate: Double
    public var artwork: Data?
    public var commands: [MediaCommand]

    /// Playback position now, advanced locally from the last report.
    public func position(at now: Date) -> TimeInterval {
        var value = elapsed
        if playing, let timestamp {
            value += max(now.timeIntervalSince(timestamp), 0) * (rate > 0 ? rate : 1)
        }
        if let duration, duration > 0 { value = min(value, duration) }
        return max(value, 0)
    }

    /// True when the current app lets us send this command right now.
    public func supports(_ id: Int) -> Bool {
        commands.contains { $0.id == id && $0.enabled }
    }

    /// Same track, ignoring position and play state.
    public func isSameTrack(as other: NowPlayingInfo) -> Bool {
        title == other.title && artist == other.artist && bundleID == other.bundleID
    }
}

/// Merges the adapter's `stream` lines into one state. Every field is optional;
/// unknown or malformed data is ignored rather than fatal.
public struct NowPlayingStream: Sendable {
    private var payload: [String: JSONValue] = [:]

    public init() {}

    /// Applies one line. Returns false when the line was not usable.
    @discardableResult
    public mutating func apply(line: Data) -> Bool {
        guard let object = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
              let incoming = object["payload"] as? [String: Any] else { return false }
        let diff = (object["diff"] as? Bool) ?? false
        let converted = incoming.mapValues(JSONValue.init)
        if !diff { payload = [:] }
        for (key, value) in converted {
            if case .null = value { payload[key] = nil } else { payload[key] = value }
        }
        return true
    }

    public var info: NowPlayingInfo? {
        guard let title = payload["title"]?.string, !title.isEmpty,
              let bundle = payload["parentApplicationBundleIdentifier"]?.string ?? payload["bundleIdentifier"]?.string
        else { return nil }
        // Times arrive in seconds, or in microseconds with `--micros`.
        func seconds(_ plain: String, _ micros: String) -> Double? {
            if let v = payload[micros]?.number { return v / 1_000_000 }
            return payload[plain]?.number
        }
        var timestamp: Date?
        if let micros = payload["timestampEpochMicros"]?.number {
            timestamp = Date(timeIntervalSince1970: micros / 1_000_000)
        } else if let text = payload["timestamp"]?.string {
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            timestamp = formatter.date(from: text) ?? ISO8601DateFormatter().date(from: text)
        } else if let epoch = payload["timestamp"]?.number {
            timestamp = Date(timeIntervalSince1970: epoch)
        }
        let commands: [MediaCommand] = (payload["supportedCommands"]?.array ?? []).compactMap { entry in
            guard let id = entry.object?["id"]?.number else { return nil }
            return MediaCommand(id: Int(id), enabled: entry.object?["enabled"]?.bool ?? true)
        }
        return NowPlayingInfo(
            title: title,
            artist: payload["artist"]?.string,
            album: payload["album"]?.string,
            bundleID: bundle,
            playing: payload["playing"]?.bool ?? false,
            duration: seconds("duration", "durationMicros"),
            elapsed: seconds("elapsedTime", "elapsedTimeMicros") ?? 0,
            timestamp: timestamp,
            rate: payload["playbackRate"]?.number ?? 1,
            artwork: payload["artworkData"]?.string.flatMap { Data(base64Encoded: $0) },
            commands: commands
        )
    }
}

/// Small Sendable JSON value, so the merged state can cross threads.
enum JSONValue: Sendable, Equatable {
    case null, bool(Bool), number(Double), string(String)
    case array([JSONValue]), object([String: JSONValue])

    init(_ any: Any) {
        switch any {
        case is NSNull: self = .null
        case let n as NSNumber:
            self = CFGetTypeID(n) == CFBooleanGetTypeID() ? .bool(n.boolValue) : .number(n.doubleValue)
        case let s as String: self = .string(s)
        case let a as [Any]: self = .array(a.map(JSONValue.init))
        case let o as [String: Any]: self = .object(o.mapValues(JSONValue.init))
        default: self = .null
        }
    }

    var string: String? { if case .string(let v) = self { v } else { nil } }
    var number: Double? { if case .number(let v) = self { v } else { nil } }
    var bool: Bool? { if case .bool(let v) = self { v } else { nil } }
    var array: [JSONValue]? { if case .array(let v) = self { v } else { nil } }
    var object: [String: JSONValue]? { if case .object(let v) = self { v } else { nil } }
}
