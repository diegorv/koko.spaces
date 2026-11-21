import KokoCore
import Testing

/// Plain values the core tests build on.
enum Fixtures {
    static let mainDisplay = Display(
        id: DisplayID(uuid: "37D8832A-2D66-02CA-B9F7-8F30A301B230", index: 0),
        frame: Frame(x: 0, y: 0, width: 1512, height: 982),
        visibleFrame: Frame(x: 0, y: 33, width: 1512, height: 949),
        isMain: true)

    static let sideDisplay = Display(
        id: DisplayID(uuid: "9A1C55E0-4B1F-4C3D-8E2A-7D6B5C4A3B21", index: 0),
        frame: Frame(x: 1512, y: 0, width: 2560, height: 1440),
        visibleFrame: Frame(x: 1512, y: 0, width: 2560, height: 1415),
        isMain: false)

    static let bootSession = BootSessionID(rawValue: 1_763_337_600_000_000)

    /// koko's own pid: no fixture app has it, so none of its windows is tracked.
    static let kokoPID: Int32 = 900

    /// A running app with the given windows in its Accessibility answer.
    static func app(
        pid: Int32, bundleID: String = "com.apple.Terminal", activationPolicy: ActivationPolicy = .regular,
        isKoko: Bool = false, windows: [WindowCandidate] = []
    ) -> ObservedApp {
        ObservedApp(
            bundleID: BundleID(rawValue: bundleID), pid: pid, processStart: Double(pid) * 10,
            activationPolicy: activationPolicy, isKoko: isKoko, answer: .answered(windows))
    }

    /// A standard, movable window at layer 0, the kind koko manages.
    static func window(
        _ windowID: UInt32, _ frame: Frame, title: String? = nil, isMinimized: Bool = false,
        isAppHidden: Bool = false, isFullscreen: Bool = false
    ) -> WindowCandidate {
        WindowCandidate(
            role: "AXWindow", subrole: "AXStandardWindow", windowID: windowID, frame: frame, isMinimized: isMinimized,
            isAppHidden: isAppHidden, isFullscreen: isFullscreen, title: title)
    }

    static func firstLaunch(displays: [Display] = [mainDisplay], apps: [ObservedApp] = []) -> Event {
        .launched(persisted: nil, observation: Observation(displays: displays, apps: apps), bootSession: bootSession)
    }

    /// An observation of `apps` on `displays`. The CoreGraphics window list holds
    /// every window the apps answered with plus `alsoListed`, and exactly these apps are running.
    static func observation(
        displays: [Display] = [mainDisplay], apps: [ObservedApp], alsoListed: [WindowListEntry] = [],
        isSessionLocked: Bool = false, time: Duration = .zero
    ) -> Observation {
        var windowList: [WindowListEntry] = []
        for app in apps {
            guard case .answered(let windows) = app.answer else { continue }
            windowList += windows.map { listed($0.windowID, pid: app.pid, bounds: $0.frame) }
        }
        return Observation(
            displays: displays, windowList: windowList + alsoListed, apps: apps, runningPIDs: Set(apps.map(\.pid)),
            isSessionLocked: isSessionLocked, time: time)
    }

    /// A layer-0 entry of the CoreGraphics window list.
    static func listed(
        _ windowID: UInt32, pid: Int32, bounds: Frame = Frame(x: 40, y: 60, width: 800, height: 500)
    ) -> WindowListEntry {
        WindowListEntry(windowID: windowID, pid: pid, layer: 0, bounds: bounds)
    }

    /// The state right after a first launch on the given displays, with the given apps' windows.
    static func launchedState(displays: [Display] = [mainDisplay], apps: [ObservedApp] = []) -> WorkspaceState {
        var state = WorkspaceState()
        _ = state.handle(firstLaunch(displays: displays, apps: apps))
        return state
    }
}

/// SW-23: every core test checks the invariants after every step.
func expectInvariantsHold(_ state: WorkspaceState, sourceLocation: SourceLocation = #_sourceLocation) {
    #expect(state.invariantViolations() == [], sourceLocation: sourceLocation)
}
