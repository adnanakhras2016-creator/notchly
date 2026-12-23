import AppKit
import Carbon.HIToolbox
import NotchCore
import Observation

/// Owns one controller per visible screen, the pointer monitor and shortcuts.
@MainActor @Observable
final class NotchManager {
    static let shared = NotchManager()

    @ObservationIgnored private var controllers: [CGDirectDisplayID: NotchScreenController] = [:]
    @ObservationIgnored private let hover = HoverMonitor()
    @ObservationIgnored private var toggleKey: GlobalHotKey?
    @ObservationIgnored private var escapeKey: GlobalHotKey?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var registeredShortcut: (code: Int, modifiers: Int)?
    @ObservationIgnored private var shortcutSuspended = false

    /// False when the open shortcut is already taken by another app.
    private(set) var shortcutAvailable = true

    func start() {
        Preferences.register()
        PrayerStore.shared.start()
        MusicStore.shared.start()
        ClipboardStore.shared.start()
        TaskStore.shared.start()
        ClaudeStore.shared.start()
        LevelStore.shared.start()
        CalendarStore.shared.start()
        CalendarStore.shared.startMeetingWatch()
        ServicesStore.shared.start()
        reconcile()
        FirstRunController.shared.showIfNeeded()

        hover.onMove = { [weak self] point in
            self?.controllers.values.forEach { $0.pointerMoved(point) }
        }
        hover.start()

        let center = NotificationCenter.default
        observers.append(center.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { self?.reconcile() } })
        observers.append(center.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.reconcile()
                self?.registerShortcutIfChanged()
            }
        })
        registerShortcutIfChanged()
    }

    /// Re-registers the open shortcut when the setting changed. If another app
    /// already owns the combination, `shortcutAvailable` turns false and
    /// Settings says so.
    private func registerShortcutIfChanged() {
        guard !shortcutSuspended else { return }
        let wanted = (code: Preferences.shortcutKeyCode, modifiers: Preferences.shortcutModifiers)
        if let current = registeredShortcut, current == wanted, toggleKey != nil { return }
        toggleKey?.unregister()
        let key = GlobalHotKey(keyCode: wanted.code, modifiers: wanted.modifiers) { [weak self] in
            self?.toggleOnPointerScreen()
        }
        toggleKey = key
        registeredShortcut = wanted
        shortcutAvailable = key.isRegistered
    }

    /// Settings pauses the shortcut while it records a new one.
    func setShortcutSuspended(_ suspended: Bool) {
        shortcutSuspended = suspended
        if suspended {
            toggleKey?.unregister()
            toggleKey = nil
            registeredShortcut = nil
        } else {
            registerShortcutIfChanged()
        }
    }

    /// Creates, updates and removes panels to match the connected screens.
    private func reconcile() {
        var live = Set<CGDirectDisplayID>()
        for screen in NSScreen.screens {
            guard let id = screen.displayID else { continue }
            let hardware = NotchGeometry.hardwareNotch(for: screen)
            // A screen without a notch gets a drawn one when the setting is on.
            guard hardware != nil || Preferences.showOnExternal else { continue }
            let size = hardware ?? NotchSizing.virtualNotch
            live.insert(id)
            if let controller = controllers[id] {
                controller.update(screen: screen, hardware: size)
            } else {
                let controller = NotchScreenController(screen: screen, hardware: size)
                controller.onOpenChanged = { [weak self] in self?.syncEscapeKey() }
                controllers[id] = controller
            }
        }
        for (id, controller) in controllers where !live.contains(id) {
            controller.tearDown()
            controllers[id] = nil
        }
        syncEscapeKey()
    }

    /// Settings: plays the chosen animation on the real notch, then closes it.
    func previewOpenClose() {
        let target = NSScreen.screens.first { NotchGeometry.hardwareNotch(for: $0) != nil } ?? NSScreen.main
        guard let id = target?.displayID, let controller = controllers[id], !controller.isOpen else { return }
        controller.open(byKeyboard: true)
        Task { [weak controller] in
            try? await Task.sleep(for: .milliseconds(1600))
            controller?.close()
        }
    }

    private func toggleOnPointerScreen() {
        let pointer = NSEvent.mouseLocation
        let target = NSScreen.screens.first { $0.frame.contains(pointer) } ?? NSScreen.main
        guard let id = target?.displayID, let controller = controllers[id] else { return }
        controller.toggle()
    }

    /// Esc closes the panel. A hot key is registered only while one is open,
    /// so Esc keeps working everywhere else.
    private func syncEscapeKey() {
        let anyOpen = controllers.values.contains { $0.isOpen }
        if anyOpen, escapeKey == nil {
            escapeKey = GlobalHotKey(keyCode: kVK_Escape, modifiers: 0) { [weak self] in
                self?.controllers.values.forEach { $0.close() }
            }
        } else if !anyOpen {
            escapeKey?.unregister()
            escapeKey = nil
        }
    }
}
