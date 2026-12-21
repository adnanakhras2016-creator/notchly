import AppKit
import SwiftUI
import Observation
import NotchCore

/// Now Playing state, controls, and the closed-notch music alert.
@MainActor @Observable
final class MusicStore {
    static let shared = MusicStore()

    enum Status { case starting, running, failed }

    private(set) var status: Status = .starting
    private(set) var info: NowPlayingInfo?
    private(set) var artwork: NSImage?
    private(set) var tint: Color = Tokens.orange
    private(set) var appName: String?

    @ObservationIgnored private var source: NowPlayingSource = AdapterNowPlayingSource()
    @ObservationIgnored private var artworkKey: Data?
    @ObservationIgnored private var shownKey: String?
    @ObservationIgnored private var observer: NSObjectProtocol?

    func start() {
        source.onInfo = { [weak self] info in self?.received(info) }
        source.onFailure = { [weak self] in
            self?.status = .failed
            self?.info = nil
            self?.syncAlert()
        }
        status = .starting
        source.start()
        observer = NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.syncAlert() }
        }
    }

    func stop() { source.stop() }

    /// The retry button after a failure.
    func retry() {
        source.stop()
        status = .starting
        source.start()
    }

    // MARK: Updates

    private func received(_ new: NowPlayingInfo?) {
        status = .running
        info = new
        if let data = new?.artwork {
            if data != artworkKey {
                artworkKey = data
                artwork = NSImage(data: data)
                tint = artwork.map(ArtworkColor.dominant(of:)) ?? Tokens.orange
            }
        } else {
            artworkKey = nil
            artwork = nil
            tint = Tokens.orange
        }
        appName = new.flatMap { Self.displayName(for: $0.bundleID) }
        syncAlert()
    }

    private static func displayName(for bundleID: String) -> String? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        let bundle = Bundle(url: url)
        return (bundle?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (bundle?.object(forInfoDictionaryKey: "CFBundleName") as? String)
            ?? FileManager.default.displayName(atPath: url.path)
    }

    // MARK: Controls

    var playing: Bool { info?.playing ?? false }

    func togglePlayPause() {
        guard let current = info else { return }
        source.send(current.supports(MediaCommandID.togglePlayPause)
                    ? MediaCommandID.togglePlayPause
                    : (current.playing ? MediaCommandID.pause : MediaCommandID.play))
        // Show the change at once; the stream confirms it.
        var next = current
        next.elapsed = current.position(at: Date())
        next.timestamp = Date()
        next.playing.toggle()
        info = next
        syncAlert()
    }

    func next() { if info != nil { source.send(MediaCommandID.nextTrack) } }
    func previous() { if info != nil { source.send(MediaCommandID.previousTrack) } }

    var canNext: Bool { info?.supports(MediaCommandID.nextTrack) ?? false }
    var canPrevious: Bool { info?.supports(MediaCommandID.previousTrack) ?? false }

    func seek(to seconds: TimeInterval) {
        guard var current = info else { return }
        source.seek(to: seconds)
        current.elapsed = seconds
        current.timestamp = Date()
        info = current
    }

    // MARK: Closed notch

    /// Posts or removes the "music playing" alert according to the settings.
    private func syncAlert() {
        let defaults = UserDefaults.standard
        let look = defaults.string(forKey: Preferences.Key.musicLook) ?? Preferences.Default.musicLook
        let hideOnPause = defaults.bool(forKey: Preferences.Key.musicHideOnPause)
        let center = AlertCenter.shared

        guard let info, look != "hidden", info.playing || !hideOnPause else {
            shownKey = nil
            center.remove(id: "music.playing")
            return
        }
        // Timed durations count from the start of a song or of playing.
        let key = "\(info.bundleID)|\(info.title)|\(info.artist ?? "")|\(info.playing)"
        guard key != shownKey else { return }
        shownKey = key
        let seconds: Double? = switch defaults.string(forKey: Preferences.Key.musicDuration) {
        case "ten": 10
        case "five": 5
        default: nil
        }
        center.post(AlertItem(
            id: "music.playing", payload: .musicPlaying,
            expiresAt: seconds.map { AppClock.now.addingTimeInterval($0) }
        ))
    }
}
