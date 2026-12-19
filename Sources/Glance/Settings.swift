import Foundation
import Observation

/// User preferences, saved in UserDefaults.
@MainActor @Observable
final class Settings {
    private enum Key {
        static let focusMinutes = "focusMinutes"
        static let restSeconds = "restSeconds"
        static let playSound = "playSound"  // old on/off switch, read once to carry it over
        static let soundPath = "soundPath"
        static let soundAtBreakEnd = "soundAtBreakEnd"
        static let resetAfterAway = "resetAfterAway"
    }

    @ObservationIgnored private let defaults = UserDefaults.standard

    /// Minutes between breaks (20-20-20 rule: 20).
    var focusMinutes: Int { didSet { defaults.set(focusMinutes, forKey: Key.focusMinutes) } }
    /// Length of a break in seconds (20-20-20 rule: 20).
    var restSeconds: Int { didSet { defaults.set(restSeconds, forKey: Key.restSeconds) } }
    /// Sound file played when a break starts; empty for none.
    var soundPath: String { didSet { defaults.set(soundPath, forKey: Key.soundPath) } }
    /// Also play the sound when a break is over, so you know to look back.
    var soundAtBreakEnd: Bool { didSet { defaults.set(soundAtBreakEnd, forKey: Key.soundAtBreakEnd) } }
    /// When the screen was locked or asleep for at least one break, start a fresh cycle.
    var resetAfterAway: Bool { didSet { defaults.set(resetAfterAway, forKey: Key.resetAfterAway) } }

    init() {
        defaults.register(defaults: [
            Key.focusMinutes: 20,
            Key.restSeconds: 20,
            Key.soundAtBreakEnd: false,
            Key.resetAfterAway: true,
        ])
        focusMinutes = defaults.integer(forKey: Key.focusMinutes)
        restSeconds = defaults.integer(forKey: Key.restSeconds)
        if let saved = defaults.string(forKey: Key.soundPath) {
            soundPath = saved
        } else {
            soundPath = defaults.bool(forKey: Key.playSound) ? SoundLibrary.defaultPath : ""
        }
        soundAtBreakEnd = defaults.bool(forKey: Key.soundAtBreakEnd)
        resetAfterAway = defaults.bool(forKey: Key.resetAfterAway)
    }
}
