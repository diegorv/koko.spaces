import CoreGraphics
import KokoCore

/// Arrangement A with a window on each display, for the tests of what acts
/// on the focused display: Terminal's window 11 (key 1, member 1) shown on
/// the MacBook in Workspace 1, and Notes' window 21 (key 2, member 2) shown
/// on the AW2724HF in Workspace 2, both at free placements.
enum TwoDisplayDesk {
    static let terminalFrame = Frame(x: 40, y: 60, width: 600, height: 400)
    static let notesFrame = Frame(x: -142, y: -950, width: 960, height: 630)
    static let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    static let notes21 = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)

    static var macBook: Display { Fixtures.arrangementA[0] }
    static var external: Display { Fixtures.arrangementA[1] }

    static var apps: [ObservedApp] {
        [
            Fixtures.app(pid: 501, windows: [Fixtures.window(11, terminalFrame)]),
            Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, notesFrame)]),
        ]
    }

    /// The desk right after a first launch, nothing focused yet.
    static func launched() -> WorkspaceState {
        Fixtures.launchedState(displays: Fixtures.arrangementA, apps: apps)
    }

    /// `launched()`, then a click on the AW2724HF's bare desktop, which
    /// makes it the focused display.
    static func focusedOnTheExternal() -> WorkspaceState {
        var state = launched()
        focus(external.id, in: &state)
        return state
    }

    /// A click on the bare desktop of `display`, which makes it the focused display.
    static func focus(_ display: DisplayID, in state: inout WorkspaceState) {
        let point = display == external.id ? CGPoint(x: 1500, y: -100) : CGPoint(x: 1000, y: 800)
        _ = state.handle(.pointer(.down(location: point, window: nil)))
    }

    /// Where `app`'s window of `width` parks on `display` in arrangement A.
    static func parkPoint(on display: Display, app: String, width: Double) -> CGPoint {
        ParkingGeometry.parkPoint(
            in: display.visibleFrame, of: display.frame,
            corner: ParkingGeometry.corner(for: display.frame, among: Fixtures.arrangementA.map(\.frame)),
            app: BundleID(rawValue: app), width: width)
    }
}
