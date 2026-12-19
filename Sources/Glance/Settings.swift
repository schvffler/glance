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
        static let soundAtBreakEnd = "soundAtBreakEnd"  // old on/off switch, read once to carry it over
        static let endSoundPath = "endSoundPath"
        static let resetAfterAway = "resetAfterAway"
    }

    @ObservationIgnored private let defaults = UserDefaults.standard

    /// Minutes between breaks (20-20-20 rule: 20).
    var focusMinutes: Int { didSet { defaults.set(focusMinutes, forKey: Key.focusMinutes) } }
    /// Length of a break in seconds (20-20-20 rule: 20).
    var restSeconds: Int { didSet { defaults.set(restSeconds, forKey: Key.restSeconds) } }
    /// Sound file played when a break starts; empty for none.
    var soundPath: String { didSet { defaults.set(soundPath, forKey: Key.soundPath) } }
    /// Sound file played when a break is over, so you know to look back; empty for none.
    var endSoundPath: String { didSet { defaults.set(endSoundPath, forKey: Key.endSoundPath) } }
    /// When the screen was locked or asleep for at least one break, start a fresh cycle.
    var resetAfterAway: Bool { didSet { defaults.set(resetAfterAway, forKey: Key.resetAfterAway) } }

    init() {
        defaults.register(defaults: [
            Key.focusMinutes: 20,
            Key.restSeconds: 20,
            Key.resetAfterAway: true,
        ])
        focusMinutes = defaults.integer(forKey: Key.focusMinutes)
        restSeconds = defaults.integer(forKey: Key.restSeconds)
        if let saved = defaults.string(forKey: Key.soundPath) {
            soundPath = saved
        } else {
            soundPath = defaults.bool(forKey: Key.playSound) ? SoundLibrary.defaultPath : ""
        }
        if let saved = defaults.string(forKey: Key.endSoundPath) {
            endSoundPath = saved
        } else {
            endSoundPath = defaults.bool(forKey: Key.soundAtBreakEnd) ? soundPath : ""
        }
        resetAfterAway = defaults.bool(forKey: Key.resetAfterAway)
    }
}
