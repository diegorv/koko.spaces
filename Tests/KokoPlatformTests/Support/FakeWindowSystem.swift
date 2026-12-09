import CoreGraphics
import KokoCore
import KokoPlatform

/// An in-memory window table (SW-22): each app with the Accessibility answer it
/// gives when it answers. It records the observation time of each observation it
/// is asked for, the last observation it returned, every window-id read, every
/// position write and every restore, park, focus and activation of koko in order, moves its windows
/// on restores and parks (a restore no narrower than the window's minimum
/// width), and can hold observations and calls until a test releases them.
@MainActor
final class FakeWindowSystem: WindowSystem {
    var apps: [ObservedApp]
    /// How long a hung app's read takes unless it is cancelled: far past the
    /// scan's timeout, yet short enough that a scan which waits for it fails
    /// the test instead of stalling the suite.
    static let hangTime = Duration.seconds(10)

    /// Apps whose reads and calls, like an app stuck in a hung Accessibility
    /// call, end only after `hangTime` or when they are cancelled.
    var hungPIDs: Set<Int32> = []
    private(set) var observationTimes: [Duration] = []
    private(set) var lastObservation: Observation?
    var observationCount: Int { observationTimes.count }
    /// The CoreGraphics id of the window the observations report as
    /// frontmost. The app the table lists it under is the frontmost app;
    /// with no such window, no app is.
    var frontmostWindow: UInt32?
    /// Every position write, in order, refused ones included.
    private(set) var positionWrites: [PositionWrite] = []
    /// The error every position write fails with; nil lets them succeed.
    var positionError: AccessibilityFailure?

    struct PositionWrite: Equatable {
        let window: LiveBinding
        let position: CGPoint
    }

    /// One restore, park, focus or activation of koko asked of the window system.
    enum Call: Equatable {
        case restore(LiveBinding, Frame)
        case park(LiveBinding, CGPoint)
        case focus(LiveBinding)
        case activateKoko
    }

    /// Every restore, park, focus and activation of koko, in the order they were asked for.
    private(set) var calls: [Call] = []
    /// Runs as each call arrives, before it is recorded.
    var willCall: ((Call) -> Void)?
    /// Calls that are recorded, then fail with `failure`.
    var failingCalls: [Call] = []
    /// The error the failing calls throw.
    var failure: any Error = AccessibilityError.cannotComplete
    /// How many points above the requested park point a park lands. macOS
    /// keeps a park's x but may refuse its y: on a real Mac parked windows
    /// sat 27 to 51 points higher (Issue 05 of mvp-01-hardening), so by
    /// default the fake parks the way macOS does.
    var parkLandsAbove: Double = 40
    /// Each window's minimum width, by CoreGraphics id: a restore narrower
    /// than it lands at this width, as an app with a minimum size keeps it.
    var minimumWidths: [UInt32: Double] = [:]

    init(apps: [ObservedApp] = []) {
        self.apps = apps
    }

    /// While true, each observation takes its snapshot of the table, then
    /// waits until `releaseObservation(_:)` lets it finish: a scan the test controls.
    var holdsObservations = false
    /// The held observations, in the order they were asked for; nil once released.
    private var held: [CheckedContinuation<Void, Never>?] = []
    /// How many observations have been held so far, released ones included.
    var heldCount: Int { held.count }
    private(set) var windowIDReadCount = 0

    /// Lets the `index`th held observation finish.
    func releaseObservation(_ index: Int) {
        held[index]?.resume()
        held[index] = nil
    }

    /// How many of the next observations asked through the protocol fail, as
    /// when CoreGraphics returns no window list. The window-id reads stay
    /// unaffected, so the window-id check's ticks never consume one.
    var unavailableObservations = 0

    /// The protocol's observation: nil while a scripted failure is left, the
    /// table's observation otherwise. Disfavoured, so tests that build an
    /// observation from the table get the non-optional one.
    @_disfavoredOverload
    func observe(displays: [Display], time: Duration) async -> Observation? {
        if unavailableObservations > 0 {
            unavailableObservations -= 1
            observationTimes.append(time)
            return nil
        }
        return await observe(displays: displays, time: time) as Observation
    }

    /// The table as an observation, read through the same scan as the live
    /// window system: every window of the table is in the CoreGraphics window
    /// list, whether or not its app answers, and every app is running.
    func observe(displays: [Display], time: Duration) async -> Observation {
        observationTimes.append(time)
        let apps = apps
        let windowList = windowList
        if holdsObservations {
            await withCheckedContinuation { held.append($0) }
        }
        let answers = await WindowScan.answers(to: apps.map(read))
        let observedApps = zip(apps, answers).map { app, answer in
            var observed = app
            observed.answer = answer
            return observed
        }
        let observation = Observation(
            displays: displays, windowList: windowList, apps: observedApps, runningPIDs: Set(apps.map(\.pid)),
            frontmostWindow: frontmostWindow,
            frontmostPID: frontmostWindow.flatMap { id in windowList.first { $0.windowID == id }?.pid }, time: time)
        lastObservation = observation
        return observation
    }

    /// How many of the next window-id reads fail, as when CoreGraphics
    /// returns no window list. Observations stay unaffected.
    var unavailableWindowIDReads = 0

    func windowIDs() async -> Set<UInt32>? {
        windowIDReadCount += 1
        if unavailableWindowIDReads > 0 {
            unavailableWindowIDReads -= 1
            return nil
        }
        return Set(windowList.map(\.windowID))
    }

    /// What `onScreenWindowList()` returns instead of the table's windows,
    /// so a test can make CoreGraphics and Accessibility disagree, as they
    /// do for a hung app whose windows are still on screen.
    var onScreenWindowListOverride: [WindowListEntry]?
    private(set) var onScreenWindowListReadCount = 0

    /// The Dock's app items: where each is and the pid of its app.
    var dockItems: [(frame: Frame, pid: Int32)] = []
    private(set) var dockItemReadCount = 0

    func dockItemApp(at point: CGPoint) async -> Int32? {
        dockItemReadCount += 1
        return dockItems.first { $0.frame.rect.contains(point) }?.pid
    }

    /// The table's windows, front to back in table order, unless overridden.
    func onScreenWindowList() async -> [WindowListEntry] {
        onScreenWindowListReadCount += 1
        return onScreenWindowListOverride ?? windowList
    }

    func setPosition(of window: LiveBinding, to position: CGPoint) async throws {
        positionWrites.append(PositionWrite(window: window, position: position))
        if let positionError { throw positionError }
    }

    func restore(_ window: LiveBinding, to frame: Frame) async throws {
        let width = max(frame.width, minimumWidths[window.windowID] ?? 0)
        try await carryOut(.restore(window, frame), on: window) {
            $0 = Frame(x: frame.x, y: frame.y, width: width, height: frame.height)
        }
    }

    func park(_ window: LiveBinding, at position: CGPoint) async throws -> CGPoint? {
        let landed = CGPoint(x: position.x, y: position.y - parkLandsAbove)
        try await carryOut(.park(window, position), on: window) {
            $0.x = landed.x
            $0.y = landed.y
        }
        return frame(of: window.windowID).map { CGPoint(x: $0.x, y: $0.y) }
    }

    func focus(_ window: LiveBinding) async throws {
        try await carryOut(.focus(window), on: window) { _ in }
    }

    func activateKoko() async {
        try? await carryOut(.activateKoko, on: nil) { _ in }
    }

    /// Where `pointerLocation()` finds the mouse pointer; nil when it cannot be read.
    var pointer: CGPoint?
    /// Every pointer warp, in order. Kept apart from `calls`: a warp runs
    /// on no lane, so its place among them follows no order.
    private(set) var warps: [CGPoint] = []

    func pointerLocation() -> CGPoint? { pointer }

    func warpPointer(to point: CGPoint) {
        warps.append(point)
        pointer = point
    }

    /// While true, each call is recorded, then waits until
    /// `releaseCalls()`.
    var holdsCalls = false
    private var heldCalls: [CheckedContinuation<Void, Never>] = []
    /// How many calls are waiting to be released right now.
    var heldCallCount: Int { heldCalls.count }

    /// Lets every held call finish, and stops holding new ones.
    func releaseCalls() {
        holdsCalls = false
        for call in heldCalls { call.resume() }
        heldCalls = []
    }

    /// Lets the oldest held call finish; while `holdsCalls` is true, new calls are still held.
    func releaseOldestCall() {
        guard !heldCalls.isEmpty else { return }
        heldCalls.removeFirst().resume()
    }

    /// The frame the table holds for a window, nil when there is no such window.
    func frame(of windowID: UInt32) -> Frame? {
        for app in apps {
            guard case .answered(let windows) = app.answer else { continue }
            if let window = windows.first(where: { $0.windowID == windowID }) { return window.frame }
        }
        return nil
    }

    /// Moves a window of the table, as the user or the app would.
    func move(_ window: LiveBinding, _ change: (inout Frame) -> Void) {
        guard let app = apps.firstIndex(where: { $0.pid == window.pid }),
            case .answered(var windows) = apps[app].answer,
            let index = windows.firstIndex(where: { $0.windowID == window.windowID })
        else { return }
        change(&windows[index].frame)
        apps[app].answer = .answered(windows)
    }

    /// Records the call, waits while calls are held or the window's app
    /// hangs, then fails it or moves the window, when it names one.
    private func carryOut(_ call: Call, on window: LiveBinding?, _ change: (inout Frame) -> Void) async throws {
        willCall?(call)
        calls.append(call)
        if holdsCalls { await withCheckedContinuation { heldCalls.append($0) } }
        if let window, hungPIDs.contains(window.pid) { try await Task.sleep(for: Self.hangTime) }
        if failingCalls.contains(call) { throw failure }
        if let window { move(window, change) }
    }

    /// The table's windows as CoreGraphics lists them; a not-answering app
    /// in the table has none.
    private var windowList: [WindowListEntry] {
        apps.flatMap { app -> [WindowListEntry] in
            guard case .answered(let windows) = app.answer else { return [] }
            return windows.map {
                WindowListEntry(windowID: $0.windowID, pid: app.pid, layer: $0.layer, bounds: $0.frame)
            }
        }
    }

    private func read(_ app: ObservedApp) -> WindowScan.Read {
        if hungPIDs.contains(app.pid) {
            return {
                try await Task.sleep(for: FakeWindowSystem.hangTime)
                return []
            }
        }
        switch app.answer {
        case .answered(let windows): return { windows }
        case .notAnswering: return { throw AccessibilityError.cannotComplete }
        }
    }
}
