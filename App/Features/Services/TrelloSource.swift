import Foundation
import NotchCore

/// Trello cards that have a due date, from every open board of the member.
/// The key and token are pasted by the user and live in the Keychain; they
/// travel in a header, never in the URL.
struct TrelloSource: TaskSource {
    let id = TaskSourceID.trello
    private let base = "https://api.trello.com/1"

    private func auth() throws -> [String: String] {
        guard let key = Keychain.read(TaskAccount.trelloKey), let token = Keychain.read(TaskAccount.trelloToken) else {
            throw TaskSourceError.notConfigured
        }
        return Self.header(key: key, token: token)
    }

    static func header(key: String, token: String) -> [String: String] {
        ["Authorization": "OAuth oauth_consumer_key=\"\(key)\", oauth_token=\"\(token)\""]
    }

    private func get(_ path: String, headers: [String: String]) async throws -> Data {
        var r = URLRequest(url: URL(string: base + path)!, timeoutInterval: 20)
        for (k, v) in headers { r.setValue(v, forHTTPHeaderField: k) }
        return try await HTTP.send(r)
    }

    func tasks(for range: TaskRange) async throws -> [TaskItem] {
        let headers = try auth()
        let boards = (try? JSONSerialization.jsonObject(with: try await get("/members/me/boards?filter=open&fields=name", headers: headers)) as? [[String: Any]]) ?? []
        var names: [String: String] = [:]
        for b in boards { if let id = b["id"] as? String { names[id] = b["name"] as? String } }
        let data = try await get("/members/me/cards?filter=visible&fields=name,due,dueComplete,url,idBoard", headers: headers)
        guard let cards = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { throw TaskSourceError.failed }
        return cards.compactMap { card in
            guard let id = card["id"] as? String, let name = card["name"] as? String,
                  let dueText = card["due"] as? String, let due = TaskDue.parse(dueText) else { return nil }
            let item = TaskItem(id: id, source: .trello, title: name, project: (card["idBoard"] as? String).flatMap { names[$0] },
                                due: due, isCompleted: card["dueComplete"] as? Bool ?? false, url: card["url"] as? String)
            return TaskLogic.range(of: item, now: AppClock.now, calendar: .current) == range ? item : nil
        }
    }

    func setCompleted(_ id: String, _ done: Bool) async throws {
        var r = URLRequest(url: URL(string: "\(base)/cards/\(id)?dueComplete=\(done)")!, timeoutInterval: 20)
        r.httpMethod = "PUT"
        for (k, v) in try auth() { r.setValue(v, forHTTPHeaderField: k) }
        _ = try await HTTP.send(r)
    }

    func create(_ draft: TaskDraft) async throws -> TaskItem { throw TaskSourceError.failed }

    static func verify(key: String, token: String) async throws {
        var r = URLRequest(url: URL(string: "https://api.trello.com/1/members/me?fields=id")!, timeoutInterval: 20)
        for (k, v) in header(key: key, token: token) { r.setValue(v, forHTTPHeaderField: k) }
        _ = try await HTTP.send(r)
    }
}
