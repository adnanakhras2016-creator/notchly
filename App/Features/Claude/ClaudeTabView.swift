import SwiftUI
import NotchCore

extension ClaudeState {
    var color: Color {
        switch self {
        case .waiting: Tokens.orange
        case .working: Tokens.blue
        case .done: Tokens.green
        case .failed: Tokens.red
        default: Tokens.secondaryText
        }
    }
    var titleKey: LocalizedStringKey {
        switch self {
        case .known: "claude.state.known"
        case .working: "claude.state.working"
        case .waiting: "claude.state.waiting"
        case .done: "claude.state.done"
        case .failed: "claude.state.failed"
        case .idle: "claude.state.idle"
        }
    }
}

enum ClaudeTime {
    /// "قبل دقيقة" within the hour, the clock time after that.
    static func text(_ date: Date, now: Date) -> String {
        let seconds = now.timeIntervalSince(date)
        if seconds >= 3600 { return Formatting.time(date) }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = AppLanguage.locale
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: max(now, date))
    }
}

/// Claude tab, as in ClaudeSessions.png: one card per session.
struct ClaudeTabView: View {
    let state: NotchState
    private let store = ClaudeStore.shared

    var body: some View {
        Group {
            if store.sessions.isEmpty { empty } else { list }
        }
        .frame(width: 740, height: 227, alignment: .top)
        .environment(\.layoutDirection, AppLanguage.direction)
    }

    private var list: some View {
        ScrollView {
            TimelineView(.periodic(from: .now, by: 30)) { context in
                VStack(spacing: 8) {
                    ForEach(store.sessions.prefix(6)) { session in
                        SessionRow(session: session, now: AppClock.shifted(context.date))
                    }
                }
            }
            .padding(.top, 14)
        }
        .scrollIndicators(.hidden)
    }

    private var empty: some View {
        VStack(spacing: 8) {
            Image(systemName: "terminal").font(.system(size: 28, weight: .light)).foregroundStyle(Tokens.secondaryText)
            Text(store.connected ? "claude.empty.connected" : "claude.empty.notConnected")
                .font(.system(size: 14, weight: .semibold)).foregroundStyle(Tokens.text)
            Text(store.connected ? "claude.empty.connected.hint" : "claude.empty.notConnected.hint")
                .font(.system(size: 13)).foregroundStyle(Tokens.secondaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.bottom, 24)
    }
}

private struct SessionRow: View {
    let session: ClaudeSession
    let now: Date

    var body: some View {
        let waiting = session.state == .waiting
        HStack(spacing: 12) {
            Circle().fill(session.state.color).frame(width: 10, height: 10)
            Text(verbatim: session.project.isEmpty ? "—" : session.project)
                .font(.system(size: 15, weight: .semibold)).foregroundStyle(Tokens.text).lineLimit(1)
            Text(session.state.titleKey)
                .font(.system(size: 14)).foregroundStyle(waiting ? Tokens.orange : Tokens.secondaryText).lineLimit(1)
            Spacer(minLength: 8)
            Text(verbatim: ClaudeTime.text(session.since, now: now))
                .font(.system(size: 13)).foregroundStyle(Tokens.secondaryText)
            Button { ClaudeStore.shared.openSession() } label: {
                Text("claude.open")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(waiting ? Color.black : Tokens.text)
                    .padding(.horizontal, 16).frame(height: 30)
                    .background(Capsule().fill(waiting ? Tokens.orange : Tokens.controlFill))
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16).frame(height: 56)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .fill(waiting ? Tokens.orange.opacity(0.14) : Tokens.cardFill))
        .accessibilityElement(children: .combine)
    }
}
