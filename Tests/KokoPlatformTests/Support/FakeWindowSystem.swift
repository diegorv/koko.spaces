import KokoCore
import KokoPlatform

/// An in-memory window table (SW-22): each app with its Accessibility answer.
/// It records the observation time of each observation it is asked for.
@MainActor
final class FakeWindowSystem: WindowSystem {
    var apps: [ObservedApp]
    private(set) var observationTimes: [Duration] = []
    var observationCount: Int { observationTimes.count }

    init(apps: [ObservedApp] = []) {
        self.apps = apps
    }

    /// The table as an observation: every answered window is also in the
    /// CoreGraphics window list, and every app is running.
    func observe(displays: [Display], time: Duration) async -> Observation {
        observationTimes.append(time)
        var windowList: [WindowListEntry] = []
        for app in apps {
            guard case .answered(let windows) = app.answer else { continue }
            windowList += windows.map {
                WindowListEntry(windowID: $0.windowID, pid: app.pid, layer: $0.layer, bounds: $0.frame)
            }
        }
        return Observation(
            displays: displays, windowList: windowList, apps: apps, runningPIDs: Set(apps.map(\.pid)), time: time)
    }
}
