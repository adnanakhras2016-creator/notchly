import SwiftUI
import NotchCore

struct NotchRootView: View {
    let state: NotchState
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @AppStorage(Preferences.Key.backgroundTransparency) private var transparency = Preferences.Default.backgroundTransparency

    var body: some View {
        let spec = state.spec
        let shape = NotchShape(width: spec.width, height: spec.height, radius: spec.radius, ear: spec.ear)
        let chrome = state.isOpen ? 1.0 : 0.0

        ZStack(alignment: .top) {
            // Base: pure black, merges with the hardware notch when closed.
            shape
                .fill(Color.black)
                .shadow(color: .black.opacity(0.5 * chrome), radius: 13, x: 0, y: 14)
                .animation(chromeAnimation, value: state.isOpen)

            // Glass, rim and tint only while open. The blur view keeps one fixed
            // size (the open size) and only its mask animates, so the blur is
            // not recomputed every frame.
            Group {
                if reduceTransparency {
                    shape.fill(Tokens.solidPanel)
                } else {
                    GlassBackground()
                        .frame(width: state.openSpec.totalWidth + 40, height: state.openSpec.height + 24)
                        .frame(maxHeight: .infinity, alignment: .top)
                        .mask(shape)
                    shape.fill(tint(height: spec.height))
                }
                shape.stroke(rim, lineWidth: 1)
            }
            .opacity(chrome)
            .animation(chromeAnimation, value: state.isOpen)

            if !state.isOpen, let alert = AlertCenter.shared.current {
                ClosedAlertView(alert: alert, hardwareWidth: state.hardware.width)
                    .frame(width: spec.totalWidth, height: state.hardware.height)
                    .transition(.opacity)
            }

            openContent
                .frame(width: state.openSpec.width, height: state.openSpec.height, alignment: .top)
                .clipShape(shape)
                .opacity(state.contentVisible ? 1 : 0)
                .animation(state.contentVisible ? Tokens.contentFadeIn : Tokens.contentFadeOut,
                           value: state.contentVisible)
                .allowsHitTesting(state.isOpen)
        }
        .animation(.easeOut(duration: 0.2), value: AlertCenter.shared.current)
        .onChange(of: AlertCenter.shared.current) { _, _ in state.alertChanged() }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .opacity(state.groupOpacity)
        .environment(\.layoutDirection, AppLanguage.direction)
        .environment(\.locale, AppLanguage.locale)
        .preferredColorScheme(.dark)
    }

    /// Glass appears at once on open and leaves after the shape has shrunk.
    private var chromeAnimation: Animation {
        state.isOpen ? .easeOut(duration: 0.1) : .easeIn(duration: 0.16).delay(0.14)
    }

    /// Black 94% at the top, 76% at 46 pt, 56% at the bottom.
    private func tint(height: CGFloat) -> LinearGradient {
        let mid = min(max(46 / max(height, 1), 0.01), 0.99)
        // 20% is the drawn default; more transparency lightens the tint.
        let scale = min(max(1 - (transparency - 0.2), 0), 1.25)
        func black(_ opacity: Double) -> Color { .black.opacity(min(opacity * scale, 1)) }
        return LinearGradient(
            stops: [
                .init(color: black(0.94), location: 0),
                .init(color: black(0.76), location: mid),
                .init(color: black(0.56), location: 1),
            ],
            startPoint: .top, endPoint: .bottom
        )
    }

    private var rim: LinearGradient {
        LinearGradient(
            colors: [.white.opacity(0.04), .white.opacity(0.5)],
            startPoint: .top, endPoint: .bottom
        )
    }

    private var openContent: some View {
        VStack(spacing: 0) {
            topBar
            tabBody
        }
    }

    @ViewBuilder private var tabBody: some View {
        // Tabs are laid out at 740 pt and centered in the one big card.
        tabContent.frame(maxWidth: .infinity, alignment: .top)
    }

    @ViewBuilder private var tabContent: some View {
        switch state.tab {
        case .home: HomeTabView(state: state)
        case .music: MusicTabView()
        case .clipboard: ClipboardTabView(state: state)
        case .tasks: TasksTabView(state: state)
        case .prayer: PrayerTabView()
        case .claude: ClaudeTabView(state: state)
        case .calendar: CalendarTabView(state: state)
        }
    }

    private var topBar: some View {
        HStack(spacing: 0) {
            // First item sits on the right in RTL: Home, then the rest.
            HStack(spacing: 8) {
                ForEach(NotchTab.allCases) { tab in
                    TabButton(tab: tab, isSelected: state.tab == tab) { state.select(tab) }
                }
            }
            Spacer(minLength: 0)
            SettingsButton()
        }
        .padding(.horizontal, 28)
        .padding(.top, Tokens.topBarTop)
        .frame(height: Tokens.topBarTop + Tokens.tabButtonSize)
    }
}

private struct TabButton: View {
    let tab: NotchTab
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: tab.symbol)
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(Tokens.text)
                .frame(width: Tokens.tabButtonSize, height: Tokens.tabButtonSize)
                .background(Circle().fill(isSelected ? Tokens.controlFill : .clear))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(tab.titleKey))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Opens the settings window.
private struct SettingsButton: View {
    var body: some View {
        Button { SettingsWindowController.shared.show() } label: {
            Image(systemName: "gearshape")
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(Tokens.text)
                .frame(width: Tokens.tabButtonSize, height: Tokens.tabButtonSize)
                .background(Circle().fill(Tokens.controlFill))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("tab.settings"))
    }
}
