import AppKit

struct AlertSound: Identifiable, Hashable {
    let name: String
    let path: String
    var id: String { path }
}

struct SoundGroup: Identifiable {
    let title: String
    let sounds: [AlertSound]
    var id: String { title }
}

/// The alert sounds that come with macOS, plus any the user put in ~/Library/Sounds.
/// Folders that don't exist on this Mac are skipped, so a macOS update can't break the list.
enum SoundLibrary {
    private static let tones = "/System/Library/PrivateFrameworks/ToneLibrary.framework/Resources/AlertTones"
    private static let audioExtensions: Set<String> = ["aiff", "aif", "caf", "m4r", "m4a", "wav", "mp3"]

    static let groups: [SoundGroup] = [
        ("Mac", "/System/Library/Sounds"),
        ("Modern", "\(tones)/Modern"),
        ("Newer", "\(tones)/EncoreInfinitum"),
        ("Classic", "\(tones)/Classic"),
        ("Your sounds", NSHomeDirectory() + "/Library/Sounds"),
    ].compactMap { title, folder in
        let files = (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []
        let sounds = files
            .filter { audioExtensions.contains(($0 as NSString).pathExtension.lowercased()) }
            .map { file in
                let name = ((file as NSString).deletingPathExtension)
                    .replacingOccurrences(of: "-EncoreInfinitum", with: "")
                return AlertSound(name: name, path: "\(folder)/\(file)")
            }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        return sounds.isEmpty ? nil : SoundGroup(title: title, sounds: sounds)
    }

    static let defaultPath = "/System/Library/Sounds/Tink.aiff"

    @MainActor private static var playing: NSSound?

    /// Plays the sound at `path` at `volume` (0…1); an empty path means no sound.
    @MainActor static func play(_ path: String, volume: Double = 1) {
        playing?.stop()
        playing = nil
        guard !path.isEmpty, let sound = NSSound(contentsOfFile: path, byReference: true) else { return }
        sound.volume = Float(min(1, max(0, volume)))
        sound.play()
        playing = sound
    }
}
