import XCTest
@testable import NotchCore

final class PrayerScheduleTests: XCTestCase {
    private let aleppo = CityCatalog.all.first { $0.id == "aleppo" }!

    private func minutes(_ date: Date, _ zone: TimeZone) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return parts.hour! * 60 + parts.minute!
    }

    func testAleppoCheckValues() {
        let day = PrayerCalculator.day(city: aleppo, method: "muslimWorldLeague", year: 2026, month: 12, day: 18)
        let expected: [PrayerName: (Int, Int)] = [
            .fajr: (6, 5), .sunrise: (7, 37), .dhuhr: (12, 28), .asr: (15, 1), .maghrib: (17, 19), .isha: (18, 46),
        ]
        for (name, hm) in expected {
            XCTAssertEqual(Double(minutes(day.time(name), day.timeZone)), Double(hm.0 * 60 + hm.1), accuracy: 2, "\(name)")
        }
        XCTAssertTrue(day.isFriday)
    }

    func testReminderTable() {
        let day = PrayerCalculator.day(city: aleppo, method: "muslimWorldLeague", year: 2026, month: 12, day: 18)
        let yesterday = PrayerCalculator.neighbor(of: day, by: -1, city: aleppo, method: "muslimWorldLeague")
        let planned = ReminderPlanner.reminders(for: day, yesterdayIsha: yesterday.time(.isha),
                                                offsets: [180, 120, 60, 0], skip: true)
        func has(_ p: PrayerName, _ o: Int) -> Bool { planned.contains { $0.prayer == p && $0.offsetMinutes == o } }
        XCTAssertTrue(has(.dhuhr, 180) && has(.dhuhr, 120) && has(.dhuhr, 60))
        XCTAssertFalse(has(.asr, 180)); XCTAssertTrue(has(.asr, 120) && has(.asr, 60))
        XCTAssertFalse(has(.maghrib, 180)); XCTAssertTrue(has(.maghrib, 120) && has(.maghrib, 60))
        XCTAssertFalse(has(.isha, 180) || has(.isha, 120)); XCTAssertTrue(has(.isha, 60))
        XCTAssertTrue(planned.allSatisfy { $0.prayer != .sunrise })
        let all = ReminderPlanner.reminders(for: day, yesterdayIsha: yesterday.time(.isha),
                                            offsets: [180, 120, 60, 0], skip: false)
        XCTAssertTrue(all.contains { $0.prayer == .isha && $0.offsetMinutes == 180 })
    }

    func testNextPrayerAfterIshaIsTomorrowFajr() {
        let day = PrayerCalculator.day(city: aleppo, method: "muslimWorldLeague", year: 2026, month: 12, day: 18)
        let next = PrayerCalculator.next(city: aleppo, method: "muslimWorldLeague",
                                         now: day.time(.isha).addingTimeInterval(60))
        XCTAssertEqual(next.name, .fajr)
        XCTAssertGreaterThan(next.date, day.time(.isha))
    }

    func testSunriseIsNeverNext() {
        let day = PrayerCalculator.day(city: aleppo, method: "muslimWorldLeague", year: 2026, month: 12, day: 18)
        let next = PrayerCalculator.next(city: aleppo, method: "muslimWorldLeague",
                                         now: day.time(.fajr).addingTimeInterval(60))
        XCTAssertEqual(next.name, .dhuhr)
    }

    func testDayIsComputedInCityZone() {
        // 22:30 UTC on 17 Dec is already 18 Dec 00:30 in Aleppo.
        let moment = ISO8601DateFormatter().date(from: "2026-12-17T22:30:00Z")!
        let day = PrayerCalculator.day(city: aleppo, method: "muslimWorldLeague", containing: moment)
        XCTAssertEqual(day.day, 18)
    }

    func testMinuteAdjustment() {
        let plain = PrayerCalculator.day(city: aleppo, method: "muslimWorldLeague", year: 2026, month: 12, day: 18)
        let moved = PrayerCalculator.day(city: aleppo, method: "muslimWorldLeague", year: 2026, month: 12, day: 18,
                                         adjustments: [.maghrib: 3])
        XCTAssertEqual(moved.time(.maghrib).timeIntervalSince(plain.time(.maghrib)), 180, accuracy: 0.5)
        XCTAssertEqual(moved.time(.asr), plain.time(.asr))
    }
}
