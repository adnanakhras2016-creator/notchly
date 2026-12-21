import SwiftUI
import AppKit

/// Borderless window: the glass, corners and window buttons are all ours.
final class SettingsWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    /// Esc closes the window.
    override func cancelOperation(_ sender: Any?) { close() }
}

/// One settings window at most.
@MainActor
final class SettingsWindowController {
    static let shared = SettingsWindowController()
    private var window: SettingsWindow?

    func show(page: SettingsPage? = nil) {
        if window == nil { window = makeWindow() }
        guard let window else { return }
        if let page {
            DispatchQueue.main.async { NotificationCenter.default.post(name: .openSettingsPage, object: page) }
        }
        if window.isMiniaturized { window.deminiaturize(nil) }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> SettingsWindow {
        let size = NSSize(width: 960, height: 688)
        let window = SettingsWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .miniaturizable, .closable],
            backing: .buffered,
            defer: false
        )
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.level = .normal
        let host = NSHostingView(rootView: SettingsRootView(window: window))
        host.sizingOptions = []
        window.contentView = host
        window.center()
        return window
    }
}

extension Notification.Name {
    static let openSettingsPage = Notification.Name("openSettingsPage")
}
