import AppKit
import EventKit
import SwiftUI
import Observation
import NotchCore

struct CalendarEvent: Identifiable, Equatable {
    let id: String
    let title: String
    let start: Date
    let end: Date
    let isAllDay: Bool
    let isOnline: Bool
    let joinURL: URL?
    let color: Color
}

/// This week's events from EventKit. Titles are shown but never logged.
@MainActor @Observable
final class CalendarStore {
    static let shared = CalendarStore()

    enum Access { case notDetermined, denied, granted }

    private(set) var access: Access = .notDetermined
    private(set) var events: [CalendarEvent] = []
    private(set) var today = Calendar.current.startOfDay(for: Date())
    private(set) var selectedDay = Calendar.current.startOfDay(for: Date())

    @ObservationIgnored private let store = EKEventStore()
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var started = false

    /// Weeks start on Saturday.
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 7
        return c
    }

    var weekDays: [Date] {
        let c = calendar
        let start = c.dateInterval(of: .weekOfYear, for: selectedDay)?.start ?? selectedDay
        return (0..<7).compactMap { c.date(byAdding: .day, value: $0, to: start) }
    }

    func start() {
        guard !started else { return }
        started = true
        refreshAccess()
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.reload() }
        })
        observers.append(center.addObserver(forName: .NSCalendarDayChanged, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.dayChanged() }
        })
        reload()
    }

    func select(_ day: Date) {
        selectedDay = calendar.startOfDay(for: day)
        reload()
    }

    /// Called when the tab appears: always show today first.
    func showToday() {
        dayChanged()
        select(today)
    }

    private func dayChanged() {
        today = calendar.startOfDay(for: Date())
    }

    private func refreshAccess() {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess: access = .granted
        case .notDetermined: access = .notDetermined
        default: access = .denied
        }
    }

    func requestAccess() async {
        _ = try? await store.requestFullAccessToEvents()
        refreshAccess()
        reload()
    }

    func reload() {
        refreshAccess()
        guard access == .granted else { events = []; return }
        let c = calendar
        let start = c.startOfDay(for: selectedDay)
        guard let end = c.date(byAdding: .day, value: 1, to: start) else { return }
        let found = store.events(matching: store.predicateForEvents(withStart: start, end: end, calendars: nil))
        events = found
            .sorted { ($0.isAllDay ? 0 : 1, $0.startDate!) < ($1.isAllDay ? 0 : 1, $1.startDate!) }
            .map { event in
                CalendarEvent(
                    id: event.eventIdentifier ?? UUID().uuidString,
                    title: event.title ?? "",
                    start: event.startDate, end: event.endDate,
                    isAllDay: event.isAllDay,
                    isOnline: Self.isOnline(event),
                    joinURL: Self.joinURL(event),
                    color: Color(nsColor: NSColor(cgColor: event.calendar.cgColor) ?? .systemBlue)
                )
            }
    }

    private static func isOnline(_ event: EKEvent) -> Bool {
        let hosts = ["zoom.us", "meet.google.com", "teams.microsoft.com", "webex.com", "facetime.apple.com"]
        let text = [event.url?.absoluteString, event.location, event.notes].compactMap { $0 }.joined(separator: " ").lowercased()
        return hosts.contains { text.contains($0) }
    }

    /// The first Zoom, Meet, Teams or Webex link in the event's link, place or notes.
    static func joinURL(_ event: EKEvent) -> URL? {
        let hosts = ["zoom.us", "meet.google.com", "teams.microsoft.com", "webex.com"]
        let text = [event.url?.absoluteString, event.location, event.notes].compactMap { $0 }.joined(separator: " ")
        guard let regex = try? NSRegularExpression(pattern: "https://[^\\s<>\"')]+") else { return nil }
        for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            guard let r = Range(match.range, in: text), let url = URL(string: String(text[r])), let host = url.host?.lowercased() else { continue }
            if hosts.contains(where: { host == $0 || host.hasSuffix("." + $0) }) { return url }
        }
        return nil
    }

    func join(_ event: CalendarEvent) { if let url = event.joinURL { NSWorkspace.shared.open(url) } }

    // MARK: Meeting alert

    @ObservationIgnored private var meetingTimer: Timer?
    @ObservationIgnored private var announced: Set<String> = []

    /// Every 20 s: a meeting with a join link that starts within the next minute raises an alert.
    func startMeetingWatch() {
        guard meetingTimer == nil else { return }
        meetingTimer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.checkMeetings() }
        }
    }

    private func checkMeetings() {
        guard UserDefaults.standard.object(forKey: Preferences.Key.meetingAlert) as? Bool ?? true,
              EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return }
        let now = Date()
        let found = store.events(matching: store.predicateForEvents(withStart: now.addingTimeInterval(-60), end: now.addingTimeInterval(75), calendars: nil))
        for event in found where !event.isAllDay && Self.joinURL(event) != nil {
            let key = (event.eventIdentifier ?? "") + String(Int(event.startDate.timeIntervalSince1970))
            guard !announced.contains(key), event.startDate.timeIntervalSince(now) <= 60 else { continue }
            announced.insert(key)
            AlertCenter.shared.post(AlertItem(id: "meeting." + key, payload: .meetingSoon(title: event.title ?? "", at: event.startDate),
                                              expiresAt: now.addingTimeInterval(10 * AlertCenter.durationScale)))
        }
    }

    /// Clicking an event opens it in Calendar.
    func open(_ event: CalendarEvent) {
        let encoded = event.id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? event.id
        if let url = URL(string: "ical://ekevent/\(encoded)?method=show&options=more"), NSWorkspace.shared.open(url) { return }
        if let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.iCal") {
            NSWorkspace.shared.openApplication(at: app, configuration: .init())
        }
    }

    func openPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
            NSWorkspace.shared.open(url)
        }
    }
}
