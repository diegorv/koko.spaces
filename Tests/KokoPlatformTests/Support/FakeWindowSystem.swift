import KokoCore
import KokoPlatform

/// An in-memory window table (SW-22): each app with the Accessibility answer it
/// gives when it answers. It records the observation time of each observation it
/// is asked for, and the last observation it returned.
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

    init(apps: [ObservedApp] = []) {
        self.apps = apps
    }

    /// The table as an observation, read through the same scan as the live
    /// window system: every window of the table is in the CoreGraphics window
    /// list, whether or not its app answers, and every app is running.
    func observe(displays: [Display], time: Duration) async -> Observation {
        observationTimes.append(time)
        var windowList: [WindowListEntry] = []
        for app in apps {
            guard case .answered(let windows) = app.answer else { continue }
            windowList += windows.map {
                WindowListEntry(windowID: $0.windowID, pid: app.pid, layer: $0.layer, bounds: $0.frame)
            }
        }
        let answers = await WindowScan.answers(to: apps.map(read))
        let observedApps = zip(apps, answers).map { app, answer in
            var observed = app
            observed.answer = answer
            return observed
        }
        let observation = Observation(
            displays: displays, windowList: windowList, apps: observedApps, runningPIDs: Set(apps.map(\.pid)),
            time: time)
        lastObservation = observation
        return observation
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
