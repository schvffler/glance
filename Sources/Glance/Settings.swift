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
        static let startVolume = "startVolume"
        static let endVolume = "endVolume"
        static let resetAfterAway = "resetAfterAway"
        static let muteWhenMicOrCameraInUse = "muteWhenMicOrCameraInUse"  // old switch, read once to carry it over
        static let ruleApps = "ruleApps"
        static let appStyles = "appStyles"
        static let sharedAppStyle = "style.apps"  // old choice for all listed apps, read to carry it over
        static func style(_ s: Situation) -> String { "style.\(s.rawValue)" }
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
    /// Volume of the start sound, 0…1.
    var startVolume: Double { didSet { defaults.set(startVolume, forKey: Key.startVolume) } }
    /// Volume of the end sound, 0…1.
    var endVolume: Double { didSet { defaults.set(endVolume, forKey: Key.endVolume) } }
    /// What a break does in each situation.
    private(set) var styles: [Situation: BreakStyle] = [:]
    /// Bundle IDs of the apps with their own break style, in the order they were added.
    private(set) var ruleApps: [String] { didSet { defaults.set(ruleApps, forKey: Key.ruleApps) } }
    /// What a break does while each of those apps is open.
    private var appStyles: [String: BreakStyle] = [:] {
        didSet { defaults.set(appStyles.mapValues(\.rawValue), forKey: Key.appStyles) }
    }

    func style(forApp bundleID: String) -> BreakStyle { appStyles[bundleID] ?? .nothing }

    func setStyle(_ style: BreakStyle, forApp bundleID: String) { appStyles[bundleID] = style }

    func addApp(_ bundleID: String) {
        guard !ruleApps.contains(bundleID) else { return }
        ruleApps.append(bundleID)
        appStyles[bundleID] = .nothing
    }

    func removeApp(_ bundleID: String) {
        ruleApps.removeAll { $0 == bundleID }
        appStyles[bundleID] = nil
    }

    func style(for situation: Situation) -> BreakStyle { styles[situation] ?? situation.defaultStyle }

    func setStyle(_ style: BreakStyle, for situation: Situation) {
        styles[situation] = style
        defaults.set(style.rawValue, forKey: Key.style(situation))
    }
    /// When the screen was locked or asleep for at least one break, start a fresh cycle.
    var resetAfterAway: Bool { didSet { defaults.set(resetAfterAway, forKey: Key.resetAfterAway) } }

    init() {
        defaults.register(defaults: [
            Key.focusMinutes: 20,
            Key.restSeconds: 20,
            Key.resetAfterAway: true,
            Key.startVolume: 1.0,
            Key.endVolume: 1.0,
        ])
        focusMinutes = defaults.integer(forKey: Key.focusMinutes)
        restSeconds = defaults.integer(forKey: Key.restSeconds)
        let startSound = defaults.string(forKey: Key.soundPath)
            ?? (defaults.bool(forKey: Key.playSound) ? SoundLibrary.defaultPath : "")
        soundPath = startSound
        if let saved = defaults.string(forKey: Key.endSoundPath) {
            endSoundPath = saved
        } else {
            endSoundPath = defaults.bool(forKey: Key.soundAtBreakEnd) ? startSound : ""
        }
        resetAfterAway = defaults.bool(forKey: Key.resetAfterAway)
        startVolume = defaults.double(forKey: Key.startVolume)
        ruleApps = defaults.stringArray(forKey: Key.ruleApps) ?? []
        endVolume = defaults.double(forKey: Key.endVolume)
        let savedAppStyles = defaults.dictionary(forKey: Key.appStyles) as? [String: String] ?? [:]
        let sharedAppStyle = defaults.string(forKey: Key.sharedAppStyle).flatMap(BreakStyle.init) ?? .nothing
        for app in ruleApps {
            appStyles[app] = savedAppStyles[app].flatMap(BreakStyle.init) ?? sharedAppStyle
        }
        let mutedForCalls = defaults.object(forKey: Key.muteWhenMicOrCameraInUse) as? Bool ?? true
        for situation in Situation.allCases {
            if let raw = defaults.string(forKey: Key.style(situation)), let style = BreakStyle(rawValue: raw) {
                styles[situation] = style
            } else if !mutedForCalls, situation == .camera || situation == .microphone {
                styles[situation] = .reminderAndSound
            }
        }
    }
}
