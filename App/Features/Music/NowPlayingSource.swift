import Foundation
import NotchCore

/// Where Now Playing comes from. The only implementation uses a private
/// system API through a helper script (PROJECT.md section 12), so it sits
/// behind this protocol, fails quietly and can be replaced.
@MainActor
protocol NowPlayingSource: AnyObject {
    var onInfo: ((NowPlayingInfo?) -> Void)? { get set }
    /// Called once if the helper cannot run. It is never restarted in a loop.
    var onFailure: (() -> Void)? { get set }
    func start()
    func stop()
    func send(_ command: Int)
    func seek(to seconds: TimeInterval)
}

/// Runs `/usr/bin/perl mediaremote-adapter.pl <framework> stream` and merges
/// its JSON lines. The framework is bundled, never linked.
@MainActor
final class AdapterNowPlayingSource: NowPlayingSource {
    var onInfo: ((NowPlayingInfo?) -> Void)?
    var onFailure: (() -> Void)?

    private var process: Process?
    private var stopping = false

    private static var folder: URL? {
        Bundle.main.resourceURL?.appendingPathComponent("MediaRemote", isDirectory: true)
    }

    private static var paths: (script: String, framework: String)? {
        guard let folder else { return nil }
        let script = folder.appendingPathComponent("mediaremote-adapter.pl").path
        let framework = folder.appendingPathComponent("MediaRemoteAdapter.framework").path
        guard FileManager.default.fileExists(atPath: script), FileManager.default.fileExists(atPath: framework) else { return nil }
        return (script, framework)
    }

    func start() {
        guard process == nil else { return }
        guard let paths = Self.paths else { onFailure?(); return }
        stopping = false

        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        task.arguments = [paths.script, paths.framework, "stream", "--debounce=100", "--micros"]
        let out = Pipe()
        task.standardOutput = out
        task.standardError = FileHandle.nullDevice
        task.standardInput = FileHandle.nullDevice

        let reader = LineReader { [weak self] info in
            Task { @MainActor in self?.onInfo?(info) }
        }
        out.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            if data.isEmpty { handle.readabilityHandler = nil } else { reader.feed(data) }
        }
        task.terminationHandler = { [weak self] finished in
            let status = finished.terminationStatus
            Task { @MainActor in
                guard let self else { return }
                self.process = nil
                // A non-zero exit is fatal: show the failure, do not restart.
                if !self.stopping && status != 0 { self.onFailure?() }
            }
        }
        do {
            try task.run()
            process = task
        } catch {
            onFailure?()
        }
    }

    func stop() {
        stopping = true
        process?.terminate()
        process = nil
    }

    func send(_ command: Int) { run(["send", String(command)]) }

    func seek(to seconds: TimeInterval) { run(["seek", String(Int(max(seconds, 0) * 1_000_000))]) }

    /// One short helper run; failures are ignored quietly.
    private func run(_ arguments: [String]) {
        guard let paths = Self.paths else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            let task = Process()
            task.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
            task.arguments = [paths.script, paths.framework] + arguments
            task.standardOutput = FileHandle.nullDevice
            task.standardError = FileHandle.nullDevice
            try? task.run()
            task.waitUntilExit()
        }
    }
}

/// Collects stdout into lines and merges them. Lives on the reader's thread.
private final class LineReader: @unchecked Sendable {
    private var buffer = Data()
    private var stream = NowPlayingStream()
    private var last: NowPlayingInfo?
    private let lock = NSLock()
    private let emit: @Sendable (NowPlayingInfo?) -> Void

    init(emit: @escaping @Sendable (NowPlayingInfo?) -> Void) { self.emit = emit }

    func feed(_ data: Data) {
        lock.lock(); defer { lock.unlock() }
        buffer.append(data)
        while let newline = buffer.firstIndex(of: 0x0A) {
            let line = buffer.subdata(in: buffer.startIndex..<newline)
            buffer.removeSubrange(buffer.startIndex...newline)
            guard !line.isEmpty, stream.apply(line: line) else { continue }
            let info = stream.info
            if info != last { last = info; emit(info) }
        }
    }
}
