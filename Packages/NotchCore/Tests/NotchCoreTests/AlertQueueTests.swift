import XCTest
@testable import NotchCore

final class AlertQueueTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_000_000)

    func testHigherPriorityInterruptsAndLowerReturns() {
        var queue = AlertQueue()
        queue.post(AlertItem(id: "near", payload: .prayerNear(prayer: .dhuhr, at: t0 + 900), expiresAt: t0 + 900))
        XCTAssertEqual(queue.current(at: t0)?.id, "near")
        queue.post(AlertItem(id: "r", payload: .prayerReminder(prayer: .dhuhr, offsetMinutes: 60), expiresAt: t0 + 10))
        XCTAssertEqual(queue.current(at: t0 + 1)?.id, "r")
        XCTAssertEqual(queue.current(at: t0 + 11)?.id, "near")
        XCTAssertNil(queue.current(at: t0 + 901))
    }

    func testSameIdReplacesAndRemoveWorks() {
        var queue = AlertQueue()
        queue.post(AlertItem(id: "a", payload: .prayerNear(prayer: .asr, at: t0 + 60), expiresAt: nil))
        queue.post(AlertItem(id: "a", payload: .prayerNear(prayer: .maghrib, at: t0 + 60), expiresAt: nil))
        XCTAssertEqual(queue.current(at: t0)?.payload, .prayerNear(prayer: .maghrib, at: t0 + 60))
        queue.remove(id: "a")
        XCTAssertNil(queue.current(at: t0))
    }

    func testTiesGoToTheNewest() {
        var queue = AlertQueue()
        queue.post(AlertItem(id: "one", payload: .prayerReminder(prayer: .asr, offsetMinutes: 120), expiresAt: t0 + 10))
        queue.post(AlertItem(id: "two", payload: .prayerReminder(prayer: .maghrib, offsetMinutes: 120), expiresAt: t0 + 10))
        XCTAssertEqual(queue.current(at: t0)?.id, "two")
    }
}
