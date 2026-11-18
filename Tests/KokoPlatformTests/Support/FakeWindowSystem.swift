import CoreGraphics
import KokoCore
import KokoPlatform

/// An in-memory window table (SW-22): each app with the Accessibility answer it
/// gives when it answers. It records the observation time of each observation it
/// is asked for, the last observation it returned, every window-id read and
/// every position write, and can hold observations until a test releases them.
@MainActor
final class FakeWindowSystem: WindowSystem {
    var apps: [ObservedApp]
    /// How long a hung app's read takes unless it is cancelled: far past the
    /// scan's timeout, yet short enough that a scan which waits for it fails
    /// the test instead of stalling the suite.
    static let hangTime = Duration.seconds(10)

    /// Apps whose read, like an app stuck in a hung Accessibility call, ends
    /// only after `hangTime` or when it is cancelled.
    var hungPIDs: Set<Int32> = []
    private(set) var observationTimes: [Duration] = []
    private(set) var lastObservation: Observation?
    var observationCount: Int { observationTimes.count }
    /// The CoreGraphics id of the window the observations report as frontmost.
    var frontmostWindow: UInt32?
    /// Every position write, in order, refused ones included.
    private(set) var positionWrites: [PositionWrite] = []
    /// The error every position write fails with; nil lets them succeed.
    var positionError: AccessibilityError?

    struct PositionWrite: Equatable {
        let window: LiveBinding
        let position: CGPoint
    }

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
            frontmostWindow: frontmostWindow, time: time)
        lastObservation = observation
        return observation
    }

    func windowIDs() async -> Set<UInt32> {
        windowIDReadCount += 1
        return Set(windowList.map(\.windowID))
    }

    func setPosition(of window: LiveBinding, to position: CGPoint) async throws {
        positionWrites.append(PositionWrite(window: window, position: position))
        if let positionError { throw positionError }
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
