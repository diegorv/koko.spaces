import KokoCore
import KokoPlatform
import Testing

private let laptopID = DisplayID(uuid: "37D8832A", index: 0)
private let aboveID = DisplayID(uuid: "9C1F04B2", index: 0)
private let goneID = DisplayID(uuid: "0F0F0F0F", index: 0)
private let laptop = Display(
    id: laptopID, frame: Frame(x: 0, y: 0, width: 1512, height: 982),
    visibleFrame: Frame(x: 0, y: 33, width: 1512, height: 949), isMain: true, isBuiltIn: true)
private let above = Display(
    id: aboveID, frame: Frame(x: 0, y: -1080, width: 1920, height: 1080),
    visibleFrame: Frame(x: 0, y: -1080, width: 1920, height: 1080), isMain: false)
private let one = WorkspaceID(rawValue: 1)
private let two = WorkspaceID(rawValue: 2)
private let three = WorkspaceID(rawValue: 3)
private let key7 = WindowKey(rawValue: 7)
private let member4 = MemberID(rawValue: 4)
private let terminal = BundleID(rawValue: "com.apple.Terminal")
private let frame7 = Frame(x: 40, y: 60, width: 800, height: 500)
private let both = DisplayConfigurationID(displays: [laptopID, aboveID])

/// Two displays: workspace 1 on the laptop holds Terminal's window 7 as
/// member 4, its most recently focused one; workspace 2 on the display above
/// and the hidden workspace 3 are empty. The laptop has the focus and
/// workspace 3 as its previous.
private func desk() -> WorkspaceState {
    var state = WorkspaceState()
    state.displays = [laptop, above]
    let empty = [both: Arrangement(zoneLayout: nil, placements: [:])]
    state.workspaces = [
        Workspace(
            id: one, number: 1, name: "Mail", members: [member4: Member(id: member4, app: terminal, window: key7)],
            arrangements: [
                both: Arrangement(zoneLayout: nil, placements: [member4: .free(frame: frame7, display: laptopID)])
            ], lastFocused: member4),
        Workspace(id: two, number: 2, name: "Web", arrangements: empty),
        Workspace(id: three, number: 3, name: "Notes", arrangements: empty),
    ]
    state.desk = Desk(shown: [laptopID: one, aboveID: two], previous: [laptopID: three], view: .normal)
    state.windows = [
        key7: TrackedWindow(
            key: key7, binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 306),
            fingerprint: Fingerprint(app: terminal, title: "zsh"), display: laptopID, visibility: .shown(frame: frame7),
            isLeftAlone: false)
    ]
    state.focusedDisplay = laptopID
    return state
}

/// The display above alone, not the main display: no display shows a
/// workspace, and there is no target display.
private func noMainDisplay() -> WorkspaceState {
    var state = desk()
    state.displays = [above]
    state.desk = Desk(shown: [:], view: .normal)
    state.windows = [:]
    state.workspaces[0].members = [:]
    state.workspaces[0].lastFocused = nil
    state.focusedDisplay = nil
    return state
}

private func edited(_ edit: (inout WorkspaceState) -> Void) -> WorkspaceState {
    var state = desk()
    edit(&state)
    return state
}

/// The switch line of `event` handled on `before`, numbered 12.
private func switchLine(_ event: Event, on before: WorkspaceState) -> String? {
    var after = before
    _ = after.handle(event)
    return ActionLines.switchLine(event, before: before, after: after, index: 12)
}

/// The `did nothing` line of `event` handled on `before`, numbered 12.
private func frontWindowLine(_ event: Event, on before: WorkspaceState) -> String? {
    var after = before
    let effects = after.handle(event)
    return ActionLines.frontWindowLine(event, before: before, hadEffects: !effects.isEmpty, index: 12)
}

struct ActionLinesTests {
    // MARK: Switch outcomes

    @Test func `a switch that changed the target display's workspace switched`() {
        #expect(switchLine(.switchTo(three), on: desk()) == "12 switch ws 3 number 3 switched on 37D8832A#0")
        #expect(switchLine(.switchToPrevious, on: desk()) == "12 switch ws 3 number 3 switched on 37D8832A#0")
        #expect(
            switchLine(.switchToNumber(3, display: aboveID), on: desk())
                == "12 switch ws 3 number 3 switched on 9C1F04B2#0 via other")
    }

    @Test func `a hidden workspace opened by number says whether that was its preferred display`() {
        let preferring = edited {
            $0.displayProfiles = [
                DisplayProfile(
                    name: "work", rules: [SlotRule(slot: "aw", uuids: ["9C1F04B2"])], preferredDisplays: [3: "aw"])
            ]
            $0.activeProfile = "work"
        }
        #expect(
            switchLine(.switchToNumber(3, display: nil), on: preferring)
                == "12 switch ws 3 number 3 switched on 9C1F04B2#0 via preferred")
        #expect(
            switchLine(.switchToNumber(3, display: aboveID), on: preferring)
                == "12 switch ws 3 number 3 switched on 9C1F04B2#0 via preferred")
        #expect(
            switchLine(.switchToNumber(3, display: laptopID), on: preferring)
                == "12 switch ws 3 number 3 switched on 37D8832A#0 via other")
        #expect(
            switchLine(.switchToOwnDisplay(three), on: preferring)
                == "12 switch ws 3 number 3 switched on 9C1F04B2#0 via preferred")
        #expect(
            switchLine(.switchToNumber(3, display: nil), on: desk())
                == "12 switch ws 3 number 3 switched on 37D8832A#0 via other")
        #expect(
            switchLine(.switchToOwnDisplay(three), on: desk())
                == "12 switch ws 3 number 3 switched on 37D8832A#0 via other")
    }

    @Test func `a switch to the workspace the target display shows re-asserts`() {
        #expect(
            switchLine(.switchTo(one), on: desk()) == "12 switch ws 1 number 1 already shown on 37D8832A#0: re-assert")
        #expect(
            switchLine(.switchToNumber(1, display: nil), on: desk())
                == "12 switch ws 1 number 1 already shown on 37D8832A#0: re-assert")
        // A previous that is the shown workspace is no refusal: the switch back re-asserts.
        #expect(
            switchLine(.switchToPrevious, on: edited { $0.desk.previous[laptopID] = one })
                == "12 switch ws 1 number 1 already shown on 37D8832A#0: re-assert")
    }

    @Test func `a switch to the workspace another display shows only moves the focus`() {
        #expect(
            switchLine(.switchTo(two), on: desk()) == "12 switch ws 2 number 2 shown on 9C1F04B2#0: focus only")
        #expect(
            switchLine(.switchToNumber(2, display: nil), on: desk())
                == "12 switch ws 2 number 2 shown on 9C1F04B2#0: focus only")
        #expect(
            switchLine(.switchToOwnDisplay(two), on: desk())
                == "12 switch ws 2 number 2 shown on 9C1F04B2#0: focus only")
    }

    @Test func `an unnumbered workspace has number none`() {
        let unnumbered = edited { $0.workspaces[2].number = nil }
        #expect(switchLine(.switchTo(three), on: unnumbered) == "12 switch ws 3 number none switched on 37D8832A#0")
    }

    // MARK: Switch refusals

    @Test(arguments: [
        (WorkspaceState(), Event.switchToPrevious, "12 switch refused: not launched"),
        (desk(), Event.switchToNumber(9, display: nil), "12 switch refused: no workspace"),
        (desk(), Event.switchTo(two, display: goneID), "12 switch refused: display gone"),
        (noMainDisplay(), Event.switchToPrevious, "12 switch refused: no target display"),
        (edited { $0.desk.previous = [:] }, Event.switchToPrevious, "12 switch refused: no previous"),
        (noMainDisplay(), Event.switchTo(one, display: aboveID), "12 switch refused: display shows nothing"),
    ])
    func `a refused switch names the guard that stopped it`(state: WorkspaceState, event: Event, line: String) {
        #expect(switchLine(event, on: state) == line)
    }

    @Test func `switched is written exactly when a display's shown workspace changed`() {
        let cases: [(WorkspaceState, Event)] = [
            (desk(), .switchTo(three)), (desk(), .switchToPrevious), (desk(), .switchToNumber(3, display: nil)),
            (desk(), .switchToOwnDisplay(three)), (desk(), .switchTo(one)), (desk(), .switchTo(two)),
            (desk(), .switchToNumber(2, display: nil)), (desk(), .switchToNumber(9, display: nil)),
            (desk(), .switchTo(two, display: goneID)), (noMainDisplay(), .switchToPrevious),
            (edited { $0.desk.previous = [:] }, .switchToPrevious),
            (edited { $0.desk.previous[laptopID] = one }, .switchToPrevious),
        ]
        for (before, event) in cases {
            var after = before
            _ = after.handle(event)
            let line = ActionLines.switchLine(event, before: before, after: after, index: 12)
            #expect(
                line?.contains(" switched on ") == (before.desk.shown != after.desk.shown), "\(event): \(line ?? "nil")"
            )
        }
    }

    @Test func `an event that is not a switch writes no switch line`() {
        #expect(switchLine(.cycleZone, on: desk()) == nil)
        #expect(switchLine(.sendFrontWindow(toNumber: 2), on: desk()) == nil)
        #expect(switchLine(.activated(pid: 501, focusedWindow: 306), on: desk()) == nil)
    }

    // MARK: Front window

    @Test(arguments: [
        (WorkspaceState(), Event.sendFrontWindow(toNumber: 2), "12 send did nothing: not launched"),
        (WorkspaceState(), Event.putFrontWindowInZone(1), "12 zone did nothing: not launched"),
        (noMainDisplay(), Event.sendFrontWindow(toNumber: 2), "12 send did nothing: no main display"),
        (noMainDisplay(), Event.putFrontWindowInZone(1), "12 zone did nothing: no target display"),
        (edited { $0.desk.view = .showingAll }, Event.putFrontWindowInZone(1), "12 zone did nothing: showing all"),
        (
            edited { $0.desk.shown = [aboveID: two] }, Event.sendFrontWindow(toNumber: 2),
            "12 send did nothing: display shows nothing"
        ),
        (
            edited {
                $0.desk.view = .showingAll
                $0.focusedWindow = key7
                $0.workspaces[0].members = [:]
            }, Event.sendFrontWindow(toNumber: 2), "12 send did nothing: window has no workspace"
        ),
        (desk(), Event.sendFrontWindow(toNumber: 1), "12 send did nothing: same workspace"),
        (
            edited { $0.workspaces[0].lastFocused = nil }, Event.sendFrontWindow(toNumber: 2),
            "12 send did nothing: no focused member"
        ),
        (
            edited { $0.workspaces[0].lastFocused = MemberID(rawValue: 99) }, Event.sendFrontWindow(toNumber: 2),
            "12 send did nothing: focused member gone"
        ),
        (edited { $0.windows = [:] }, Event.sendFrontWindow(toNumber: 2), "12 send did nothing: window not tracked"),
        (
            edited { $0.windows[key7]?.isLeftAlone = true }, Event.sendFrontWindow(toNumber: 2),
            "12 send did nothing: window left alone"
        ),
        (
            edited { $0.windows[key7]?.visibility = .parked(lastShown: frame7) }, Event.sendFrontWindow(toNumber: 2),
            "12 send did nothing: window parked"
        ),
    ])
    func `a send or zone hotkey with no effects names why`(state: WorkspaceState, event: Event, line: String) {
        #expect(frontWindowLine(event, on: state) == line)
    }

    @Test func `a send or zone hotkey with effects writes no line, and neither does another event`() {
        #expect(frontWindowLine(.sendFrontWindow(toNumber: 2), on: desk()) == nil)
        #expect(frontWindowLine(.sendFrontWindow(toNumber: 9), on: desk()) == nil)
        #expect(frontWindowLine(.putFrontWindowInZone(9), on: desk()) == nil)
        #expect(frontWindowLine(.cycleZone, on: desk()) == nil)
        #expect(frontWindowLine(.switchToPrevious, on: edited { $0.desk.previous = [:] }) == nil)
    }
}
