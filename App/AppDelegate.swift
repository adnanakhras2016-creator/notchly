import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        NotchManager.shared.start()
        // Development aid: `open --args --show-settings` opens the settings window at launch.
        if CommandLine.arguments.contains("--show-settings") {
            SettingsWindowController.shared.show()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        MusicStore.shared.stop()
        ClipboardStore.shared.stop()
        ClaudeStore.shared.stop()
        LevelStore.shared.stop()
    }
}
