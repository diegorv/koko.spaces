import CoreGraphics
import KokoCore
import Testing

/// The focused display (ADR-0010): the display of the last activated
/// tracked window, the last mouse-down or the last switch. It is kept in the
/// core and never saved. What acts on it is in `FocusedDisplaySwitchTests`.
struct FocusedDisplayTests {
    private let macBook = Fixtures.macBookID
    private let external = Fixtures.externalID
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let workspace3 = WorkspaceID(rawValue: 3)

    /// Points on the bare desktop of each display in arrangement A.
    private let onTheMacBook = CGPoint(x: 1200, y: 700)
    private let onTheExternal = CGPoint(x: 1500, y: -100)

    private func terminal() -> ObservedApp {
        Fixtures.app(
            pid: 501, bundleID: "com.apple.Terminal",
            windows: [
                Fixtures.window(11, Frame(x: 40, y: 60, width: 800, height: 500)),
                Fixtures.window(12, Frame(x: 700, y: 300, width: 600, height: 400)),
            ])
    }

    private func notes() -> ObservedApp {
        Fixtures.app(
            pid: 502, bundleID: "com.apple.Notes",
            windows: [Fixtures.window(21, Frame(x: -142, y: -950, width: 960, height: 630))])
    }

    private func mail() -> ObservedApp {
        Fixtures.app(
            pid: 503, bundleID: "com.apple.mail",
            windows: [Fixtures.window(31, Frame(x: 100, y: 100, width: 600, height: 400))])
    }

    /// Arrangement A: Workspace 1 on the MacBook with Terminal's window 11,
    /// Workspace 2 on the AW2724HF with Notes' window 21, and the hidden
    /// Workspace 3 with Terminal's window 12 and Mail's window 31, parked.
    private func desk() -> WorkspaceState {
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA, apps: [terminal(), notes(), mail()])
        _ = state.handle(.newWorkspace)
        _ = state.handle(.rename(workspace3, to: "Mail"))
        _ = state.handle(.switchTo(workspace1))
        for window: UInt32 in [12, 31] {
            _ = state.handle(.activated(pid: window == 12 ? 501 : 503, focusedWindow: window))
            _ = state.handle(.sendFrontWindow(toNumber: 3))
        }
        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace1, external: WorkspaceID(rawValue: 2)])
        #expect(state.workspaces.first { $0.id == workspace3 }?.members.count == 2)
        return state
    }

    private func pointerDown(_ state: inout WorkspaceState, at location: CGPoint) {
        _ = state.handle(.pointer(.down(location: location, window: nil)))
    }

    @Test(arguments: [UInt32?.none, UInt32?.some(99)])
    func `a mouse-down on the AW2724HF's bare desktop focuses it, and koko's own activation keeps it`(
        kokoWindow: UInt32?
    ) {
        var state = desk()
        pointerDown(&state, at: onTheMacBook)
        #expect(state.focusedDisplay == macBook)

        pointerDown(&state, at: onTheExternal)
        #expect(state.focusedDisplay == external)

        _ = state.handle(.activated(pid: Fixtures.kokoPID, focusedWindow: kokoWindow))

        expectInvariantsHold(state)
        #expect(state.focusedWindow == nil)
        #expect(state.focusedDisplay == external)
    }

    @Test(arguments: [
        "shown window on the AW2724HF", "shown window on the MacBook", "sibling", "bring-in while building",
        "switch by number naming the MacBook", "switch to the MacBook's workspace",
        "switch by number to the MacBook's workspace", "new workspace",
    ])
    func `activating a tracked window or switching focuses the display it acts on`(how: String) {
        var state = desk()
        let expected = how == "shown window on the AW2724HF" ? external : macBook
        pointerDown(&state, at: expected == external ? onTheMacBook : onTheExternal)
        #expect(state.focusedDisplay != expected)

        switch how {
        case "shown window on the AW2724HF": _ = state.handle(.activated(pid: 502, focusedWindow: 21))
        case "shown window on the MacBook": _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        // Window 12 is parked; Terminal's window 11 is shown on the MacBook.
        case "sibling": _ = state.handle(.activated(pid: 501, focusedWindow: 12))
        // Build mode starts on the MacBook, then a click moves the focus to the AW2724HF.
        case "bring-in while building":
            pointerDown(&state, at: onTheMacBook)
            _ = state.handle(.setBuildMode(true))
            pointerDown(&state, at: onTheExternal)
            _ = state.handle(.activated(pid: 503, focusedWindow: 31))
        case "switch by number naming the MacBook": _ = state.handle(.switchToNumber(3, display: macBook))
        // With the focus on the AW2724HF, a switch to the workspace the
        // MacBook shows moves the focus there.
        case "switch to the MacBook's workspace": _ = state.handle(.switchTo(workspace1))
        // ⌃⌥⌘N acts on the focused display; with none (it went away), on the main display.
        case "new workspace":
            state.focusedDisplay = nil
            _ = state.handle(.newWorkspace)
        default: _ = state.handle(.switchToNumber(1, display: nil))
        }

        expectInvariantsHold(state)
        #expect(state.focusedDisplay == expected)
    }

    @Test(arguments: [true, false])
    func `unplugging the focused display clears it, and unplugging another display keeps it`(
        isTheExternalFocused: Bool
    ) {
        var state = desk()
        pointerDown(&state, at: isTheExternalFocused ? onTheExternal : onTheMacBook)

        _ = state.handle(
            .observed(
                Fixtures.observation(
                    displays: Fixtures.arrangementA.filter(\.isMain), apps: [terminal(), notes(), mail()])))

        expectInvariantsHold(state)
        #expect(state.displays.map(\.id) == [macBook])
        #expect(state.focusedDisplay == (isTheExternalFocused ? nil : macBook))
    }

    /// Finder, in front with no window after a click on the bare desktop: an app koko tracks no window of.
    private let finder: Int32 = 950

    /// After a click on the AW2724HF's bare desktop, a reading can still name
    /// Terminal's window 11, which had the keyboard before it: an activation,
    /// or an observation whose frontmost app is still Terminal once Finder's
    /// activation has cleared the focused window.
    @Test(arguments: ["activation", "observation"])
    func `after a click on a bare desktop, an activation of no tracked window takes the focus back to its display`(
        late: String
    ) {
        var state = desk()
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        pointerDown(&state, at: onTheExternal)
        #expect(state.focusedDisplay == external)

        if late == "activation" {
            _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        } else {
            _ = state.handle(.activated(pid: finder, focusedWindow: nil))
            var observation = Fixtures.observation(
                displays: Fixtures.arrangementA, apps: [terminal(), notes(), mail()])
            observation.frontmostPID = 501
            observation.frontmostWindow = 11
            _ = state.handle(.observed(observation))
        }
        #expect(state.focusedDisplay == macBook)
        _ = state.handle(.activated(pid: finder, focusedWindow: nil))

        expectInvariantsHold(state)
        #expect(state.focusedWindow == nil)
        #expect(state.focusedDisplay == external)
    }

    @Test(arguments: ["a mouse-down on a window on the MacBook", "a switch to the MacBook's workspace", "an unplug"])
    func `a click on a window, a switch or an unplug ends a bare-desktop click`(then: String) {
        var state = desk()
        pointerDown(&state, at: onTheExternal)

        switch then {
        case "a mouse-down on a window on the MacBook":
            let window = Fixtures.listed(11, pid: 501, bounds: Frame(x: 40, y: 60, width: 800, height: 500))
            _ = state.handle(.pointer(.down(location: CGPoint(x: 100, y: 100), window: window)))
        case "a switch to the MacBook's workspace":
            _ = state.handle(.switchTo(workspace1))
        default:
            _ = state.handle(
                .observed(
                    Fixtures.observation(
                        displays: Fixtures.arrangementA.filter(\.isMain), apps: [terminal(), notes(), mail()])))
        }
        let expected = then == "an unplug" ? nil : macBook
        #expect(state.focusedDisplay == expected)
        _ = state.handle(.activated(pid: finder, focusedWindow: nil))

        expectInvariantsHold(state)
        #expect(state.focusedDisplay == expected)
    }

    /// A settled observation of arrangement A whose frontmost app is `pid`
    /// with its focused window `window`.
    private func scan(front pid: Int32, window: UInt32?) -> Observation {
        var observation = Fixtures.observation(displays: Fixtures.arrangementA, apps: [terminal(), notes(), mail()])
        observation.frontmostPID = pid
        observation.frontmostWindow = window
        return observation
    }

    /// After a click on the AW2724HF's bare desktop, its scan finds Finder
    /// in front with no window. ⌘Tab then focuses Terminal's window 11 on
    /// the MacBook, and the scan after it names that window in front: the
    /// click's readings are over. A dialog of Terminal, or koko's activation
    /// after a send that empties Workspace 1, leaves the MacBook focused
    /// (owner answer 5).
    @Test(arguments: ["a dialog", "a send"])
    func `after a bare-desktop click and ⌘Tab to a tracked window, an untracked activation keeps its display`(
        then: String
    ) {
        var state = desk()
        pointerDown(&state, at: onTheExternal)
        _ = state.handle(.activated(pid: finder, focusedWindow: nil))
        _ = state.handle(.observed(scan(front: finder, window: nil)))
        #expect(state.focusedDisplay == external)
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        _ = state.handle(.observed(scan(front: 501, window: 11)))
        #expect(state.focusedDisplay == macBook)

        if then == "a dialog" {
            _ = state.handle(.activated(pid: 501, focusedWindow: 999))
        } else {
            #expect(state.handle(.sendFrontWindow(toNumber: 3)).contains(.activateKoko))
            _ = state.handle(.activated(pid: Fixtures.kokoPID, focusedWindow: nil))
        }

        expectInvariantsHold(state)
        #expect(state.focusedDisplay == macBook)
    }

    @Test func `a relaunch starts with no focused display`() {
        var before = desk()
        pointerDown(&before, at: onTheExternal)
        #expect(before.focusedDisplay == external)

        var state = WorkspaceState()
        _ = state.handle(
            .launched(
                persisted: before,
                observation: Fixtures.observation(
                    displays: Fixtures.arrangementA, apps: [terminal(), notes(), mail()]),
                bootSession: Fixtures.bootSession))

        expectInvariantsHold(state)
        #expect(state.isLaunched)
        #expect(state.focusedDisplay == nil)

        // The click before the relaunch is not brought back either.
        _ = state.handle(.activated(pid: finder, focusedWindow: nil))
        #expect(state.focusedDisplay == nil)
    }
}
