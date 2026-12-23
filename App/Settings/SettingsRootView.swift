import SwiftUI
import AppKit

struct SettingsRootView: View {
    let window: NSWindow
    @State private var page: SettingsPage = .general

    var body: some View {
        ZStack {
            GlassBackground()
            Color.black.opacity(0.38)
            HStack(spacing: 0) {
                // First item sits on the right in right-to-left layout.
                Sidebar(page: $page, window: window)
                    .frame(width: 224)
                    .padding(10)
                PageContainer(page: page)
            }
        }
        .overlay(alignment: .top) { WindowDragStrip().frame(height: 26) }
        // Window buttons sit on the physical left, whatever the language.
        .overlay(alignment: .top) {
            HStack(spacing: 0) {
                WindowButtons(window: window)
                Spacer(minLength: 0)
            }
            .padding(.leading, 18).padding(.top, 12)
            .environment(\.layoutDirection, .leftToRight)
        }
        .frame(width: 960, height: 688)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
        )
        .environment(\.layoutDirection, AppLanguage.direction)
        .environment(\.locale, AppLanguage.locale)
        .preferredColorScheme(.dark)
        .onReceive(NotificationCenter.default.publisher(for: .openSettingsPage)) { note in
            if let target = note.object as? SettingsPage { page = target }
        }
    }
}

private struct PageContainer: View {
    let page: SettingsPage

    var body: some View {
        Group {
            switch page {
            case .general: GeneralPage()
            case .home: HomePage()
            case .music: MusicPage()
            case .alerts: AlertsPage()
            case .prayer: PrayerPage()
            case .tasks: TasksPage()
            case .services: ServicesPage()
            case .claude: ClaudePage()
            case .clipboard: ClipboardPage()
            case .about: AboutPage()
            }
        }
        .id(page)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct Sidebar: View {
    @Binding var page: SettingsPage
    let window: NSWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 46, height: 46)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: Bundle.main.appName)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Tokens.text)
                    Text("settings.title")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.secondaryText)
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 34)
            .padding(.bottom, 14)

            VStack(spacing: 4) {
                ForEach(SettingsPage.allCases) { item in
                    SidebarRow(item: item, selected: item == page) { page = item }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .frame(maxHeight: .infinity)
        .background {
            let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
            shape.fill(Color.white.opacity(0.07))
            shape.strokeBorder(Tokens.cardLine, lineWidth: 1)
        }
    }
}

private struct SidebarRow: View {
    let item: SettingsPage
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                IconTile(symbol: item.symbol, color: item.color)
                Text(item.titleKey).font(.system(size: 14)).foregroundStyle(Tokens.text)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .frame(height: 42)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(selected ? Color.white.opacity(0.16) : .clear))
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Close, minimize and zoom drawn by hand: the window has no title bar.
private struct WindowButtons: View {
    let window: NSWindow

    var body: some View {
        HStack(spacing: 8) {
            // Left to right: close, minimize, zoom (the window has one size, so zoom is inert).
            dot(Color(hex: 0xFF5F57), label: "window.close") { window.close() }
            dot(Color(hex: 0xFEBC2E), label: "window.minimize") { window.miniaturize(nil) }
            dot(Color(hex: 0x28C840), label: "window.zoom", enabled: false) {}
        }
    }

    private func dot(_ color: Color, label: LocalizedStringKey, enabled: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Circle().fill(color).frame(width: 12, height: 12)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(Text(label))
    }
}

/// The only part of the window that drags it.
private struct WindowDragStrip: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { DragView() }
    func updateNSView(_ view: NSView, context: Context) {}

    private final class DragView: NSView {
        override var mouseDownCanMoveWindow: Bool { false }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
    }
}
