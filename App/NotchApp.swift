import SwiftUI

@main
struct NotchApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        // The settings window arrives in milestone 2.
        Settings { EmptyView() }
    }
}
