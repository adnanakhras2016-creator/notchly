import XCTest
@testable import NotchCore

final class TasksTests: XCTestCase {
    private var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Asia/Damascus")!; return c }

    func testDueKeepsDateAndTimeApart() {
        XCTAssertEqual(TaskDue.parse("2026-12-18"), .date(year: 2026, month: 12, day: 18))
        XCTAssertTrue(TaskDue.parse("2026-12-18T11:30:00", floatingZone: cal.timeZone)!.hasTime)
        XCTAssertTrue(TaskDue.parse("2026-12-18T08:30:00Z")!.hasTime)
        XCTAssertNil(TaskDue.parse("soon"))
    }

    func testRangesAndOrder() {
        let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 9))!
        let tasks = [
            TaskItem(id: "1", source: .todoist, title: "late", due: .date(year: 2026, month: 12, day: 17)),
            TaskItem(id: "2", source: .todoist, title: "dayonly", due: .date(year: 2026, month: 12, day: 18)),
            TaskItem(id: "3", source: .notion, title: "timed", due: TaskDue.parse("2026-12-18T11:30:00", floatingZone: cal.timeZone)),
            TaskItem(id: "4", source: .reminders, title: "done", due: .date(year: 2026, month: 12, day: 18), isCompleted: true),
            TaskItem(id: "5", source: .todoist, title: "soon", due: .date(year: 2026, month: 12, day: 20)),
            TaskItem(id: "6", source: .todoist, title: "far", due: .date(year: 2027, month: 2, day: 1)),
        ]
        let today = TaskLogic.filter(tasks, range: .today, now: now, calendar: cal, showCompleted: true)
        XCTAssertEqual(today.map(\.title), ["timed", "dayonly", "done"])
        XCTAssertEqual(TaskLogic.filter(tasks, range: .today, now: now, calendar: cal, showCompleted: false).count, 2)
        XCTAssertEqual(TaskLogic.filter(tasks, range: .overdue, now: now, calendar: cal, showCompleted: true).map(\.title), ["late"])
        XCTAssertEqual(TaskLogic.filter(tasks, range: .upcoming, now: now, calendar: cal, showCompleted: true).map(\.title), ["soon"])
    }

    func testTodoistParsing() {
        let json = #"{"results":[{"id":"a1","content":"إرسال عرض السعر","project_id":"p1","due":{"date":"2026-12-18T11:30:00"},"checked":false},{"id":"a2","content":"x","due":null,"checked":true},{"content":"no id"}],"next_cursor":"abc"}"#
        let page = TodoistParser.tasks(from: Data(json.utf8), projects: ["p1": "العمل"])!
        XCTAssertEqual(page.tasks.count, 2)
        XCTAssertEqual(page.tasks[0].project, "العمل"); XCTAssertTrue(page.tasks[0].due!.hasTime)
        XCTAssertTrue(page.tasks[1].isCompleted); XCTAssertEqual(page.nextCursor, "abc")
        XCTAssertEqual(TodoistParser.projects(from: Data(#"{"results":[{"id":"p1","name":"العمل"}]}"#.utf8)), ["p1": "العمل"])
    }

    func testNotionSchemaMappingAndPages() {
        let schema = #"{"title":[{"plain_text":"Tasks"}],"properties":{"Name":{"type":"title","title":{}},"Due":{"type":"date","date":{}},"Status":{"type":"status","status":{"options":[{"id":"o1","name":"Todo"},{"id":"o2","name":"Done"}],"groups":[{"name":"Complete","option_ids":["o2"]}]}}}}"#
        let parsed = NotionParser.schema(from: Data(schema.utf8))!
        let mapping = NotionParser.guess(dataSourceID: "ds", schema: parsed)!
        XCTAssertEqual(mapping.titleProperty, "Name"); XCTAssertEqual(mapping.dateProperty, "Due")
        XCTAssertEqual(mapping.doneValue, "Done"); XCTAssertEqual(mapping.openValue, "Todo")
        let pages = #"{"results":[{"id":"x","url":"https://n/x","properties":{"Name":{"title":[{"plain_text":"مراجعة"}]},"Due":{"date":{"start":"2026-12-18"}},"Status":{"status":{"name":"Done"}}}}],"has_more":false}"#
        let result = NotionParser.tasks(from: Data(pages.utf8), mapping: mapping)!
        XCTAssertTrue(result.tasks[0].isCompleted); XCTAssertEqual(result.tasks[0].due, .date(year: 2026, month: 12, day: 18))
        let body = NotionParser.completionBody(mapping: mapping, done: false)!
        XCTAssertNotNil((body["properties"] as? [String: Any])?["Status"])
    }
}
