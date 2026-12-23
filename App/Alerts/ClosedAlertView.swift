import SwiftUI
import NotchCore

extension AlertItem {
    /// Reminders carry pips, so they get the wider shape.
    var liveSide: CGFloat {
        switch payload {
        case .prayerReminder, .taskDue, .claudeWaiting, .claudeFinished, .level, .meetingSoon: return NotchSizing.wideLiveSide
        case .musicPlaying:
            switch UserDefaults.standard.string(forKey: Preferences.Key.musicLook) ?? Preferences.Default.musicLook {
            case "title": return NotchSizing.wideLiveSide
            case "waveOnly": return 44
            default: return NotchSizing.liveSide
            }
        default: return NotchSizing.liveSide
        }
    }
}

/// What the closed notch shows for the current alert: name on the right,
/// state on the left, the hardware notch in between.
struct ClosedAlertView: View {
    let alert: AlertItem
    let hardwareWidth: CGFloat

    var body: some View {
        HStack(spacing: 0) {
            right.frame(maxWidth: .infinity, alignment: .trailing)
            Color.clear.frame(width: hardwareWidth)
            left.frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 14)
        .font(.system(size: 14, weight: .medium))
        .lineLimit(1)
        .allowsHitTesting(false)
    }

    @AppStorage(Preferences.Key.musicLook) private var musicLook = Preferences.Default.musicLook
    @AppStorage(Preferences.Key.musicTintWave) private var tintWave = true
    private let music = MusicStore.shared

    @ViewBuilder private var right: some View {
        switch alert.payload {
        case .taskDue(let title):
            Text(verbatim: title).foregroundStyle(Tokens.text)
        case .musicPlaying:
            if musicLook != "waveOnly" { ArtworkView(image: music.artwork, radius: 6).frame(width: 24, height: 24) }
        case .claudeWaiting(let project), .claudeFinished(let project, _):
            HStack(spacing: 6) {
                Text(verbatim: project).foregroundStyle(Tokens.text)
                Image(systemName: "terminal").foregroundStyle(Tokens.secondaryText)
            }
        case .level(let kind, let value, let muted):
            Image(systemName: levelSymbol(kind, value, muted)).foregroundStyle(Tokens.text)
                .environment(\.layoutDirection, kind == .volume ? .leftToRight : AppLanguage.direction)
        case .copied(let kind, let hex):
            if kind == .color, let hex, let color = Color(clipHex: hex) {
                RoundedRectangle(cornerRadius: 4, style: .continuous).fill(color).frame(width: 16, height: 16)
            } else {
                Image(systemName: copiedSymbol(kind)).foregroundStyle(Tokens.text)
            }
        case .claudeUsage:
            Image(systemName: "gauge.with.dots.needle.67percent").foregroundStyle(Tokens.orange)
        case .service(let kind, _):
            Image(systemName: kind.symbol).foregroundStyle(Tokens.text)
        case .meetingSoon(let title, _):
            HStack(spacing: 6) {
                Text(verbatim: title).foregroundStyle(Tokens.text)
                Image(systemName: "video.fill").foregroundStyle(Tokens.blue)
            }
        case .prayerReminder(let prayer, _), .prayerNear(let prayer, _):
            HStack(spacing: 6) {
                Text(LocalizedStringKey(name(prayer))).foregroundStyle(Tokens.text)
                Image(systemName: "moon").foregroundStyle(Tokens.orange)
            }
        }
    }

    @ViewBuilder private var left: some View {
        switch alert.payload {
        case .taskDue:
            Text("tasks.now").foregroundStyle(Tokens.orange)
        case .musicPlaying:
            if musicLook == "title" {
                Text(music.info?.title ?? "").foregroundStyle(Tokens.text)
            } else {
                WaveformView(playing: music.playing, tint: tintWave ? music.tint : Tokens.orange, height: 18, barWidth: 3)
            }
        case .level(_, let value, let muted):
            HStack(spacing: 8) {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.25))
                        Capsule().fill(Tokens.text).frame(width: proxy.size.width * (muted ? 0 : value))
                    }
                }
                .frame(width: 44, height: 5)
                Text(verbatim: "\(LevelControl.percent(muted ? 0 : value))")
                    .monospacedDigit().foregroundStyle(Tokens.text)
            }
            .environment(\.layoutDirection, .leftToRight)
        case .copied:
            Text("alert.copied").foregroundStyle(Tokens.green)
        case .claudeWaiting:
            Text("claude.alert.waiting").foregroundStyle(Tokens.orange)
        case .claudeFinished(_, let failed):
            Text(failed ? "claude.alert.failed" : "claude.alert.done").foregroundStyle(failed ? Tokens.red : Tokens.green)
        case .claudeUsage(let percent):
            Text("claude.alert.usage \(percent)").foregroundStyle(Tokens.orange)
        case .service(_, let count):
            Text("service.alert.count \(count)").foregroundStyle(Tokens.orange)
        case .meetingSoon:
            Text("meeting.alert.now").foregroundStyle(Tokens.blue)
        case .prayerReminder(_, let offset):
            HStack(spacing: 6) {
                Text(LocalizedStringKey(reminderKey(offset)))
                    .foregroundStyle(offset <= 60 ? Tokens.orange : Tokens.text)
                if offset > 0 { pips(filled: offset == 180 ? 1 : offset == 120 ? 2 : 3) }
            }
        case .prayerNear(_, let at):
            TimelineView(.periodic(from: .now, by: 15)) { context in
                let minutes = max(Int((at.timeIntervalSince(AppClock.shifted(context.date)) / 60).rounded(.up)), 1)
                Text("prayer.near.minutes \(minutes)").foregroundStyle(Tokens.orange)
            }
        }
    }

    private func levelSymbol(_ kind: LevelKind, _ value: Double, _ muted: Bool) -> String {
        if kind == .brightness { return "sun.max.fill" }
        if muted || value <= 0 { return "speaker.slash.fill" }
        return value < 0.34 ? "speaker.wave.1.fill" : value < 0.67 ? "speaker.wave.2.fill" : "speaker.wave.3.fill"
    }

    private func copiedSymbol(_ kind: ClipKind) -> String {
        switch kind {
        case .link: "link"
        case .code: "chevron.left.forwardslash.chevron.right"
        case .image: "photo"
        case .file: "doc"
        default: "doc.on.doc"
        }
    }

    private func pips(filled: Int) -> some View {
        HStack(spacing: 3) {
            ForEach(0..<3, id: \.self) { i in
                Circle().fill(i < filled ? Tokens.orange : Color.white.opacity(0.28)).frame(width: 5, height: 5)
            }
        }
    }

    private func name(_ prayer: PrayerName) -> String {
        if prayer == .dhuhr, PrayerStore.shared.today.isFriday { return "prayer.name.jumuah" }
        return "prayer.name." + prayer.rawValue
    }

    private func reminderKey(_ offset: Int) -> String {
        switch offset {
        case 180: "prayer.in3h"
        case 120: "prayer.in2h"
        case 60: "prayer.in1h"
        default: "prayer.adhanNow"
        }
    }
}

extension ServiceKind {
    var symbol: String {
        switch self {
        case .gmail: "envelope.fill"
        case .slack: "bubble.left.and.bubble.right.fill"
        case .figma: "pencil.and.outline"
        }
    }
    var titleKey: LocalizedStringKey { LocalizedStringKey("service." + rawValue) }
}
