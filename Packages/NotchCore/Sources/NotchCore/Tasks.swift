import Foundation

public enum TaskSourceID: String, Codable, Sendable, CaseIterable {
    case todoist, notion, reminders, trello, msTodo
}

public enum TaskRange: String, Sendable, CaseIterable {
    case today, upcoming, overdue
}

/// A due date is either a whole day or a moment. A day is never turned into midnight.
public enum TaskDue: Equatable, Codable, Sendable {
    case date(year: Int, month: Int, day: Int)
    case dateTime(Date)

    public func dayStart(in calendar: Calendar) -> Date {
        switch self {
        case let .date(year, month, day):
            return calendar.date(from: DateComponents(year: year, month: month, day: day)) ?? .distantPast
        case let .dateTime(date):
            return calendar.startOfDay(for: date)
        }
    }

    public var hasTime: Bool { if case .dateTime = self { true } else { false } }

    /// Parses "2026-12-18", "2026-12-18T11:30:00" (floating, local zone) or an ISO date with an offset or Z.
    public static func parse(_ text: String, floatingZone: TimeZone = .current) -> TaskDue? {
        let head = String(text.prefix(10))
        let parts = head.split(separator: "-").compactMap { Int($0) }
        guard head.count == 10, parts.count == 3 else { return nil }
        if text.count == 10 { return .date(year: parts[0], month: parts[1], day: parts[2]) }

        let formatter = ISO8601DateFormatter()
        for options: ISO8601DateFormatter.Options in [[.withInternetDateTime], [.withInternetDateTime, .withFractionalSeconds]] {
            formatter.formatOptions = options
            if let date = formatter.date(from: text) { return .dateTime(date) }
        }
        let floating = DateFormatter()
        floating.locale = Locale(identifier: "en_US_POSIX")
        floating.timeZone = floatingZone
        for format in ["yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd'T'HH:mm:ss.SSS", "yyyy-MM-dd'T'HH:mm"] {
            floating.dateFormat = format
            if let date = floating.date(from: text) { return .dateTime(date) }
        }
        return .date(year: parts[0], month: parts[1], day: parts[2])
    }
}

public struct TaskItem: Identifiable, Equatable, Codable, Sendable {
    public var key: String { "\(source.rawValue):\(id)" }
    public var id: String
    public var source: TaskSourceID
    public var title: String
    public var project: String?
    public var due: TaskDue?
    public var isCompleted: Bool
    public var url: String?

    public init(id: String, source: TaskSourceID, title: String, project: String? = nil,
                due: TaskDue? = nil, isCompleted: Bool = false, url: String? = nil) {
        self.id = id; self.source = source; self.title = title; self.project = project
        self.due = due; self.isCompleted = isCompleted; self.url = url
    }
}

/// A new task: one title and an optional date. No natural-language parsing.
public struct TaskDraft: Sendable, Equatable {
    public var title: String
    public var due: TaskDue?
    public init(title: String, due: TaskDue? = nil) { self.title = title; self.due = due }
}

public protocol TaskSource: Sendable {
    var id: TaskSourceID { get }
    func tasks(for range: TaskRange) async throws -> [TaskItem]
    func setCompleted(_ id: String, _ done: Bool) async throws
    func create(_ draft: TaskDraft) async throws -> TaskItem
}

public enum TaskSourceError: Error, Equatable, Sendable {
    /// The token was rejected: show "انتهت صلاحية الربط" for this source only.
    case unauthorized
    case offline
    case notConfigured
    case failed
}

public enum TaskLogic {
    public static func range(of task: TaskItem, now: Date, calendar: Calendar) -> TaskRange? {
        guard let due = task.due else { return nil }
        let today = calendar.startOfDay(for: now)
        let day = due.dayStart(in: calendar)
        if day < today { return .overdue }
        if day == today { return .today }
        if let end = calendar.date(byAdding: .day, value: 8, to: today), day < end { return .upcoming }
        return nil
    }

    /// Unfinished first, then by time; tasks with a time before day-only tasks of the same day.
    public static func sorted(_ tasks: [TaskItem], calendar: Calendar) -> [TaskItem] {
        func key(_ t: TaskItem) -> (Int, Date, Int, Date, String) {
            let day = t.due?.dayStart(in: calendar) ?? .distantFuture
            var moment = Date.distantFuture
            var timed = 1
            if case let .dateTime(date)? = t.due { moment = date; timed = 0 }
            return (t.isCompleted ? 1 : 0, day, timed, moment, t.title)
        }
        return tasks.sorted { key($0) < key($1) }
    }

    public static func filter(_ tasks: [TaskItem], range: TaskRange, now: Date, calendar: Calendar, showCompleted: Bool) -> [TaskItem] {
        sorted(tasks.filter { task in
            guard showCompleted || !task.isCompleted else { return false }
            return self.range(of: task, now: now, calendar: calendar) == range
        }, calendar: calendar)
    }
}

// MARK: - Todoist

public enum TodoistParser {
    public struct Page: Sendable { public var tasks: [TaskItem]; public var nextCursor: String? }

    /// `{ "results": [...], "next_cursor": ... }`. Every field is optional; a task without id or title is skipped.
    public static func tasks(from data: Data, projects: [String: String]) -> Page? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        let rows = root["results"] as? [[String: Any]] ?? []
        let items: [TaskItem] = rows.compactMap { row in
            guard let id = row["id"] as? String ?? (row["id"] as? Int).map(String.init),
                  let title = row["content"] as? String else { return nil }
            let project = (row["project_id"] as? String).flatMap { projects[$0] }
            var due: TaskDue?
            if let dueObject = row["due"] as? [String: Any], let text = dueObject["date"] as? String {
                due = TaskDue.parse(text)
            }
            let done = (row["checked"] as? Bool) ?? (row["completed_at"] is String)
            let url = row["url"] as? String ?? "https://app.todoist.com/app/task/\(id)"
            return TaskItem(id: id, source: .todoist, title: title, project: project, due: due, isCompleted: done, url: url)
        }
        return Page(tasks: items, nextCursor: root["next_cursor"] as? String)
    }

    public static func projects(from data: Data) -> [String: String] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
        var map: [String: String] = [:]
        for row in root["results"] as? [[String: Any]] ?? [] {
            if let id = row["id"] as? String, let name = row["name"] as? String { map[id] = name }
        }
        return map
    }

    public static func query(for range: TaskRange) -> String {
        switch range {
        case .today: "today"
        case .overdue: "overdue"
        case .upcoming: "next 7 days"
        }
    }
}

// MARK: - Notion

public struct NotionMapping: Codable, Equatable, Sendable {
    public var dataSourceID: String
    public var titleProperty: String
    public var dateProperty: String?
    /// A status or checkbox property.
    public var doneProperty: String?
    public var doneIsCheckbox: Bool
    /// For a status property: the option that means done, and one that means not done.
    public var doneValue: String?
    public var openValue: String?

    public init(dataSourceID: String, titleProperty: String, dateProperty: String? = nil, doneProperty: String? = nil,
                doneIsCheckbox: Bool = false, doneValue: String? = nil, openValue: String? = nil) {
        self.dataSourceID = dataSourceID; self.titleProperty = titleProperty; self.dateProperty = dateProperty
        self.doneProperty = doneProperty; self.doneIsCheckbox = doneIsCheckbox
        self.doneValue = doneValue; self.openValue = openValue
    }
}

public struct NotionSchema: Equatable, Sendable {
    public struct Property: Equatable, Sendable { public var name: String; public var type: String; public var options: [String]; public var doneOptions: [String] }
    public var title: String
    public var properties: [Property]
}

public enum NotionParser {
    public static let version = "2026-03-11"

    /// Reads `GET /data_sources/{id}`: property names, types, and status options.
    public static func schema(from data: Data) -> NotionSchema? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let props = root["properties"] as? [String: Any] else { return nil }
        let title = ((root["title"] as? [[String: Any]])?.compactMap { $0["plain_text"] as? String }.joined()) ?? ""
        var list: [NotionSchema.Property] = []
        for (name, value) in props {
            guard let object = value as? [String: Any], let type = object["type"] as? String else { continue }
            var options: [String] = [], done: [String] = []
            if type == "status", let status = object[type] as? [String: Any] {
                let all = status["options"] as? [[String: Any]] ?? []
                options = all.compactMap { $0["name"] as? String }
                let doneIDs = Set((status["groups"] as? [[String: Any]] ?? [])
                    .filter { ($0["name"] as? String)?.lowercased() == "complete" }
                    .flatMap { $0["option_ids"] as? [String] ?? [] })
                done = all.filter { doneIDs.contains($0["id"] as? String ?? "") }.compactMap { $0["name"] as? String }
            }
            list.append(.init(name: name, type: type, options: options, doneOptions: done))
        }
        return NotionSchema(title: title, properties: list.sorted { $0.name < $1.name })
    }

    /// A first guess for the column mapping; the user can change it.
    public static func guess(dataSourceID: String, schema: NotionSchema) -> NotionMapping? {
        guard let title = schema.properties.first(where: { $0.type == "title" }) else { return nil }
        let date = schema.properties.first { $0.type == "date" }
        let status = schema.properties.first { $0.type == "status" }
        let checkbox = schema.properties.first { $0.type == "checkbox" }
        var mapping = NotionMapping(dataSourceID: dataSourceID, titleProperty: title.name, dateProperty: date?.name)
        if let status {
            mapping.doneProperty = status.name
            mapping.doneValue = status.doneOptions.first ?? status.options.last
            mapping.openValue = status.options.first { $0 != mapping.doneValue }
        } else if let checkbox {
            mapping.doneProperty = checkbox.name
            mapping.doneIsCheckbox = true
        }
        return mapping
    }

    /// `{ "results": [pages], "has_more", "next_cursor" }`
    public static func tasks(from data: Data, mapping: NotionMapping) -> (tasks: [TaskItem], next: String?)? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        let pages = root["results"] as? [[String: Any]] ?? []
        let items: [TaskItem] = pages.compactMap { page in
            guard let id = page["id"] as? String, let props = page["properties"] as? [String: Any] else { return nil }
            let titleObject = props[mapping.titleProperty] as? [String: Any]
            let title = (titleObject?["title"] as? [[String: Any]])?.compactMap { $0["plain_text"] as? String }.joined() ?? ""
            guard !title.isEmpty else { return nil }
            var due: TaskDue?
            if let name = mapping.dateProperty,
               let date = (props[name] as? [String: Any])?["date"] as? [String: Any], let start = date["start"] as? String {
                due = TaskDue.parse(start)
            }
            var done = false
            if let name = mapping.doneProperty, let object = props[name] as? [String: Any] {
                if mapping.doneIsCheckbox { done = object["checkbox"] as? Bool ?? false }
                else if let status = object["status"] as? [String: Any] { done = (status["name"] as? String) == mapping.doneValue }
            }
            return TaskItem(id: id, source: .notion, title: title, project: nil, due: due, isCompleted: done, url: page["url"] as? String)
        }
        return (items, (root["has_more"] as? Bool ?? false) ? root["next_cursor"] as? String : nil)
    }

    public static func completionBody(mapping: NotionMapping, done: Bool) -> [String: Any]? {
        guard let name = mapping.doneProperty else { return nil }
        if mapping.doneIsCheckbox { return ["properties": [name: ["checkbox": done]]] }
        guard let value = done ? mapping.doneValue : mapping.openValue else { return nil }
        return ["properties": [name: ["status": ["name": value]]]]
    }

    public static func createBody(mapping: NotionMapping, draft: TaskDraft, timeZone: TimeZone = .current) -> [String: Any] {
        var props: [String: Any] = [mapping.titleProperty: ["title": [["text": ["content": draft.title]]]]]
        if let name = mapping.dateProperty, let due = draft.due {
            props[name] = ["date": ["start": dateString(due, timeZone: timeZone)]]
        }
        return ["parent": ["type": "data_source_id", "data_source_id": mapping.dataSourceID], "properties": props]
    }

    public static func dateString(_ due: TaskDue, timeZone: TimeZone) -> String {
        switch due {
        case let .date(y, m, d): return String(format: "%04d-%02d-%02d", y, m, d)
        case let .dateTime(date):
            let f = ISO8601DateFormatter(); f.timeZone = timeZone; f.formatOptions = [.withInternetDateTime]
            return f.string(from: date)
        }
    }
}
