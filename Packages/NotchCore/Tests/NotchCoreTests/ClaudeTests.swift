import XCTest
@testable import NotchCore

final class ClaudeTests: XCTestCase {
    private let helper = "/Users/x/Library/Application Support/App/bin/claude-hook"

    func testHelperKeepsOnlyAllowedFields() {
        let input = #"{"session_id":"s1","cwd":"/Users/x/code/my-app","hook_event_name":"UserPromptSubmit","prompt":"SECRET","transcript_path":"/t"}"#
        let event = ClaudeHookInput.hookEvent(from: Data(input.utf8), now: Date(timeIntervalSince1970: 100))!
        XCTAssertEqual(event.kind, .working); XCTAssertEqual(event.project, "my-app")
        let encoded = String(decoding: try! JSONEncoder().encode(event), as: UTF8.self)
        XCTAssertFalse(encoded.contains("SECRET")); XCTAssertFalse(encoded.contains("/Users"))
        XCTAssertNil(ClaudeHookInput.hookEvent(from: Data(#"{"session_id":"s","hook_event_name":"Notification","notification_type":"idle_prompt"}"#.utf8)))
    }

    func testStateMachine() {
        var book = ClaudeSessionBook()
        func e(_ k: ClaudeEventKind, _ t: Double) -> ClaudeEvent { ClaudeEvent(kind: k, sessionID: "a", project: "p", time: t) }
        book.apply(e(.sessionStart, 1)); book.apply(e(.working, 2))
        XCTAssertEqual(book.apply(e(.waiting, 3))?.session.state, .waiting)
        XCTAssertEqual(book.sessions["a"]?.state, .waiting)
        XCTAssertNil(book.apply(e(.sessionStart, 4)))
        book.apply(e(.working, 5)); XCTAssertEqual(book.sessions["a"]?.state, .working)
        book.apply(e(.waiting, 6)); book.apply(e(.done, 7)); XCTAssertEqual(book.sessions["a"]?.state, .done)
        book.apply(e(.end, 8)); XCTAssertTrue(book.sessions.isEmpty)
    }

    func testUsageReadings() {
        let json = #"{"session_id":"s","rate_limits":{"five_hour":{"used_percentage":42.5,"resets_at":2000}}}"#
        let event = ClaudeHookInput.usageEvent(from: Data(json.utf8), now: Date(timeIntervalSince1970: 1000))!
        var usage = ClaudeUsage(); usage.apply(event)
        XCTAssertEqual(ClaudeUsage.reading(usage.fiveHour, now: Date(timeIntervalSince1970: 1500))?.percent, 42.5)
        XCTAssertEqual(ClaudeUsage.reading(usage.fiveHour, now: Date(timeIntervalSince1970: 2500)), .init(percent: 0, estimated: true))
        XCTAssertNil(ClaudeUsage.reading(usage.sevenDay, now: Date()))
    }

    func testConnectKeepsExistingAndDisconnectRestores() throws {
        let original = #"{"model":"opus","hooks":{"Stop":[{"hooks":[{"type":"command","command":"echo hi"}]}]},"statusLine":{"type":"command","command":"my-line","padding":1}}"#
        let plan = try ClaudeSettings.plan(settings: Data(original.utf8), helper: helper)
        XCTAssertEqual(plan.previousStatusLine?["command"], "my-line")
        let merged = try JSONSerialization.jsonObject(with: plan.newData) as! [String: Any]
        XCTAssertEqual(((merged["hooks"] as! [String: Any])["Stop"] as! [Any]).count, 2)
        XCTAssertTrue(ClaudeSettings.isConnected(settings: plan.newData, helper: helper))
        let back = try ClaudeSettings.disconnect(settings: plan.newData, helper: helper, previousStatusLine: plan.previousStatusLine)
        let a = try JSONSerialization.jsonObject(with: back) as! NSDictionary
        XCTAssertEqual(a, try JSONSerialization.jsonObject(with: Data(original.utf8)) as! NSDictionary)
    }

    func testInvalidJSONIsNeverOverwritten() {
        XCTAssertThrowsError(try ClaudeSettings.plan(settings: Data("{ not json".utf8), helper: helper))
    }

    func testWriteMakesBackup() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let file = dir.appendingPathComponent("settings.json")
        try Data("{}".utf8).write(to: file)
        let backup = try ClaudeSettings.write(Data("{\"a\":1}".utf8), to: file, backupStamp: "t")
        XCTAssertEqual(try Data(contentsOf: backup!), Data("{}".utf8))
        try? FileManager.default.removeItem(at: dir)
    }
}
