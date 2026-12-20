import AppKit
import Observation

/// Runs the focus → rest cycle.
///
/// Battery: when nothing is on screen, the engine holds exactly one timer, set for the end of the
/// current phase. A per-second tick only runs while a view that shows the countdown is visible
/// (see `addTickClient`), and it fires once per displayed second, not on a fixed fast interval.
@MainActor @Observable
final class TimerEngine {
    enum Phase { case focus, rest }

    let settings: Settings

    private(set) var phase: Phase = .focus
    private(set) var isPaused = false
    private(set) var endDate = Date()
    private(set) var now = Date()
    private var pausedRemaining: TimeInterval = 0
    /// Why the due break is waiting, or nil. Set when the rules say "nothing" for what's going on.
    private(set) var heldReason: String?

    @ObservationIgnored var onPhaseChange: ((Phase) -> Void)?
    /// Called when a break runs out on its own (not when skipped).
    @ObservationIgnored var onBreakFinished: (() -> Void)?
    /// Asked when a break is due: return a reason to make it wait, or nil to start it.
    @ObservationIgnored var holdReason: (() -> String?)?
    @ObservationIgnored private var holdTimer: Timer?
    @ObservationIgnored private var phaseTimer: Timer?
    @ObservationIgnored private var tickTimer: Timer?
    @ObservationIgnored private var tickClients = 0
    @ObservationIgnored private var awaySince: Date?
    @ObservationIgnored private var screenLocked = false
    @ObservationIgnored private var observers: [(NotificationCenter, NSObjectProtocol)] = []

    init(settings: Settings) {
        self.settings = settings
        begin(.focus)
        observeSystem()
    }

    // MARK: - Derived values

    var duration: TimeInterval {
        if phase == .focus {
            // For trying the reminder: `open Glance.app --args -demoFocusSeconds 5`
            let demo = UserDefaults.standard.integer(forKey: "demoFocusSeconds")
            return demo > 0 ? TimeInterval(demo) : TimeInterval(settings.focusMinutes * 60)
        }
        return TimeInterval(settings.restSeconds)
    }

    var remaining: TimeInterval {
        isPaused ? pausedRemaining : max(0, endDate.timeIntervalSince(now))
    }

    /// Whole seconds left, rounded up, so the display reads 20…1 rather than 19…0.
    var displaySeconds: Int { Int(remaining.rounded(.up)) }

    var progress: Double {
        guard duration > 0 else { return 0 }
        return min(1, max(0, 1 - remaining / duration))
    }

    // MARK: - Controls

    func togglePause() { isPaused ? resume() : pause() }

    func pause() {
        guard !isPaused else { return }
        now = Date()
        pausedRemaining = max(0, endDate.timeIntervalSince(now))
        isPaused = true
        phaseTimer?.invalidate()
        clearHold()
        rescheduleTick()
    }

    func resume() {
        guard isPaused else { return }
        now = Date()
        endDate = now.addingTimeInterval(pausedRemaining)
        isPaused = false
        schedulePhaseEnd()
        rescheduleTick()
    }

    /// Starts a break now, or ends the current break.
    func skip() { begin(phase == .focus ? .rest : .focus) }

    /// Starts a fresh focus period.
    func reset() { begin(.focus) }

    /// Call after the user changed durations, so the current period uses them.
    func durationsChanged() {
        let wasPaused = isPaused
        begin(phase)
        if wasPaused { pause() }
    }

    // MARK: - Ticking (only while something shows the countdown)

    func addTickClient() {
        tickClients += 1
        rescheduleTick()
    }

    func removeTickClient() {
        tickClients = max(0, tickClients - 1)
        rescheduleTick()
    }

    private func rescheduleTick() {
        tickTimer?.invalidate()
        tickTimer = nil
        now = Date()
        guard tickClients > 0, !isPaused else { return }
        let left = endDate.timeIntervalSince(now)
        guard left > 0 else { return }
        // Fire right when the displayed whole second changes.
        let shown = left.rounded(.up)
        let next = endDate.addingTimeInterval(-(shown - 1) + 0.005)
        let timer = Timer(fire: next, interval: 0, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.rescheduleTick() }
        }
        timer.tolerance = 0.02
        RunLoop.main.add(timer, forMode: .common)
        tickTimer = timer
    }

    // MARK: - Phases

    private func begin(_ newPhase: Phase) {
        let changed = newPhase != phase
        clearHold()
        phase = newPhase
        isPaused = false
        now = Date()
        endDate = now.addingTimeInterval(duration)
        schedulePhaseEnd()
        rescheduleTick()
        if changed { onPhaseChange?(newPhase) }
    }

    private func schedulePhaseEnd() {
        phaseTimer?.invalidate()
        phaseTimer = nil
        guard !isPaused else { return }
        let timer = Timer(fire: endDate, interval: 0, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.phaseEnded() }
        }
        // A focus period may end a second late; that lets macOS batch the wake-up.
        timer.tolerance = phase == .focus ? 1 : 0.05
        RunLoop.main.add(timer, forMode: .common)
        phaseTimer = timer
    }

    private func phaseEnded() {
        if Date() < endDate.addingTimeInterval(-0.5) {
            schedulePhaseEnd()  // fired early (clock change); try again
            return
        }
        if phase == .focus, let reason = holdReason?() {
            hold(reason)
            return
        }
        let finishedBreak = phase == .rest
        begin(phase == .focus ? .rest : .focus)
        if finishedBreak { onBreakFinished?() }
    }

    // MARK: - Waiting breaks

    /// Keeps the due break waiting and looks again every few seconds (only while waiting).
    private func hold(_ reason: String) {
        heldReason = reason
        holdTimer?.invalidate()
        let timer = Timer(timeInterval: 5, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.phaseEnded() }
        }
        timer.tolerance = 2
        RunLoop.main.add(timer, forMode: .common)
        holdTimer = timer
    }

    private func clearHold() {
        holdTimer?.invalidate()
        holdTimer = nil
        heldReason = nil
    }

    // MARK: - Sleep, screen lock

    private func observeSystem() {
        let ws = NSWorkspace.shared.notificationCenter
        let dist = DistributedNotificationCenter.default()

        func on(_ center: NotificationCenter, _ name: Notification.Name, _ action: @escaping (TimerEngine) -> Void) {
            let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { if let self { action(self) } }
            }
            observers.append((center, token))
        }

        on(ws, NSWorkspace.willSleepNotification) { $0.wentAway() }
        on(ws, NSWorkspace.screensDidSleepNotification) { $0.wentAway() }
        on(ws, NSWorkspace.didWakeNotification) { if !$0.screenLocked { $0.cameBack() } }
        on(ws, NSWorkspace.screensDidWakeNotification) { if !$0.screenLocked { $0.cameBack() } }
        on(dist, Notification.Name("com.apple.screenIsLocked")) { $0.screenLocked = true; $0.wentAway() }
        on(dist, Notification.Name("com.apple.screenIsUnlocked")) { $0.screenLocked = false; $0.cameBack() }
    }

    private func wentAway() {
        if awaySince == nil { awaySince = Date() }
        // Nothing needs to happen while nobody is looking; the timers are rebuilt on return.
        phaseTimer?.invalidate()
        tickTimer?.invalidate()
        holdTimer?.invalidate()
    }

    private func cameBack() {
        guard let since = awaySince else { return }
        awaySince = nil
        guard !isPaused else { return }
        let away = Date().timeIntervalSince(since)
        if settings.resetAfterAway && away >= TimeInterval(settings.restSeconds) {
            begin(.focus)  // your eyes already had their break
            return
        }
        now = Date()
        if now >= endDate {
            phaseEnded()
        } else {
            schedulePhaseEnd()
            rescheduleTick()
        }
    }
}
