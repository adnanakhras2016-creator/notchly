import AppKit
import Observation
import NotchCore

/// Gmail, Slack, Figma and Toggl: small numbers, no content. Titles, senders
/// and message text are never read into this app. Secrets live in the Keychain.
@MainActor @Observable
final class ServicesStore {
    static let shared = ServicesStore()

    enum Service: String, CaseIterable, Identifiable {
        case gmail, slack, figma, toggl
        var id: String { rawValue }
        var accounts: [String] {
            switch self {
            case .gmail: ["gmail.address", "gmail.password"]
            default: ["\(rawValue).token"]
            }
        }
    }

    struct Timer: Equatable { var id: Int; var workspace: Int; var title: String; var start: Date }

    private(set) var counts: [ServiceKind: Int] = [:]
    private(set) var timer: Timer?
    private(set) var errors: Set<Service> = []
    private(set) var revision = 0

    @ObservationIgnored private var ticker: Foundation.Timer?
    @ObservationIgnored private var lastFigmaCheck = Date.distantPast
    @ObservationIgnored private var busy = false

    func isConnected(_ s: Service) -> Bool { s.accounts.allSatisfy(Keychain.exists) }

    func connect(_ s: Service, secrets: [String]) {
        for (account, value) in zip(s.accounts, secrets) { Keychain.write(value, account: account) }
        revision += 1
        Task { await refresh() }
    }

    func disconnect(_ s: Service) {
        s.accounts.forEach(Keychain.delete)
        errors.remove(s)
        switch s {
        case .gmail: counts[.gmail] = nil
        case .slack: counts[.slack] = nil
        case .figma: counts[.figma] = nil
        case .toggl: timer = nil
        }
        revision += 1
    }

    func start() {
        ticker = Foundation.Timer.scheduledTimer(withTimeInterval: 120, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.refresh() }
        }
        Task { await refresh() }
    }

    func refresh() async {
        guard !busy else { return }
        busy = true; defer { busy = false }
        if isConnected(.gmail) { await run(.gmail) { try await IMAPUnread.count(user: Keychain.read("gmail.address") ?? "", password: Keychain.read("gmail.password") ?? "") }
            .map { update(.gmail, $0) } }
        if isConnected(.slack) { await run(.slack) { try await SlackAPI.unread(token: Keychain.read("slack.token") ?? "") }.map { update(.slack, $0) } }
        if isConnected(.figma), Date().timeIntervalSince(lastFigmaCheck) > 280 {
            lastFigmaCheck = Date()
            await run(.figma) { try await FigmaAPI.newComments(token: Keychain.read("figma.token") ?? "") }.map { update(.figma, $0) }
        }
        if isConnected(.toggl) { await refreshTimer() }
    }

    /// Runs one service; on failure marks it and returns nil. Never logs anything.
    private func run(_ s: Service, _ work: () async throws -> Int) async -> Int? {
        do { let n = try await work(); errors.remove(s); return n }
        catch { errors.insert(s); return nil }
    }

    private func update(_ s: Service, _ value: Int) {
        let kind: ServiceKind = s == .gmail ? .gmail : s == .slack ? .slack : .figma
        let before = counts[kind]
        counts[kind] = value
        let on = UserDefaults.standard.object(forKey: "services.alert.\(s.rawValue)") as? Bool ?? true
        guard on, value > 0, s == .figma ? true : value > (before ?? value) else { return }
        AlertCenter.shared.post(AlertItem(id: "service.\(s.rawValue)", payload: .service(kind: kind, count: s == .figma ? value : value - (before ?? 0)),
                                          expiresAt: AppClock.now.addingTimeInterval(6 * AlertCenter.durationScale)))
    }

    // MARK: Toggl

    func refreshTimer() async {
        do { timer = try await TogglAPI.current(token: Keychain.read("toggl.token") ?? ""); errors.remove(.toggl) }
        catch { errors.insert(.toggl) }
    }

    func toggleTimer(title: String) {
        Task {
            let token = Keychain.read("toggl.token") ?? ""
            do {
                if let timer { try await TogglAPI.stop(token: token, entry: timer) }
                else { try await TogglAPI.start(token: token, title: title) }
                await refreshTimer()
            } catch { errors.insert(.toggl) }
        }
    }
}

// MARK: APIs

enum SlackAPI {
    /// Unread direct and group messages, summed over the first 25 conversations.
    static func unread(token: String) async throws -> Int {
        func get(_ path: String) async throws -> [String: Any] {
            let data = try await HTTP.send(HTTP.request("https://slack.com/api/" + path, token: token))
            let o = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
            if o["ok"] as? Bool != true { throw (o["error"] as? String).map { ["invalid_auth", "token_revoked", "not_authed", "account_inactive"].contains($0) } == true ? TaskSourceError.unauthorized : TaskSourceError.failed }
            return o
        }
        let list = try await get("users.conversations?types=im,mpim&exclude_archived=true&limit=25")
        var total = 0
        for channel in (list["channels"] as? [[String: Any]] ?? []).prefix(25) {
            guard let id = channel["id"] as? String else { continue }
            let info = try await get("conversations.info?channel=\(id)")
            total += ((info["channel"] as? [String: Any])?["unread_count_display"] as? Int) ?? 0
        }
        return total
    }
}

enum FigmaAPI {
    static var files: [String] {
        (UserDefaults.standard.string(forKey: "figma.files") ?? "").split(whereSeparator: { $0 == "\n" || $0 == "," || $0 == " " })
            .compactMap { fileKey(String($0)) }
    }

    static func fileKey(_ input: String) -> String? {
        let parts = input.split(separator: "/").map(String.init)
        if let i = parts.firstIndex(where: { ["design", "file", "board", "make"].contains($0) }), i + 1 < parts.count { return parts[i + 1] }
        return input.range(of: "^[A-Za-z0-9]{10,}$", options: .regularExpression) != nil ? input : nil
    }

    /// Comments by others that appeared since the last check; the first check only sets the baseline.
    static func newComments(token: String) async throws -> Int {
        let headers = ["X-Figma-Token": token]
        let me = (try? JSONSerialization.jsonObject(with: try await HTTP.send(HTTP.request("https://api.figma.com/v1/me", token: token, headers: headers))) as? [String: Any])?["id"] as? String
        var fresh = 0
        let defaults = UserDefaults.standard
        for key in files.prefix(10) {
            let data = try await HTTP.send(HTTP.request("https://api.figma.com/v1/files/\(key)/comments", token: token, headers: headers))
            let comments = ((try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["comments"] as? [[String: Any]]) ?? []
            let ids = Set(comments.compactMap { $0["id"] as? String })
            let storeKey = "figma.seen.\(key)"
            if let seen = defaults.array(forKey: storeKey) as? [String] {
                let known = Set(seen)
                fresh += comments.filter { c in
                    guard let id = c["id"] as? String, !known.contains(id) else { return false }
                    return (c["user"] as? [String: Any])?["id"] as? String != me
                }.count
            }
            defaults.set(Array(ids), forKey: storeKey)
        }
        return fresh
    }
}

enum TogglAPI {
    private static let base = "https://api.track.toggl.com/api/v9"
    private static func headers(_ token: String) -> [String: String] {
        ["Authorization": "Basic " + Data("\(token):api_token".utf8).base64EncodedString()]
    }
    private static func req(_ path: String, _ token: String, method: String = "GET", json: [String: Any]? = nil) throws -> URLRequest {
        var r = try HTTP.request(base + path, method: method, token: token, json: json)
        r.setValue(headers(token)["Authorization"], forHTTPHeaderField: "Authorization")
        return r
    }

    static func current(token: String) async throws -> ServicesStore.Timer? {
        let data = try await HTTP.send(try req("/me/time_entries/current", token))
        guard let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let id = o["id"] as? Int,
              let wid = (o["workspace_id"] ?? o["wid"]) as? Int, let start = o["start"] as? String,
              let date = ISO8601DateFormatter().date(from: start) else { return nil }
        return .init(id: id, workspace: wid, title: o["description"] as? String ?? "", start: date)
    }

    static func stop(token: String, entry: ServicesStore.Timer) async throws {
        _ = try await HTTP.send(try req("/workspaces/\(entry.workspace)/time_entries/\(entry.id)/stop", token, method: "PATCH"))
    }

    static func start(token: String, title: String) async throws {
        let me = try await HTTP.send(try req("/me", token))
        guard let o = try? JSONSerialization.jsonObject(with: me) as? [String: Any], let wid = o["default_workspace_id"] as? Int else { throw TaskSourceError.failed }
        let now = ISO8601DateFormatter().string(from: Date())
        _ = try await HTTP.send(try req("/workspaces/\(wid)/time_entries", token, method: "POST", json: [
            "created_with": "app", "description": title, "start": now, "duration": -1, "workspace_id": wid]))
    }
}
