import CoreGraphics
import KokoCore
import Testing

struct RelaunchTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let notesFrame = Frame(x: 700, y: 300, width: 600, height: 400)
    private let main = Fixtures.mainDisplay.id
    private let otherBoot = BootSessionID(rawValue: 1_763_424_000_000_000)

    private func terminal(_ windows: [WindowCandidate], processStart: Double = 5_010) -> ObservedApp {
        var app = Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: windows)
        app.processStart = processStart
        return app
    }

    private func notes(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: windows)
    }

    /// The state koko wrote before it stopped: Terminal's windows 11 and 12
    /// (keys 1 and 2, members 1 and 2), window 11 snapped to the right half.
    private func persisted() throws -> WorkspaceState {
        var state = Fixtures.launchedState(apps: [
            terminal([Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(12, notesFrame, title: "vim")])
        ])
        let configuration = state.currentConfiguration
        let rightHalf = try #require(state.workspaces[0].arrangements[configuration]?.zoneLayout?.zones.last)
        state.workspaces[0].arrangements[configuration]?.placements[MemberID(rawValue: 1)] = .zone(
            id: rightHalf.id, display: main)
        return state
    }

    private func relaunch(
        _ persisted: WorkspaceState?, apps: [ObservedApp], alsoListed: [WindowListEntry] = [],
        bootSession: BootSessionID = Fixtures.bootSession, variants: [Int: [VariantDefinition]] = [:]
    ) -> (state: WorkspaceState, effects: [Effect]) {
        var state = WorkspaceState()
        let effects = state.handle(
            .launched(
                persisted: persisted, observation: Fixtures.observation(apps: apps, alsoListed: alsoListed),
                bootSession: bootSession, variants: variants))
        return (state, effects)
    }

    // MARK: Same boot session

    @Test
    func `in the same boot a window whose pid, window id and process start match keeps its membership and placement`()
        throws
    {
        let before = try persisted()

        let (state, effects) = relaunch(
            before,
            apps: [
                terminal(
                    [Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(12, notesFrame, title: "vim")],
                    processStart: 5_010.4)
            ])

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.windows == before.windows)
        #expect(state.workspaces == before.workspaces)
        #expect(state.desk == before.desk)
        #expect(state.nextIDs == before.nextIDs)
    }

    @Test
    func
        `in the same boot a window whose process start differs by more than half a second fills the place it left`()
        throws
    {
        let before = try persisted()

        let (state, effects) = relaunch(
            before,
            apps: [
                terminal(
                    [Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(12, notesFrame, title: "vim")],
                    processStart: 5_010.6)
            ])

        expectInvariantsHold(state)
        #expect(state.windows[WindowKey(rawValue: 1)] == nil)
        #expect(state.windows[WindowKey(rawValue: 2)] == nil)
        // The restarted app's windows fill the places its records left, under new keys.
        #expect(state.windows.values.map(\.binding.processStart).sorted() == [5_010.6, 5_010.6])
        #expect(Set(state.windows.keys) == [WindowKey(rawValue: 3), WindowKey(rawValue: 4)])
        let workspace = try #require(state.workspaces.first)
        #expect(
            workspace.members.mapValues(\.window) == [
                MemberID(rawValue: 1): WindowKey(rawValue: 3), MemberID(rawValue: 2): WindowKey(rawValue: 4),
            ])
        #expect(state.waitingPlaces.isEmpty)
        let placed = before.workspaces[0].arrangements[before.currentConfiguration]?.placements
        #expect(workspace.arrangements[state.currentConfiguration]?.placements == placed)
        #expect(workspace.arrangements[state.currentConfiguration]?.remembered.isEmpty == true)
        // Member 1 is back in its right-half zone.
        let rightHalf = Frame(x: 756, y: 33, width: 756, height: 949)
        #expect(state.windows[WindowKey(rawValue: 3)]?.visibility == .shown(frame: rightHalf))
        #expect(
            effects.contains(
                .restore(
                    window: WindowKey(rawValue: 3), binding: LiveBinding(pid: 501, processStart: 5_010.6, windowID: 11),
                    frame: rightHalf)))
    }

    @Test
    func
        `in the same boot a record whose window is gone is dropped and an unknown managed window joins the active workspace`()
        throws
    {
        let before = try persisted()

        let (state, _) = relaunch(
            before,
            apps: [
                terminal([Fixtures.window(11, terminalFrame, title: "~")]),
                notes([Fixtures.window(21, notesFrame, title: "Groceries")]),
            ])

        expectInvariantsHold(state)
        #expect(state.windows[WindowKey(rawValue: 1)] == before.windows[WindowKey(rawValue: 1)])
        #expect(state.windows[WindowKey(rawValue: 2)] == nil)
        let joined = TrackedWindow(
            key: WindowKey(rawValue: 3), binding: LiveBinding(pid: 502, processStart: 5_020, windowID: 21),
            fingerprint: Fingerprint(app: BundleID(rawValue: "com.apple.Notes"), title: "Groceries"), display: main,
            visibility: .shown(frame: notesFrame), isLeftAlone: false)
        #expect(state.windows[WindowKey(rawValue: 3)] == joined)
        let workspace = try #require(state.workspaces.first)
        #expect(
            workspace.members.mapValues(\.window) == [
                MemberID(rawValue: 1): WindowKey(rawValue: 1), MemberID(rawValue: 3): WindowKey(rawValue: 3),
            ])
        #expect(
            workspace.arrangements[state.currentConfiguration]?.placements[MemberID(rawValue: 3)]
                == .free(frame: notesFrame, display: main))
    }

    @Test func `in the same boot the windows of an app that is not answering are matched through the window list`()
        throws
    {
        let before = try persisted()
        var hung = terminal([])
        hung.answer = .notAnswering

        let (state, _) = relaunch(
            before, apps: [hung],
            alsoListed: [Fixtures.listed(11, pid: 501), Fixtures.listed(12, pid: 501)])

        expectInvariantsHold(state)
        #expect(state.windows == before.windows)
        #expect(state.workspaces == before.workspaces)
    }

    @Test func `a matched window's title and frame are refreshed from the observation`() throws {
        let before = try persisted()
        let moved = Frame(x: 100, y: 120, width: 800, height: 500)

        let (state, _) = relaunch(
            before,
            apps: [
                terminal([Fixtures.window(11, moved, title: "make"), Fixtures.window(12, notesFrame, title: "vim")])
            ])

        expectInvariantsHold(state)
        #expect(state.windows[WindowKey(rawValue: 1)]?.fingerprint.title == "make")
        #expect(state.windows[WindowKey(rawValue: 1)]?.visibility == .shown(frame: moved))
    }

    @Test func `a relaunch is running again, so the clean-shutdown flag is cleared`() throws {
        var before = try persisted()
        _ = before.handle(.quit(at: Fixtures.savedAt))

        let (state, _) = relaunch(
            before,
            apps: [
                terminal([
                    Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(12, notesFrame, title: "vim"),
                ])
            ])

        #expect(before.cleanShutdown)
        #expect(state.cleanShutdown == false)
        #expect(state.bootSession == Fixtures.bootSession)
    }

    @Test func `a relaunch starts with no focused window`() throws {
        var before = try persisted()
        before.focusedWindow = WindowKey(rawValue: 1)

        let (state, _) = relaunch(
            before,
            apps: [
                terminal([
                    Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(12, notesFrame, title: "vim"),
                ])
            ])

        #expect(state.focusedWindow == nil)
    }

    // MARK: Resuming the desk

    private let chatFrame = Frame(x: 200, y: 150, width: 600, height: 400)

    private func chat(_ windows: [WindowCandidate], processStart: Double = 5_030) -> ObservedApp {
        var app = Fixtures.app(pid: 503, bundleID: "com.example.Chat", windows: windows)
        app.processStart = processStart
        return app
    }

    /// Where a window on the main display is parked.
    private let parkPoint = CGPoint(x: 1511, y: 981)

    /// `frame` moved to the park point, as a parked window sits.
    private func atParkPoint(_ frame: Frame) -> Frame {
        Frame(x: parkPoint.x, y: parkPoint.y, width: frame.width, height: frame.height)
    }

    /// `persisted()` after a switch to workspace 2, which holds Chat's
    /// window 31 (key 3) and any `alsoInChat`: Terminal's windows 11 and 12 are parked.
    private func onWorkspace2(alsoInChat: [WindowCandidate] = []) throws -> WorkspaceState {
        var state = try persisted()
        _ = state.handle(.newWorkspace)
        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([
                        Fixtures.window(11, atParkPoint(terminalFrame), title: "~"),
                        Fixtures.window(12, atParkPoint(notesFrame), title: "vim"),
                    ]),
                    chat([Fixtures.window(31, chatFrame, title: "General")] + alsoInChat),
                ])))
        _ = state.handle(.switchTo(WorkspaceID(rawValue: 2)))
        try #require(state.windows[WindowKey(rawValue: 3)] != nil)
        return state
    }

    @Test
    func
        `in the same boot after a crash only out-of-place windows move: active members are restored, others parked`()
        throws
    {
        let randomFrame = Frame(x: 900, y: 200, width: 500, height: 400)
        let before = try onWorkspace2(alsoInChat: [Fixtures.window(32, randomFrame, title: "Random")])
        try #require(before.windows[WindowKey(rawValue: 4)]?.binding.windowID == 32)

        let (state, effects) = relaunch(
            before,
            apps: [
                terminal([
                    Fixtures.window(11, atParkPoint(terminalFrame), title: "~"),
                    Fixtures.window(12, notesFrame, title: "vim"),
                ]),
                chat([
                    Fixtures.window(31, atParkPoint(chatFrame), title: "General"),
                    Fixtures.window(32, randomFrame, title: "Random"),
                ]),
            ])

        expectInvariantsHold(state)
        #expect(
            effects == [
                .restore(
                    window: WindowKey(rawValue: 3), binding: LiveBinding(pid: 503, processStart: 5_030, windowID: 31),
                    frame: chatFrame),
                .park(
                    window: WindowKey(rawValue: 2), binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 12),
                    position: CGPoint(x: 1511, y: 981)),
            ])
        #expect(state.desk.shown[main] == WorkspaceID(rawValue: 2))
        #expect(state.windows[WindowKey(rawValue: 1)]?.visibility == .parked(lastShown: terminalFrame))
        #expect(state.windows[WindowKey(rawValue: 2)]?.visibility == .parked(lastShown: notesFrame))
        // Chat's window 32, an active member already in place, gets nothing.
        #expect(state.windows[WindowKey(rawValue: 4)]?.visibility == .shown(frame: randomFrame))
    }

    @Test func `a launch after a clean quit resumes the same active workspace and parks every non-member`() throws {
        var before = try onWorkspace2()
        _ = before.handle(.quit(at: Fixtures.savedAt))

        let (state, effects) = relaunch(
            before,
            apps: [
                terminal([
                    Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(12, notesFrame, title: "vim"),
                ]),
                chat([Fixtures.window(31, chatFrame, title: "General")]),
            ])

        expectInvariantsHold(state)
        #expect(state.desk == before.desk)
        #expect(
            effects == [
                .park(
                    window: WindowKey(rawValue: 1), binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 11),
                    position: CGPoint(x: 1511, y: 981)),
                .park(
                    window: WindowKey(rawValue: 2), binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 12),
                    position: CGPoint(x: 1511, y: 981)),
            ])
    }

    // MARK: Variants

    @Test func `an offline resize uses the edited first variant for exactly one restore per window`() throws {
        var before = try persisted()
        _ = before.handle(.setBuildMode(true))
        _ = before.handle(.addVariant(named: "Other", on: main))
        #expect(before.workspaces[0].activeVariant == 1)
        let resized = Display(
            id: main, frame: Frame(x: 0, y: 0, width: 1800, height: 1200),
            visibleFrame: Frame(x: 0, y: 50, width: 1800, height: 1150), isMain: true)
        let edited = VariantDefinition(name: "Variant 1", zones: [ZoneRect(0, 0, 1, 1)])
        let app = terminal([Fixtures.window(11, terminalFrame), Fixtures.window(12, notesFrame)])
        var state = WorkspaceState()
        let effects = state.handle(
            .launched(
                persisted: before, observation: Fixtures.observation(displays: [resized], apps: [app]),
                bootSession: Fixtures.bootSession, variants: [1: [edited]]))
        let targets = effects.compactMap { effect -> UInt32? in
            guard case .restore(_, let binding, _) = effect else { return nil }
            return binding.windowID
        }
        #expect(targets.sorted() == [11, 12])
        #expect(state.workspaces[0].activeVariant == 0)
        #expect(state.windows[WindowKey(rawValue: 1)]?.visibility == .shown(frame: resized.visibleFrame))
        expectInvariantsHold(state)
    }

    @Test func `a relaunch starts every workspace on its first variant`() throws {
        let leftHalf = Frame(x: 0, y: 33, width: 756, height: 949)
        let rightHalf = Frame(x: 756, y: 33, width: 756, height: 949)
        let full = Frame(x: 0, y: 33, width: 1512, height: 949)
        let fullTemplate = try #require(BuiltInTemplates.all.first { $0.name == "Full" })
        var before = try onWorkspace2()
        // Workspace 2, shown: Chat in the left half of "Variant 1", then "stacked" (Full) active.
        for event: Event in [
            .activated(pid: 503, focusedWindow: 31), .putFrontWindowInZone(1), .setBuildMode(true),
            .addVariant(named: "stacked", on: main), .chooseTemplate(fullTemplate, on: main), .setBuildMode(false),
        ] {
            _ = before.handle(event)
        }
        // Workspace 1, hidden: a "stacked" variant with both Terminal windows in one Full zone, active.
        let configuration = before.currentConfiguration
        let zone = Zone(id: ZoneID(rawValue: 99), rect: ZoneRect(0, 0, 1, 1))
        before.workspaces[0].variants.append(
            Variant(
                name: "stacked",
                arrangements: [
                    configuration: Arrangement(
                        zoneLayout: ZoneLayout(zones: [zone]),
                        placements: [
                            MemberID(rawValue: 1): .zone(id: zone.id, display: main),
                            MemberID(rawValue: 2): .zone(id: zone.id, display: main),
                        ])
                ]))
        before.workspaces[0].activeVariant = 1
        expectInvariantsHold(before)
        _ = before.handle(.quit(at: Fixtures.savedAt))

        var (state, effects) = relaunch(
            before,
            apps: [
                terminal([
                    Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(12, notesFrame, title: "vim"),
                ]),
                chat([Fixtures.window(31, full, title: "General")]),
            ])

        expectInvariantsHold(state)
        #expect(state.workspaces.map(\.activeVariant) == [0, 0])
        let chatBinding = LiveBinding(pid: 503, processStart: 5_030, windowID: 31)
        #expect(effects.first == .restore(window: WindowKey(rawValue: 3), binding: chatBinding, frame: leftHalf))
        #expect(effects.filter { if case .restore = $0 { true } else { false } }.count == 1)
        let lastRestore = effects.lastIndex { if case .restore = $0 { true } else { false } } ?? -1
        let firstPark = effects.firstIndex { if case .park = $0 { true } else { false } } ?? effects.endIndex
        #expect(lastRestore < firstPark)
        #expect(effects.count { if case .park = $0 { true } else { false } } == 2)

        effects = state.handle(.switchTo(WorkspaceID(rawValue: 1)))

        expectInvariantsHold(state)
        #expect(
            effects.contains(
                .restore(
                    window: WindowKey(rawValue: 1), binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 11),
                    frame: rightHalf)))
        #expect(
            effects.contains(
                .restore(
                    window: WindowKey(rawValue: 2), binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 12),
                    frame: notesFrame)))
    }

    // MARK: Rescue

    /// A window of `size` centred on the main display's visible frame.
    private func centred(_ size: Frame) -> Frame {
        Frame(x: 756 - size.width / 2, y: 507.5 - size.height / 2, width: size.width, height: size.height)
    }

    @Test func `in the same boot an unknown managed window centred on no display is rescued and nothing else moves`()
        throws
    {
        let before = try onWorkspace2()

        let (state, effects) = relaunch(
            before,
            apps: [
                terminal([
                    Fixtures.window(11, atParkPoint(terminalFrame), title: "~"),
                    Fixtures.window(12, atParkPoint(notesFrame), title: "vim"),
                ]),
                chat([Fixtures.window(31, chatFrame, title: "General")]),
                notes([Fixtures.window(21, atParkPoint(notesFrame), title: "Groceries")]),
            ])

        expectInvariantsHold(state)
        let rescued = WindowKey(rawValue: 4)
        #expect(
            effects == [
                .restore(
                    window: rescued, binding: LiveBinding(pid: 502, processStart: 5_020, windowID: 21),
                    frame: centred(notesFrame))
            ])
        #expect(state.workspaces[1].members.values.compactMap(\.window).contains(rescued))
    }

    @Test
    func
        `after a reboot a managed window at its park point fills its place in its hidden workspace, as the windows on screen fill theirs`()
        throws
    {
        let before = try onWorkspace2()
        let rightHalf = try #require(
            before.workspaces[0].arrangements[before.currentConfiguration]?.zoneLayout?.zones.last)

        // Both apps run under new processes: their pids repeat, their starts do not.
        let (state, effects) = relaunch(
            before,
            apps: [
                terminal(
                    [
                        Fixtures.window(11, atParkPoint(terminalFrame), title: "~"),
                        Fixtures.window(12, notesFrame, title: "vim"),
                    ], processStart: 6_000),
                chat([Fixtures.window(31, chatFrame, title: "General")], processStart: 6_030),
            ],
            bootSession: otherBoot)

        expectInvariantsHold(state)
        // Window 12 fills member 2 in hidden workspace 1, so it is parked;
        // Chat's window 31 fills member 3 where it is. Window 11 is on no
        // display: it fills member 1, back in its zone of hidden workspace 1,
        // and is parked, not rescued.
        let filled = try #require(state.windows.values.first { $0.binding.windowID == 11 })
        #expect(filled.key == WindowKey(rawValue: 6))
        #expect(
            state.workspaces[0].members.mapValues(\.window) == [
                MemberID(rawValue: 1): filled.key, MemberID(rawValue: 2): WindowKey(rawValue: 4),
            ])
        #expect(state.workspaces[1].members.mapValues(\.window) == [MemberID(rawValue: 3): WindowKey(rawValue: 5)])
        #expect(
            state.workspaces[0].arrangements[state.currentConfiguration]?.placements[MemberID(rawValue: 1)]
                == .zone(id: rightHalf.id, display: main))
        #expect(state.waitingPlaces.isEmpty)
        #expect(
            effects == [
                .restore(
                    window: WindowKey(rawValue: 5), binding: LiveBinding(pid: 503, processStart: 6_030, windowID: 31),
                    frame: chatFrame),
                .park(
                    window: WindowKey(rawValue: 4), binding: LiveBinding(pid: 501, processStart: 6_000, windowID: 12),
                    position: parkPoint),
                .park(window: filled.key, binding: filled.binding, position: parkPoint),
                .announce("com.apple.Terminal → Workspace 1 (hidden), com.example.Chat → Workspace 2"),
            ])
        #expect(!effects.contains(.restore(window: filled.key, binding: filled.binding, frame: centred(terminalFrame))))
        #expect(state.windows[WindowKey(rawValue: 4)]?.visibility == .parked(lastShown: notesFrame))
        #expect(filled.visibility == .parked(lastShown: Frame(x: 756, y: 33, width: 756, height: 949)))
        #expect(
            state.windows.values.filter { ![WindowKey(rawValue: 4), filled.key].contains($0.key) }.allSatisfy {
                if case .shown = $0.visibility { true } else { false }
            })
    }

    // MARK: Another boot session

    @Test
    func
        `after a reboot workspaces, numbers, names and zone layouts are kept, each window fills its place, and the others join the active workspace`()
        throws
    {
        var before = try persisted()
        let configuration = before.currentConfiguration
        let thirds = ZoneLayout(zones: [
            Zone(id: ZoneID(rawValue: 3), rect: ZoneRect(0, 0, 1.0 / 3, 1)),
            Zone(id: ZoneID(rawValue: 4), rect: ZoneRect(1.0 / 3, 0, 2.0 / 3, 1)),
        ])
        let member = try #require(before.workspaces[0].members[MemberID(rawValue: 2)])
        before.workspaces[0].members[member.id] = nil
        before.workspaces[0].arrangements[configuration]?.placements[member.id] = nil
        before.workspaces.append(
            Workspace(
                id: WorkspaceID(rawValue: 2), number: 2, name: "Music", members: [member.id: member],
                arrangements: [
                    configuration: Arrangement(
                        zoneLayout: thirds, placements: [member.id: .free(frame: notesFrame, display: main)])
                ]))
        before.desk = Desk(
            shown: [main: WorkspaceID(rawValue: 2)], previous: [main: WorkspaceID(rawValue: 1)], view: .normal)
        before.windows[WindowKey(rawValue: 1)]?.visibility = .parked(lastShown: terminalFrame)

        let (state, effects) = relaunch(
            before,
            apps: [
                terminal(
                    [Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(12, notesFrame, title: "vim")],
                    processStart: 6_000),
                notes([Fixtures.window(21, notesFrame)]),
            ],
            bootSession: otherBoot)

        expectInvariantsHold(state)
        // Window 11 fills member 1 in hidden workspace 1 and is parked,
        // window 12 fills member 2 in "Music", and Notes' window 21 joins "Music".
        #expect(
            effects == [
                .restore(
                    window: WindowKey(rawValue: 4), binding: LiveBinding(pid: 501, processStart: 6_000, windowID: 12),
                    frame: notesFrame),
                .park(
                    window: WindowKey(rawValue: 3), binding: LiveBinding(pid: 501, processStart: 6_000, windowID: 11),
                    position: parkPoint),
                .announce("com.apple.Terminal → Workspace 1 (hidden), com.apple.Terminal → Music"),
            ])
        #expect(state.bootSession == otherBoot)
        #expect(state.workspaces.map(\.id) == [WorkspaceID(rawValue: 1), WorkspaceID(rawValue: 2)])
        #expect(state.workspaces.map(\.number) == [1, 2])
        #expect(state.workspaces.map(\.name) == ["Workspace 1", "Music"])
        #expect(
            state.workspaces.map { $0.arrangements[configuration]?.zoneLayout }
                == before.workspaces.map { $0.arrangements[configuration]?.zoneLayout })
        #expect(state.desk == before.desk)

        #expect(Set(state.windows.keys) == [WindowKey(rawValue: 3), WindowKey(rawValue: 4), WindowKey(rawValue: 5)])
        #expect(state.windows[WindowKey(rawValue: 3)]?.binding.windowID == 11)
        #expect(state.windows[WindowKey(rawValue: 3)]?.visibility == .parked(lastShown: terminalFrame))
        #expect(state.workspaces[0].members.mapValues(\.window) == [MemberID(rawValue: 1): WindowKey(rawValue: 3)])
        #expect(state.workspaces[0].lastFocused == nil)
        #expect(
            state.workspaces[1].members.mapValues(\.window) == [
                MemberID(rawValue: 2): WindowKey(rawValue: 4), MemberID(rawValue: 3): WindowKey(rawValue: 5),
            ])
        // Each record's place is filled: its placement is its member's again.
        #expect(state.waitingPlaces.isEmpty)
        #expect(
            state.workspaces[0].arrangements[configuration]?.placements
                == before.workspaces[0].arrangements[configuration]?.placements)
        let musicMember = MemberID(rawValue: 2)
        #expect(
            state.workspaces[1].arrangements[configuration]?.placements[musicMember]
                == before.workspaces[1].arrangements[configuration]?.placements[musicMember])
        #expect(state.workspaces.allSatisfy { $0.arrangements[configuration]?.remembered.isEmpty == true })
    }

    // MARK: Damaged and quit states

    @Test func `a launch with a workspace whose saved variants are empty takes a window that joins it`() {
        var before = Fixtures.launchedState()
        before.workspaces[0].variants = []

        let (state, _) = relaunch(before, apps: [terminal([Fixtures.window(11, terminalFrame, title: "~")])])

        expectInvariantsHold(state)
        let workspace = state.workspaces[0]
        #expect(workspace.variants.map(\.name) == ["Variant 1"])
        #expect(workspace.activeVariant == 0)
        #expect(workspace.members.count == 1)
        #expect(state.windows.count == 1)
    }

    @Test
    func
        `a launch with a workspace whose saved variants are empty and no entry for it starts it on its default variant`()
    {
        var before = Fixtures.launchedState()
        before.workspaces[0].variants = []

        let (state, _) = relaunch(before, apps: [])

        expectInvariantsHold(state)
        let workspace = state.workspaces[0]
        #expect(workspace.variants.map(\.name) == ["Variant 1"])
        #expect(workspace.activeVariant == 0)
        #expect(workspace.arrangements[state.currentConfiguration]?.zoneLayout != nil)
    }

    @Test
    func
        `a relaunch with a workspace saved with no variants places its re-matched members when settings has no entry for it`()
        throws
    {
        var before = try persisted()
        before.workspaces[0].variants = []

        let (state, _) = relaunch(
            before,
            apps: [
                terminal(
                    [Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(12, notesFrame, title: "vim")])
            ])

        expectInvariantsHold(state)
        let workspace = state.workspaces[0]
        #expect(
            workspace.members.keys.sorted(by: { $0.rawValue < $1.rawValue })
                == [MemberID(rawValue: 1), MemberID(rawValue: 2)])
        let placements = try #require(workspace.arrangements[state.currentConfiguration]?.placements)
        #expect(workspace.members.keys.allSatisfy { placements[$0] != nil })
    }

    @Test
    func
        `a relaunch with a workspace saved with no variants places its re-matched members when settings has its default variant`()
        throws
    {
        var before = try persisted()
        let definitions = before.variantDefinitions
        before.workspaces[0].variants = []

        let (state, _) = relaunch(
            before,
            apps: [
                terminal(
                    [Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(12, notesFrame, title: "vim")])
            ],
            variants: definitions)

        expectInvariantsHold(state)
        let workspace = state.workspaces[0]
        #expect(workspace.variants.map(\.name) == ["Variant 1"])
        #expect(workspace.activeVariant == 0)
        let placements = try #require(workspace.arrangements[state.currentConfiguration]?.placements)
        #expect(workspace.members.keys.allSatisfy { placements[$0] != nil })
    }

    /// Two workspaces on the main display, both with live members: 1 shown
    /// with Terminal's windows 11 and 12, 2 hidden with Chat's window 31
    /// parked.
    private func onWorkspace1WithHiddenWorkspace2() throws -> WorkspaceState {
        var state = try onWorkspace2()
        _ = state.handle(.switchTo(WorkspaceID(rawValue: 1)))
        return state
    }

    /// The relaunch observation of `before`: Terminal's windows where the
    /// shown workspace 1 keeps them, Chat's window at the park point.
    private func relaunchingBothWorkspaces(
        _ before: WorkspaceState, variants: [Int: [VariantDefinition]] = [:]
    ) -> (state: WorkspaceState, effects: [Effect]) {
        let rightHalf = Frame(x: 756, y: 33, width: 756, height: 949)
        return relaunch(
            before,
            apps: [
                terminal([
                    Fixtures.window(11, rightHalf, title: "~"), Fixtures.window(12, notesFrame, title: "vim"),
                ]),
                chat([Fixtures.window(31, atParkPoint(chatFrame), title: "General")]),
            ],
            variants: variants)
    }

    @Test
    func
        `a relaunch of a hidden workspace saved with no variants keeps its windows parked when settings has no entry for it`()
        throws
    {
        var before = try onWorkspace1WithHiddenWorkspace2()
        before.workspaces[1].variants = []

        let (state, effects) = relaunchingBothWorkspaces(before)

        expectInvariantsHold(state)
        let hidden = state.workspaces[1]
        let placements = try #require(hidden.arrangements[state.currentConfiguration]?.placements)
        #expect(hidden.members.keys.allSatisfy { placements[$0] != nil })
        #expect(state.desk.shown[main] == WorkspaceID(rawValue: 1))
        #expect(state.desk.shown.values.contains(WorkspaceID(rawValue: 2)) == false)
        let parked = hidden.members.values.map(\.window)
        let staysParked: (WindowKey) -> Bool = { key in
            guard let window = state.windows[key] else { return false }
            guard case .parked = window.visibility else { return false }
            return true
        }
        #expect(parked.allSatisfy(staysParked))
        #expect(effects == [])
        #expect(
            !effects.contains { effect in
                switch effect {
                case .restore(let key, _, _), .focus(let key, _): parked.contains(key)
                default: false
                }
            })
    }

    @Test
    func
        `a relaunch of a hidden workspace saved with no variants keeps its windows parked when settings has its default variant`()
        throws
    {
        var before = try onWorkspace1WithHiddenWorkspace2()
        let definitions = before.variantDefinitions
        before.workspaces[1].variants = []

        let (state, effects) = relaunchingBothWorkspaces(before, variants: definitions)

        expectInvariantsHold(state)
        let hidden = state.workspaces[1]
        #expect(hidden.variants.map(\.name) == ["Variant 1"])
        #expect(hidden.activeVariant == 0)
        let placements = try #require(hidden.arrangements[state.currentConfiguration]?.placements)
        #expect(hidden.members.keys.allSatisfy { placements[$0] != nil })
        #expect(state.desk.shown[main] == WorkspaceID(rawValue: 1))
        #expect(state.desk.shown.values.contains(WorkspaceID(rawValue: 2)) == false)
        let parked = hidden.members.values.map(\.window)
        let staysParked: (WindowKey) -> Bool = { key in
            guard let window = state.windows[key] else { return false }
            guard case .parked = window.visibility else { return false }
            return true
        }
        #expect(parked.allSatisfy(staysParked))
        #expect(effects == [])
        #expect(
            !effects.contains { effect in
                switch effect {
                case .restore(let key, _, _), .focus(let key, _): parked.contains(key)
                default: false
                }
            })
    }

    /// `relaunchingBothWorkspaces(_:variants:)` after a quit: `quit` puts
    /// every parked window back on screen, so Chat's window 31 is listed at
    /// its last shown frame and the state the quit writes is the one
    /// relaunched.
    private func relaunchingBothWorkspacesAfterQuit(
        _ before: WorkspaceState, variants: [Int: [VariantDefinition]] = [:]
    ) -> (state: WorkspaceState, effects: [Effect]) {
        var before = before
        _ = before.handle(.quit(at: Fixtures.savedAt))
        let rightHalf = Frame(x: 756, y: 33, width: 756, height: 949)
        return relaunch(
            before,
            apps: [
                terminal([
                    Fixtures.window(11, rightHalf, title: "~"), Fixtures.window(12, notesFrame, title: "vim"),
                ]),
                chat([Fixtures.window(31, chatFrame, title: "General")]),
            ],
            variants: variants)
    }

    @Test
    func
        `after a quit a hidden workspace saved with no variants is parked again on relaunch when settings has no entry for it`()
        throws
    {
        var before = try onWorkspace1WithHiddenWorkspace2()
        before.workspaces[1].variants = []

        var (state, effects) = relaunchingBothWorkspacesAfterQuit(before)

        expectInvariantsHold(state)
        #expect(state.desk.shown[main] == WorkspaceID(rawValue: 1))
        #expect(state.desk.shown.values.contains(WorkspaceID(rawValue: 2)) == false)
        let hidden = state.workspaces[1]
        let member = try #require(hidden.members.values.first { $0.window == WindowKey(rawValue: 3) })
        #expect(
            hidden.arrangements[state.currentConfiguration]?.placements
                == [member.id: .free(frame: chatFrame, display: main)])
        // Window 31 was back on screen at the quit; the launch parks it there
        // and moves nothing else.
        #expect(
            effects == [
                .park(
                    window: WindowKey(rawValue: 3), binding: LiveBinding(pid: 503, processStart: 5_030, windowID: 31),
                    position: parkPoint)
            ])
        #expect(state.windows[WindowKey(rawValue: 3)]?.visibility == .parked(lastShown: chatFrame))

        let switching = state.handle(.switchTo(WorkspaceID(rawValue: 2)))

        expectInvariantsHold(state)
        #expect(
            switching.contains(
                .restore(
                    window: WindowKey(rawValue: 3), binding: LiveBinding(pid: 503, processStart: 5_030, windowID: 31),
                    frame: chatFrame)))
    }

    @Test
    func
        `after a quit a hidden workspace saved with no variants is parked again on relaunch when settings has its default variant`()
        throws
    {
        var before = try onWorkspace1WithHiddenWorkspace2()
        let definitions = before.variantDefinitions
        before.workspaces[1].variants = []

        var (state, effects) = relaunchingBothWorkspacesAfterQuit(before, variants: definitions)

        expectInvariantsHold(state)
        #expect(state.desk.shown[main] == WorkspaceID(rawValue: 1))
        #expect(state.desk.shown.values.contains(WorkspaceID(rawValue: 2)) == false)
        let hidden = state.workspaces[1]
        #expect(hidden.variants.map(\.name) == ["Variant 1"])
        #expect(hidden.activeVariant == 0)
        let member = try #require(hidden.members.values.first { $0.window == WindowKey(rawValue: 3) })
        #expect(
            hidden.arrangements[state.currentConfiguration]?.placements
                == [member.id: .free(frame: chatFrame, display: main)])
        #expect(
            effects == [
                .park(
                    window: WindowKey(rawValue: 3), binding: LiveBinding(pid: 503, processStart: 5_030, windowID: 31),
                    position: parkPoint)
            ])
        #expect(state.windows[WindowKey(rawValue: 3)]?.visibility == .parked(lastShown: chatFrame))

        let switching = state.handle(.switchTo(WorkspaceID(rawValue: 2)))

        expectInvariantsHold(state)
        #expect(
            switching.contains(
                .restore(
                    window: WindowKey(rawValue: 3), binding: LiveBinding(pid: 503, processStart: 5_030, windowID: 31),
                    frame: chatFrame)))
    }

    // MARK: Build mode

    /// The two-display desk being built on the AW2724HF, relaunched in the
    /// same boot on `displays` with both windows where they were.
    private func relaunchBuildingOnTheExternal(
        on displays: [Display], buildDisplay: DisplayID? = Fixtures.externalID
    ) -> WorkspaceState {
        var persisted = TwoDisplayDesk.focusedOnTheExternal()
        _ = persisted.handle(.setBuildMode(true))
        expectInvariantsHold(persisted)
        persisted.desk.buildDisplay = buildDisplay
        var state = WorkspaceState()
        _ = state.handle(
            .launched(
                persisted: persisted,
                observation: Fixtures.observation(displays: displays, apps: TwoDisplayDesk.apps),
                bootSession: Fixtures.bootSession))
        expectInvariantsHold(state)
        return state
    }

    @Test func `a relaunch resumes building on the build display when it is connected`() {
        let state = relaunchBuildingOnTheExternal(on: Fixtures.arrangementA)

        #expect(state.desk.view == .building)
        #expect(state.desk.buildDisplay == Fixtures.externalID)
    }

    @Test func `a relaunch of a building desk saved with no build display ends build mode`() {
        let state = relaunchBuildingOnTheExternal(on: Fixtures.arrangementA, buildDisplay: nil)

        #expect(state.desk.view == .normal)
        #expect(state.desk.buildDisplay == nil)
    }

    @Test func `a relaunch with the build display gone ends build mode`() {
        let state = relaunchBuildingOnTheExternal(on: [Fixtures.arrangementA[0]])

        #expect(state.desk.view == .normal)
        #expect(state.desk.buildDisplay == nil)
    }

    @Test(arguments: [DeskView.normal, .showingAll])
    func `a relaunch of a desk saved with a build display outside build mode clears it`(view: DeskView) {
        var persisted = TwoDisplayDesk.focusedOnTheExternal()
        persisted.desk.view = view
        persisted.desk.buildDisplay = Fixtures.externalID
        var state = WorkspaceState()
        _ = state.handle(
            .launched(
                persisted: persisted,
                observation: Fixtures.observation(displays: Fixtures.arrangementA, apps: TwoDisplayDesk.apps),
                bootSession: Fixtures.bootSession))

        expectInvariantsHold(state)
        #expect(state.desk.view == .normal)
        #expect(state.desk.buildDisplay == nil)
    }

    @Test func `a persisted state without its active workspace launches as a first launch`() throws {
        var before = try persisted()
        before.workspaces = []
        let apps = [terminal([Fixtures.window(11, terminalFrame, title: "~")])]

        let (state, _) = relaunch(before, apps: apps)

        expectInvariantsHold(state)
        #expect(state == Fixtures.launchedState(apps: apps))
    }

    @Test func `quit sets the clean-shutdown flag and keeps everything else`() throws {
        let before = try persisted()
        var state = before

        let effects = state.handle(.quit(at: Fixtures.savedAt))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.cleanShutdown)
        state.cleanShutdown = false
        #expect(state == before)
    }

    @Test
    func `quit restores every parked window to its last shown frame, sets the clean-shutdown flag and keeps the desk`()
        throws
    {
        var state = try persisted()
        _ = state.handle(.newWorkspace)
        let desk = state.desk

        let effects = state.handle(.quit(at: Fixtures.savedAt))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .restore(
                    window: WindowKey(rawValue: 1), binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 11),
                    frame: terminalFrame),
                .restore(
                    window: WindowKey(rawValue: 2), binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 12),
                    frame: notesFrame),
            ])
        #expect(state.cleanShutdown)
        #expect(state.desk == desk)
        #expect(
            state.windows.mapValues(\.visibility) == [
                WindowKey(rawValue: 1): .shown(frame: terminalFrame), WindowKey(rawValue: 2): .shown(frame: notesFrame),
            ])
    }

    @Test func `quit before the first launch changes nothing`() {
        var state = WorkspaceState()

        let effects = state.handle(.quit(at: Fixtures.savedAt))

        #expect(effects == [])
        #expect(state == WorkspaceState())
    }
}
