import SwiftUI
import NotchCore

/// Artwork with a rounded corner, or a neutral placeholder.
struct ArtworkView: View {
    let image: NSImage?
    var radius: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(LinearGradient(colors: [Color(hex: 0x3A3A44), Color(hex: 0x1C1C22)], startPoint: .top, endPoint: .bottom))
            .overlay {
                if let image {
                    Image(nsImage: image).resizable().scaledToFill()
                } else {
                    Image(systemName: "music.note").font(.system(size: 34, weight: .light)).foregroundStyle(Tokens.secondaryText)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// Music tab: artwork, title, progress and controls, as in NowPlaying.png.
struct MusicTabView: View {
    private let store = MusicStore.shared
    @AppStorage(Preferences.Key.musicTintWave) private var tintWave = true

    var body: some View {
        ZStack {
            switch (store.status, store.info) {
            case (.failed, _):
                message("music.failed", hint: nil, retry: true)
            case (_, .some(let info)):
                player(info)
            default:
                message("music.nothing", hint: "music.nothing.hint", retry: false)
            }
        }
        .frame(width: 740, height: 227, alignment: .topLeading)
        .environment(\.layoutDirection, .leftToRight)
    }

    private func message(_ title: LocalizedStringKey, hint: LocalizedStringKey?, retry: Bool) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "music.note").font(.system(size: 28, weight: .light)).foregroundStyle(Tokens.secondaryText)
            Text(title).font(.system(size: 14, weight: .semibold)).foregroundStyle(Tokens.text)
            if let hint { Text(hint).font(.system(size: 13)).foregroundStyle(Tokens.secondaryText) }
            if retry { PillButton(title: "music.retry", kind: .primary) { store.retry() } }
        }
        .frame(width: 740, height: 200)
    }

    private func player(_ info: NowPlayingInfo) -> some View {
        let tint = tintWave ? store.tint : Tokens.orange
        return ZStack(alignment: .topLeading) {
            // Soft glow in the artwork's color, behind it.
            Circle()
                .fill(RadialGradient(colors: [store.tint.opacity(0.35), .clear], center: .center, startRadius: 0, endRadius: 150))
                .frame(width: 300, height: 300)
                .position(x: 628, y: 110)
                .allowsHitTesting(false)

            ArtworkView(image: store.artwork, radius: 30)
                .frame(width: 176, height: 176)
                .position(x: 628, y: 110)

            VStack(alignment: .trailing, spacing: 3) {
                Text(info.title).font(.system(size: 26, weight: .semibold)).lineLimit(1)
                Text(subtitle(info)).font(.system(size: 17)).foregroundStyle(Tokens.secondaryText).lineLimit(1)
            }
            .foregroundStyle(Tokens.text)
            .frame(width: 400, alignment: .trailing)
            .position(x: 516 - 200, y: 65)

            WaveformView(playing: info.playing, tint: tint)
                .position(x: 37, y: 62)

            ProgressRow(info: info, tint: Tokens.text) { store.seek(to: $0) }
                .frame(width: 492, height: 24)
                .position(x: 24 + 246, y: 112)

            controls(info)
                .position(x: 270, y: 162)
        }
    }

    private func subtitle(_ info: NowPlayingInfo) -> String {
        let app = store.appName
        switch (info.artist, app) {
        case let (artist?, app?): return String(localized: "music.subtitle \(artist) \(app)", locale: Formatting.locale)
        case let (artist?, nil): return artist
        case let (nil, app?): return String(localized: "music.via \(app)", locale: Formatting.locale)
        default: return ""
        }
    }

    private func controls(_ info: NowPlayingInfo) -> some View {
        HStack(spacing: 40) {
            controlButton("backward.end.fill", label: "music.previous", enabled: store.canPrevious) { store.previous() }
            Button { store.togglePlayPause() } label: {
                Image(systemName: info.playing ? "pause.fill" : "play.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(.black)
                    .frame(width: 52, height: 52)
                    .background(Circle().fill(Color.white))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(info.playing ? "music.pause" : "music.play"))
            controlButton("forward.end.fill", label: "music.next", enabled: store.canNext) { store.next() }
        }
    }

    private func controlButton(_ symbol: String, label: LocalizedStringKey, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15))
                .foregroundStyle(Tokens.text.opacity(enabled ? 1 : 0.35))
                .frame(width: 34, height: 34)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(Text(label))
    }
}

/// Elapsed time, a draggable bar, and the duration. It ticks once a second.
private struct ProgressRow: View {
    let info: NowPlayingInfo
    let tint: Color
    let seek: (TimeInterval) -> Void
    @State private var dragging: Double?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let duration = info.duration ?? 0
            let position = dragging.map { $0 * duration } ?? info.position(at: AppClock.shifted(context.date))
            let fraction = duration > 0 ? min(max(position / duration, 0), 1) : 0
            HStack(spacing: 12) {
                Text(format(position)).frame(width: 40, alignment: .leading)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.18))
                        Capsule().fill(tint).frame(width: geo.size.width * fraction)
                    }
                    .frame(height: 6)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            guard duration > 0 else { return }
                            dragging = min(max(value.location.x / geo.size.width, 0), 1)
                        }
                        .onEnded { value in
                            guard duration > 0 else { return }
                            seek(min(max(value.location.x / geo.size.width, 0), 1) * duration)
                            dragging = nil
                        })
                }
                Text(duration > 0 ? format(duration) : "").frame(width: 40, alignment: .trailing)
            }
            .font(.system(size: 13))
            .monospacedDigit()
            .foregroundStyle(Tokens.secondaryText)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("music.progress"))
            .accessibilityValue(Text(format(position)))
        }
    }

    private func format(_ seconds: TimeInterval) -> String {
        let total = max(Int(seconds), 0)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
