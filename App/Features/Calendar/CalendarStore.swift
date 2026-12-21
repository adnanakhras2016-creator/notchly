import AppKit
import EventKit
import SwiftUI
import Observation

struct CalendarEvent: Identifiable, Equatable {
    let id: String
    let title: String
    let start: Date
    let end: Date
    let isAllDay: Bool
    let isOnline: Bool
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
                    color: Color(nsColor: NSColor(cgColor: event.calendar.cgColor) ?? .systemBlue)
                )
            }
    }

    private static func isOnline(_ event: EKEvent) -> Bool {
        let hosts = ["zoom.us", "meet.google.com", "teams.microsoft.com", "webex.com", "facetime.apple.com"]
        let text = [event.url?.absoluteString, event.location, event.notes].compactMap { $0 }.joined(separator: " ").lowercased()
        return hosts.contains { text.contains($0) }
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
