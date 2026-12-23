import SwiftUI
import AppKit

/// Borderless window: the glass, corners and window buttons are all ours.
final class SettingsWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    /// Esc closes the window.
    override func cancelOperation(_ sender: Any?) { close() }
}

/// The first click on an inactive window reaches the control under it
/// (sliders and toggles work at once).
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// One settings window at most.
@MainActor
final class SettingsWindowController {
    static let shared = SettingsWindowController()
    private var window: SettingsWindow?
    private var closeObserver: NSObjectProtocol?

    func show(page: SettingsPage? = nil) {
        if window == nil { window = makeWindow() }
        guard let window else { return }
        if let page {
            DispatchQueue.main.async { NotificationCenter.default.post(name: .openSettingsPage, object: page) }
        }
        if window.isMiniaturized { window.deminiaturize(nil) }
        // While settings is open the app shows its icon in the Dock.
        NSApp.setActivationPolicy(.regular)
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
        window.isMovableByWindowBackground = false   // only the top strip drags
        window.isReleasedWhenClosed = false
        window.level = .normal
        let host = FirstMouseHostingView(rootView: SettingsRootView(window: window))
        host.sizingOptions = []
        window.contentView = host
        window.center()
        closeObserver = NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main) { _ in
            MainActor.assumeIsolated { _ = NSApp.setActivationPolicy(.accessory) }
        }
        return window
    }
}

extension Notification.Name {
    static let openSettingsPage = Notification.Name("openSettingsPage")
}
