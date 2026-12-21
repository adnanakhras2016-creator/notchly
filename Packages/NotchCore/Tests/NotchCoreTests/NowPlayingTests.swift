import XCTest
@testable import NotchCore

final class NowPlayingTests: XCTestCase {
    private func line(_ json: String) -> Data { json.data(using: .utf8)! }

    func testFullThenDiffMerges() {
        var stream = NowPlayingStream()
        XCTAssertTrue(stream.apply(line: line(#"{"type":"data","diff":false,"payload":{"title":"A","artist":"B","bundleIdentifier":"com.spotify.client","playing":true,"durationMicros":200000000,"elapsedTimeMicros":10000000,"timestampEpochMicros":1000000000000,"playbackRate":1,"supportedCommands":[{"id":2,"enabled":true},{"id":4,"enabled":false}]}}"#)))
        var info = stream.info!
        XCTAssertEqual(info.title, "A"); XCTAssertEqual(info.duration, 200)
        XCTAssertTrue(info.supports(MediaCommandID.togglePlayPause))
        XCTAssertFalse(info.supports(MediaCommandID.nextTrack))
        // Position advances from the report.
        XCTAssertEqual(info.position(at: Date(timeIntervalSince1970: 1_000_000 + 5)), 15, accuracy: 0.01)

        stream.apply(line: line(#"{"type":"data","diff":true,"payload":{"playing":false,"artist":null}}"#))
        info = stream.info!
        XCTAssertFalse(info.playing); XCTAssertNil(info.artist); XCTAssertEqual(info.title, "A")
        // Paused: the position stands still.
        XCTAssertEqual(info.position(at: Date(timeIntervalSince1970: 2_000_000)), 10, accuracy: 0.01)
    }

    func testEmptyPayloadMeansNothingPlaying() {
        var stream = NowPlayingStream()
        stream.apply(line: line(#"{"type":"data","diff":false,"payload":{}}"#))
        XCTAssertNil(stream.info)
    }

    func testBrokenLineIsIgnored() {
        var stream = NowPlayingStream()
        XCTAssertFalse(stream.apply(line: line("not json")))
        XCTAssertNil(stream.info)
    }

    func testParentBundleWinsForBrowsers() {
        var stream = NowPlayingStream()
        stream.apply(line: line(#"{"diff":false,"payload":{"title":"V","bundleIdentifier":"com.apple.WebKit.GPU","parentApplicationBundleIdentifier":"com.apple.Safari","playing":true}}"#))
        XCTAssertEqual(stream.info?.bundleID, "com.apple.Safari")
    }

    func testPlainSecondsAndIsoTimestamp() {
        var stream = NowPlayingStream()
        stream.apply(line: line(#"{"diff":false,"payload":{"title":"T","bundleIdentifier":"x","playing":true,"duration":100,"elapsedTime":20,"timestamp":"2026-12-18T10:00:00.000Z"}}"#))
        let info = stream.info!
        XCTAssertEqual(info.duration, 100); XCTAssertNotNil(info.timestamp)
    }
}
