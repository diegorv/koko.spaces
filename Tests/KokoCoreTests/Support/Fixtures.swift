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

    static func firstLaunch(displays: [Display] = [mainDisplay]) -> Event {
        .launched(persisted: nil, observation: Observation(displays: displays), bootSession: bootSession)
    }

    /// The state right after a first launch on the given displays.
    static func launchedState(displays: [Display] = [mainDisplay]) -> WorkspaceState {
        var state = WorkspaceState()
        _ = state.handle(firstLaunch(displays: displays))
        return state
    }
}

/// SW-23: every core test checks the invariants after every step.
func expectInvariantsHold(_ state: WorkspaceState, sourceLocation: SourceLocation = #_sourceLocation) {
    #expect(state.invariantViolations() == [], sourceLocation: sourceLocation)
}
