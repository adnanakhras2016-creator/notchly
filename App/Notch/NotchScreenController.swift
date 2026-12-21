import SwiftUI
import AppKit
import NotchCore

/// One notch panel on one screen: placement, hover rules, open and close.
@MainActor
final class NotchScreenController {
    static let openCloseDelay: Duration = .milliseconds(350)
    private static let shadowPadding: CGFloat = 60

    private(set) var screen: NSScreen
    let state: NotchState
    let panel = NotchPanel()
    var onOpenChanged: (() -> Void)?

    private var openTask: Task<Void, Never>?
    private var closeTask: Task<Void, Never>?
    /// Opened by shortcut while the pointer is elsewhere: do not auto-close
    /// until the pointer has visited the panel.
    private var waitingForPointer = false

    init(screen: NSScreen, hardware: CGSize) {
        self.screen = screen
        state = NotchState(hardware: hardware, screenWidth: screen.frame.width)
        let host = NSHostingView(rootView: NotchRootView(state: state))
        host.sizingOptions = []
        host.layer?.backgroundColor = .clear
        panel.contentView = host
        // Text fields (search) need the panel to accept the keyboard, only while one is active.
        state.onKeyboardRequest = { [weak self] wanted in
            guard let self else { return }
            self.panel.allowsKey = wanted
            if wanted { NSApp.activate(ignoringOtherApps: true); self.panel.makeKeyAndOrderFront(nil) }
        }
        place()
        panel.orderFrontRegardless()
    }

    var isOpen: Bool { state.isOpen }

    func update(screen: NSScreen, hardware: CGSize) {
        self.screen = screen
        state.updateGeometry(hardware: hardware, screenWidth: screen.frame.width)
        place()
        panel.orderFrontRegardless()
    }

    func tearDown() {
        openTask?.cancel()
        closeTask?.cancel()
        panel.orderOut(nil)
        panel.contentView = nil
    }

    /// Panel frame is fixed at the largest shape plus shadow room; hit
    /// testing is switched off outside the visible shape instead.
    private func place() {
        let frame = screen.frame
        let home = NotchSizing.open(home: true, screenWidth: frame.width)
        let live = NotchSizing.closedLive(hardware: state.hardware, side: NotchSizing.wideLiveSide)
        let width = max(home.totalWidth, live.totalWidth) + 2 * Self.shadowPadding
        let height = NotchSizing.tabSize.height + Self.shadowPadding
        panel.setFrame(
            NSRect(x: frame.midX - width / 2, y: frame.maxY - height, width: width, height: height),
            display: true
        )
    }

    private func rect(for spec: NotchShapeSpec) -> CGRect {
        let frame = screen.frame
        return CGRect(
            x: frame.midX - spec.totalWidth / 2,
            y: frame.maxY - spec.height,
            width: spec.totalWidth,
            height: spec.height
        )
    }

    /// Top edge is inclusive: the pointer pinned at the very top counts.
    private func contains(_ rect: CGRect, _ point: CGPoint) -> Bool {
        point.x >= rect.minX && point.x <= rect.maxX && point.y >= rect.minY && point.y <= rect.maxY + 1
    }

    func pointerMoved(_ point: CGPoint) {
        if state.isOpen {
            let inside = contains(rect(for: state.spec), point)
            panel.ignoresMouseEvents = !inside
            if inside {
                waitingForPointer = false
                closeTask?.cancel()
                closeTask = nil
            } else if !waitingForPointer {
                scheduleClose()
            }
        } else {
            panel.ignoresMouseEvents = true
            let inside = Preferences.openOnHover && contains(rect(for: state.closedSpec), point)
            if inside {
                scheduleOpen()
            } else {
                openTask?.cancel()
                openTask = nil
            }
        }
    }

    private func scheduleOpen() {
        guard openTask == nil else { return }
        let delay = Duration.milliseconds(Int(Preferences.openDelay * 1000))
        openTask = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled, let self else { return }
            self.openTask = nil
            self.open()
        }
    }

    private func scheduleClose() {
        guard closeTask == nil else { return }
        closeTask = Task { [weak self] in
            try? await Task.sleep(for: Self.openCloseDelay)
            guard !Task.isCancelled, let self else { return }
            self.closeTask = nil
            // A drag, menu or text field keeps the panel open; check again later.
            if self.state.isBusy || NSEvent.pressedMouseButtons != 0 {
                self.scheduleClose()
            } else {
                self.close()
            }
        }
    }

    func open(byKeyboard: Bool = false) {
        openTask?.cancel()
        openTask = nil
        waitingForPointer = byKeyboard && !contains(rect(for: state.openTargetSpec), NSEvent.mouseLocation)
        state.open()
        panel.ignoresMouseEvents = waitingForPointer
        onOpenChanged?()
    }

    func close() {
        closeTask?.cancel()
        closeTask = nil
        waitingForPointer = false
        state.close()
        panel.ignoresMouseEvents = true
        panel.allowsKey = false
        onOpenChanged?()
    }

    func toggle() {
        state.isOpen ? close() : open(byKeyboard: true)
    }
}
