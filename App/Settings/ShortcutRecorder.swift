import SwiftUI
import AppKit
import Carbon.HIToolbox

/// Pill that shows the open shortcut; click it, then press a new combination.
struct ShortcutRecorder: View {
    @AppStorage(Preferences.Key.shortcutLabel) private var label = Preferences.Default.shortcutLabel
    @State private var recording = false
    @State private var monitor: Any?

    var body: some View {
        Button(action: toggle) {
            Group {
                if recording {
                    Text("general.shortcut.recording")
                } else {
                    Text(verbatim: label).environment(\.layoutDirection, .leftToRight)
                }
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(recording ? Tokens.blue : Tokens.text)
            .padding(.horizontal, 14)
            .frame(height: 30)
            .background(Capsule().fill(Tokens.controlFill))
            .overlay(Capsule().strokeBorder(recording ? Tokens.blue : .clear, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("general.shortcut"))
        .onDisappear(perform: stop)
    }

    private func toggle() { recording ? stop() : start() }

    private func start() {
        recording = true
        NotchManager.shared.setShortcutSuspended(true)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            handle(event)
            return nil
        }
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        recording = false
        NotchManager.shared.setShortcutSuspended(false)
    }

    private func handle(_ event: NSEvent) {
        if event.keyCode == UInt16(kVK_Escape) { stop(); return }
        var carbon = 0
        var symbols = ""
        let flags = event.modifierFlags
        if flags.contains(.control) { carbon |= controlKey; symbols += "⌃" }
        if flags.contains(.option) { carbon |= optionKey; symbols += "⌥" }
        if flags.contains(.shift) { carbon |= shiftKey; symbols += "⇧" }
        if flags.contains(.command) { carbon |= cmdKey; symbols += "⌘" }
        // Needs ⌃, ⌥ or ⌘ so ordinary typing never triggers it.
        guard carbon & (controlKey | optionKey | cmdKey) != 0 else { return }
        let defaults = UserDefaults.standard
        defaults.set(Int(event.keyCode), forKey: Preferences.Key.shortcutKeyCode)
        defaults.set(carbon, forKey: Preferences.Key.shortcutModifiers)
        label = symbols + " " + Self.keyName(for: event)
        stop()
    }

    private static func keyName(for event: NSEvent) -> String {
        switch Int(event.keyCode) {
        case kVK_Space: return "Space"
        case kVK_Return: return "Return"
        case kVK_Tab: return "Tab"
        case kVK_Delete: return "⌫"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        default:
            let text = event.charactersIgnoringModifiers?.uppercased() ?? ""
            return text.isEmpty ? "#\(event.keyCode)" : text
        }
    }
}
