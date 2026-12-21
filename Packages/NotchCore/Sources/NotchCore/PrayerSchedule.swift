import Foundation
import Adhan

/// The six moments shown in the Prayer tab. Sunrise is shown but is not a
/// prayer: it gets no reminders and is never "the next prayer".
public enum PrayerName: String, CaseIterable, Sendable, Codable {
    case fajr, sunrise, dhuhr, asr, maghrib, isha

    public var isPrayer: Bool { self != .sunrise }
}

public struct PrayerTime: Equatable, Sendable {
    public let name: PrayerName
    public let date: Date
}

/// One day of times in one city's time zone.
public struct PrayerDay: Equatable, Sendable {
    /// Calendar day in the city's time zone.
    public let year: Int, month: Int, day: Int
    public let timeZone: TimeZone
    public let times: [PrayerTime]

    public func time(_ name: PrayerName) -> Date {
        times.first { $0.name == name }!.date
    }

    /// True when this day is a Friday in the city's time zone.
    public var isFriday: Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let noon = calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
        return calendar.component(.weekday, from: noon) == 6
    }
}

public struct PrayerReminder: Equatable, Sendable {
    /// Minutes before the prayer: 180, 120, 60 or 0.
    public let offsetMinutes: Int
    public let prayer: PrayerName
    public let prayerDate: Date
    public var fireDate: Date { prayerDate.addingTimeInterval(-Double(offsetMinutes) * 60) }
}

public enum PrayerCalculator {
    /// Calculation method ids as stored in settings.
    public static let methodIDs = [
        "muslimWorldLeague", "egyptian", "karachi", "ummAlQura", "dubai",
        "qatar", "kuwait", "turkey", "northAmerica",
    ]

    private static func method(_ id: String) -> CalculationMethod {
        switch id {
        case "egyptian": .egyptian
        case "karachi": .karachi
        case "ummAlQura": .ummAlQura
        case "dubai": .dubai
        case "qatar": .qatar
        case "kuwait": .kuwait
        case "turkey": .turkey
        case "northAmerica": .northAmerica
        default: .muslimWorldLeague
        }
    }

    /// Times for the calendar day that contains `moment` in the city's time
    /// zone. `adjustments` are whole minutes per prayer (the local timetable).
    public static func day(
        city: City, method methodID: String, containing moment: Date,
        adjustments: [PrayerName: Int] = [:]
    ) -> PrayerDay {
        let zone = TimeZone(identifier: city.timeZoneID) ?? .current
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.year, .month, .day], from: moment)
        return day(city: city, method: methodID, year: parts.year!, month: parts.month!, day: parts.day!,
                   adjustments: adjustments)
    }

    public static func day(
        city: City, method methodID: String, year: Int, month: Int, day: Int,
        adjustments: [PrayerName: Int] = [:]
    ) -> PrayerDay {
        let zone = TimeZone(identifier: city.timeZoneID) ?? .current
        var params = method(methodID).params
        params.madhab = .shafi
        let coordinates = Coordinates(latitude: city.latitude, longitude: city.longitude)
        let raw = PrayerTimes(
            coordinates: coordinates,
            date: DateComponents(year: year, month: month, day: day),
            calculationParameters: params
        )!
        func shifted(_ name: PrayerName, _ date: Date) -> PrayerTime {
            PrayerTime(name: name, date: date.addingTimeInterval(Double(adjustments[name] ?? 0) * 60))
        }
        return PrayerDay(year: year, month: month, day: day, timeZone: zone, times: [
            shifted(.fajr, raw.fajr), shifted(.sunrise, raw.sunrise), shifted(.dhuhr, raw.dhuhr),
            shifted(.asr, raw.asr), shifted(.maghrib, raw.maghrib), shifted(.isha, raw.isha),
        ])
    }

    /// Calendar day before or after, in the city's zone.
    public static func neighbor(of current: PrayerDay, by days: Int, city: City, method methodID: String,
                                adjustments: [PrayerName: Int] = [:]) -> PrayerDay {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = current.timeZone
        let noon = calendar.date(from: DateComponents(year: current.year, month: current.month, day: current.day, hour: 12))!
        let moved = calendar.date(byAdding: .day, value: days, to: noon)!
        return day(city: city, method: methodID, containing: moved, adjustments: adjustments)
    }

    /// The next prayer after `now`: sunrise is skipped; after Isha it is
    /// tomorrow's Fajr.
    public static func next(
        city: City, method methodID: String, now: Date, adjustments: [PrayerName: Int] = [:]
    ) -> PrayerTime {
        let today = day(city: city, method: methodID, containing: now, adjustments: adjustments)
        if let hit = today.times.first(where: { $0.name.isPrayer && $0.date > now }) { return hit }
        let tomorrow = neighbor(of: today, by: 1, city: city, method: methodID, adjustments: adjustments)
        return PrayerTime(name: .fajr, date: tomorrow.time(.fajr))
    }
}

public enum ReminderPlanner {
    /// Reminders for one day, in time order.
    ///
    /// With `skip` on, a reminder fires only if its time is at or after the
    /// previous prayer's time. Sunrise does not count as a prayer here, and
    /// Fajr's previous prayer is yesterday's Isha.
    public static func reminders(
        for day: PrayerDay, yesterdayIsha: Date, offsets: [Int], skip: Bool
    ) -> [PrayerReminder] {
        let prayers = day.times.filter { $0.name.isPrayer }
        var result: [PrayerReminder] = []
        for (index, prayer) in prayers.enumerated() {
            let previous = index == 0 ? yesterdayIsha : prayers[index - 1].date
            for offset in offsets {
                let reminder = PrayerReminder(offsetMinutes: offset, prayer: prayer.name, prayerDate: prayer.date)
                if skip && reminder.fireDate < previous { continue }
                result.append(reminder)
            }
        }
        return result.sorted { $0.fireDate < $1.fireDate }
    }
}
