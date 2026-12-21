import AppKit

/// Reports pointer movement anywhere on screen. Mouse-moved events need no
/// special permission.
@MainActor
final class HoverMonitor {
    var onMove: ((CGPoint) -> Void)?
    private var globalToken: Any?
    private var localToken: Any?

    func start() {
        guard globalToken == nil else { return }
        let mask: NSEvent.EventTypeMask = [
            .mouseMoved, .leftMouseDragged, .rightMouseDragged, .leftMouseUp, .leftMouseDown,
        ]
        globalToken = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] _ in
            MainActor.assumeIsolated { self?.onMove?(NSEvent.mouseLocation) }
        }
        localToken = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            MainActor.assumeIsolated { self?.onMove?(NSEvent.mouseLocation) }
            return event
        }
    }

    func stop() {
        if let globalToken { NSEvent.removeMonitor(globalToken) }
        if let localToken { NSEvent.removeMonitor(localToken) }
        globalToken = nil
        localToken = nil
    }
}
