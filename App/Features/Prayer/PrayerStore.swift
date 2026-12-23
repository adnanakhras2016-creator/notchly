import AppKit
import Observation
import NotchCore

/// Today's times, the next prayer, and the reminders. Everything is computed
/// in the chosen city's time zone and re-planned at midnight, after wake and
/// on clock, time-zone, city or settings changes.
@MainActor @Observable
final class PrayerStore {
    static let shared = PrayerStore()

    private(set) var city: City = CityCatalog.all[0]
    private(set) var today: PrayerDay
    private(set) var next: PrayerTime

    @ObservationIgnored private var plan: [PrayerReminder] = []
    @ObservationIgnored private var fired = Set<String>()
    @ObservationIgnored private var signature = ""
    @ObservationIgnored private var timer: Task<Void, Never>?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    static let adjustmentKeys: [PrayerName: String] = [
        .fajr: "prayer.adjust.fajr", .dhuhr: "prayer.adjust.dhuhr", .asr: "prayer.adjust.asr",
        .maghrib: "prayer.adjust.maghrib", .isha: "prayer.adjust.isha",
    ]

    private init() {
        let city = CityCatalog.all[0]
        let day = PrayerCalculator.day(city: city, method: Preferences.Default.prayerMethod, containing: AppClock.now)
        today = day
        next = PrayerCalculator.next(city: city, method: Preferences.Default.prayerMethod, now: AppClock.now)
    }

    func start() {
        replan(force: true)
        let center = NotificationCenter.default
        let workspace = NSWorkspace.shared.notificationCenter
        let again: @Sendable (Notification) -> Void = { [weak self] _ in
            Task { @MainActor in self?.replan(force: true) }
        }
        observers.append(workspace.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main, using: again))
        observers.append(center.addObserver(forName: .NSSystemClockDidChange, object: nil, queue: .main, using: again))
        observers.append(center.addObserver(forName: .NSSystemTimeZoneDidChange, object: nil, queue: .main, using: again))
        observers.append(center.addObserver(forName: NSNotification.Name.NSCalendarDayChanged, object: nil, queue: .main, using: again))
        observers.append(center.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.replan(force: false) }
        })
    }

    // MARK: Settings

    private var defaults: UserDefaults { .standard }

    private var methodID: String { defaults.string(forKey: Preferences.Key.prayerMethod) ?? Preferences.Default.prayerMethod }

    var remindersOn: Bool { defaults.bool(forKey: Preferences.Key.prayerRemindersOn) }

    private var adjustments: [PrayerName: Int] {
        Self.adjustmentKeys.mapValues { defaults.integer(forKey: $0) }
    }

    private var offsets: [Int] {
        var result: [Int] = []
        if defaults.bool(forKey: Preferences.Key.remind3h) { result.append(180) }
        if defaults.bool(forKey: Preferences.Key.remind2h) { result.append(120) }
        if defaults.bool(forKey: Preferences.Key.remind1h) { result.append(60) }
        if defaults.bool(forKey: Preferences.Key.remindAdhan) { result.append(0) }
        return result
    }

    private var skip: Bool { defaults.bool(forKey: Preferences.Key.prayerSkip) }

    func toggleReminders() {
        defaults.set(!remindersOn, forKey: Preferences.Key.prayerRemindersOn)
    }

    // MARK: Planning

    /// True when Dhuhr of `next`'s day is a Friday (label الجمعة).
    var nextIsFridayDhuhr: Bool {
        next.name == .dhuhr && today.isFriday
    }

    private func replan(force: Bool) {
        let id = defaults.string(forKey: Preferences.Key.prayerCity) ?? Preferences.Default.prayerCity
        let adjust = adjustments
        let sig = [id, methodID, "\(offsets)", "\(skip)", "\(remindersOn)", "\(adjust.sorted { $0.key.rawValue < $1.key.rawValue }.map(\.value))",
                   TimeZone.current.identifier].joined(separator: "|")
        let dayChanged = !isSameDay(AppClock.now, as: today)
        guard force || sig != signature || dayChanged else { return }
        signature = sig

        city = CityCatalog.all.first { $0.id == id } ?? CityCatalog.all[0]
        let method = methodID
        let now = AppClock.now
        let day = PrayerCalculator.day(city: city, method: method, containing: now, adjustments: adjust)
        let yesterday = PrayerCalculator.neighbor(of: day, by: -1, city: city, method: method, adjustments: adjust)
        let tomorrow = PrayerCalculator.neighbor(of: day, by: 1, city: city, method: method, adjustments: adjust)
        today = day
        plan = ReminderPlanner.reminders(for: day, yesterdayIsha: yesterday.time(.isha), offsets: offsets, skip: skip)
            + ReminderPlanner.reminders(for: tomorrow, yesterdayIsha: day.time(.isha), offsets: offsets, skip: skip)
        // Fired reminders are remembered so a settings change cannot repeat one.
        tick()
    }

    private func isSameDay(_ date: Date, as day: PrayerDay) -> Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = day.timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return parts.year == day.year && parts.month == day.month && parts.day == day.day
    }

    private func key(_ reminder: PrayerReminder) -> String { "\(Int(reminder.prayerDate.timeIntervalSince1970))-\(reminder.offsetMinutes)" }

    /// Fires what is due, shows the 15-minute state, and sleeps until the next event.
    private func tick() {
        let now = AppClock.now
        if !isSameDay(now, as: today) { replan(force: true); return }
        next = PrayerCalculator.next(city: city, method: methodID, now: now, adjustments: adjustments)
        let center = AlertCenter.shared

        // A reminder shows only if it is due right now. After sleep, a missed
        // one is not shown late; the 15-minute state below shows the present.
        for reminder in plan where reminder.fireDate <= now && now.timeIntervalSince(reminder.fireDate) < 60 {
            let id = key(reminder)
            guard remindersOn, !fired.contains(id) else { continue }
            fired.insert(id)
            let lasts = 10 * AlertCenter.durationScale
            center.post(AlertItem(
                id: "prayer.reminder." + id,
                payload: .prayerReminder(prayer: reminder.prayer, offsetMinutes: reminder.offsetMinutes),
                expiresAt: now.addingTimeInterval(lasts)
            ))
            if defaults.string(forKey: Preferences.Key.prayerSound) != "none" { NSSound(named: "Tink")?.play() }
        }

        let remaining = next.date.timeIntervalSince(now)
        if remindersOn, defaults.bool(forKey: Preferences.Key.prayerNearAlert), remaining > 0, remaining <= 15 * 60 {
            center.post(AlertItem(id: "prayer.near", payload: .prayerNear(prayer: next.name, at: next.date), expiresAt: next.date))
        } else {
            center.remove(id: "prayer.near")
        }

        // Next wake: reminder, 15-minute mark, the prayer itself, or midnight.
        var candidates: [Date] = [next.date, next.date.addingTimeInterval(-15 * 60), midnight(after: now)]
        candidates += plan.map(\.fireDate)
        let wake = candidates.filter { $0 > now.addingTimeInterval(0.5) }.min() ?? now.addingTimeInterval(60)
        timer?.cancel()
        timer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(AppClock.delay(until: wake) + 0.2))
            guard !Task.isCancelled else { return }
            self?.tick()
        }
    }

    private func midnight(after date: Date) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = today.timeZone
        return calendar.nextDate(after: date, matching: DateComponents(hour: 0, minute: 0, second: 1), matchingPolicy: .nextTime)
            ?? date.addingTimeInterval(3600)
    }
}
