import Foundation
import NotchCore

/// Microsoft sign-in by device code: the user opens a page, types a short
/// code, and approves. Needs a free app registration (public client); its
/// Client ID is pasted once. Only a refresh token is stored (Keychain).
enum MicrosoftAuth {
    struct DeviceCode { let userCode: String; let url: String; let deviceCode: String; let interval: Int; let expires: Date }

    private static let authority = "https://login.microsoftonline.com/consumers/oauth2/v2.0"
    private static let scope = "offline_access Tasks.ReadWrite"
    private nonisolated(unsafe) static var access: (token: String, expires: Date)?

    static func forget() { access = nil }

    private static func form(_ url: String, _ fields: [String: String]) async throws -> [String: Any] {
        var r = URLRequest(url: URL(string: url)!, timeoutInterval: 20)
        r.httpMethod = "POST"
        r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var allowed = CharacterSet.alphanumerics; allowed.insert(charactersIn: "-._~")
        r.httpBody = fields.map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: allowed) ?? "")" }
            .joined(separator: "&").data(using: .utf8)
        do {
            let (data, _) = try await URLSession.shared.data(for: r)
            return (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
        } catch let error as URLError where error.code == .notConnectedToInternet { throw TaskSourceError.offline }
    }

    static func begin(clientID: String) async throws -> DeviceCode {
        let o = try await form("\(authority)/devicecode", ["client_id": clientID, "scope": scope])
        guard let code = o["user_code"] as? String, let url = o["verification_uri"] as? String,
              let device = o["device_code"] as? String else { throw TaskSourceError.unauthorized }
        let interval = o["interval"] as? Int ?? 5
        return DeviceCode(userCode: code, url: url, deviceCode: device, interval: max(interval, 2),
                          expires: Date().addingTimeInterval(Double(o["expires_in"] as? Int ?? 900)))
    }

    /// Waits until the user approves. Stores the refresh token on success.
    static func finish(_ code: DeviceCode, clientID: String) async throws {
        while Date() < code.expires {
            try await Task.sleep(for: .seconds(code.interval))
            let o = try await form("\(authority)/token", [
                "grant_type": "urn:ietf:params:oauth:grant-type:device_code", "client_id": clientID, "device_code": code.deviceCode])
            if let refresh = o["refresh_token"] as? String, let token = o["access_token"] as? String {
                Keychain.write(refresh, account: TaskAccount.msRefresh)
                Keychain.write(clientID, account: TaskAccount.msClient)
                access = (token, Date().addingTimeInterval(Double(o["expires_in"] as? Int ?? 3000) - 60))
                return
            }
            let error = o["error"] as? String
            if error != "authorization_pending" && error != "slow_down" { throw TaskSourceError.unauthorized }
        }
        throw TaskSourceError.unauthorized
    }

    static func token() async throws -> String {
        if let access, access.expires > Date() { return access.token }
        guard let refresh = Keychain.read(TaskAccount.msRefresh), let client = Keychain.read(TaskAccount.msClient) else {
            throw TaskSourceError.notConfigured
        }
        let o = try await form("\(authority)/token", [
            "grant_type": "refresh_token", "client_id": client, "refresh_token": refresh, "scope": scope])
        guard let token = o["access_token"] as? String else { throw TaskSourceError.unauthorized }
        if let next = o["refresh_token"] as? String { Keychain.write(next, account: TaskAccount.msRefresh) }
        access = (token, Date().addingTimeInterval(Double(o["expires_in"] as? Int ?? 3000) - 60))
        return token
    }
}

struct MicrosoftTodoSource: TaskSource {
    let id = TaskSourceID.msTodo
    private let base = "https://graph.microsoft.com/v1.0/me/todo"

    private func get(_ path: String) async throws -> [String: Any] {
        let token = try await MicrosoftAuth.token()
        let data = try await HTTP.send(HTTP.request(base + path, token: token))
        return (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
    }

    func tasks(for range: TaskRange) async throws -> [TaskItem] {
        let lists = (try await get("/lists")["value"] as? [[String: Any]]) ?? []
        var out: [TaskItem] = []
        for list in lists.prefix(12) {
            guard let listID = list["id"] as? String else { continue }
            let name = list["displayName"] as? String
            let query = "/lists/\(listID)/tasks?$top=100&$filter=" + "status ne 'completed'".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)!
            for task in (try await get(query)["value"] as? [[String: Any]]) ?? [] {
                guard let id = task["id"] as? String, let title = task["title"] as? String,
                      let due = (task["dueDateTime"] as? [String: Any])?["dateTime"] as? String, let parsed = TaskDue.parse(String(due.prefix(10))) else { continue }
                let item = TaskItem(id: "\(listID)|\(id)", source: .msTodo, title: title, project: name, due: parsed)
                if TaskLogic.range(of: item, now: AppClock.now, calendar: .current) == range { out.append(item) }
            }
        }
        return out
    }

    private func send(_ path: String, method: String, json: [String: Any]) async throws -> Data {
        let token = try await MicrosoftAuth.token()
        return try await HTTP.send(HTTP.request(base + path, method: method, token: token, json: json))
    }

    func setCompleted(_ id: String, _ done: Bool) async throws {
        let parts = id.split(separator: "|").map(String.init)
        guard parts.count == 2 else { throw TaskSourceError.failed }
        _ = try await send("/lists/\(parts[0])/tasks/\(parts[1])", method: "PATCH", json: ["status": done ? "completed" : "notStarted"])
    }

    func create(_ draft: TaskDraft) async throws -> TaskItem {
        let lists = (try await get("/lists")["value"] as? [[String: Any]]) ?? []
        guard let list = lists.first(where: { $0["wellknownListName"] as? String == "defaultList" }) ?? lists.first,
              let listID = list["id"] as? String else { throw TaskSourceError.failed }
        var body: [String: Any] = ["title": draft.title]
        switch draft.due {
        case let .date(y, m, d)?: body["dueDateTime"] = ["dateTime": String(format: "%04d-%02d-%02dT00:00:00", y, m, d), "timeZone": "UTC"]
        case let .dateTime(date)?:
            let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
            body["dueDateTime"] = ["dateTime": String(format: "%04d-%02d-%02dT00:00:00", c.year!, c.month!, c.day!), "timeZone": "UTC"]
        case nil: break
        }
        let data = try await send("/lists/\(listID)/tasks", method: "POST", json: body)
        guard let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let id = o["id"] as? String else { throw TaskSourceError.failed }
        return TaskItem(id: "\(listID)|\(id)", source: .msTodo, title: draft.title, project: list["displayName"] as? String, due: draft.due)
    }
}
