import XCTest
import CoreGraphics
@testable import NotchCore

final class NotchSizingTests: XCTestCase {
    let hardware = CGSize(width: 200, height: 34)

    func testIdleMatchesHardwareWidth() {
        let spec = NotchSizing.closedIdle(hardware: hardware)
        XCTAssertEqual(spec.totalWidth, 200)
        XCTAssertEqual(spec.height, 34)
    }

    func testLiveAddsSidesToHardware() {
        XCTAssertEqual(NotchSizing.closedLive(hardware: hardware).totalWidth, 200 + 208)
        let wide = NotchSizing.closedLive(hardware: hardware, side: NotchSizing.wideLiveSide)
        XCTAssertEqual(wide.totalWidth, 200 + 272)
    }

    func testHomeAndTabSizes() {
        let home = NotchSizing.open(home: true, screenWidth: 1728)
        XCTAssertEqual([home.width, home.height, home.radius, home.ear], [1220, 268, 46, 20])
        let tab = NotchSizing.open(home: false, screenWidth: 1728)
        XCTAssertEqual([tab.width, tab.height, tab.radius], [1220, 268, 46])
    }

    func testHomeNeverExceedsScreenMinusMargin() {
        XCTAssertEqual(NotchSizing.open(home: true, screenWidth: 1100).width, 1020)
    }
}
