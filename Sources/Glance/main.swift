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
                SoundLibrary.play(settings.soundPath, volume: settings.startVolume)
            case .focus:
                overlay.hide()
            }
        }
        engine.onBreakFinished = { [weak self] in
            guard let self else { return }
            SoundLibrary.play(settings.endSoundPath, volume: settings.endVolume)
        }
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
