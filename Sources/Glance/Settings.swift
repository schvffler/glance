import Foundation
import Observation

/// User preferences, saved in UserDefaults.
@MainActor @Observable
final class Settings {
    private enum Key {
        static let focusMinutes = "focusMinutes"
        static let restSeconds = "restSeconds"
        static let playSound = "playSound"
        static let resetAfterAway = "resetAfterAway"
    }

    @ObservationIgnored private let defaults = UserDefaults.standard

    /// Minutes between breaks (20-20-20 rule: 20).
    var focusMinutes: Int { didSet { defaults.set(focusMinutes, forKey: Key.focusMinutes) } }
    /// Length of a break in seconds (20-20-20 rule: 20).
    var restSeconds: Int { didSet { defaults.set(restSeconds, forKey: Key.restSeconds) } }
    /// Play a soft sound when a break starts.
    var playSound: Bool { didSet { defaults.set(playSound, forKey: Key.playSound) } }
    /// When the screen was locked or asleep for at least one break, start a fresh cycle.
    var resetAfterAway: Bool { didSet { defaults.set(resetAfterAway, forKey: Key.resetAfterAway) } }

    init() {
        defaults.register(defaults: [
            Key.focusMinutes: 20,
            Key.restSeconds: 20,
            Key.playSound: false,
            Key.resetAfterAway: true,
        ])
        focusMinutes = defaults.integer(forKey: Key.focusMinutes)
        restSeconds = defaults.integer(forKey: Key.restSeconds)
        playSound = defaults.bool(forKey: Key.playSound)
        resetAfterAway = defaults.bool(forKey: Key.resetAfterAway)
    }
}
