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
                let decision = BreakRules.decide(settings)
                if decision.showReminder { overlay.show() }
                if decision.playSound { SoundLibrary.play(settings.soundPath, volume: settings.startVolume) }
            case .focus:
                overlay.hide()
            }
        }
        engine.onBreakFinished = { [weak self] in
            guard let self else { return }
            // Look again: a call may have started during the break.
            if BreakRules.decide(settings).playSound {
                SoundLibrary.play(settings.endSoundPath, volume: settings.endVolume)
            }
        }
        engine.holdReason = { [weak self] in
            guard let self else { return nil }
            let decision = BreakRules.decide(settings)
            return decision.holds ? decision.reasons.joined(separator: ", ") : nil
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
