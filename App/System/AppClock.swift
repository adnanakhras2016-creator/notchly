import Foundation

/// The app's notion of "now". A development launch argument
/// `--simulate-now 2026-12-18T09:28:30+02:00` shifts it so reminders can be
/// seen without waiting; the clock keeps running from that moment.
enum AppClock {
    static let offset: TimeInterval = {
        let args = CommandLine.arguments
        guard let index = args.firstIndex(of: "--simulate-now"), index + 1 < args.count,
              let target = ISO8601DateFormatter().date(from: args[index + 1]) else { return 0 }
        return target.timeIntervalSinceNow
    }()

    static var now: Date { Date().addingTimeInterval(offset) }

    /// Converts a date from a timeline (real time) into app time.
    static func shifted(_ real: Date) -> Date { real.addingTimeInterval(offset) }

    /// Real-time delay until an app-time moment.
    static func delay(until appTime: Date) -> TimeInterval { max(appTime.timeIntervalSince(now), 0) }
}
