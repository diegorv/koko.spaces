import Foundation
import Observation
import os

// Scoped imports: a plain `import KokoCore` brings in the core's `Observation`
// type, which shadows the Observation module that `@Observable` expands into.
// Code that needs the core's `Observation` lives in `Engine+Launch.swift`.
import enum KokoCore.AccessibilityTrust
import struct KokoCore.BarSnapshot
import struct KokoCore.BootSessionID
import struct KokoCore.BundleID
import struct KokoCore.DisplayID
import struct KokoCore.DropReport
import enum KokoCore.Effect
import enum KokoCore.Event
import struct KokoCore.InvariantViolation
import struct KokoCore.ObservationGate
import struct KokoCore.ReadModel
import struct KokoCore.UserSettings
import struct KokoCore.WindowKey
import struct KokoCore.WorkspaceID
import struct KokoCore.WorkspaceState

/// The imperative shell around the core (SW-13): it owns the workspace state,
/// feeds events to `handle(_:)` one at a time on the main actor, and carries
/// out the effects that come back.
@MainActor
@Observable
package final class Engine {
    /// The state after the last event handled; the menu is drawn from it (SW-18).
    package private(set) var state = WorkspaceState()
    /// The last trust reading; the menu and the setup window are drawn from it.
    package internal(set) var trust = AccessibilityTrust.untrusted
    package private(set) var isNativeTilingOn = false
    /// The workspace Rename… asks a new name for, until the name prompt is
    /// confirmed or cancelled; nil while no rename prompt is open. Not core
    /// state and not persisted: a rename prompt moves nothing, so the
    /// reducer never needs it; the name prompt and the hotkeys read it.
    package internal(set) var renaming: WorkspaceID?
    /// True while Save as template… asks for the template's name, until it
    /// is saved or cancelled. Not core state, like `renaming`.
    package internal(set) var isNamingTemplate = false
    /// The name of the template of yours whose rename prompt is open, until
    /// it is renamed or cancelled; nil while none is. Not core state, like
    /// `renaming`.
    package internal(set) var renamingTemplate: String?
    /// True while "New variant…" asks for the new variant's name, until it
    /// is added or cancelled. Not core state, like `renaming`.
    package internal(set) var isNamingVariant = false
    /// The index of the variant of the build display's workspace whose
    /// rename prompt is open, until it is renamed or cancelled; nil while
    /// none is. Not core state, like `renaming`.
    package internal(set) var renamingVariant: Int?
    /// True while a Settings window row records a hotkey; the hotkeys are
    /// unregistered meanwhile, so the press reaches the row. Not core state,
    /// like `renaming`.
    package internal(set) var isRecordingHotkey = false
    /// The user settings read at launch, with the templates saved, renamed
    /// and overwritten since and the Settings window's changes; the
    /// build-mode panel lists their templates, the focus border follows
    /// their style and the hotkeys their bindings table.
    package internal(set) var settings: UserSettings

    @ObservationIgnored let displayProvider: any DisplayProvider
    @ObservationIgnored let windowSystem: any WindowSystem
    @ObservationIgnored let runtimeStateFile: any RuntimeStateFile
    /// Where the bar's snapshot is written after each state write that
    /// changes it; nil writes none.
    @ObservationIgnored let barSnapshotFile: (any BarSnapshotFile)?
    /// Posted after each snapshot write; nil posts nothing.
    @ObservationIgnored let deskChangeNotifier: (any DeskChangeNotifier)?
    /// koko's process id, for the snapshot.
    @ObservationIgnored let pid: Int32
    /// The name macOS shows for an app, for the snapshot and the read model.
    @ObservationIgnored let appName: @MainActor (BundleID) -> String?
    /// The name macOS gives each connected display, for the read model.
    @ObservationIgnored let displayNames: @MainActor () -> [DisplayID: String]
    @ObservationIgnored let bootSession: BootSessionID
    @ObservationIgnored let trustSource: any TrustSource
    @ObservationIgnored let nativeTilingDetector: any NativeTilingDetector
    /// Started on the grant and stopped on revocation; none exists before the
    /// first grant. The effect dispatcher is one of them.
    @ObservationIgnored let services: [any Service]
    @ObservationIgnored let effectDispatcher: EffectDispatcher
    @ObservationIgnored let hud: any HUD
    /// Where the `events` lines go: the unified log and, from the app, the event log files.
    @ObservationIgnored package let eventLog: EventLog
    /// Writes what `eventLog`'s file still holds and returns how many records
    /// that was; the quit awaits it before it answers termination. Nil when
    /// the lines have no file.
    @ObservationIgnored let flushEventLog: (@MainActor () async -> Int)?
    /// Where the lines on `flushEventLog`'s outcome go: never `eventLog`'s
    /// file, which is closed by the time they are written.
    @ObservationIgnored let flushLog: EventLog
    /// The clock observation times are read from.
    @ObservationIgnored let scheduler: any Scheduler
    /// The wall clock a saved arrangement is stamped from; the scheduler's
    /// clock is monotonic, so it cannot say when a save happened.
    @ObservationIgnored let wallClock: @MainActor () -> Date
    /// False until the trust source's first reading, which is not a grant even when trusted.
    @ObservationIgnored var hasReadTrust = false
    /// The first observation taken while trusted and the `launched` it leads
    /// to; nil until then. Started on the first trusted reading; a launch
    /// revoked before its scan sets it back to nil, and the next grant starts it again.
    @ObservationIgnored package internal(set) var launching: Task<Void, Never>?
    /// The scan in flight, or the last one; nil before the first request. A
    /// new request cancels and replaces it.
    @ObservationIgnored package internal(set) var scanning: Task<Void, Never>?
    /// True from a scan request until its observation is sent; the window-id
    /// check waits while it is true.
    @ObservationIgnored var isScanInFlight = false
    /// The app that last asked for an `activated` after the next observation
    /// sent, which names the frontmost app instead when it has one
    /// (`requestScan(thenActivate:)`); nil when none is asked.
    @ObservationIgnored var activationAfterScan: Int32?
    /// `handledEventCount` when the pending `activationAfterScan` was first
    /// asked for; meaningful only while one is pending.
    @ObservationIgnored var activationAskedAt = 0
    /// Whether the pending `activationAfterScan` is sent only when its app is
    /// the one in front (`requestScan(thenActivateIfFrontmost:)`).
    @ObservationIgnored var activationNeedsFrontmost = false
    /// Order of workspace notifications and requests that can change the keyboard.
    /// Record the request when the reducer returns it, before waiting to write state.
    @ObservationIgnored var foregroundOrder = 0
    @ObservationIgnored var latestAppActivationOrder: Int?
    @ObservationIgnored var activationNoticeAfterScan: AppActivationNotice?
    /// The next tick of the window-id check; nil while the check is stopped.
    @ObservationIgnored var windowListTimer: (any ScheduledCall)?
    /// The window-id check the last tick started.
    @ObservationIgnored package internal(set) var windowListCheck: Task<Void, Never>?
    /// The CoreGraphics window ids of the last observation sent to the core;
    /// nil before the first one.
    @ObservationIgnored var observedWindowIDs: Set<UInt32>?
    /// The last runtime-state write started; each waits for the one before
    /// it. Never cancelled: a write that has started is let finish.
    @ObservationIgnored package internal(set) var writing: Task<Void, Never>?
    /// The last snapshot write started, with its post; each waits for the
    /// one before it and for the state write it follows. Nothing in `process`
    /// waits for it, so no effect waits on the snapshot.
    @ObservationIgnored package internal(set) var snapshotWriting: Task<Void, Never>?
    /// Writes the given fields of the settings to `settings.json`; the
    /// composition root's writes the live file.
    @ObservationIgnored let saveSettings: @MainActor (UserSettings, Set<SettingsField>) async throws -> Void
    @ObservationIgnored let mirrors: VariantMirrorPersistence
    /// The last settings write started; each waits for the one before it, so
    /// a field ends with the latest value written for it. Never cancelled.
    @ObservationIgnored package internal(set) var settingsWriting: Task<Void, Never>?
    /// The snapshot last written; nil before the first write succeeds.
    @ObservationIgnored var lastSnapshot: BarSnapshot?
    /// The pending write of a title-only change; nil when none is pending.
    @ObservationIgnored var titleWrite: (any ScheduledCall)?
    /// The quit `terminate(reply:)` started; nil before it is called.
    @ObservationIgnored package internal(set) var terminating: Task<Void, Never>?
    /// The termination reply not yet given; nil once it has been.
    @ObservationIgnored var terminationReply: (@MainActor () -> Void)?
    /// The termination timeout; nil once it fired or was cancelled.
    @ObservationIgnored var terminationTimeout: (any ScheduledCall)?
    /// The `flushEventLog` call the termination reply waits for; nil until
    /// the reply is due.
    @ObservationIgnored package internal(set) var flushingEventLog: Task<Void, Never>?
    /// The bound on `flushingEventLog`; nil once it fired or was cancelled.
    @ObservationIgnored var flushTimeoutCall: (any ScheduledCall)?
    /// Events and requests sent and not yet handled by the loop. A test seam:
    /// the loop and its stream are private, so this is how a test sees the
    /// loop idle.
    @ObservationIgnored package private(set) var queuedEventCount = 0
    /// Moved by one at the end of each loop step whose revision key differs
    /// from `lastRevisionKey`; `revision` is built from it.
    @ObservationIgnored var revisionCounter = 0
    /// The revision key when `revisionCounter` last moved; at first the key
    /// of the empty state, so the first `launched` moves the counter to 1.
    @ObservationIgnored var lastRevisionKey = ReadModel.revisionKey(of: WorkspaceState())
    /// The revision key of each of the last `keptRevisions` counters, the
    /// current one included, so an if-revision is checked against the desk
    /// it saw (`revisionConflict(for:)`).
    @ObservationIgnored var recentRevisionKeys = [0: ReadModel.revisionKey(of: WorkspaceState())]
    /// Told of each event and the effects the core returned for it, before
    /// the runtime state is written; nil in the app. A test seam: it lets a
    /// test check that each event's write lands before its effects (ADR-0005).
    @ObservationIgnored package var didHandle: (@MainActor (Event, [Effect]) -> Void)?
    /// Told of each window an observation sees at its park point while the
    /// state holds it as shown (`WorkspaceState.windowsLeftAtParkPoint`).
    @ObservationIgnored let leftAtParkPoint: @MainActor (WindowKey) -> Void
    /// How many events `process` has handled; the one it is handling has this index.
    @ObservationIgnored private(set) var handledEventCount = 0
    /// For each parked window, the index of the last event other than an
    /// observation whose effects parked it; a window loses its entry once
    /// any event un-parks it.
    @ObservationIgnored private var parkedByEvent: [WindowKey: Int] = [:]
    /// For each window, the index of the last event whose effects focused it
    /// and the scheduler's time then (`isReportOfOwnFocus`).
    @ObservationIgnored private var focusedByEvent: [WindowKey: (index: Int, time: Duration)] = [:]
    /// Why the last observations were ignored or deferred, and which apps
    /// did not answer, so each stretch is written once (`EventChangeLines.Transitions`).
    @ObservationIgnored private var observationTransitions = EventChangeLines.Transitions()
    /// When the window stacking is read, and the order last written for each display.
    @ObservationIgnored private var stacking = StackingLines.Tracker()
    /// The invariants the state broke at the last check, each written once
    /// when it broke (`EventLogLine.newlyBroken`).
    @ObservationIgnored private var openViolations: Set<InvariantViolation> = []
    /// The CoreGraphics ids of the windows written as unmanaged, each once
    /// while it stays listed (`EventLogLine.unmanaged`).
    @ObservationIgnored private var reportedUnmanaged: Set<UInt32> = []
    /// SW-7, SW-12: one ordered stream, consumed by one loop, so no event or request is dropped or reordered.
    @ObservationIgnored private let events: AsyncStream<Queued>
    @ObservationIgnored private let continuation: AsyncStream<Queued>.Continuation
    @ObservationIgnored private var loop: Task<Void, Never>?

    /// An element of the loop's stream: an event, or a request the loop
    /// answers between events. A scan's activation carries
    /// `handledEventCount` from when the activation was asked for
    /// (`scanAskedAt`). A request is a closure that does its work on the
    /// loop and resumes its caller's continuation, so its payload type
    /// stays out of the stream.
    private enum Queued: Sendable {
        case event(Event, scanAskedAt: Int?, foreground: AppActivationNotice?)
        case syncRuleSettings
        case request(@MainActor @Sendable () async -> Void)
    }

    /// The windows an observation saw left at their park point, each reported
    /// once until an observation sees it anywhere else or koko no longer
    /// tracks it.
    @ObservationIgnored private var windowsReportedAtParkPoint: Set<WindowKey> = []

    /// `reparkCapped` and `leftAtParkPoint` default to a line in category
    /// `effects` and `observing`, on `eventLog`'s file. With no
    /// `barSnapshotFile` no snapshot is built or written. `saveSettings`
    /// defaults to writing nothing, and `displayNames` to no names. The
    /// default `eventLog` writes the unified log only, with no
    /// `flushEventLog` termination is answered without a flush, the default
    /// `flushLog` writes the unified log only, and `wallClock` is the system's.
    package init(
        displayProvider: any DisplayProvider, windowSystem: any WindowSystem, runtimeStateFile: any RuntimeStateFile,
        bootSession: BootSessionID, trustSource: any TrustSource, nativeTilingDetector: any NativeTilingDetector,
        services: [any Service], hud: any HUD, scheduler: any Scheduler,
        reparkCapped: (@MainActor (WindowKey) -> Void)? = nil,
        leftAtParkPoint: (@MainActor (WindowKey) -> Void)? = nil,
        barSnapshotFile: (any BarSnapshotFile)? = nil, deskChangeNotifier: (any DeskChangeNotifier)? = nil,
        pid: Int32 = 0, appName: @escaping @MainActor (BundleID) -> String? = { _ in nil },
        displayNames: @escaping @MainActor () -> [DisplayID: String] = { [:] },
        settings: UserSettings = UserSettings(),
        variantRecoveryFiles: LiveSettingsFile? = nil,
        saveSettings: @escaping @MainActor (UserSettings, Set<SettingsField>) async throws -> Void = { _, _ in },
        eventLog: EventLog = EventLog(.events),
        flushEventLog: (@MainActor () async -> Int)? = nil,
        flushLog: EventLog = EventLog(.termination),
        wallClock: @escaping @MainActor () -> Date = { Date() }
    ) {
        self.eventLog = eventLog
        self.flushEventLog = flushEventLog
        self.flushLog = flushLog
        self.wallClock = wallClock
        self.settings = settings
        mirrors = VariantMirrorPersistence(settings: settings, files: variantRecoveryFiles)
        self.saveSettings = saveSettings
        let observingLog = eventLog.with(.observing)
        self.leftAtParkPoint =
            leftAtParkPoint ?? { window in
                observingLog.log("window \(window.rawValue) is shown in the state but seen at its park point")
            }
        self.displayProvider = displayProvider
        self.windowSystem = windowSystem
        self.runtimeStateFile = runtimeStateFile
        self.barSnapshotFile = barSnapshotFile
        self.deskChangeNotifier = deskChangeNotifier
        self.pid = pid
        self.appName = appName
        self.displayNames = displayNames
        self.bootSession = bootSession
        self.trustSource = trustSource
        self.nativeTilingDetector = nativeTilingDetector
        effectDispatcher = EffectDispatcher(
            windowSystem: windowSystem, hud: hud, scheduler: scheduler, eventLog: eventLog,
            reparkCapped: reparkCapped)
        self.services = services + [effectDispatcher]
        self.hud = hud
        self.scheduler = scheduler
        (events, continuation) = AsyncStream.makeStream(of: Queued.self)
    }

    /// Starts the event loop and starts reading trust and native tiling. The
    /// launch follows the first trusted reading.
    ///
    /// The loop holds `self` strongly and is never cancelled: the Engine lives as
    /// long as the app, and `finish()` is what ends the loop, after the queued
    /// events are handled. Cancelling it instead would drop those events (SW-7).
    package func start() {
        loop = Task { await self.run() }
        watchTrustAndTiling()
    }

    /// Starts the trust source and the native-tiling detector; their readings
    /// update `trust` and `isNativeTilingOn` from then on. Each tiling reading
    /// is written to the log: the detector reports only its first reading and
    /// a change.
    package func watchTrustAndTiling() {
        trustSource.start { [weak self] in self?.trustRead($0) }
        nativeTilingDetector.start { [weak self] isOn in
            self?.isNativeTilingOn = isOn
            self?.eventLog.with(.app).log("native tiling \(isOn ? "on" : "off")")
        }
    }

    /// Queues an event behind every event sent before it.
    package func send(_ event: Event) {
        send(event, scanAskedAt: nil)
    }

    /// `send(_:)` for a scan's `activated`, with `handledEventCount` from
    /// when that activation was asked for.
    func send(_ event: Event, scanAskedAt: Int?, foreground: AppActivationNotice? = nil) {
        _ = enqueue(.event(event, scanAskedAt: scanAskedAt, foreground: foreground))
    }

    /// Resolve the Settings window's rule lists when this turn runs. A pending CLI request
    /// or number exchange can update those lists between enqueue and execution.
    func sendAppRules() {
        _ = enqueue(.syncRuleSettings)
    }

    /// Queues a mutation behind every event and request sent before it and
    /// returns its reply, given once the state write of its last event has
    /// returned (ADR-0005). The effects are not waited for, so a hung app
    /// holds up no reply. After `finish()` it answers `shuttingDown` at once.
    ///
    /// Give it user-intent events only, never `observed`, `parkLanded`,
    /// `launched` or `quit`: a dry run's copy skips the landed-park fold and
    /// the `windowsBeingMoved` stamp those need, and `quit` writes after its
    /// effects, not before.
    package func perform<Payload: Sendable>(_ mutation: EngineMutation<Payload>) async -> EngineReply<Payload> {
        await withCheckedContinuation { reply in
            let request = Queued.request { reply.resume(returning: await self.answer(mutation)) }
            if !enqueue(request) {
                reply.resume(returning: EngineReply(revision: revision, result: .failure(.shuttingDown)))
            }
        }
    }

    /// Queues a read behind every event and request sent before it: `body`
    /// gets the state and its revision between two loop steps, so it never
    /// pairs a new state with an old revision. Nil once the stream has
    /// finished.
    package func read<Value: Sendable>(
        _ body: @escaping @MainActor @Sendable (WorkspaceState, String) -> Value
    ) async -> Value? {
        await withCheckedContinuation { reply in
            let request = Queued.request { reply.resume(returning: body(self.state, self.revision)) }
            if !enqueue(request) { reply.resume(returning: nil) }
        }
    }

    /// Yields `queued` and counts it in `queuedEventCount`; false once the
    /// stream has finished.
    private func enqueue(_ queued: Queued) -> Bool {
        guard case .enqueued = continuation.yield(queued) else { return false }
        queuedEventCount += 1
        return true
    }

    /// Ends the stream; the loop returns once the queued events and requests
    /// are handled.
    package func finish() {
        continuation.finish()
    }

    /// Sends `quit`, stamped with the wall clock for the save it may make,
    /// and ends the stream, then returns once every queued
    /// event, `quit` last, is handled, its restores are carried out, and the
    /// runtime state is written with the clean-shutdown flag set, and the
    /// bar's snapshot and its post are done, so the bar holds the last desk,
    /// and the last settings write is done.
    package func quit() async {
        send(.quit(at: wallClock()))
        finish()
        await loop?.value
        await writing?.value
        await snapshotWriting?.value
        await settingsWriting?.value
        mirrors.retry?.cancel()
        mirrors.retry = nil
        await retryVariantMirror()
    }

    func enqueueMirrorRetry() {
        _ = enqueue(.request { await self.retryVariantMirror() })
    }

    /// The serial event loop. It runs until `finish()`, then returns once
    /// every effect is carried out.
    package func run() async {
        for await queued in events {
            switch queued {
            case .event(let event, let scanAskedAt, let foreground):
                await process(event, scanAskedAt: scanAskedAt, foreground: foreground)
            case .syncRuleSettings: await process(ruleSettingsEvent)
            case .request(let answer): await answer()
            }
            queuedEventCount -= 1
        }
        await waitForEffects()
    }

    /// One step of the loop. After the event the runtime state is written,
    /// and only once the write has finished are the effects dispatched
    /// (ADR-0005, SW-34); the loop does not wait for them, so a newer effect
    /// can replace a pending one and a hung app holds up no event.
    ///
    /// `quit` goes the other way round: its restores are carried out first
    /// and the clean-shutdown flag is written after them, so a quit cut short
    /// leaves a state that still records every parked window. A pending
    /// title write is cancelled first: firing during the wait, it would write
    /// that flag early, and the write after the restores holds every title.
    /// The parks of an `observed` event of windows already parked before it
    /// are re-parks of escaped windows, which the dispatcher caps; a window
    /// back from being left alone can add a switch, whose effects are not
    /// capped. After a display change (an observation with other displays,
    /// or a re-assert still pending) no park is a re-park: the re-assert
    /// parks at the new displays' corners, so its park replaces a pending
    /// one at an old corner, such as a switch's handled before the change's
    /// observation (daily-workflow-gaps Issue 22). An `observed` event is
    /// told first which windows the dispatcher is still moving, so their
    /// position read by the scan is not trusted.
    /// After it, each window it saw left at its park point is reported; the
    /// state from before it is asked, so a window it restores is not one.
    ///
    /// Before the event, the parks that landed since the last one are
    /// handled (`parkLanded`), so the event, an observation included, sees
    /// where macOS put each parked window, and the event's write holds it.
    /// They are handled here rather than sent, so they never wait behind
    /// events queued before they landed.
    ///
    /// A scan's activation (`scanAskedAt`) that names a window koko parked
    /// since that activation was asked for, by an event other than an observation
    /// (a switch, a send) or by an observation that first saw the window (a
    /// ruled newcomer of a rule without `switch`), reaches no rule: the scan
    /// read the app in front before koko's own focus landed, and handing it
    /// on would switch the desk back to the workspace just hidden
    /// (daily-workflow-gaps Issue 22).
    ///
    /// Each event writes one `events` log line (`EventLogLine.processed`)
    /// once the core has handled it, then the effects it gave
    /// (`EventLogLine.effects`) when it gave any, and an activation the
    /// window it named (`EventLogLine.activation`). What the event changed
    /// (`EventChangeLines`), after what a switch did and why a send or zone
    /// hotkey did nothing (`ActionLines`), is written after a renumber's re-handle, so the
    /// rules it moved are in it, and before the `quit` branch returns; a drag's
    /// moves and ⇧ changes are not compared. An observation of the launched
    /// desk whose frontmost app or window changed since the last read, or
    /// that follows an event with effects, reads the window server's
    /// on-screen list last and writes each display's changed stacking order
    /// (`StackingLines`). The step ends with the revision bump
    /// (`bumpRevisionIfChanged()`), the landed parks included.
    package func process(_ event: Event) async {
        await process(event, scanAskedAt: nil)
    }

    /// Returns the effects the core gave for the event.
    @discardableResult
    private func process(_ event: Event, scanAskedAt: Int?, foreground: AppActivationNotice? = nil) async -> [Effect] {
        let index = handledEventCount
        defer { handledEventCount += 1 }
        defer { bumpRevisionIfChanged() }
        let unwritten = state
        for landed in effectDispatcher.takeLandedParks() { _ = state.handle(landed) }
        var event = event
        if case .observed(var observation) = event {
            observation.windowsBeingMoved = effectDispatcher.windowsBeingMoved(observedAt: observation.time)
            event = .observed(observation)
        }
        let before = state
        let gate: ObservationGate? =
            if case .observed(let observation) = event { before.observationGate(for: observation) } else { nil }
        var placed: WindowKey?
        var dropped: DropReport?
        let effects =
            isReadBeforeKokoParked(event, scanAskedAt: scanAskedAt) || isReportOfOwnFocus(event)
            ? [] : state.handle(event, acceptedFreePlacement: &placed, dropped: &dropped)
        if let placed { effectDispatcher.discardPendingMove(of: placed) }
        if let foreground, case .observed(let observation) = event {
            acceptForeground(foreground, from: observation, scanAskedAt: scanAskedAt)
        }
        if effects.contains(where: \.requestsKeyboard) { foregroundOrder += 1 }
        let displaysChanged = gate?.isDisplayChange ?? false
        let line = EventLogLine.processed(
            event, index: index, queued: queuedEventCount, shownBefore: before.desk.shown,
            shownAfter: state.desk.shown, displaysChanged: displaysChanged, effects: effects.count)
        let shownChanged = before.desk.shown != state.desk.shown
        eventLog.log(
            level: EventLogLine.level(
                for: event, shownChanged: shownChanged, displaysChanged: displaysChanged, hadEffects: !effects.isEmpty),
            line)
        if !effects.isEmpty { eventLog.log(EventLogLine.effects(of: index, effects)) }
        if case .activated(let pid, let focusedWindow) = event {
            let tracked = focusedWindow.flatMap { id in
                before.windows.values.first { $0.binding.pid == pid && $0.binding.windowID == id }
            }
            // An untracked window, or none, still names its app when koko tracks another window of the pid.
            let app = (tracked ?? before.windows.values.first { $0.binding.pid == pid })?.fingerprint.app
            eventLog.log(
                EventLogLine.activation(index, pid: pid, focusedWindow: focusedWindow, tracked: tracked?.key),
                private: app?.rawValue)
        }
        parkedByEvent = parkedByEvent.filter {
            if case .parked = state.windows[$0.key]?.visibility { true } else { false }
        }
        focusedByEvent = focusedByEvent.filter { state.windows[$0.key] != nil }
        for case .focus(let window, _) in effects { focusedByEvent[window] = (index, scheduler.now) }
        if case .observed = event {
            // Its parks answer what its own scan read (a re-park, a re-assert), except
            // the park of a window the state did not hold before: a newcomer a rule
            // without `switch` parked is koko's own decision, which the scan's
            // activation of that app must not undo.
            for case .park(let window, _, _) in effects where before.windows[window] == nil {
                parkedByEvent[window] = index
            }
        } else {
            for case .park(let window, _, _) in effects { parkedByEvent[window] = index }
        }
        // The template and variant prompts belong to build mode: once it
        // ends (Done, Esc, a switch on the build display; a switch on another
        // display leaves build mode on) the save has nothing left to save, and
        // a rename closes with the panel it was opened from.
        if state.desk.view != .building {
            isNamingTemplate = false
            renamingTemplate = nil
            isNamingVariant = false
            renamingVariant = nil
        }
        // The rename names its variant by index, and the panel stays
        // clickable while the prompt is open: a variant added, deleted or
        // renamed meanwhile could shift that index onto another variant.
        if renamingVariant != nil, Self.buildVariantNames(before) != Self.buildVariantNames(state) {
            renamingVariant = nil
        }
        let mirrorChanged = updateVariantDefinitions()
        // The settings keep the rules and preferred displays by number, so a
        // reorder or a renumber renumbers the settings' own lists, not the core's
        // copy, which may be empty before the launch or behind a Settings-window
        // change, and a delete removes the deleted number's entries from them.
        switch event {
        case .reorderWorkspace, .renumberWorkspace, .delete:
            if renumberRuleSettings(before: before) {
                _ = state.handle(ruleSettingsEvent)
                _ = state.handle(profilesEvent)
            }
        default: break
        }
        logChanges(of: event, index: index, from: before, gate: gate, hadEffects: !effects.isEmpty, dropped: dropped)
        logBrokenInvariants(after: event, index: index)
        didHandle?(event, effects)
        if case .quit = event {
            logArrangementSavedAtQuit(from: before)
            cancelTitleWrite()
            logIfDropped(effects, index: index)
            effectDispatcher.dispatch(effects)
            await waitForEffects()
            await persist(after: event, from: unwritten)
            return effects
        }
        await persist(after: event, from: unwritten)
        if mirrorChanged { writeSettings([.variants]) }
        // The displays chose another profile (`WorkspaceState.chooseProfile`):
        // the settings keep it, so a relaunch starts with it. The launch's
        // profiles event can choose one too. The unlaunched core drops these
        // events and has chosen nothing, so its nil must not replace the
        // settings' choice, which the launch's profiles event still sends.
        let mayChooseProfile =
            switch event {
            case .observed, .displayProfilesChanged: true
            default: false
            }
        if mayChooseProfile, state.isLaunched, state.activeProfile != settings.activeProfile {
            settings.activeProfile = state.activeProfile
            writeSettings([.activeProfile])
        }
        if case .observed(let observation) = event {
            let wereParked = before.windows.values.filter {
                if case .parked = $0.visibility { gate?.isSettled == true } else { false }
            }
            logIfDropped(effects, index: index)
            effectDispatcher.dispatchReparks(
                effects, observedAt: observation.time, wereParked: Set(wereParked.map(\.key)))
            let atParkPoint = before.windowsLeftAtParkPoint(in: observation)
            for window in atParkPoint where !windowsReportedAtParkPoint.contains(window) { leftAtParkPoint(window) }
            // A scan that does not see the window (its app did not answer, the
            // session is locked, koko is moving it) keeps its mark.
            let seenElsewhere = before.windowsSeen(in: observation).subtracting(atParkPoint)
            windowsReportedAtParkPoint = windowsReportedAtParkPoint.subtracting(seenElsewhere)
                .union(atParkPoint).filter { state.windows[$0] != nil }
            let readsStacking = state.isLaunched && stacking.shouldRead(after: observation)
            if !effects.isEmpty { stacking.eventHadEffects() }
            if readsStacking { await logStacking(index: index) }
        } else {
            logIfDropped(effects, index: index)
            effectDispatcher.dispatch(effects)
            if !effects.isEmpty { stacking.eventHadEffects() }
        }
        return effects
    }

    /// Writes, at notice, that the `index`th event's `effects` are about to be
    /// dropped: the dispatcher drops every batch handed to it while it is
    /// stopped, before the first grant and after a revocation.
    private func logIfDropped(_ effects: [Effect], index: Int) {
        guard !effects.isEmpty, !effectDispatcher.isRunning else { return }
        eventLog.log(EventLogLine.effectsDropped(of: index, count: effects.count))
    }

    /// Checks the state's invariants after the `index`th event and writes,
    /// at fault, each one it broke that was not broken at the last check.
    /// Called before the state is written, so the line is queued before
    /// anything in the write path runs. A pointer event, many a second
    /// during a drag, is not checked.
    private func logBrokenInvariants(after event: Event, index: Int) {
        if case .pointer = event { return }
        let check = EventLogLine.newlyBroken(state.invariantViolations(), open: openViolations)
        openViolations = check.open
        for violation in check.written {
            eventLog.log(level: .fault, EventLogLine.invariantBroken(violation, index: index, event: event))
        }
    }

    /// Reads the window server's on-screen list and writes, at notice, the
    /// order of each display that changed since its last line
    /// (`StackingLines`), numbered with the `index`th event.
    private func logStacking(index: Int) async {
        let entries = await windowSystem.onScreenWindowList()
        let orders = StackingLines.orders(entries, in: state, kokoPID: pid)
        for line in stacking.lines(for: orders, index: index) { eventLog.log(line) }
    }

    /// Writes, at notice, what a switch did and why a send or zone hotkey
    /// with no effects did nothing (`ActionLines`), then what the `index`th
    /// event changed from `before` to the state
    /// now, then, for an observation of the launched desk, the
    /// observation's transitions from the core's `gate`, and for any observation each window it
    /// saw that eligibility refuses for good, once while listed. A drag's moves and ⇧ changes, many a
    /// second, are not compared: a move compares only the case of the
    /// drag, and the drop writes what it did, from the core's report
    /// `dropped`, before what it changed, with the armed line first when the
    /// mouse-up itself made the move or resize.
    private func logChanges(
        of event: Event, index: Int, from before: WorkspaceState, gate: ObservationGate?, hadEffects: Bool,
        dropped: DropReport?
    ) {
        if let line = ActionLines.switchLine(event, before: before, after: state, index: index) { eventLog.log(line) }
        if let line = ActionLines.frontWindowLine(event, before: before, hadEffects: hadEffects, index: index) {
            eventLog.log(line)
        }
        if case .pointer(let pointer) = event {
            switch pointer {
            case .dragged:
                if let line = DragLines.armed(before: before.drag, after: state.drag, index: index) {
                    eventLog.log(line)
                }
                return
            case .shiftChanged: return
            case .up:
                let lines = DragLines.mouseUp(dropped, before: before, after: state, index: index)
                if let armed = lines.armed { eventLog.log(armed) }
                if let drop = lines.drop { eventLog.log(level: drop.level, drop.text) }
            case .down: break
            }
        }
        var lines = EventChangeLines.lines(before: before, after: state, event: event, index: index, gate: gate)
        if case .observed(let observation) = event, state.isLaunched, let gate {
            lines += observationTransitions.lines(
                for: observation, gate: gate, hasMainDisplay: state.mainDisplay != nil, index: index)
        }
        if case .observed(let observation) = event {
            let unmanaged = EventLogLine.unmanaged(index, in: observation, state: state, reported: reportedUnmanaged)
            reportedUnmanaged = unmanaged.reported
            lines += unmanaged.lines
        }
        for line in lines { eventLog.log(line.text, private: line.privatePart) }
    }

    /// The variant names of the workspace the build display shows; nil
    /// with no build display. A variant's rename prompt closes when they change.
    static func buildVariantNames(_ state: WorkspaceState) -> [String]? {
        state.desk.buildDisplay.flatMap { state.shownWorkspace(on: $0) }?.variants.map(\.name)
    }

    /// Answers a mutation between events, in this order: trust, then ready,
    /// then the if-revision (`revisionConflict(for:)`: the desk it saw must
    /// be the current one), then `resolve` against the current state. A dry
    /// run handles the events on a copy (SW-13), so it writes nothing,
    /// dispatches nothing and moves no revision. A real run sends each event
    /// through the loop's own step, one after the other, so the reply comes
    /// after the last one's write.
    private func answer<Payload: Sendable>(_ mutation: EngineMutation<Payload>) async -> EngineReply<Payload> {
        func refused(_ refusal: EngineRefusal) -> EngineReply<Payload> {
            EngineReply(revision: revision, result: .failure(refusal))
        }
        guard trust == .trusted else { return refused(.notTrusted) }
        guard state.isLaunched else { return refused(.notReady) }
        if let ifRevision = mutation.ifRevision, let conflict = revisionConflict(for: ifRevision) {
            return refused(conflict)
        }
        let resolution: EngineResolution<Payload>
        switch mutation.resolve(state) {
        case .success(let resolved): resolution = resolved
        case .failure(let refusal): return refused(refusal)
        }
        let before = state
        var after = state
        var effects: [Effect] = []
        let changed: Bool
        if mutation.isDryRun {
            for event in resolution.events { effects += after.handle(event) }
            changed = ReadModel.revisionKey(of: after) != lastRevisionKey
        } else {
            let counter = revisionCounter
            for event in resolution.events { effects += await process(event, scanAskedAt: nil) }
            after = state
            changed = revisionCounter != counter
        }
        let announced = effects.compactMap { effect -> String? in
            if case .announce(let text) = effect { text } else { nil }
        }
        let payload = resolution.refine?(resolution.payload, before, after) ?? resolution.payload
        return EngineReply(
            revision: revision,
            result: .success(
                EngineOutcome(changed: changed, messages: resolution.messages + announced, payload: payload)))
    }

    /// Whether `event` is a scan's activation, asked for when
    /// `handledEventCount` was `scanAskedAt`, of a window the state holds as
    /// parked and that an event handled since then parked, with no event
    /// un-parking it after that park (`parkedByEvent`). An activation naming
    /// a floating window koko refused counts as one of the parked window it
    /// stands for (`followedParkedWindow`).
    func isReadBeforeKokoParked(_ event: Event, scanAskedAt: Int?) -> Bool {
        guard let scanAskedAt, case .activated(let pid, let windowID?) = event,
            let window = state.windows.values.first(where: {
                $0.binding.pid == pid && $0.binding.windowID == windowID
            }) ?? state.followedParkedWindow(pid: pid, focusedWindow: windowID),
            case .parked = window.visibility, let parkedAt = parkedByEvent[window.key]
        else { return false }
        return parkedAt >= scanAskedAt
    }

    /// Whether `event` is an activation of a parked window that koko focused
    /// less than `ownFocusReportTime` ago and an event handled since parked:
    /// the app reporting koko's own focus after a later switch hid its
    /// window. Answering it would focus the window again; with two apps
    /// reporting late, each answer causes the other's report and the desk
    /// flips between their workspaces without end.
    func isReportOfOwnFocus(_ event: Event) -> Bool {
        guard case .activated(let pid, let windowID?) = event,
            let window = state.windows.values.first(where: {
                $0.binding.pid == pid && $0.binding.windowID == windowID
            }),
            case .parked = window.visibility, let parkedAt = parkedByEvent[window.key],
            let focused = focusedByEvent[window.key]
        else { return false }
        return parkedAt > focused.index && scheduler.now - focused.time < Self.ownFocusReportTime
    }

    /// Returns once every effect dispatched so far has been carried out.
    package func waitForEffects() async {
        await effectDispatcher.finished()
    }
}
