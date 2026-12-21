import XCTest
@testable import NotchCore

final class CityCatalogTests: XCTestCase {
    func testDefaultIsAleppo() {
        let city = CityCatalog.city(id: CityCatalog.defaultID)
        XCTAssertEqual(city.latitude, 36.2021, accuracy: 0.0001)
        XCTAssertEqual(city.timeZoneID, "Asia/Damascus")
    }

    func testUnknownIDFallsBackAndAllTimeZonesAreValid() {
        XCTAssertEqual(CityCatalog.city(id: "nowhere").id, "aleppo")
        for city in CityCatalog.all {
            XCTAssertNotNil(TimeZone(identifier: city.timeZoneID), city.id)
        }
        XCTAssertEqual(Set(CityCatalog.all.map(\.id)).count, CityCatalog.all.count)
    }
}
