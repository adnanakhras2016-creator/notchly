import AppKit
import Observation
import NotchCore

/// Watches the general pasteboard and keeps the history.
/// Nothing here is ever logged: not text, not file names, not passwords.
@MainActor @Observable
final class ClipboardStore {
    static let shared = ClipboardStore()

    enum Access { case allowed, denied }

    private(set) var history = ClipHistory()
    private(set) var access: Access = .allowed
    var filter: ClipFilter = .all
    var query = ""

    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var lastChange = NSPasteboard.general.changeCount
    @ObservationIgnored private var ownWrite: Int?
    @ObservationIgnored private var lastPrune = Date.distantPast

    private let imageLimit = 5 * 1024 * 1024
    private let thumbnailSide: CGFloat = 480

    // MARK: Files

    private var folder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent(Bundle.main.bundleIdentifier ?? "app", isDirectory: true)
            .appendingPathComponent("Clipboard", isDirectory: true)
    }
    private var historyFile: URL { folder.appendingPathComponent("history.json") }

    private func prepareFolder() {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                                                 attributes: [.posixPermissions: 0o700])
    }

    private func write(_ data: Data, to url: URL) {
        try? data.write(to: url, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }

    private func load() {
        guard let data = try? Data(contentsOf: historyFile),
              let items = try? JSONDecoder().decode([ClipItem].self, from: data) else { return }
        history = ClipHistory(items: items.filter { $0.kind != .password })
    }

    private func save() {
        prepareFolder()
        if let data = try? JSONEncoder().encode(history.persistable) { write(data, to: historyFile) }
    }

    private func removeFiles(_ items: [ClipItem]) {
        for file in items.compactMap(\.imageFile) {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(file))
        }
    }

    // MARK: Watching

    func start() {
        prepareFolder()
        load()
        prune()
        lastChange = NSPasteboard.general.changeCount
        // There is no change notification: poll the counter every half second.
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        timer?.tolerance = 0.1
    }

    func stop() { timer?.invalidate(); timer = nil }

    private func accessAllowed() -> Bool {
        if #available(macOS 15.4, *) { return NSPasteboard.general.accessBehavior != .alwaysDeny }
        return true
    }

    private func tick() {
        let now = AppClock.now
        if now.timeIntervalSince(lastPrune) >= 1 { prune() }

        // macOS 15.4+: when access is denied, explain it instead of polling.
        let allowed = accessAllowed()
        if !allowed {
            if access != .denied { access = .denied }
            return
        }
        if access != .allowed { access = .allowed; lastChange = NSPasteboard.general.changeCount }

        let pasteboard = NSPasteboard.general
        let count = pasteboard.changeCount
        guard count != lastChange else { return }
        lastChange = count
        if ownWrite == count { ownWrite = nil; return }
        capture(pasteboard)
    }

    private func capture(_ pasteboard: NSPasteboard) {
        let types = (pasteboard.types ?? []).map(\.rawValue)
        let decision = PasteboardPolicy.decide(types: types)
        guard decision != .skip else { return }

        let source = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        if source == Bundle.main.bundleIdentifier { return }
        if let source, excludedApps.contains(source) { return }

        let defaults = UserDefaults.standard
        if decision == .password {
            // Marked as concealed by the app that copied it. Memory only.
            guard defaults.bool(forKey: Preferences.Key.clipHidePasswords),
                  let text = pasteboard.string(forType: .string), !text.isEmpty else { return }
            let seconds = defaults.integer(forKey: Preferences.Key.clipPasswordSeconds)
            let life = TimeInterval(seconds > 0 ? seconds : Preferences.Default.clipPasswordSeconds)
            history.add(ClipItem(kind: .password, text: text, date: AppClock.now, sourceBundleID: source,
                                 expiresAt: AppClock.now.addingTimeInterval(life)))
            return
        }

        if let item = makeItem(from: pasteboard, source: source) {
            history.add(item)
            save()
            if defaults.bool(forKey: Preferences.Key.alertCopy) {
                AlertCenter.shared.post(AlertItem(
                    id: "copied", payload: .copied(kind: item.kind, colorHex: item.kind == .color ? item.text : nil),
                    expiresAt: AppClock.now.addingTimeInterval(AlertCenter.durationScale * 2)))
            }
        }
    }

    private func makeItem(from pasteboard: NSPasteboard, source: String?) -> ClipItem? {
        let now = AppClock.now
        // Files first: Finder also puts the file name on the pasteboard as text.
        if let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
           !urls.isEmpty {
            return ClipItem(kind: .file, text: urls.map(\.path).joined(separator: "\n"), date: now, sourceBundleID: source)
        }
        if let text = pasteboard.string(forType: .string), !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let kind = ClipClassifier.classify(text: text)
            return ClipItem(kind: kind, text: String(text.prefix(20_000)), date: now, sourceBundleID: source)
        }
        if let image = NSImage(pasteboard: pasteboard), let file = storeImage(image, original: pasteboard) {
            return ClipItem(kind: .image, imageFile: file, date: now, sourceBundleID: source)
        }
        return nil
    }

    /// Keeps the image itself up to 5 MB; above that only a thumbnail.
    private func storeImage(_ image: NSImage, original pasteboard: NSPasteboard) -> String? {
        let raw = pasteboard.data(forType: .png) ?? pasteboard.data(forType: .tiff)
        let data: Data?
        if let raw, raw.count <= imageLimit, let png = pngData(of: image) { data = png.count <= imageLimit ? png : thumbnail(of: image) }
        else { data = thumbnail(of: image) }
        guard let data else { return nil }
        prepareFolder()
        let name = UUID().uuidString + ".png"
        write(data, to: folder.appendingPathComponent(name))
        return name
    }

    private func pngData(of image: NSImage) -> Data? {
        guard let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) else { return nil }
        return rep.representation(using: .png, properties: [:])
    }

    private func thumbnail(of image: NSImage) -> Data? {
        let size = image.size
        guard size.width > 0, size.height > 0 else { return nil }
        let scale = min(1, thumbnailSide / max(size.width, size.height))
        let target = NSSize(width: size.width * scale, height: size.height * scale)
        let small = NSImage(size: target)
        small.lockFocus()
        image.draw(in: NSRect(origin: .zero, size: target), from: .zero, operation: .copy, fraction: 1)
        small.unlockFocus()
        return pngData(of: small)
    }

    // MARK: Settings

    private var excludedApps: Set<String> {
        let json = UserDefaults.standard.string(forKey: Preferences.Key.clipExcludedApps) ?? "[]"
        return Set((try? JSONDecoder().decode([String].self, from: Data(json.utf8))) ?? [])
    }

    private var retention: TimeInterval {
        switch UserDefaults.standard.string(forKey: Preferences.Key.clipRetention) ?? Preferences.Default.clipRetention {
        case "day": 86_400
        case "month": 30 * 86_400
        default: 7 * 86_400
        }
    }

    // MARK: Actions

    /// Removes expired passwords and old items.
    func prune() {
        lastPrune = AppClock.now
        let removed = history.prune(now: AppClock.now, retention: retention)
        guard !removed.isEmpty else { return }
        removeFiles(removed)
        if removed.contains(where: { $0.kind != .password }) { save() }
    }

    /// Click to copy again. Passwords are written marked as concealed.
    func copy(_ item: ClipItem) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        switch item.kind {
        case .image:
            if let file = item.imageFile, let image = NSImage(contentsOf: folder.appendingPathComponent(file)) {
                pasteboard.writeObjects([image])
            }
        case .file:
            let urls = (item.text ?? "").split(separator: "\n").map { URL(fileURLWithPath: String($0)) as NSURL }
            pasteboard.writeObjects(urls)
        case .password:
            pasteboard.setString(item.text ?? "", forType: .string)
            pasteboard.setData(Data(), forType: NSPasteboard.PasteboardType(PasteboardPolicy.concealed))
        default:
            pasteboard.setString(item.text ?? "", forType: .string)
        }
        ownWrite = pasteboard.changeCount
        lastChange = pasteboard.changeCount
        // Copying again brings it to the top, for passwords without extending their life.
        var again = item
        again.date = AppClock.now
        history.add(again)
        if item.kind != .password { save() }
    }

    func togglePin(_ item: ClipItem) { history.togglePin(item.id); save() }

    func remove(_ item: ClipItem) {
        if let removed = history.remove(item.id) { removeFiles([removed]) }
        save()
    }

    func clearAll() {
        removeFiles(history.clearAll())
        save()
    }

    func image(for item: ClipItem) -> NSImage? {
        item.imageFile.flatMap { NSImage(contentsOf: folder.appendingPathComponent($0)) }
    }

    var visible: [ClipItem] { history.visible(filter: filter, query: query) }

    func openPasteboardSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Pasteboard") {
            NSWorkspace.shared.open(url)
        }
    }
}
