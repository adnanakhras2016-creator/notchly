import Foundation
import Observation
import NotchCore

/// Owns the one alert queue. The notch draws `current`.
@MainActor @Observable
final class AlertCenter {
    static let shared = AlertCenter()

    private(set) var current: AlertItem?
    @ObservationIgnored private var queue = AlertQueue()
    @ObservationIgnored private var expiryTask: Task<Void, Never>?

    func post(_ item: AlertItem) {
        queue.post(item)
        refresh()
    }

    func remove(id: String) {
        queue.remove(id: id)
        refresh()
    }

    private func refresh() {
        let next = queue.current(at: AppClock.now)
        if next != current { current = next }
        expiryTask?.cancel()
        guard let expiry = queue.nextExpiry() else { return }
        let delay = AppClock.delay(until: expiry) + 0.05
        expiryTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            self?.refresh()
        }
    }

    /// Alert durations scale with the setting (2 s is the drawn default).
    static var durationScale: Double {
        max(UserDefaults.standard.double(forKey: Preferences.Key.alertDuration), 1) / Preferences.Default.alertDuration
    }
}
