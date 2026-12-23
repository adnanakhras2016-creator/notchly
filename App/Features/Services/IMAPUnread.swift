import Foundation
import Network
import NotchCore

/// Counts unread mail with the three IMAP commands it needs: LOGIN, STATUS, LOGOUT.
/// Nothing is stored and no message is read. Gmail needs an app password.
final class IMAPUnread: @unchecked Sendable {
    private let conn = NWConnection(host: "imap.gmail.com", port: 993, using: .tls)
    private var buffer = ""

    static func count(user: String, password: String) async throws -> Int {
        try await IMAPUnread().run(user: user, password: password)
    }

    private func run(user: String, password: String) async throws -> Int {
        let timeout = DispatchWorkItem { [conn] in conn.cancel() }
        DispatchQueue.global().asyncAfter(deadline: .now() + 15, execute: timeout)
        defer { timeout.cancel(); conn.cancel() }
        try await connect()
        _ = try await read(until: nil)   // server greeting
        func quote(_ s: String) -> String { "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\"" }
        let login = try await command("a1", "LOGIN \(quote(user)) \(quote(password.filter { !$0.isWhitespace }))")
        guard login.contains("a1 OK") else { throw TaskSourceError.unauthorized }
        let status = try await command("a2", "STATUS INBOX (UNSEEN)")
        _ = try? await command("a3", "LOGOUT")
        guard let range = status.range(of: "UNSEEN "), let n = Int(status[range.upperBound...].prefix { $0.isNumber }) else { throw TaskSourceError.failed }
        return n
    }

    private func connect() async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            nonisolated(unsafe) var done = false
            conn.stateUpdateHandler = { state in
                guard !done else { return }
                switch state {
                case .ready: done = true; continuation.resume()
                case .failed, .cancelled: done = true; continuation.resume(throwing: TaskSourceError.offline)
                default: break
                }
            }
            conn.start(queue: .global())
        }
    }

    private func command(_ tag: String, _ text: String) async throws -> String {
        try await send("\(tag) \(text)\r\n")
        return try await read(until: tag)
    }

    private func send(_ text: String) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            conn.send(content: Data(text.utf8), completion: .contentProcessed { error in
                if let error { continuation.resume(throwing: error) } else { continuation.resume() }
            })
        }
    }

    /// Reads until a line starting with the tag and a status (or one chunk when no tag).
    private func read(until tag: String?) async throws -> String {
        while true {
            if let tag, let r = buffer.range(of: "\r\n\(tag) ") ?? (buffer.hasPrefix("\(tag) ") ? buffer.startIndex..<buffer.startIndex : nil),
               buffer[r.upperBound...].contains("\r\n") {
                defer { buffer = "" }
                return buffer
            }
            if tag == nil, buffer.contains("\r\n") { defer { buffer = "" }; return buffer }
            let chunk: Data = try await withCheckedThrowingContinuation { continuation in
                conn.receive(minimumIncompleteLength: 1, maximumLength: 4096) { data, _, _, error in
                    if let data, !data.isEmpty { continuation.resume(returning: data) }
                    else { continuation.resume(throwing: error ?? TaskSourceError.failed) }
                }
            }
            buffer += String(decoding: chunk, as: UTF8.self)
        }
    }
}
