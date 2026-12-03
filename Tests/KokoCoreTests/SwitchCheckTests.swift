import KokoCore
import Testing

/// The switch query (`WorkspaceState.switchTarget(of:)`): the workspace and
/// display a switch event acts on, or the guard of the switch rules that
/// stopped it. The rules take their guards from it, so the Engine's switch
/// line names the reason the core decided by.
struct SwitchCheckTests {
    private let macBook = Fixtures.macBookID
    private let external = Fixtures.externalID
    private let gone = DisplayID(uuid: "0F0F0F0F-0000-0000-0000-000000000000", index: 0)
    private let side = Fixtures.sideDisplay.id
    private let unknown = WorkspaceID(rawValue: 99)

    private func id(_ number: Int, _ state: WorkspaceState) -> WorkspaceID {
        state.workspaces.first { $0.number == number }!.id
    }

    /// `TwoDisplayDesk.launched()`, then the empty Workspace 3 created on the
    /// MacBook and left again: the MacBook shows Workspace 1, with Workspace
    /// 3 as its previous, and has the focus; the AW2724HF shows Workspace 2.
    private func desk() -> WorkspaceState {
        var state = TwoDisplayDesk.launched()
        let first = state.shownID(on: macBook)
        _ = state.handle(.createWorkspace(name: nil, display: macBook))
        _ = state.handle(.switchTo(first, display: macBook))
        expectInvariantsHold(state)
        #expect(state.desk.previous[macBook] == id(3, state))
        #expect(state.targetDisplay == macBook)
        return state
    }

    /// A launch whose one display is not the main one: Workspace 1 is shown
    /// nowhere and there is no target display.
    private func noMainDisplay() -> WorkspaceState {
        let state = Fixtures.launchedState(displays: [Fixtures.sideDisplay])
        expectInvariantsHold(state)
        #expect(state.desk.shown.isEmpty)
        #expect(state.targetDisplay == nil)
        return state
    }

    private func refusal(_ event: Event, in state: WorkspaceState) -> SwitchRefusal? {
        guard case .failure(let refusal)? = state.switchTarget(of: event) else { return nil }
        return refusal
    }

    @Test func `before the launch every switch is refused as not launched`() {
        let state = WorkspaceState()
        for event: Event in [
            .switchTo(WorkspaceID(rawValue: 1)), .switchToNumber(1, display: nil),
            .switchToOwnDisplay(WorkspaceID(rawValue: 1)), .switchToPrevious,
        ] {
            #expect(refusal(event, in: state) == .notLaunched, "\(event)")
        }
    }

    @Test func `a workspace that does not exist is refused as no workspace`() {
        let state = desk()
        for event: Event in [
            .switchTo(unknown), .switchTo(unknown, display: external), .switchToNumber(9, display: nil),
            .switchToNumber(9, display: macBook), .switchToOwnDisplay(unknown),
        ] {
            #expect(refusal(event, in: state) == .noWorkspace, "\(event)")
        }
    }

    @Test func `a named display that is not connected is refused as display gone, before the number`() {
        let state = desk()
        for event: Event in [
            .switchTo(id(2, state), display: gone), .switchToNumber(2, display: gone),
            .switchToNumber(9, display: gone),
        ] {
            #expect(refusal(event, in: state) == .displayGone, "\(event)")
        }
    }

    @Test func `with no target display a switch to it and back are refused as no target display`() {
        let state = noMainDisplay()
        let first = state.workspaces[0].id
        for event: Event in [
            .switchTo(first), .switchToPrevious, .switchToNumber(1, display: nil), .switchToOwnDisplay(first),
        ] {
            #expect(refusal(event, in: state) == .noTargetDisplay, "\(event)")
        }
    }

    @Test func `back with no previous is refused as no previous`() {
        let state = TwoDisplayDesk.launched()
        #expect(state.desk.previous.isEmpty)
        #expect(refusal(.switchToPrevious, in: state) == .noPrevious)
    }

    @Test func `a switch on a display that shows nothing is refused as display shows nothing`() {
        let state = noMainDisplay()
        let first = state.workspaces[0].id
        for event: Event in [.switchTo(first, display: side), .switchToNumber(1, display: side)] {
            #expect(refusal(event, in: state) == .displayShowsNothing, "\(event)")
        }
    }

    @Test func `a switch that goes ahead names its workspace and the display it switches`() {
        var state = desk()
        let (one, two, three) = (id(1, state), id(2, state), id(3, state))
        #expect(state.switchTarget(of: .switchTo(three)) == .success(SwitchTarget(workspace: three, display: macBook)))
        #expect(
            state.switchTarget(of: .switchTo(two, display: macBook))
                == .success(SwitchTarget(workspace: two, display: macBook)))
        #expect(state.switchTarget(of: .switchToPrevious) == .success(SwitchTarget(workspace: three, display: macBook)))
        #expect(
            state.switchTarget(of: .switchToNumber(1, display: external))
                == .success(SwitchTarget(workspace: one, display: external)))
        // A shown workspace by number or id: the target display.
        #expect(
            state.switchTarget(of: .switchToOwnDisplay(two)) == .success(SwitchTarget(workspace: two, display: macBook))
        )
        // A hidden one: its own display, the main one, then its preferred one.
        #expect(
            state.switchTarget(of: .switchToNumber(3, display: nil))
                == .success(SwitchTarget(workspace: three, display: macBook)))
        state.prefer([3: external])
        #expect(
            state.switchTarget(of: .switchToNumber(3, display: nil))
                == .success(SwitchTarget(workspace: three, display: external)))
        #expect(state.switchTarget(of: .cycleZone) == nil)
        #expect(state.switchTarget(of: .sendFrontWindow(toNumber: 2)) == nil)
    }

    @Test func `each switch rule changes nothing but its announcement exactly when the query gives a reason`() {
        var preferring = desk()
        preferring.prefer([3: external])
        let launched = TwoDisplayDesk.launched()
        let cases: [(WorkspaceState, Event)] =
            [
                (WorkspaceState(), .switchToPrevious), (WorkspaceState(), .switchToNumber(1, display: nil)),
                (launched, .switchToPrevious),
            ]
            + [
                .switchTo(unknown), .switchToNumber(9, display: nil), .switchToNumber(9, display: macBook),
                .switchToOwnDisplay(unknown), .switchTo(id(2, desk()), display: gone),
                .switchToNumber(2, display: gone),
                .switchTo(id(3, desk())), .switchTo(id(2, desk()), display: macBook), .switchToPrevious,
                .switchToNumber(3, display: nil), .switchToNumber(2, display: nil), .switchToOwnDisplay(id(3, desk())),
                .switchToOwnDisplay(id(2, desk())), .switchToNumber(3, display: external),
            ].map { (desk(), $0) }
            + [.switchTo(noMainDisplay().workspaces[0].id), .switchToPrevious, .switchToNumber(1, display: nil)]
            .map { (noMainDisplay(), $0) }
            + [.switchTo(noMainDisplay().workspaces[0].id, display: side), .switchToNumber(1, display: side)]
            .map { (noMainDisplay(), $0) }
            + [(preferring, .switchToNumber(3, display: nil)), (preferring, .switchToOwnDisplay(id(3, preferring)))]
        for (before, event) in cases {
            var after = before
            let effects = after.handle(event)
            let refused = refusal(event, in: before) != nil
            let onlyAnnounced = effects.allSatisfy { if case .announce = $0 { true } else { false } }
            #expect(refused == onlyAnnounced, "\(event): \(effects)")
            if refused { #expect(after == before, "\(event)") }
            expectInvariantsHold(after)
        }
    }

    @Test func `a re-assert of a desk already in place is no refusal, though it returns no effects`() {
        var state = desk()
        let first = id(1, state)
        #expect(state.switchTarget(of: .switchTo(first)) == .success(SwitchTarget(workspace: first, display: macBook)))
        #expect(state.handle(.switchTo(first)) == [])
    }
}
