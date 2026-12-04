import CoreGraphics
import KokoCore
import KokoPlatform
import Testing

private let laptopID = DisplayID(uuid: "37D8832A", index: 0)
private let aboveID = DisplayID(uuid: "9C1F04B2", index: 0)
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
private let key8 = WindowKey(rawValue: 8)
private let member4 = MemberID(rawValue: 4)
private let member5 = MemberID(rawValue: 5)
private let terminal = BundleID(rawValue: "com.apple.Terminal")
private let notes = BundleID(rawValue: "com.apple.Notes")
private let frame7 = Frame(x: 40, y: 60, width: 800, height: 500)
private let both = DisplayConfigurationID(displays: [laptopID, aboveID])
private let laptopOnly = DisplayConfigurationID(displays: [laptopID])

/// Terminal's window 7 (member 4, pid 501, CoreGraphics id 306), free on the laptop.
private let window7 = TrackedWindow(
    key: key7, binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 306),
    fingerprint: Fingerprint(app: terminal, title: "zsh"), display: laptopID, visibility: .shown(frame: frame7),
    isLeftAlone: false)

/// Notes' window 8 (pid 502, CoreGraphics id 41), on the display above.
private let window8 = TrackedWindow(
    key: key8, binding: LiveBinding(pid: 502, processStart: 5_020, windowID: 41),
    fingerprint: Fingerprint(app: notes, title: "List"), display: aboveID, visibility: .shown(frame: frame7),
    isLeftAlone: false)

/// Two displays: workspace 1 "Mail" on the laptop holds window 7 as member 4,
/// workspace 2 "Web" on the display above is empty.
private func desk() -> WorkspaceState {
    var state = WorkspaceState()
    state.displays = [laptop, above]
    state.workspaces = [
        Workspace(
            id: one, number: 1, name: "Mail", members: [member4: Member(id: member4, app: terminal, window: key7)],
            arrangements: [
                both: Arrangement(zoneLayout: nil, placements: [member4: .free(frame: frame7, display: laptopID)])
            ]),
        Workspace(
            id: two, number: 2, name: "Web", arrangements: [both: Arrangement(zoneLayout: nil, placements: [:])]),
    ]
    state.desk = Desk(shown: [laptopID: one, aboveID: two], view: .normal)
    state.windows = [key7: window7]
    return state
}

/// A place of Terminal's member 4 in workspace 1.
private func place(provisional: Bool) -> WaitingPlace {
    WaitingPlace(
        member: member4, bundleID: terminal, workspace: one, pid: 501, processStart: 5_010, frame: frame7,
        display: laptopID, title: "zsh", isProvisional: provisional)
}

/// `state` with window 7 gone: no longer tracked and no longer member 4 of workspace 1.
private func withoutWindow7(_ state: WorkspaceState) -> WorkspaceState {
    var state = state
    state.windows[key7] = nil
    state.workspaces[0].members[member4] = nil
    state.workspaces[0].arrangements[both]?.placements[member4] = nil
    return state
}

private let key12 = WindowKey(rawValue: 12)
private let member6 = MemberID(rawValue: 6)

/// Notes' window 12, a window new in a launch, back with window 8's pid and CoreGraphics id after a reboot.
private let window12 = TrackedWindow(
    key: key12, binding: LiveBinding(pid: 502, processStart: 9_020, windowID: 41),
    fingerprint: Fingerprint(app: notes, title: "List"), display: aboveID, visibility: .shown(frame: frame7),
    isLeftAlone: false)

/// The waiting place of Notes' member 5 in workspace 2.
private let place5 = WaitingPlace(
    member: member5, bundleID: notes, workspace: two, pid: 502, processStart: 5_020, frame: frame7, display: aboveID,
    title: "List", isProvisional: false)

/// A provisional place of Terminal's member 6 in workspace 1.
private let provisional6 = WaitingPlace(
    member: member6, bundleID: terminal, workspace: one, pid: 501, processStart: 5_010, frame: frame7,
    display: laptopID, title: "zsh", isProvisional: true)

/// The desk as state.json saved it in boot session 7, after a quit unless
/// `quit` is false: `desk()` with Notes' window 8 as member 5 of workspace 2.
private func savedDesk(quit: Bool = true) -> WorkspaceState {
    var state = desk()
    state.bootSession = BootSessionID(rawValue: 7)
    state.cleanShutdown = quit
    state.windows[key8] = window8
    state.workspaces[1].members[member5] = Member(id: member5, app: notes, window: key8)
    return state
}

/// `state` with window 8 gone: no longer tracked and no longer member 5 of workspace 2.
private func withoutWindow8(_ state: WorkspaceState) -> WorkspaceState {
    var state = state
    state.windows[key8] = nil
    state.workspaces[1].members[member5] = nil
    return state
}

/// A launch from `persisted` in boot session `boot`, with the observation `observed`.
private func launch(_ persisted: WorkspaceState?, boot: Int64 = 7, observed: Observation? = nil) -> Event {
    .launched(
        persisted: persisted, observation: observed ?? observation(), bootSession: BootSessionID(rawValue: boot))
}

/// A saved arrangement holding `workspaces`, each with an empty arrangement.
private func saved(_ workspaces: [WorkspaceID]) -> SavedArrangement {
    SavedArrangement(
        shown: [:], displays: [:],
        workspaces: workspaces.map {
            SavedWorkspace(
                id: $0, name: "Mail", variant: 0, variantName: "Variant 1",
                arrangement: Arrangement(zoneLayout: nil, placements: [:]))
        })
}

/// An event that changes nothing by itself: the lines come from the states alone.
private let anEvent = Event.switchToPrevious

private func texts(
    _ before: WorkspaceState, _ after: WorkspaceState, _ event: Event = anEvent, index: Int = 12,
    gate: ObservationGate? = nil
) -> [String] {
    EventChangeLines.lines(before: before, after: after, event: event, index: index, gate: gate).map(\.text)
}

/// The core's gate of an observation it takes as a display change.
private let displayChange = ObservationGate(ignored: nil, unsettled: .displaysUnsettled, waitsForButtonUp: false)

/// The core's gate of an observation of the displays the state holds.
private let sameDisplays = ObservationGate(ignored: nil, unsettled: nil, waitsForButtonUp: false)

/// The lines of an observation of `after`'s displays that the core took as a display change.
private func displayChangeTexts(_ before: WorkspaceState, _ after: WorkspaceState) -> [String] {
    texts(before, after, .observed(observation(displays: after.displays)), gate: displayChange)
}

private func observation(
    displays: [Display] = [laptop, above], locked: Bool = false, mouseDown: Bool = false, apps: [ObservedApp] = []
) -> Observation {
    Observation(displays: displays, apps: apps, isSessionLocked: locked, isLeftMouseDown: mouseDown)
}

private func app(_ pid: Int32, _ bundle: BundleID, answering: Bool) -> ObservedApp {
    ObservedApp(
        bundleID: bundle, pid: pid, processStart: 5_010, activationPolicy: .regular, isKoko: false,
        answer: answering ? .answered([]) : .notAnswering)
}

struct EventChangeLinesTests {
    // MARK: Nothing changed

    @Test func `an event that changes none of the rows writes no line`() {
        #expect(texts(desk(), desk()).isEmpty)
        // A free window moved within its display changes its frame only.
        var moved = desk()
        moved.workspaces[0].arrangements[both]?.placements[member4] = .free(
            frame: Frame(x: 300, y: 300, width: 800, height: 500), display: laptopID)
        moved.windows[key7]?.visibility = .shown(frame: Frame(x: 300, y: 300, width: 800, height: 500))
        #expect(texts(desk(), moved).isEmpty)
    }

    // MARK: Windows

    @Test func `a window new in the state joined its workspace, its bundle id private`() {
        var after = desk()
        after.windows[key8] = window8
        after.workspaces[1].members[member5] = Member(id: member5, app: notes, window: key8)
        after.workspaces[1].arrangements[both]?.placements[member5] = .free(frame: frame7, display: aboveID)
        let lines = EventChangeLines.lines(before: desk(), after: after, event: anEvent, index: 12, gate: nil)
        #expect(lines.map(\.text) == ["12 window 8 joined ws 2 member 5 display 9C1F04B2#0 pid 502 cg 41"])
        #expect(lines.map(\.privatePart) == ["com.apple.Notes"])
    }

    @Test func `a fresh launch writes no line per window`() {
        let launch = Event.launched(
            persisted: nil, observation: observation(), bootSession: BootSessionID(rawValue: 1))
        var after = desk()
        after.windows[key7]?.isLeftAlone = true
        // The launch line counts `windows`; a window's own line says ` window `.
        #expect(!texts(WorkspaceState(), after, launch).contains { $0.contains(" window ") })
    }

    @Test func `a gone window names the place it left, waiting or provisional`() {
        var waiting = withoutWindow7(desk())
        waiting.waitingPlaces = [place(provisional: false)]
        #expect(texts(desk(), waiting) == ["12 window 7 gone -> place 4 ws 1 waiting"])
        var provisional = withoutWindow7(desk())
        provisional.waitingPlaces = [place(provisional: true)]
        #expect(texts(desk(), provisional) == ["12 window 7 gone -> place 4 ws 1 provisional"])
    }

    @Test func `a gone window that left no place is forgotten`() {
        #expect(texts(desk(), withoutWindow7(desk())) == ["12 window 7 gone -> forgotten"])
    }

    @Test func `a gone window whose place another window filled in the same event names it`() {
        // A give-back refilled in one event: window 8 moves from workspace 2
        // into the member window 7 gave back, so no place is left after the event.
        var before = desk()
        before.windows[key8] = window8
        before.workspaces[1].members[member5] = Member(id: member5, app: notes, window: key8)
        var refilled = withoutWindow7(desk())
        refilled.windows[key8] = window8
        refilled.workspaces[0].members[member4] = Member(id: member4, app: notes, window: key8)
        #expect(texts(before, refilled) == ["12 window 7 gone -> filled by window 8 ws 1", "12 window 8 ws 2 -> 1"])
        // A newcomer fills the returned place in the same event.
        var newcomer = withoutWindow7(desk())
        newcomer.windows[key8] = window8
        newcomer.workspaces[0].members[member4] = Member(id: member4, app: notes, window: key8)
        #expect(
            texts(desk(), newcomer) == [
                "12 window 8 joined ws 1 member 4 display 9C1F04B2#0 pid 502 cg 41",
                "12 window 7 gone -> filled by window 8 ws 1",
            ])
        // The same member id held in another workspace fills nothing.
        var elsewhere = withoutWindow7(desk())
        elsewhere.windows[key8] = window8
        elsewhere.workspaces[1].members[member4] = Member(id: member4, app: notes, window: key8)
        #expect(
            texts(desk(), elsewhere) == [
                "12 window 8 joined ws 2 member 4 display 9C1F04B2#0 pid 502 cg 41",
                "12 window 7 gone -> forgotten",
            ])
    }

    @Test func `a window kept by the event in another workspace moved from one to the other`() {
        var after = withoutWindow7(desk())
        after.workspaces[1].members[member4] = Member(id: member4, app: terminal, window: key7)
        after.workspaces[1].arrangements[both]?.placements[member4] = .free(frame: frame7, display: laptopID)
        after.windows[key7] = window7
        #expect(texts(desk(), after, .sendWindow(key7, to: two)) == ["12 window 7 ws 1 -> 2"])
    }

    @Test func `a window left alone, then back`() {
        var alone = desk()
        alone.windows[key7]?.isLeftAlone = true
        #expect(texts(desk(), alone) == ["12 window 7 left alone"])
        #expect(texts(alone, desk()) == ["12 window 7 back"])
    }

    @Test func `a window that keeps its key while its CoreGraphics id changes says so`() {
        // A native-tab swap: the tab shown takes the window's place under a new id.
        var swapped = desk()
        swapped.windows[key7]?.binding.windowID = 307
        #expect(texts(desk(), swapped) == ["12 window 7 cg 306 -> 307"])
    }

    // MARK: Zones

    @Test func `a window put in a zone, in another zone, then back to free writes one zone line each`() {
        func placed(_ placement: Placement) -> WorkspaceState {
            var state = desk()
            state.workspaces[0].arrangements[both]?.placements[member4] = placement
            return state
        }
        let zone3 = placed(.zone(id: ZoneID(rawValue: 3), display: laptopID))
        let zone4 = placed(.zone(id: ZoneID(rawValue: 4), display: laptopID))
        #expect(texts(desk(), zone3) == ["12 window 7 ws 1 zone free -> 3"])
        #expect(texts(zone3, zone4) == ["12 window 7 ws 1 zone 3 -> 4"])
        #expect(texts(zone4, desk()) == ["12 window 7 ws 1 zone 4 -> free"])
        // The same zone carried to another display is no change of zone.
        #expect(texts(zone3, placed(.zone(id: ZoneID(rawValue: 3), display: aboveID))).isEmpty)
    }

    @Test func `placements are not compared when the configuration changed`() {
        var after = desk()
        after.displays = [laptop]
        after.desk.shown = [laptopID: one]
        after.desk.returning = [aboveID: two]
        after.workspaces[0].arrangements[laptopOnly] = Arrangement(
            zoneLayout: nil, placements: [member4: .zone(id: ZoneID(rawValue: 3), display: laptopID)])
        #expect(!texts(desk(), after).contains { $0.contains(" zone ") })
    }

    // MARK: Numbers, rules and preferred displays

    @Test func `an exchange of numbers writes one number line per workspace, its name private`() {
        var after = desk()
        after.workspaces[0].number = 2
        after.workspaces[1].number = 1
        let lines = EventChangeLines.lines(
            before: desk(), after: after, event: .reorderWorkspace(.right), index: 12, gate: nil)
        #expect(lines.map(\.text) == ["12 ws 1 number 1 -> 2", "12 ws 2 number 2 -> 1"])
        #expect(lines.map(\.privatePart) == ["Mail", "Web"])
        var unnumbered = desk()
        unnumbered.workspaces[1].number = nil
        #expect(texts(desk(), unnumbered) == ["12 ws 2 number 2 -> none"])
    }

    @Test func `changed app rules give their numbers, the apps private`() {
        var before = desk()
        before.appRules = [AppRule(app: terminal, workspace: 1), AppRule(app: notes, workspace: 2, switch: true)]
        var after = before
        after.appRules = [AppRule(app: terminal, workspace: 2), AppRule(app: notes, workspace: 1, switch: true)]
        let lines = EventChangeLines.lines(before: before, after: after, event: anEvent, index: 12, gate: nil)
        #expect(lines.map(\.text) == ["12 app rules 1,2 -> 2,1"])
        #expect(
            lines.map(\.privatePart) == [
                "com.apple.Terminal:1, com.apple.Notes:2 switch -> com.apple.Terminal:2, com.apple.Notes:1 switch"
            ])
        var none = before
        none.appRules = []
        #expect(texts(before, none) == ["12 app rules 1,2 -> none"])
    }

    @Test func `changed preferred displays are written, their slots private`() {
        var before = desk()
        before.displayProfiles = [DisplayProfile(name: "trabalho", preferredDisplays: [1: "mac", 2: "aw"])]
        before.activeProfile = "trabalho"
        var after = before
        after.displayProfiles = [DisplayProfile(name: "trabalho", preferredDisplays: [1: "aw", 2: "mac"])]
        let lines = EventChangeLines.lines(before: before, after: after, event: anEvent, index: 12, gate: nil)
        // The preference is the profile's, so the profile list changed too.
        #expect(
            lines.map(\.text) == ["12 preferred displays changed", "12 profiles 1 -> 1: added 0 removed 0 changed 1"])
        #expect(lines.first?.privatePart == "1:mac, 2:aw -> 1:aw, 2:mac")
    }

    // MARK: The focused display

    @Test func `a mouse-down that moves the focused display names the event kind`() {
        var before = desk()
        before.focusedDisplay = laptopID
        var after = desk()
        after.focusedDisplay = aboveID
        let down = Event.pointer(.down(location: CGPoint(x: 10, y: -500), window: nil))
        #expect(texts(before, after, down) == ["12 focus display 37D8832A#0 -> 9C1F04B2#0 by pointer"])
        #expect(
            texts(after, desk(), .activated(pid: 501, focusedWindow: 306))
                == ["12 focus display 9C1F04B2#0 -> none by activated"])
    }

    // MARK: Waiting places

    @Test func `a provisional place settles into a waiting one`() {
        var before = desk()
        before.waitingPlaces = [place(provisional: true)]
        var after = desk()
        after.waitingPlaces = [place(provisional: false)]
        #expect(texts(before, after) == ["12 place 4 settled ws 1"])
    }

    @Test func `a waiting place that ended with no window in it expired`() {
        var before = withoutWindow7(desk())
        before.waitingPlaces = [place(provisional: false)]
        #expect(texts(before, withoutWindow7(desk())) == ["12 place 4 expired ws 1"])
    }

    @Test func `a provisional place that ended with no window in it was dropped because the window closed`() {
        var before = withoutWindow7(desk())
        before.waitingPlaces = [place(provisional: true)]
        #expect(texts(before, withoutWindow7(desk())) == ["12 place 4 dropped ws 1: window closed"])
    }

    @Test func `a place whose workspace went with the event was dropped, waiting or provisional`() {
        for provisional in [false, true] {
            var before = desk()
            before.workspaces.append(Workspace(id: three, number: 3, name: "Chat", arrangements: [:]))
            var place = place(provisional: provisional)
            place.member = member5
            place.workspace = three
            before.waitingPlaces = [place]
            #expect(
                texts(before, desk()) == ["12 place 5 dropped ws 3: workspace gone", "12 workspace 3 deleted"])
        }
    }

    @Test func `a place a window filled names that window`() {
        var before = withoutWindow7(desk())
        before.waitingPlaces = [place(provisional: false)]
        var after = desk()
        after.windows[key7] = nil
        after.windows[key8] = window8
        after.workspaces[0].members[member4] = Member(id: member4, app: terminal, window: key8)
        let lines = texts(before, after)
        #expect(lines.contains("12 place 4 filled by window 8 ws 1"))
        #expect(lines.contains("12 window 8 joined ws 1 member 4 display 9C1F04B2#0 pid 502 cg 41"))
    }

    // MARK: Restore bursts

    @Test func `a burst started, a process excluded, and a burst closed`() {
        let first = RestoreBursts.Key(pid: 501, processStart: 5_010)
        let second = RestoreBursts.Key(pid: 502, processStart: 5_020)
        var started = desk()
        started.restoreBursts.startedAt = [first: .seconds(3)]
        #expect(texts(desk(), started) == ["12 burst pid 501 started"])
        var excluded = desk()
        excluded.restoreBursts.none = [second]
        #expect(texts(desk(), excluded) == ["12 burst pid 502 excluded"])
        #expect(texts(started, desk()) == ["12 burst pid 501 closed"])
    }

    // MARK: Display changes

    /// `desk()` after the display above went: workspace 2 is returning, and
    /// workspace 1 keeps its arrangement, seeded into the laptop's configuration.
    private func unplugged() -> WorkspaceState {
        var after = desk()
        after.displays = [laptop]
        after.desk.shown = [laptopID: one]
        after.desk.returning = [aboveID: two]
        for index in after.workspaces.indices {
            after.workspaces[index].arrangements[laptopOnly] = after.workspaces[index].arrangements[both]
        }
        return after
    }

    @Test func `an unplug writes the change, the display gone and its returning workspace, the combination private`() {
        let lines = EventChangeLines.lines(
            before: desk(), after: unplugged(), event: .observed(observation(displays: [laptop])), index: 12,
            gate: displayChange)
        #expect(
            lines.map(\.text) == [
                "12 display change: displays 2 -> 1 configuration 37D8832A#0,9C1F04B2#0 -> 37D8832A#0 arrangement reused ws none seeded ws 1,2",
                "12 display gone 9C1F04B2#0: ws 2 returning",
            ])
        #expect(lines.map(\.privatePart) == ["9C1F04B2#0,built-in -> built-in", nil])
    }

    @Test func `a display that took the gone display's workspace holds it, shown via held`() {
        var before = desk()
        before.workspaces[0].members = [:]
        var after = unplugged()
        after.workspaces[0].members = [:]
        after.desk.shown = [laptopID: two]
        after.desk.previous = [laptopID: one]
        after.desk.held = [laptopID: two]
        #expect(
            displayChangeTexts(before, after).dropFirst() == [
                "12 display gone 9C1F04B2#0: ws 2 returning held by display 37D8832A#0",
                "12 display 37D8832A#0 shows ws 2 via held from 9C1F04B2#0",
            ])
    }

    @Test func `a replug shows the returning workspace via returning, its arrangement reused`() {
        var after = desk()
        after.workspaces = unplugged().workspaces
        #expect(
            displayChangeTexts(unplugged(), after) == [
                "12 display change: displays 1 -> 2 configuration 37D8832A#0 -> 37D8832A#0,9C1F04B2#0 arrangement reused ws 1,2 seeded ws none",
                "12 display 9C1F04B2#0 shows ws 2 via returning",
            ])
    }

    @Test func `a display shows its previous workspace via previous`() {
        var before = unplugged()
        before.desk.shown = [laptopID: two]
        before.desk.previous = [laptopID: one]
        before.desk.held = [laptopID: two]
        var after = desk()
        after.workspaces = before.workspaces
        after.desk.previous = [laptopID: two]
        #expect(displayChangeTexts(before, after).contains("12 display 37D8832A#0 shows ws 1 via previous"))
    }

    @Test func `a display shows a workspace minted for it via new, and another hidden one via hidden`() {
        var before = unplugged()
        before.desk.returning = [:]
        before.workspaces.append(
            Workspace(
                id: three, number: 3, name: "Chat",
                arrangements: [laptopOnly: Arrangement(zoneLayout: nil, placements: [:])]))
        var minted = desk()
        minted.workspaces = before.workspaces
        minted.workspaces.append(
            Workspace(id: WorkspaceID(rawValue: 4), number: 4, name: "Workspace 4", arrangements: [:]))
        minted.desk.shown = [laptopID: one, aboveID: WorkspaceID(rawValue: 4)]
        #expect(displayChangeTexts(before, minted).contains("12 display 9C1F04B2#0 shows ws 4 via new"))
        var hidden = desk()
        hidden.workspaces = before.workspaces
        hidden.desk.shown = [laptopID: one, aboveID: three]
        #expect(displayChangeTexts(before, hidden).contains("12 display 9C1F04B2#0 shows ws 3 via hidden"))
    }

    @Test func `a known display's frame changing alone writes the change with the same configuration on both sides`() {
        var after = desk()
        after.displays[0].frame = Frame(x: 0, y: 0, width: 1728, height: 1117)
        let lines = EventChangeLines.lines(
            before: desk(), after: after, event: .observed(observation(displays: after.displays)), index: 12,
            gate: displayChange)
        #expect(
            lines.map(\.text) == [
                "12 display change: displays 2 -> 2 configuration 37D8832A#0,9C1F04B2#0 -> 37D8832A#0,9C1F04B2#0 arrangement reused ws 1,2 seeded ws none"
            ])
        #expect(lines.map(\.privatePart) == ["9C1F04B2#0,built-in -> 9C1F04B2#0,built-in"])
    }

    @Test func `the same displays in another order, which the core calls the same, write no line`() {
        let left = Display(
            id: DisplayID(uuid: "5E7B2D41", index: 0), frame: Frame(x: -1920, y: 0, width: 1920, height: 1080),
            visibleFrame: Frame(x: -1920, y: 0, width: 1920, height: 1080), isMain: false)
        var before = desk()
        before.displays = [laptop, above, left]
        var after = before
        after.displays = [laptop, left, above]
        #expect(texts(before, after, .observed(observation(displays: after.displays)), gate: sameDisplays).isEmpty)
    }

    @Test func `a display change the state did not take writes no line`() {
        #expect(texts(desk(), desk(), .observed(observation(displays: [above])), gate: displayChange).isEmpty)
    }

    @Test func `displays that differ write no change and no shown line unless the core called it a display change`() {
        var after = desk()
        after.workspaces = unplugged().workspaces
        for gate in [nil, sameDisplays] {
            let lines = texts(unplugged(), after, .observed(observation()), gate: gate)
            #expect(!lines.contains { $0.contains(" display change: ") || $0.contains(" shows ws ") }, "\(lines)")
        }
    }

    @Test func `the desk re-assert pending, then done`() {
        var pending = desk()
        pending.isDeskReassertPending = true
        #expect(texts(desk(), pending) == ["12 desk reassert pending"])
        #expect(texts(pending, desk()) == ["12 desk reassert done"])
    }

    @Test func `a profile change gives the indexes, the names private`() {
        var before = desk()
        before.displayProfiles = [DisplayProfile(name: "casa"), DisplayProfile(name: "trabalho")]
        before.activeProfile = "casa"
        var after = before
        after.activeProfile = "trabalho"
        let lines = EventChangeLines.lines(before: before, after: after, event: anEvent, index: 12, gate: nil)
        #expect(lines.map(\.text) == ["12 profile 0 -> 1"])
        #expect(lines.map(\.privatePart) == ["casa -> trabalho"])
        var none = before
        none.activeProfile = nil
        #expect(texts(before, none) == ["12 profile 0 -> none"])
    }

    // MARK: Workspaces, variants, saved arrangements, profiles and the view

    @Test func `a workspace created, deleted or renamed writes its line, the name private`() {
        var created = desk()
        created.workspaces.append(Workspace(id: three, number: 3, name: "Chat", arrangements: [:]))
        let made = EventChangeLines.lines(before: desk(), after: created, event: anEvent, index: 12, gate: nil)
        #expect(made.map(\.text) == ["12 workspace 3 created"])
        #expect(made.map(\.privatePart) == ["Chat"])
        let gone = EventChangeLines.lines(before: created, after: desk(), event: anEvent, index: 12, gate: nil)
        #expect(gone.map(\.text) == ["12 workspace 3 deleted"])
        #expect(gone.map(\.privatePart) == ["Chat"])
        var renamed = desk()
        renamed.workspaces[1].name = "Docs"
        let rename = EventChangeLines.lines(before: desk(), after: renamed, event: anEvent, index: 12, gate: nil)
        #expect(rename.map(\.text) == ["12 workspace 2 renamed"])
        #expect(rename.map(\.privatePart) == ["Web -> Docs"])
    }

    @Test func `a variant added, chosen, renamed or removed gives the counts and active index, the names private`() {
        var added = desk()
        added.workspaces[0].variants.append(Variant(name: "Focus", arrangements: [:]))
        let add = EventChangeLines.lines(before: desk(), after: added, event: anEvent, index: 12, gate: nil)
        #expect(add.map(\.text) == ["12 variants ws 1 1 active 0 -> 2 active 0"])
        #expect(add.map(\.privatePart) == ["Variant 1 -> Variant 1, Focus"])
        var chosen = added
        chosen.workspaces[0].activeVariant = 1
        #expect(texts(added, chosen) == ["12 variants ws 1 2 active 0 -> 2 active 1"])
        var renamed = chosen
        renamed.workspaces[0].variants[1].name = "Deep"
        let rename = EventChangeLines.lines(before: chosen, after: renamed, event: anEvent, index: 12, gate: nil)
        #expect(rename.map(\.text) == ["12 variants ws 1 2 active 1 -> 2 active 1"])
        #expect(rename.map(\.privatePart) == ["Variant 1, Focus -> Variant 1, Deep"])
        #expect(texts(added, desk()) == ["12 variants ws 1 2 active 0 -> 1 active 0"])
    }

    @Test func `a variant's arrangement changing, with its count, active index and names kept, writes no line`() {
        var added = desk()
        added.workspaces[0].variants.append(Variant(name: "Focus", arrangements: [:]))
        var seated = added
        seated.workspaces[0].variants[1].arrangements[both] = Arrangement(
            zoneLayout: nil, placements: [member4: .free(frame: frame7, display: laptopID)])
        #expect(texts(added, seated).isEmpty)
    }

    @Test func `an arrangement saved, replaced or removed gives the profile's index, its names private`() {
        var profiled = desk()
        profiled.displayProfiles = [DisplayProfile(name: "casa"), DisplayProfile(name: "trabalho")]
        profiled.activeProfile = "casa"
        var held = profiled
        held.savedArrangements = ["trabalho": ["left,right": saved([one, two])]]
        let save = EventChangeLines.lines(before: profiled, after: held, event: anEvent, index: 12, gate: nil)
        #expect(save.map(\.text) == ["12 arrangement saved profile 1 workspaces 2"])
        #expect(save.map(\.privatePart) == ["trabalho: left,right"])
        var replaced = held
        replaced.savedArrangements = ["trabalho": ["left,right": saved([one])]]
        #expect(texts(held, replaced) == ["12 arrangement replaced profile 1 workspaces 1"])
        #expect(texts(held, profiled) == ["12 arrangement removed profile 1 workspaces 2"])
        var unknown = profiled
        unknown.savedArrangements = ["escola": ["left": saved([one])]]
        #expect(texts(profiled, unknown) == ["12 arrangement saved profile none workspaces 1"])
    }

    @Test func `a profile removed with an arrangement removes it, indexed in the list before`() {
        var before = desk()
        before.displayProfiles = [DisplayProfile(name: "casa"), DisplayProfile(name: "trabalho")]
        before.savedArrangements = ["trabalho": ["left,right": saved([one, two])]]
        var after = desk()
        after.displayProfiles = [DisplayProfile(name: "casa")]
        #expect(
            texts(before, after) == [
                "12 arrangement removed profile 1 workspaces 2", "12 profiles 2 -> 1: added 0 removed 1 changed 0",
            ])
    }

    @Test func `a slot rename that re-keys arrangements writes the entries removed, then those saved`() {
        var before = desk()
        before.displayProfiles = [DisplayProfile(name: "casa", rules: [SlotRule(slot: "left")])]
        before.savedArrangements = ["casa": ["left,right": saved([one, two]), "desk,right": saved([one])]]
        var after = before
        after.displayProfiles = [DisplayProfile(name: "casa", rules: [SlotRule(slot: "desk")])]
        after.savedArrangements = ["casa": ["desk,right": saved([one, two])]]
        let lines = EventChangeLines.lines(before: before, after: after, event: anEvent, index: 12, gate: nil)
        #expect(
            lines.map(\.text) == [
                "12 arrangement removed profile 0 workspaces 2", "12 arrangement replaced profile 0 workspaces 2",
                "12 profiles 1 -> 1: added 0 removed 0 changed 1",
            ])
        #expect(
            lines.map(\.privatePart) == [
                "casa: left,right", "casa: desk,right", "added none; removed none; changed casa",
            ])
    }

    @Test func `profiles added, removed and edited give the counts, the names private`() {
        var added = desk()
        added.displayProfiles = [DisplayProfile(name: "casa"), DisplayProfile(name: "trabalho")]
        let add = EventChangeLines.lines(before: desk(), after: added, event: anEvent, index: 12, gate: nil)
        #expect(add.map(\.text) == ["12 profiles 0 -> 2: added 2 removed 0 changed 0"])
        #expect(add.map(\.privatePart) == ["added casa, trabalho; removed none; changed none"])
        var edited = added
        edited.displayProfiles[0].preferredDisplays = [1: "left"]
        edited.displayProfiles.remove(at: 1)
        edited.displayProfiles.append(DisplayProfile(name: "escola"))
        let edit = EventChangeLines.lines(before: added, after: edited, event: anEvent, index: 12, gate: nil)
        #expect(edit.map(\.text) == ["12 profiles 2 -> 2: added 1 removed 1 changed 1"])
        #expect(edit.map(\.privatePart) == ["added escola; removed trabalho; changed casa"])
    }

    @Test func `build mode and show all write the view line, and the build display line when it changes`() {
        var building = desk()
        building.desk.view = .building
        building.desk.buildDisplay = aboveID
        #expect(texts(desk(), building) == ["12 view normal -> building", "12 build display none -> 9C1F04B2#0"])
        #expect(texts(building, desk()) == ["12 view building -> normal", "12 build display 9C1F04B2#0 -> none"])
        var moved = building
        moved.desk.buildDisplay = laptopID
        #expect(texts(building, moved) == ["12 build display 9C1F04B2#0 -> 37D8832A#0"])
        var showingAll = desk()
        showingAll.desk.view = .showingAll
        #expect(texts(desk(), showingAll) == ["12 view normal -> showingAll"])
    }

    @Test func `the launch writes no workspace or arrangement line for what it restored`() {
        let launch = Event.launched(
            persisted: nil, observation: observation(), bootSession: BootSessionID(rawValue: 1))
        var after = desk()
        after.savedArrangements = ["casa": ["left": saved([one])]]
        #expect(
            !texts(WorkspaceState(), after, launch).contains {
                $0.contains("workspace") || $0.contains("arrangement")
            })
    }

    // MARK: Launch

    @Test func `a resumed launch writes its line first, and a re-matched window only when it changed workspace`() {
        #expect(
            texts(WorkspaceState(), savedDesk(), launch(savedDesk())) == [
                "12 launch resumed boot same previous run quit displays 2 -> 2 windows rematched 2 places 0 forgotten 0"
            ])
        var moved = savedDesk()
        moved.workspaces[1].members[member5] = nil
        moved.workspaces[0].members[member5] = Member(id: member5, app: notes, window: key8)
        #expect(texts(WorkspaceState(), moved, launch(savedDesk())).dropFirst() == ["12 window 8 ws 2 -> 1"])
    }

    /// The launch's observation refreshes the left-alone flag, so a flag that
    /// changed while koko was stopped is written as it is on any observation.
    @Test func `a resumed launch writes a re-matched window left alone or back while koko was stopped`() {
        var alone = savedDesk()
        alone.windows[key7]?.isLeftAlone = true
        #expect(texts(WorkspaceState(), alone, launch(savedDesk())).dropFirst() == ["12 window 7 left alone"])
        #expect(texts(WorkspaceState(), savedDesk(), launch(alone)).dropFirst() == ["12 window 7 back"])
    }

    /// After a reboot or an app relaunch, every re-matched window has a new CoreGraphics id.
    @Test func `a resumed launch writes a re-matched window whose CoreGraphics id changed`() {
        var rematched = savedDesk()
        rematched.windows[key7]?.binding.windowID = 307
        #expect(texts(WorkspaceState(), rematched, launch(savedDesk())).dropFirst() == ["12 window 7 cg 306 -> 307"])
    }

    @Test func `a resumed launch names the place a saved window that did not re-match left`() {
        var after = withoutWindow8(savedDesk())
        after.waitingPlaces = [place5]
        #expect(
            texts(WorkspaceState(), after, launch(savedDesk())) == [
                "12 launch resumed boot same previous run quit displays 2 -> 2 windows rematched 1 places 1 forgotten 0",
                "12 window 8 gone -> place 5 ws 2 waiting",
            ])
    }

    @Test func `a resumed launch names the window that filled a saved window's place, which joined`() {
        var after = withoutWindow8(savedDesk())
        after.windows[key12] = window12
        after.workspaces[1].members[member5] = Member(id: member5, app: notes, window: key12)
        #expect(
            texts(WorkspaceState(), after, launch(savedDesk())) == [
                "12 launch resumed boot same previous run quit displays 2 -> 2 windows rematched 1 places 1 forgotten 0",
                "12 window 12 joined ws 2 member 5 display 9C1F04B2#0 pid 502 cg 41",
                "12 window 8 gone -> filled by window 12 ws 2",
            ])
    }

    @Test func `a resumed launch writes a saved window that left no place as forgotten`() {
        #expect(
            texts(WorkspaceState(), withoutWindow8(savedDesk()), launch(savedDesk())) == [
                "12 launch resumed boot same previous run quit displays 2 -> 2 windows rematched 1 places 0 forgotten 1",
                "12 window 8 gone -> forgotten",
            ])
    }

    @Test func `a resumed launch writes a saved provisional place it dropped and a display gone while stopped`() {
        var persisted = savedDesk()
        persisted.waitingPlaces = [provisional6]
        var after = savedDesk()
        after.displays = [laptop]
        after.desk = Desk(shown: [laptopID: one], returning: [aboveID: two], view: .normal)
        #expect(
            texts(WorkspaceState(), after, launch(persisted, observed: observation(displays: [laptop]))) == [
                "12 launch resumed boot same previous run quit displays 2 -> 1 windows rematched 2 places 0 forgotten 0",
                "12 place 6 dropped ws 1: window closed",
                "12 display gone 9C1F04B2#0: ws 2 returning",
            ])
    }

    @Test func `a fresh launch with no state writes only its line, boot unknown and no previous run`() {
        var after = desk()
        after.waitingPlaces = [place5]
        after.desk.returning = [aboveID: two]
        #expect(
            texts(WorkspaceState(), after, launch(nil)) == [
                "12 launch fresh: no state boot unknown displays 0 -> 2 windows rematched 0 places 0 forgotten 0"
            ])
    }

    @Test func `a fresh launch from a damaged state forgets every saved window and writes only its line`() {
        var damaged = savedDesk(quit: false)
        damaged.desk.shown = [:]
        // The fresh desk mints window keys again from 1, so a saved key can come back.
        #expect(
            texts(WorkspaceState(), desk(), launch(damaged)) == [
                "12 launch fresh: damaged boot same previous run crashed displays 2 -> 2 windows rematched 0 places 0"
                    + " forgotten 2"
            ])
    }

    @Test func `the boot is unknown when either boot id is 0, and other when they differ`() {
        func boot(_ saved: Int64, _ now: Int64) -> String? {
            var persisted = savedDesk()
            persisted.bootSession = BootSessionID(rawValue: saved)
            return texts(WorkspaceState(), persisted, launch(persisted, boot: now)).first
        }
        #expect(boot(0, 7)?.contains(" boot unknown ") == true)
        #expect(boot(7, 0)?.contains(" boot unknown ") == true)
        #expect(boot(7, 9)?.contains(" boot other ") == true)
        #expect(boot(7, 7)?.contains(" boot same ") == true)
    }

    @Test func `a launch observed while locked or with no displays says so at the end of its line`() {
        #expect(
            texts(WorkspaceState(), savedDesk(), launch(savedDesk(), observed: observation(locked: true))).first
                == "12 launch resumed boot same previous run quit displays 2 -> 2 windows rematched 2 places 0"
                + " forgotten 0 observation locked")
        #expect(
            texts(WorkspaceState(), desk(), launch(nil, observed: observation(displays: []))).first
                == "12 launch fresh: no state boot unknown displays 0 -> 2 windows rematched 0 places 0 forgotten 0"
                + " observation no displays")
    }

    // MARK: Transitions of observations

    /// The lines of `observation` handled from `before`, with the gate the
    /// core asks of `before` and a main display after.
    private func transitionLines(
        _ transitions: inout EventChangeLines.Transitions, _ observation: Observation, before: WorkspaceState = desk(),
        index: Int
    ) -> [EventChangeLines.Line] {
        transitions.lines(
            for: observation, gate: before.observationGate(for: observation), hasMainDisplay: true, index: index)
    }

    @Test func `an app that stays not answering writes one line, then one when it answers again`() {
        var transitions = EventChangeLines.Transitions()
        var lines: [EventChangeLines.Line] = []
        for answering in [false, false, false, true, true] {
            lines += transitionLines(
                &transitions, observation(apps: [app(501, terminal, answering: answering)]), index: 12)
        }
        #expect(lines.map(\.text) == ["12 app pid 501 not answering", "12 app pid 501 answering again"])
        #expect(lines.map(\.privatePart) == ["com.apple.Terminal", "com.apple.Terminal"])
    }

    @Test func `an app that stops being listed while not answering is dropped without a line`() {
        var transitions = EventChangeLines.Transitions()
        let silent = observation(apps: [app(501, terminal, answering: false)])
        _ = transitionLines(&transitions, silent, index: 1)
        #expect(transitionLines(&transitions, observation(), index: 2).isEmpty)
        #expect(transitionLines(&transitions, silent, index: 3).map(\.text) == ["3 app pid 501 not answering"])
    }

    @Test func `a stretch of ignored observations writes one line on entering and one on leaving`() {
        var transitions = EventChangeLines.Transitions()
        var lines: [String] = []
        for (index, locked) in [false, true, true, true, false, false].enumerated() {
            lines += transitionLines(&transitions, observation(locked: locked), index: index).map(\.text)
        }
        #expect(lines == ["1 observation ignored: locked", "4 observation handled again"])
    }

    @Test func `observations with no displays or no main display after are ignored for that reason`() {
        var transitions = EventChangeLines.Transitions()
        #expect(
            transitionLines(&transitions, observation(displays: []), index: 1).map(\.text)
                == ["1 observation ignored: no displays"])
        #expect(
            transitions.lines(
                for: observation(displays: [above]),
                gate: ObservationGate(
                    ignored: nil, unsettled: nil,
                    waitsForButtonUp: false), hasMainDisplay: false, index: 2
            ).map(\.text) == ["2 observation ignored: no main display"])
    }

    @Test func `a stretch of deferred observations writes one line on entering and one on leaving`() {
        var transitions = EventChangeLines.Transitions()
        var lines: [String] = []
        for (index, down) in [false, true, true, false, false].enumerated() {
            lines += transitionLines(&transitions, observation(mouseDown: down), index: index).map(\.text)
        }
        #expect(lines == ["1 observation deferred: mouse down", "3 observation no longer deferred"])
    }

    @Test func `an observation after a display change or with a re-assert pending is deferred for that reason`() {
        var transitions = EventChangeLines.Transitions()
        #expect(
            transitionLines(&transitions, observation(displays: [laptop]), index: 1).map(\.text)
                == ["1 observation deferred: displays unsettled"])
        var pending = unplugged()
        pending.isDeskReassertPending = true
        #expect(
            transitionLines(&transitions, observation(displays: [laptop]), before: pending, index: 2).map(\.text)
                == ["2 observation deferred: reassert pending"])
        #expect(
            transitionLines(&transitions, observation(displays: [laptop]), before: unplugged(), index: 3).map(\.text)
                == ["3 observation no longer deferred"])
    }

    @Test func `the reason is the observation gate's, not the observation's own fields`() {
        let handled = ObservationGate(ignored: nil, unsettled: nil, waitsForButtonUp: false)
        var locked = EventChangeLines.Transitions()
        #expect(
            locked.lines(
                for: observation(apps: [app(501, terminal, answering: false)]),
                gate: ObservationGate(ignored: .locked, unsettled: nil, waitsForButtonUp: false), hasMainDisplay: true,
                index: 1
            ).map(\.text) == ["1 observation ignored: locked"])
        #expect(
            locked.lines(for: observation(locked: true), gate: handled, hasMainDisplay: true, index: 2).map(\.text)
                == ["2 observation handled again"])
        var held = EventChangeLines.Transitions()
        #expect(
            held.lines(
                for: observation(), gate: ObservationGate(ignored: nil, unsettled: nil, waitsForButtonUp: true),
                hasMainDisplay: true, index: 3
            ).map(\.text) == ["3 observation deferred: mouse down"])
        #expect(
            held.lines(for: observation(mouseDown: true), gate: handled, hasMainDisplay: true, index: 4).map(\.text)
                == ["4 observation no longer deferred"])
    }
}
