import AppKit
import IOKit.pwr_mgt

/// What a break does in a given situation.
enum BreakStyle: String, CaseIterable, Identifiable {
    case reminderAndSound, reminderOnly, soundOnly, nothing

    var id: String { rawValue }

    var title: String {
        switch self {
        case .reminderAndSound: "Reminder and sound"
        case .reminderOnly: "Reminder only"
        case .soundOnly: "Sound only"
        case .nothing: "Nothing (wait)"
        }
    }

    var showsReminder: Bool { self == .reminderAndSound || self == .reminderOnly }
    var playsSound: Bool { self == .reminderAndSound || self == .soundOnly }
}

/// Situations the user can set a break style for.
enum Situation: String, CaseIterable, Identifiable {
    case camera, microphone, playback, apps

    var id: String { rawValue }

    var title: String {
        switch self {
        case .camera: "Camera is in use"
        case .microphone: "Microphone is in use"
        case .playback: "Audio or video is playing"
        case .apps: "One of these apps is open"
        }
    }

    /// Short reason, shown while a break is waiting.
    var reason: String {
        switch self {
        case .camera: "camera in use"
        case .microphone: "microphone in use"
        case .playback: "something is playing"
        case .apps: "an app on your list is open"
        }
    }

    var defaultStyle: BreakStyle { self == .apps ? .nothing : .reminderOnly }
}

/// The outcome for one break: what to show and play, and which situations caused it.
struct BreakDecision {
    var showReminder = true
    var playSound = true
    var reasons: [String] = []

    /// Neither reminder nor sound: the break waits until the situation is over.
    var holds: Bool { !showReminder && !playSound }
}

@MainActor
enum BreakRules {
    /// Looks at what is going on right now. When several situations apply, the quietest wins.
    /// Only runs when a break is about to start or end (or every few seconds while one is waiting).
    static func decide(_ settings: Settings) -> BreakDecision {
        var decision = BreakDecision()
        for situation in Situation.allCases where isActive(situation, settings) {
            let style = settings.style(for: situation)
            decision.showReminder = decision.showReminder && style.showsReminder
            decision.playSound = decision.playSound && style.playsSound
            if style != .reminderAndSound { decision.reasons.append(situation.reason) }
        }
        return decision
    }

    static func isActive(_ situation: Situation, _ settings: Settings) -> Bool {
        switch situation {
        case .camera: MediaActivity.cameraInUse
        case .microphone: MediaActivity.microphoneInUse
        case .playback: MediaActivity.playbackActive
        case .apps: !openApps(from: settings.ruleApps).isEmpty
        }
    }

    static func openApps(from bundleIDs: [String]) -> [String] {
        guard !bundleIDs.isEmpty else { return [] }
        let wanted = Set(bundleIDs)
        return NSWorkspace.shared.runningApplications.compactMap { app in
            guard let id = app.bundleIdentifier, wanted.contains(id) else { return nil }
            return id
        }
    }
}

extension MediaActivity {
    /// True while another app plays audio, or keeps the display awake for video.
    ///
    /// macOS records, for every app that plays sound, a power assertion with the resource
    /// "audio-out" on that app's behalf; video players and browsers add a "keep the display on"
    /// assertion while video plays. Both are public (IOKit) and need no permission.
    /// Glance's own sounds are left out.
    static var playbackActive: Bool {
        var unmanaged: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&unmanaged) == kIOReturnSuccess,
              let byProcess = unmanaged?.takeRetainedValue() as? [AnyHashable: [[String: Any]]]
        else { return false }

        let me = Int(ProcessInfo.processInfo.processIdentifier)
        let videoWords = ["video", "media", "playback", "movie", "film", "stream"]

        for assertions in byProcess.values {
            for assertion in assertions {
                let owner = (assertion["AssertionOnBehalfOfPID"] as? Int) ?? (assertion["AssertPID"] as? Int) ?? 0
                guard owner != me else { continue }

                if let resources = assertion["ResourcesUsed"] as? [String], resources.contains("audio-out") {
                    return true
                }
                let type = (assertion["AssertionTrueType"] as? String) ?? (assertion["AssertType"] as? String) ?? ""
                let name = ((assertion["AssertName"] as? String) ?? "").lowercased()
                if type == "PreventUserIdleDisplaySleep", videoWords.contains(where: name.contains) {
                    return true
                }
            }
        }
        return false
    }
}
