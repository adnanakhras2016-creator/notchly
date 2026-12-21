import XCTest
@testable import NotchCore

final class HomeLayoutTests: XCTestCase {
    func testDefaultHasAllSectionsVisible() {
        XCTAssertEqual(HomeLayout.default.visible, HomeSectionID.allCases)
    }

    func testRoundTrip() {
        var layout = HomeLayout.default
        layout.setVisible(.claude, false)
        layout.move(fromOffsets: IndexSet(integer: 5), toOffset: 0)
        let decoded = HomeLayout(encoded: layout.encoded)
        XCTAssertEqual(decoded, layout)
        XCTAssertEqual(decoded.order.first, .clipboard)
        XCTAssertFalse(decoded.visible.contains(.claude))
    }

    func testMoveDownMatchesOnMoveSemantics() {
        var layout = HomeLayout.default
        layout.move(fromOffsets: IndexSet(integer: 0), toOffset: 3)
        XCTAssertEqual(layout.order, [.prayer, .tasks, .music, .claude, .calendar, .clipboard])
    }

    func testStaleOrBrokenStringRepairsItself() {
        XCTAssertEqual(HomeLayout(encoded: "").order, HomeSectionID.allCases)
        let layout = HomeLayout(encoded: "tasks,tasks,unknown|nothing")
        XCTAssertEqual(layout.order.first, .tasks)
        XCTAssertEqual(Set(layout.order), Set(HomeSectionID.allCases))
        XCTAssertEqual(layout.order.count, 6)
    }
}
