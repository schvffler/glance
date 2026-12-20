import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var settings: Settings!
    private var engine: TimerEngine!
    private var overlay: NotchOverlayController!
    private var statusItem: StatusItemController!

    func applicationDidFinishLaunching(_ notification: Notification) {
        settings = Settings()
        engine = TimerEngine(settings: settings)
        overlay = NotchOverlayController(engine: engine)
        statusItem = StatusItemController(engine: engine, settings: settings)

        engine.onPhaseChange = { [weak self] phase in
            guard let self else { return }
            switch phase {
            case .rest:
                overlay.show()
                playBreakSound(settings.soundPath, volume: settings.startVolume)
            case .focus:
                overlay.hide()
            }
        }
        engine.onBreakFinished = { [weak self] in
            guard let self else { return }
            playBreakSound(settings.endSoundPath, volume: settings.endVolume)
        }
    }

    private func playBreakSound(_ path: String, volume: Double) {
        if settings.muteWhenMicOrCameraInUse && MediaActivity.micOrCameraInUse { return }
        SoundLibrary.play(path, volume: volume)
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
