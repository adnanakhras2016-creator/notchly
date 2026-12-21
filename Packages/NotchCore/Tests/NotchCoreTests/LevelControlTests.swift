import XCTest
@testable import NotchCore

final class LevelControlTests: XCTestCase {
    func testStepsAndClamp() {
        XCTAssertEqual(LevelControl.next(from: 0, key: .soundUp, fine: false), 1.0 / 16, accuracy: 1e-6)
        XCTAssertEqual(LevelControl.next(from: 0, key: .soundDown, fine: false), 0)
        XCTAssertEqual(LevelControl.next(from: 1, key: .brightnessUp, fine: false), 1)
        XCTAssertEqual(LevelControl.next(from: 0.5, key: .soundUp, fine: true), 0.5 + 1.0 / 64, accuracy: 1e-6)
    }
    func testSnapsOffGridLevels() {
        // 0.30 sits between 4/16 and 5/16: the next step up is 5/16.
        XCTAssertEqual(LevelControl.next(from: 0.30, key: .soundUp, fine: false), 5.0 / 16, accuracy: 1e-6)
    }
    func testKinds() {
        XCTAssertEqual(MediaKey.mute.kind, .volume)
        XCTAssertEqual(MediaKey.brightnessDown.kind, .brightness)
    }
}
