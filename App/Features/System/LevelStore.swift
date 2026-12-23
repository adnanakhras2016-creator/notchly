import AppKit
import NotchCore

/// Volume and brightness: shows our indicator, and with the Accessibility
/// permission replaces the system one by handling the keys itself.
@MainActor
final class LevelStore {
    static let shared = LevelStore()

    private let volume = VolumeController()
    private let brightness: BrightnessProvider = DisplayServicesBrightness()
    private var tap: MediaKeyTap?
    private var timer: Timer?
    private var lastShown: [LevelKind: Double] = [:]
    private var lastMuted = false

    func start() {
        volume.start { [weak self] in self?.volumeChanged() }
        lastShown[.volume] = volume.level
        lastShown[.brightness] = brightness.level()
        lastMuted = volume.muted
        tap = MediaKeyTap { [weak self] key, isDown, fine in self?.key(key, isDown: isDown, fine: fine) ?? false }
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        syncTap()
    }

    func stop() { timer?.invalidate(); tap?.stop(); volume.stop() }

    private var counter = 0
    private func tick() {
        // Brightness has no change notification: read it four times a second (this also catches automatic changes), and
        // only when its indicator is on.
        if UserDefaults.standard.bool(forKey: Preferences.Key.alertBrightness), let value = brightness.level(),
           abs(value - (lastShown[.brightness] ?? value)) > 0.002 {
            lastShown[.brightness] = value
            // With the key tap running, a change we did not make is automatic; hide it unless asked.
            let auto = tap?.isRunning == true && !UserDefaults.standard.bool(forKey: Preferences.Key.alertBrightnessAuto)
            if !auto { show(.brightness, value: value, muted: false) }
        }
        counter += 1
        if counter % 12 == 0 { syncTap() }
    }

    /// The tap runs only while the setting is on and the permission is granted.
    private func syncTap() {
        let wanted = UserDefaults.standard.bool(forKey: Preferences.Key.hideSystemIndicator)
        if wanted, MediaKeyTap.isTrusted { tap?.start() } else { tap?.stop() }
    }

    // MARK: Volume from outside (the system indicator is still visible here)

    private func volumeChanged() {
        guard UserDefaults.standard.bool(forKey: Preferences.Key.alertVolume), let value = volume.level else { return }
        let muted = volume.muted
        let moved = abs(value - (lastShown[.volume] ?? value)) > 0.004
        guard moved || muted != lastMuted else { return }
        lastShown[.volume] = value
        lastMuted = muted
        show(.volume, value: value, muted: muted)
    }

    // MARK: Keys

    private func key(_ key: MediaKey, isDown: Bool, fine: Bool) -> Bool {
        switch key.kind {
        case .volume:
            guard volume.canSet, let level = volume.level else { return false }
            guard isDown else { return true }
            if key == .mute {
                volume.setMuted(!volume.muted)
            } else {
                if volume.muted { volume.setMuted(false) }
                volume.set(LevelControl.next(from: level, key: key, fine: fine))
            }
            let value = volume.level ?? level
            lastShown[.volume] = value
            lastMuted = volume.muted
            if UserDefaults.standard.bool(forKey: Preferences.Key.alertVolume) { show(.volume, value: value, muted: volume.muted) }
            return true
        case .brightness:
            guard brightness.isAvailable, let level = brightness.level() else { return false }
            guard isDown else { return true }
            let next = LevelControl.next(from: level, key: key, fine: fine)
            brightness.set(next)
            lastShown[.brightness] = next
            if UserDefaults.standard.bool(forKey: Preferences.Key.alertBrightness) { show(.brightness, value: next, muted: false) }
            return true
        }
    }

    private func show(_ kind: LevelKind, value: Double, muted: Bool) {
        AlertCenter.shared.post(AlertItem(
            id: "level." + kind.rawValue, payload: .level(kind: kind, value: value, muted: muted),
            expiresAt: AppClock.now.addingTimeInterval(AlertCenter.durationScale * 2)))
    }
}
