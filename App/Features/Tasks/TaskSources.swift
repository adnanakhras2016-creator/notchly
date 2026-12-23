import Foundation
import EventKit
import NotchCore

/// HTTPS only. Maps failures to `TaskSourceError`; honors Retry-After once.
enum HTTP {
    static func send(_ request: URLRequest, retry: Bool = true) async throws -> Data {
        precondition(request.url?.scheme == "https")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw TaskSourceError.failed }
            switch http.statusCode {
            case 200..<300: return data
            case 401, 403: throw TaskSourceError.unauthorized
            case 429 where retry:
                let wait = Double(http.value(forHTTPHeaderField: "Retry-After") ?? "") ?? 1
                try await Task.sleep(for: .seconds(min(max(wait, 0.5), 10)))
                return try await send(request, retry: false)
            default: throw TaskSourceError.failed
            }
        } catch let error as URLError where [.notConnectedToInternet, .networkConnectionLost, .timedOut, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed].contains(error.code) {
            throw TaskSourceError.offline
        }
    }

    static func request(_ url: String, method: String = "GET", token: String, json: [String: Any]? = nil, headers: [String: String] = [:]) throws -> URLRequest {
        guard let url = URL(string: url) else { throw TaskSourceError.failed }
        var r = URLRequest(url: url, timeoutInterval: 20)
        r.httpMethod = method
        r.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        for (k, v) in headers { r.setValue(v, forHTTPHeaderField: k) }
        if let json {
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            r.httpBody = try JSONSerialization.data(withJSONObject: json)
        }
        return r
    }
}

// MARK: Todoist

struct TodoistSource: TaskSource {
    let id = TaskSourceID.todoist
    private let base = "https://api.todoist.com/api/v1"

    private func token() throws -> String {
        guard let t = Keychain.read(TaskAccount.todoist) else { throw TaskSourceError.notConfigured }
        return t
    }

    func tasks(for range: TaskRange) async throws -> [TaskItem] {
        let token = try token()
        let projects = TodoistParser.projects(from: try await HTTP.send(HTTP.request("\(base)/projects?limit=200", token: token)))
        let query = TodoistParser.query(for: range).addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        var all: [TaskItem] = [], cursor: String?
        for _ in 0..<5 {
            var url = "\(base)/tasks/filter?query=\(query)&limit=200"
            if let cursor { url += "&cursor=\(cursor)" }
            let data = try await HTTP.send(HTTP.request(url, token: token))
            guard let page = TodoistParser.tasks(from: data, projects: projects) else { throw TaskSourceError.failed }
            all += page.tasks
            guard let next = page.nextCursor else { break }
            cursor = next
        }
        return all
    }

    func setCompleted(_ id: String, _ done: Bool) async throws {
        _ = try await HTTP.send(HTTP.request("\(base)/tasks/\(id)/\(done ? "close" : "reopen")", method: "POST", token: try token()))
    }

    func create(_ draft: TaskDraft) async throws -> TaskItem {
        var body: [String: Any] = ["content": draft.title]
        switch draft.due {
        case let .date(y, m, d)?: body["due_date"] = String(format: "%04d-%02d-%02d", y, m, d)
        case let .dateTime(date)?:
            let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime]
            body["due_datetime"] = f.string(from: date)
        case nil: break
        }
        let data = try await HTTP.send(HTTP.request("\(base)/tasks", method: "POST", token: try token(), json: body))
        guard let object = try? JSONSerialization.jsonObject(with: data),
              let wrapped = try? JSONSerialization.data(withJSONObject: ["results": [object]]),
              let task = TodoistParser.tasks(from: wrapped, projects: [:])?.tasks.first else { throw TaskSourceError.failed }
        return task
    }

    /// Used by the connect sheet to check a token.
    static func verify(token: String) async throws {
        _ = try await HTTP.send(HTTP.request("https://api.todoist.com/api/v1/projects?limit=1", token: token))
    }
}

// MARK: Notion

struct NotionSource: TaskSource {
    let id = TaskSourceID.notion
    private let base = "https://api.notion.com/v1"
    let mapping: NotionMapping

    private static func headers() -> [String: String] { ["Notion-Version": NotionParser.version] }

    private func token() throws -> String {
        guard let t = Keychain.read(TaskAccount.notion) else { throw TaskSourceError.notConfigured }
        return t
    }

    func tasks(for range: TaskRange) async throws -> [TaskItem] {
        let token = try token()
        guard let date = mapping.dateProperty else { return [] }
        let cal = Calendar.current
        let today = cal.startOfDay(for: AppClock.now)
        func day(_ offset: Int) -> String {
            let d = cal.date(byAdding: .day, value: offset, to: today)!
            let c = cal.dateComponents([.year, .month, .day], from: d)
            return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
        }
        let condition: [String: Any]
        switch range {
        case .today: condition = ["equals": day(0)]
        case .overdue: condition = ["before": day(0)]
        case .upcoming: condition = ["after": day(0)]
        }
        var filters: [[String: Any]] = [["property": date, "date": condition]]
        if range == .upcoming { filters.append(["property": date, "date": ["on_or_before": day(7)]]) }

        var all: [TaskItem] = [], cursor: String?
        for _ in 0..<3 {
            var body: [String: Any] = ["filter": ["and": filters], "page_size": 100]
            if let cursor { body["start_cursor"] = cursor }
            let data = try await HTTP.send(HTTP.request("\(base)/data_sources/\(mapping.dataSourceID)/query", method: "POST",
                                                        token: token, json: body, headers: Self.headers()))
            guard let page = NotionParser.tasks(from: data, mapping: mapping) else { throw TaskSourceError.failed }
            all += page.tasks
            guard let next = page.next else { break }
            cursor = next
        }
        return all
    }

    func setCompleted(_ id: String, _ done: Bool) async throws {
        guard let body = NotionParser.completionBody(mapping: mapping, done: done) else { throw TaskSourceError.notConfigured }
        _ = try await HTTP.send(HTTP.request("\(base)/pages/\(id)", method: "PATCH", token: try token(), json: body, headers: Self.headers()))
    }

    func create(_ draft: TaskDraft) async throws -> TaskItem {
        let body = NotionParser.createBody(mapping: mapping, draft: draft)
        let data = try await HTTP.send(HTTP.request("\(base)/pages", method: "POST", token: try token(), json: body, headers: Self.headers()))
        guard let object = try? JSONSerialization.jsonObject(with: data),
              let wrapped = try? JSONSerialization.data(withJSONObject: ["results": [object]]),
              let task = NotionParser.tasks(from: wrapped, mapping: mapping)?.tasks.first else { throw TaskSourceError.failed }
        return task
    }

    /// Reads the columns of a data source; accepts a data source id, a database id, or a pasted link.
    static func discover(token: String, input: String) async throws -> (id: String, schema: NotionSchema) {
        let id = normalizedID(input)
        guard !id.isEmpty else { throw TaskSourceError.notConfigured }
        let h = headers()
        let base = "https://api.notion.com/v1"
        do {
            let data = try await HTTP.send(HTTP.request("\(base)/data_sources/\(id)", token: token, headers: h))
            if let schema = NotionParser.schema(from: data) { return (id, schema) }
        } catch TaskSourceError.failed {}
        // It may be a database id: take its first data source.
        let db = try await HTTP.send(HTTP.request("\(base)/databases/\(id)", token: token, headers: h))
        guard let object = try? JSONSerialization.jsonObject(with: db) as? [String: Any],
              let first = (object["data_sources"] as? [[String: Any]])?.first?["id"] as? String else { throw TaskSourceError.failed }
        let data = try await HTTP.send(HTTP.request("\(base)/data_sources/\(first)", token: token, headers: h))
        guard let schema = NotionParser.schema(from: data) else { throw TaskSourceError.failed }
        return (first, schema)
    }

    static func normalizedID(_ input: String) -> String {
        let hex = input.split(separator: "?").first.map(String.init) ?? input
        let compact = hex.replacingOccurrences(of: "-", with: "")
        if let range = compact.range(of: "[0-9a-fA-F]{32}", options: .regularExpression) {
            let s = String(compact[range]).lowercased()
            return "\(s.prefix(8))-\(s.dropFirst(8).prefix(4))-\(s.dropFirst(12).prefix(4))-\(s.dropFirst(16).prefix(4))-\(s.dropFirst(20))"
        }
        return input.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: Apple Reminders

final class RemindersSource: TaskSource, @unchecked Sendable {
    let id = TaskSourceID.reminders
    private let store = EKEventStore()

    static var authorized: Bool { EKEventStore.authorizationStatus(for: .reminder) == .fullAccess }

    static func request() async -> Bool {
        (try? await EKEventStore().requestFullAccessToReminders()) ?? false
    }

    func tasks(for range: TaskRange) async throws -> [TaskItem] {
        guard Self.authorized else { throw TaskSourceError.unauthorized }
        let cal = Calendar.current
        let start = cal.startOfDay(for: AppClock.now)
        let end = cal.date(byAdding: .day, value: 8, to: start)!
        let open = await fetch(store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: end, calendars: nil))
        var items = open
        if range == .today {
            items += await fetch(store.predicateForCompletedReminders(withCompletionDateStarting: start, ending: end, calendars: nil))
        }
        return items.filter { TaskLogic.range(of: $0, now: AppClock.now, calendar: cal) == range }
    }

    private func fetch(_ predicate: NSPredicate) async -> [TaskItem] {
        await withCheckedContinuation { continuation in
            store.fetchReminders(matching: predicate) { reminders in
                let items: [TaskItem] = (reminders ?? []).compactMap { r in
                    guard let components = r.dueDateComponents, let title = r.title, !title.isEmpty else { return nil }
                    let cal = Calendar.current
                    var due: TaskDue?
                    if components.hour != nil, let date = cal.date(from: components) { due = .dateTime(date) }
                    else if let y = components.year, let m = components.month, let d = components.day { due = .date(year: y, month: m, day: d) }
                    return TaskItem(id: r.calendarItemIdentifier, source: .reminders, title: title, project: r.calendar?.title,
                                    due: due, isCompleted: r.isCompleted, url: nil)
                }
                continuation.resume(returning: items)
            }
        }
    }

    func setCompleted(_ id: String, _ done: Bool) async throws {
        guard let reminder = store.calendarItem(withIdentifier: id) as? EKReminder else { throw TaskSourceError.failed }
        reminder.isCompleted = done
        do { try store.save(reminder, commit: true) } catch { throw TaskSourceError.failed }
    }

    func create(_ draft: TaskDraft) async throws -> TaskItem {
        guard Self.authorized, let calendar = store.defaultCalendarForNewReminders() else { throw TaskSourceError.unauthorized }
        let reminder = EKReminder(eventStore: store)
        reminder.title = draft.title
        reminder.calendar = calendar
        let cal = Calendar.current
        switch draft.due {
        case let .date(y, m, d)?: reminder.dueDateComponents = DateComponents(year: y, month: m, day: d)
        case let .dateTime(date)?: reminder.dueDateComponents = cal.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        case nil: break
        }
        do { try store.save(reminder, commit: true) } catch { throw TaskSourceError.failed }
        return TaskItem(id: reminder.calendarItemIdentifier, source: .reminders, title: draft.title, project: calendar.title, due: draft.due)
    }
}

enum TaskAccount {
    static let todoist = "todoist.token"
    static let notion = "notion.token"
    static let trelloKey = "trello.key"
    static let trelloToken = "trello.token"
    static let msRefresh = "microsoft.refresh"
    static let msClient = "microsoft.client"
}
