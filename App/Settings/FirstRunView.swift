import SwiftUI
import AppKit
import NotchCore

/// Four short steps, each skippable. A system permission is asked for only
/// when its feature is switched on, never here.
struct FirstRunView: View {
    let finish: () -> Void
    @State private var step = 0
    @AppStorage(Preferences.Key.prayerCity) private var city = Preferences.Default.prayerCity

    private let last = 3

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 14) {
                Image(systemName: symbol).font(.system(size: 34, weight: .semibold)).foregroundStyle(Tokens.blue)
                    .accessibilityHidden(true)
                Text(LocalizedStringKey(titleKey)).font(.system(size: 22, weight: .bold)).foregroundStyle(Tokens.text)
                Text(LocalizedStringKey(bodyKey)).font(.system(size: 14)).foregroundStyle(Tokens.secondaryText)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                content
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 36)
            HStack {
                PillButton(title: "firstrun.skip") { advance() }
                Spacer()
                HStack(spacing: 6) {
                    ForEach(0...last, id: \.self) { index in
                        Circle().fill(index == step ? Tokens.text : Tokens.controlFill).frame(width: 7, height: 7)
                    }
                }
                .accessibilityHidden(true)
                Spacer()
                PillButton(title: step == last ? "firstrun.finish" : "firstrun.next", kind: .primary) { advance() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(20)
        }
        .frame(width: 520, height: 420)
        .background(Tokens.solidPanel)
        .environment(\.layoutDirection, AppLanguage.direction)
        .environment(\.locale, AppLanguage.locale)
        .preferredColorScheme(.dark)
    }

    private var symbol: String { ["bell.badge", "mappin.and.ellipse", "checklist", "terminal"][step] }
    private var key: String { ["welcome", "city", "tasks", "claude"][step] }
    private var titleKey: String { "firstrun.\(key).title" }
    private var bodyKey: String { "firstrun.\(key).body" }

    @ViewBuilder private var content: some View {
        switch step {
        case 1:
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                ForEach(CityCatalog.all) { item in
                    Button { city = item.id } label: {
                        Text(LocalizedStringKey("city." + item.id)).font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Tokens.text).frame(maxWidth: .infinity).frame(height: 28)
                            .background(Capsule().fill(city == item.id ? Color(hex: 0x1E6FE0) : Tokens.controlFill))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(city == item.id ? .isSelected : [])
                }
            }
        case 2:
            PillButton(title: "firstrun.tasks.button") { SettingsWindowController.shared.show(page: .tasks) }
        case 3:
            PillButton(title: "firstrun.claude.button") { SettingsWindowController.shared.show(page: .claude) }
        default:
            EmptyView()
        }
    }

    private func advance() {
        if step == last { finish() } else { withAnimation(.easeOut(duration: 0.2)) { step += 1 } }
    }
}

@MainActor
final class FirstRunController {
    static let shared = FirstRunController()
    private static let doneKey = "firstRun.done"
    private var window: NSWindow?

    func showIfNeeded() {
        guard !UserDefaults.standard.bool(forKey: Self.doneKey),
              !CommandLine.arguments.contains("--show-settings") else { return }
        show()
    }

    func show() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 420),
                              styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: FirstRunView { [weak self] in self?.close() })
        window.center()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        self.window = window
    }

    private func close() {
        UserDefaults.standard.set(true, forKey: Self.doneKey)
        window?.close()
        window = nil
    }
}
