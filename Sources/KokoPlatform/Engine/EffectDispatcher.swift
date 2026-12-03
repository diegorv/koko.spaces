import AppKit
import KokoCore

/// Carries out the core's effects through the window system. A service: it
/// runs only while koko is trusted, so after a revocation no window is
/// touched, even in the middle of a batch.
///
/// Each app has its own lane (SW-4, SW-6): its effects run one after another
/// in the order the core returned them (restores, parks, focus), while other
/// apps' lanes run on, so a hung app delays only itself. A lane keeps at most
/// one pending move per window key (SW-12): a newer restore or park replaces
/// the pending older effects of that window, its focus included, and runs in
/// their place, so rapid switches end on the latest desk without replaying
/// every step. koko's activation names no window, so it has a lane of its
/// own. Across all lanes at most one focus or activation of koko is pending:
/// the latest. An announcement goes to the HUD at once, on no lane, and a
/// pointer move is carried out at once, on no lane.
@MainActor
final class EffectDispatcher: Service {
    /// How many re-parks of one window may be dispatched within `reparkPeriod`.
    /// Starting values to tune (the spec asks for about 3 per minute).
    static let reparkLimit = 3
    static let reparkPeriod = Duration.seconds(60)

    /// One app's effects: the one being carried out, and the ones waiting.
    private final class Lane {
        var current: Effect?
        var pending: [Effect] = []
        /// Carries out the pending effects until none is left; nil while idle.
        var draining: Task<Void, Never>?

        func hasMove(of window: WindowKey) -> Bool {
            current?.movedWindow == window || pending.contains { $0.movedWindow == window }
        }
    }

    private let windowSystem: any WindowSystem
    private let hud: any HUD
    /// Where the dropped-park and pointer-move lines go, in category `events`.
    private let eventLog: EventLog
    /// Where the failed-effect and re-park-cap lines go, on the same file.
    private let effectsLog: EventLog
    /// The clock move landings are timed with, the one observations are timed with.
    private let scheduler: any Scheduler
    private(set) var isRunning = false
    /// By pid; a lane is dropped once it is idle.
    private var lanes: [Int32: Lane] = [:]
    private enum FocusFeedback {
        case inFlight
        case finished(Int)
    }
    private var focusFeedback: [Int32: FocusFeedback] = [:]
    private(set) var completedFocusCount = 0
    /// The lane of koko's activation: no process has this pid.
    nonisolated fileprivate static let kokoLane: Int32 = -1
    /// When each window's recent re-parks were dispatched.
    private var reparkTimes: [WindowKey: [Duration]] = [:]
    /// The windows reported past the re-park cap while it holds them, so
    /// each is reported once until its cap lifts.
    private var cappedWindows: Set<WindowKey> = []
    /// When the latest move landed, including a free placement that superseded a queued move.
    private var landings: [WindowKey: Duration] = [:]
    /// The `parkLanded` events of the parks carried out since the Engine
    /// last took them, in the order they landed.
    private var landedParks: [Event] = []
    /// Told of each window that escaped past the re-park cap.
    private let reparkCapped: @MainActor (WindowKey) -> Void

    /// `reparkCapped` defaults to a line in category `effects`.
    init(
        windowSystem: any WindowSystem, hud: any HUD, scheduler: any Scheduler, eventLog: EventLog,
        reparkCapped: (@MainActor (WindowKey) -> Void)? = nil
    ) {
        self.windowSystem = windowSystem
        self.hud = hud
        self.eventLog = eventLog
        let effectsLog = eventLog.with(.effects)
        self.effectsLog = effectsLog
        self.scheduler = scheduler
        self.reparkCapped =
            reparkCapped ?? { window in
                effectsLog.log("window \(window.rawValue) escaped again past the re-park cap; left alone")
            }
    }

    func start() {
        isRunning = true
    }

    /// Drops every pending effect and cancels the calls under way.
    func stop() {
        isRunning = false
        focusFeedback = [:]
        for lane in lanes.values {
            lane.pending = []
            lane.draining?.cancel()
        }
    }

    /// Queues `effects` on their apps' lanes while the service runs, and
    /// returns without waiting for them.
    func dispatch(_ effects: [Effect]) {
        guard isRunning else { return }
        for effect in effects { enqueue(effect) }
    }

    /// Queues the re-parks of escaped windows seen by an observation taken
    /// at `observed`, at most `reparkLimit` per window within `reparkPeriod`;
    /// past that the window is left alone, and reported once until the
    /// period has dropped enough of its re-parks to lift the cap.
    ///
    /// A re-park of a window whose move is pending or under way, or landed
    /// after the observation was taken, adds nothing and is not counted: the
    /// observation saw the window before that move put it where the state says.
    ///
    /// Only parks of windows in `wereParked`, the ones parked before the
    /// observation, are re-parks. The other effects, such as the switch of a
    /// window coming back from being left alone, are queued as `dispatch`
    /// queues them, so the desk always follows it.
    func dispatchReparks(_ effects: [Effect], observedAt observed: Duration, wereParked: Set<WindowKey>) {
        guard isRunning else { return }
        let now = scheduler.now
        reparkTimes = reparkTimes.compactMapValues { times in
            let recent = times.filter { now - $0 < Self.reparkPeriod }
            return recent.isEmpty ? nil : recent
        }
        cappedWindows = cappedWindows.filter { reparkTimes[$0, default: []].count >= Self.reparkLimit }
        // An observation is never that old, so older landings tell nothing.
        landings = landings.filter { now - $0.value < Self.reparkPeriod }
        for effect in effects {
            guard case .park(let window, _, _) = effect, wereParked.contains(window) else {
                enqueue(effect)
                continue
            }
            if let pid = effect.lanePID, lanes[pid]?.hasMove(of: window) == true {
                eventLog.log(EventLogLine.droppedPark(window, reason: .movePending))
                continue
            }
            if let landing = landings[window], landing >= observed {
                eventLog.log(EventLogLine.droppedPark(window, reason: .landedAfterObservation))
                continue
            }
            let times = reparkTimes[window, default: []]
            guard times.count < Self.reparkLimit else {
                if cappedWindows.insert(window).inserted { reparkCapped(window) }
                continue
            }
            reparkTimes[window] = times + [now]
            enqueue(effect)
        }
    }

    /// The windows whose restore or park is pending or under way, or landed
    /// at or after `observed`: an observation taken at `observed` may have
    /// read them before that move put them where the state says.
    func windowsBeingMoved(observedAt observed: Duration) -> Set<WindowKey> {
        let landed = landings.filter { $0.value >= observed }.keys
        return Set(windowsQueuedOrInFlight()).union(landed)
    }

    /// The windows whose restore or park is pending or under way, in key order.
    func windowsQueuedOrInFlight() -> [WindowKey] {
        let queued = lanes.values.flatMap { lane in ([lane.current] + lane.pending).compactMap { $0?.movedWindow } }
        return Set(queued).sorted { $0.rawValue < $1.rawValue }
    }

    /// The `parkLanded` events of the parks carried out since the last call,
    /// in the order they landed: where each window reported its top-left.
    func takeLandedParks() -> [Event] {
        defer { landedParks = [] }
        return landedParks
    }

    /// A drag already placed this window. Drop just its older waiting move before the Engine
    /// suspends for persistence. Keep the in-flight call and pending focus in their original order.
    func discardPendingMove(of window: WindowKey) {
        for lane in lanes.values where lane.pending.contains(where: { $0.movedWindow == window }) {
            lane.pending.removeAll { $0.movedWindow == window }
            // A scan taken while this move was pending can arrive after the free placement.
            landings[window] = scheduler.now
        }
    }

    /// Drop older keyboard effects on every lane. The current native call may finish.
    func discardPendingFocus(except selected: WindowKey? = nil) {
        for lane in lanes.values {
            lane.pending.removeAll { $0.requestsKeyboard && (selected == nil || $0.window != selected) }
        }
    }

    /// A native focus can deliver an app activation after the focus call returns.
    func consumeFocusFeedback(from pid: Int32) -> Bool {
        focusFeedback.removeValue(forKey: pid) != nil
    }

    /// Keep feedback for calls still running at receipt or issued during the confirming scan.
    func confirmForeground(of pid: Int32, afterCompletedFocus count: Int) {
        focusFeedback = focusFeedback.filter { app, feedback in
            if app != pid, case .finished(let finished) = feedback { return finished > count }
            return true
        }
    }

    /// Returns once every lane is idle.
    func finished() async {
        while let draining = lanes.values.lazy.compactMap(\.draining).first {
            await draining.value
        }
    }

    private func enqueue(_ effect: Effect) {
        guard let pid = effect.lanePID else {
            switch effect {
            case .announce(let text): hud.announce(text)
            case .movePointer(let point, let display): movePointer(to: point, unlessOn: display)
            case .restore, .park, .focus, .activateKoko: break
            }
            return
        }
        let lane = lanes[pid] ?? Lane()
        lanes[pid] = lane
        if let window = effect.movedWindow {
            lane.pending.removeAll { $0.window == window }
        } else {
            discardPendingFocus()
        }
        lane.pending.append(effect)
        if lane.draining == nil {
            lane.draining = Task { await self.drain(lane, of: pid) }
        }
    }

    /// Warps the pointer to `point` unless it is already inside `display`,
    /// a display's whole frame. A synchronous call with no app to wait on:
    /// the point comes from the state, so it need not wait for the focus.
    private func movePointer(to point: CGPoint, unlessOn display: Frame) {
        if let location = windowSystem.pointerLocation(), display.rect.contains(location) {
            eventLog.log(EventLogLine.movePointer(skipped: true))
            return
        }
        windowSystem.warpPointer(to: point)
        eventLog.log(EventLogLine.movePointer(skipped: false))
        // `%f` is OSLog's own format for an interpolated float.
        effectsLog.log(level: .debug, String(format: "pointer moved to %f, %f", point.x, point.y))
    }

    private func drain(_ lane: Lane, of pid: Int32) async {
        while isRunning, !lane.pending.isEmpty {
            let effect = lane.pending.removeFirst()
            lane.current = effect
            await carryOut(effect)
            lane.current = nil
            if let window = effect.movedWindow { landings[window] = scheduler.now }
        }
        lane.draining = nil
        if lanes[pid] === lane, lane.pending.isEmpty { lanes[pid] = nil }
    }

    /// Carries out one effect; a failed one is logged.
    private func carryOut(_ effect: Effect) async {
        do {
            // SW-40: every effect case is carried out here.
            switch effect {
            case .restore(_, let binding, let frame):
                try await windowSystem.restore(binding, to: frame)
            case .park(let window, let binding, let position):
                if let topLeft = try await windowSystem.park(binding, at: position) {
                    landedParks.append(.parkLanded(window: window, topLeft: topLeft))
                }
            case .focus(_, let binding):
                focusFeedback[binding.pid] = .inFlight
                defer {
                    completedFocusCount += 1
                    if case .inFlight = focusFeedback[binding.pid] {
                        focusFeedback[binding.pid] = .finished(completedFocusCount)
                    }
                }
                try await windowSystem.focus(binding)
            case .activateKoko:
                await windowSystem.activateKoko()
            case .announce, .movePointer:
                // Carried out by `enqueue`; it never reaches a lane.
                break
            }
        } catch {
            // SW-28: the effect's summary, the bundle id included, and the
            // error's type and code are public; the error itself stays private.
            // Only a window effect's lane pid is an app's.
            let app =
                effect.window == nil
                ? nil
                : effect.lanePID.flatMap { pid in
                    NSRunningApplication(processIdentifier: pid)?.bundleIdentifier.map(BundleID.init(rawValue:))
                }
            effectsLog.logEffectNotCarriedOut(effect.failureSummary(app: app), error)
        }
    }
}

extension EventLog {
    /// Writes `effect not carried out: <summary>` with the error's type and
    /// code. An `AccessibilityFailure` adds its point to the public text, as
    /// `logError` makes only the type and code public, and is logged as the
    /// `AccessibilityError` the app answered with.
    package func logEffectNotCarriedOut(_ summary: String, _ error: any Error) {
        guard let failure = error as? AccessibilityFailure else {
            logError("effect not carried out: \(summary)", error)
            return
        }
        logError("effect not carried out: \(summary) \(failure.point.text)", failure.error)
    }
}

extension Effect {
    var requestsKeyboard: Bool {
        switch self {
        case .focus, .activateKoko: true
        case .park, .restore, .movePointer, .announce: false
        }
    }
    /// The pid of the lane the effect runs on: its window's app, or the
    /// koko's lane for koko's activation; nil for an announcement or a
    /// pointer move.
    fileprivate var lanePID: Int32? {
        switch self {
        case .restore(_, let binding, _), .park(_, let binding, _), .focus(_, let binding): binding.pid
        case .activateKoko: EffectDispatcher.kokoLane
        case .movePointer, .announce: nil
        }
    }

    /// The window the effect acts on; nil for koko's activation, a pointer
    /// move or an announcement.
    fileprivate var window: WindowKey? {
        switch self {
        case .restore(let window, _, _), .park(let window, _, _), .focus(let window, _): window
        case .activateKoko, .movePointer, .announce: nil
        }
    }

    /// The window a restore or park moves; nil for a focus, koko's
    /// activation, a pointer move or an announcement.
    fileprivate var movedWindow: WindowKey? {
        switch self {
        case .restore(let window, _, _), .park(let window, _, _): window
        case .focus, .activateKoko, .movePointer, .announce: nil
        }
    }

    /// What a failed effect was doing, for the public part of its log line:
    /// its kind, its window key and `app`, the bundle id of the window's app
    /// (nil when unknown). No title, so nothing personal.
    package func failureSummary(app: BundleID?) -> String {
        let appText = app?.rawValue ?? "unknown app"
        switch self {
        case .restore(let window, _, _): return "restore of window \(window.rawValue) (\(appText))"
        case .park(let window, _, _): return "park of window \(window.rawValue) (\(appText))"
        case .focus(let window, _): return "focus of window \(window.rawValue) (\(appText))"
        case .activateKoko: return "activateKoko"
        case .movePointer: return "movePointer"
        case .announce: return "announce"
        }
    }
}
