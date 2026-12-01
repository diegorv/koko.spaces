import CoreGraphics
import KokoCore
import Testing

/// App rules: a new window of a ruled app joins the rule's workspace instead
/// of the one shown where it opened, without switching any display; with a
/// switch rule the desk follows it there.
struct AppRulesTests {
    private let macBook = Fixtures.macBookID
    private let external = Fixtures.externalID
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let workspace2 = WorkspaceID(rawValue: 2)
    private let workspace3 = WorkspaceID(rawValue: 3)
    private let workspace4 = WorkspaceID(rawValue: 4)

    private let chrome = BundleID(rawValue: "com.google.Chrome")
    private let spotify = BundleID(rawValue: "com.spotify.client")

    private let terminalFrame = Frame(x: 40, y: 60, width: 600, height: 400)
    private let notesFrame = Frame(x: -142, y: -950, width: 960, height: 630)
    /// On the MacBook.
    private let chromeFrame = Frame(x: 200, y: 100, width: 800, height: 500)
    /// On the AW2724HF.
    private let chromeOnTheExternal = Frame(x: 100, y: -900, width: 800, height: 500)
    /// On the MacBook.
    private let spotifyFrame = Frame(x: 300, y: 200, width: 700, height: 500)

    private let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    private let notes21 = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)

    private var macBookDisplay: Display { Fixtures.arrangementA[0] }
    private var externalDisplay: Display { Fixtures.arrangementA[1] }

    private func chrome(_ windowID: UInt32) -> LiveBinding {
        LiveBinding(pid: 601, processStart: 6_010, windowID: windowID)
    }

    private func spotify(_ windowID: UInt32) -> LiveBinding {
        LiveBinding(pid: 701, processStart: 7_010, windowID: windowID)
    }

    private var terminal: ObservedApp { Fixtures.app(pid: 501, windows: [Fixtures.window(11, terminalFrame)]) }

    private var notes: ObservedApp {
        Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, notesFrame)])
    }

    private func chromeApp(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 601, bundleID: chrome.rawValue, windows: windows)
    }

    private func spotifyApp(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 701, bundleID: spotify.rawValue, windows: windows)
    }

    private func rule(_ app: BundleID, to workspace: Int, switch: Bool = false) -> AppRule {
        AppRule(app: app, workspace: workspace, switch: `switch`)
    }

    private func setRules(_ state: inout WorkspaceState, _ rules: [AppRule], preferred: [Int: DisplayID] = [:]) {
        #expect(state.handle(.appRulesChanged(rules: rules)) == [])
        if !preferred.isEmpty { state.prefer(preferred) }
        expectInvariantsHold(state)
    }

    private func observe(
        _ state: inout WorkspaceState, _ apps: [ObservedApp], displays: [Display] = Fixtures.arrangementA,
        isLeftMouseDown: Bool = false
    ) -> [Effect] {
        var observation = Fixtures.observation(displays: displays, apps: apps)
        observation.isLeftMouseDown = isLeftMouseDown
        let effects = state.handle(.observed(observation))
        expectInvariantsHold(state)
        return effects
    }

    private func key(of windowID: UInt32, in state: WorkspaceState) throws -> WindowKey {
        try #require(state.windows.values.first { $0.binding.windowID == windowID }?.key)
    }

    private func owner(of key: WindowKey, in state: WorkspaceState) -> WorkspaceID? {
        state.workspaces.first { $0.members.values.contains { $0.window == key } }?.id
    }

    private func placement(of key: WindowKey, in state: WorkspaceState) -> Placement? {
        guard let workspace = state.workspaces.first(where: { $0.members.values.contains { $0.window == key } }),
            let member = workspace.members.values.first(where: { $0.window == key })
        else { return nil }
        return workspace.arrangements[state.currentConfiguration]?.placements[member.id]
    }

    private func shownFrame(of key: WindowKey, in state: WorkspaceState) throws -> Frame {
        guard case .shown(let frame)? = state.windows[key]?.visibility else {
            Issue.record("window \(key.rawValue) is not shown")
            throw CancellationError()
        }
        return frame
    }

    private func parkPoint(on display: Display, app: String, width: Double) -> CGPoint {
        TwoDisplayDesk.parkPoint(on: display, app: app, width: width)
    }

    /// Ends the name prompt and build mode a `newWorkspace` opened.
    private func endPromptAndBuildMode(_ state: inout WorkspaceState) {
        if let prompt = state.namePrompt { _ = state.handle(.rename(prompt, to: "")) }
        _ = state.handle(.setBuildMode(false))
    }

    /// Arrangement A: Workspace 1 on the MacBook with Terminal's window 11
    /// (key 1), Workspace 3 on the AW2724HF with Notes' window 21 (key 2),
    /// and Workspace 2, empty and hidden; with `withWorkspace4`, an empty,
    /// hidden Workspace 4 too. The MacBook is the focused display unless
    /// `focusedOnTheExternal`.
    private func desk(focusedOnTheExternal: Bool = false, withWorkspace4: Bool = false) -> WorkspaceState {
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA, apps: [terminal])
        TwoDisplayDesk.focus(external, in: &state)
        _ = state.handle(.newWorkspace)
        endPromptAndBuildMode(&state)
        _ = observe(&state, [terminal, notes])
        if withWorkspace4 {
            TwoDisplayDesk.focus(macBook, in: &state)
            _ = state.handle(.newWorkspace)
            endPromptAndBuildMode(&state)
            _ = state.handle(.switchTo(workspace1))
        }
        TwoDisplayDesk.focus(focusedOnTheExternal ? external : macBook, in: &state)
        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace3])
        return state
    }

    // MARK: The ruled workspace is hidden

    @Test(arguments: [false, true])
    func `a ruled window opening for a hidden workspace joins it parked, no display switching and nothing focused`(
        prefersTheExternal: Bool
    ) throws {
        var state = desk()
        setRules(&state, [rule(chrome, to: 2)], preferred: prefersTheExternal ? [2: external] : [:])
        let before = state.desk
        let focusedWindow = state.focusedWindow

        let effects = observe(&state, [terminal, notes, chromeApp([Fixtures.window(31, chromeFrame)])])

        let chromeKey = try key(of: 31, in: state)
        #expect(owner(of: chromeKey, in: state) == workspace2)
        #expect(placement(of: chromeKey, in: state) == .free(frame: chromeFrame, display: macBook))
        #expect(state.windows[chromeKey]?.visibility == .parked(lastShown: chromeFrame))
        #expect(
            effects == [
                .park(
                    window: chromeKey, binding: chrome(31),
                    position: parkPoint(on: macBookDisplay, app: chrome.rawValue, width: 800)),
                .announce("com.google.Chrome opened in Workspace 2 (hidden)"),
            ])
        #expect(state.desk == before)
        #expect(state.focusedDisplay == macBook)
        #expect(state.focusedWindow == focusedWindow)
        #expect(state.workspaces.first { $0.id == workspace2 }?.lastFocused == nil)
    }

    @Test func `the announce names the app by its name`() throws {
        var state = desk()
        setRules(&state, [rule(chrome, to: 2)])
        let named = Fixtures.app(
            pid: 601, bundleID: chrome.rawValue, windows: [Fixtures.window(31, chromeFrame)], name: "Google Chrome")

        let effects = observe(&state, [terminal, notes, named])

        #expect(effects.last == .announce("Google Chrome opened in Workspace 2 (hidden)"))
    }

    @Test
    func
        `a switch rule's window opening on the focused MacBook shows its hidden workspace there and takes the keyboard`()
        throws
    {
        var state = desk()
        setRules(&state, [rule(chrome, to: 2, switch: true)])

        let effects = observe(&state, [terminal, notes, chromeApp([Fixtures.window(31, chromeFrame)])])

        let chromeKey = try key(of: 31, in: state)
        #expect(owner(of: chromeKey, in: state) == workspace2)
        #expect(state.desk.shown == [macBook: workspace2, external: workspace3])
        #expect(state.desk.previous[macBook] == workspace1)
        #expect(state.windows[chromeKey]?.visibility == .shown(frame: chromeFrame))
        #expect(
            effects == [
                .park(
                    window: WindowKey(rawValue: 1), binding: terminal11,
                    position: parkPoint(on: macBookDisplay, app: "com.apple.Terminal", width: 600)),
                .focus(window: chromeKey, binding: chrome(31)),
            ])
        #expect(state.focusedDisplay == macBook)
        _ = state.handle(.switchToPrevious)
        #expect(state.desk.shown[macBook] == workspace1)
    }

    @Test
    func `with the keyboard on the AW2724HF, a switch rule's window opening on the MacBook shows its workspace there`()
        throws
    {
        var state = desk(focusedOnTheExternal: true)
        setRules(&state, [rule(chrome, to: 2, switch: true)])

        let effects = observe(&state, [terminal, notes, chromeApp([Fixtures.window(31, chromeFrame)])])

        let chromeKey = try key(of: 31, in: state)
        let shown = try shownFrame(of: chromeKey, in: state)
        #expect(externalDisplay.visibleFrame.rect.contains(shown.rect))
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        #expect(state.desk.previous[external] == workspace3)
        #expect(
            effects == [
                .restore(window: chromeKey, binding: chrome(31), frame: shown),
                .park(
                    window: WindowKey(rawValue: 2), binding: notes21,
                    position: parkPoint(on: externalDisplay, app: "com.apple.Notes", width: 960)),
                .focus(window: chromeKey, binding: chrome(31)),
            ])
        #expect(state.focusedDisplay == external)
    }

    @Test
    func
        `in arrangement B a switch rule's window opening on the MacBook shows its hidden workspace on the focused AW2724HF`()
        throws
    {
        let aw = Fixtures.arrangementB[0]
        let macBookFrame = Frame(x: 400, y: 1200, width: 800, height: 500)
        var state = Fixtures.launchedState(displays: Fixtures.arrangementB, apps: [terminal])
        _ = state.handle(.newWorkspace)
        endPromptAndBuildMode(&state)
        _ = state.handle(.switchTo(workspace1))
        #expect(state.desk.shown == [external: workspace1, macBook: workspace2])
        #expect(state.focusedDisplay == external)
        setRules(&state, [rule(chrome, to: 3, switch: true)])

        let effects = observe(
            &state, [terminal, chromeApp([Fixtures.window(31, macBookFrame)])], displays: Fixtures.arrangementB)

        let chromeKey = try key(of: 31, in: state)
        let shown = try shownFrame(of: chromeKey, in: state)
        #expect(aw.visibleFrame.rect.contains(shown.rect))
        #expect(state.desk.shown == [external: workspace3, macBook: workspace2])
        #expect(
            effects == [
                .restore(window: chromeKey, binding: chrome(31), frame: shown),
                .park(
                    window: WindowKey(rawValue: 1), binding: terminal11,
                    position: ParkingGeometry.parkPoint(
                        in: aw.visibleFrame, of: aw.frame,
                        corner: ParkingGeometry.corner(for: aw.frame, among: Fixtures.arrangementB.map(\.frame)),
                        app: BundleID(rawValue: "com.apple.Terminal"), width: 600)),
                .focus(window: chromeKey, binding: chrome(31)),
            ])
        #expect(state.focusedDisplay == external)
    }

    @Test
    func
        `for a switch rule a hidden workspace's connected preferred display shows it, the focused MacBook keeping its own`()
        throws
    {
        var state = desk()
        setRules(&state, [rule(chrome, to: 2, switch: true)], preferred: [2: external])

        let effects = observe(&state, [terminal, notes, chromeApp([Fixtures.window(31, chromeFrame)])])

        let chromeKey = try key(of: 31, in: state)
        let shown = try shownFrame(of: chromeKey, in: state)
        #expect(externalDisplay.visibleFrame.rect.contains(shown.rect))
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        #expect(
            effects == [
                .restore(window: chromeKey, binding: chrome(31), frame: shown),
                .park(
                    window: WindowKey(rawValue: 2), binding: notes21,
                    position: parkPoint(on: externalDisplay, app: "com.apple.Notes", width: 960)),
                .focus(window: chromeKey, binding: chrome(31)),
            ])
        #expect(state.focusedDisplay == external)
    }

    @Test
    func
        `for a switch rule a preferred display that is not connected is ignored: the focused display shows the workspace`()
        throws
    {
        let external = Fixtures.lidClosed[0]
        var state = Fixtures.launchedState(displays: Fixtures.lidClosed, apps: [terminal])
        _ = state.handle(.newWorkspace)
        endPromptAndBuildMode(&state)
        _ = state.handle(.switchTo(workspace1))
        #expect(state.desk.shown == [external.id: workspace1])
        setRules(&state, [rule(chrome, to: 2, switch: true)], preferred: [2: macBook])

        let effects = observe(
            &state, [terminal, chromeApp([Fixtures.window(31, chromeFrame)])], displays: Fixtures.lidClosed)

        let chromeKey = try key(of: 31, in: state)
        #expect(state.desk.shown == [external.id: workspace2])
        #expect(state.windows[chromeKey]?.visibility == .shown(frame: chromeFrame))
        #expect(effects.last == .focus(window: chromeKey, binding: chrome(31)))
        #expect(state.focusedDisplay == external.id)
    }

    // MARK: The ruled workspace is shown

    @Test(arguments: [false, true])
    func `a ruled window opening on the MacBook moves to the AW2724HF that shows its workspace, the keyboard staying`(
        prefersTheMacBook: Bool
    ) throws {
        var state = TwoDisplayDesk.launched()
        TwoDisplayDesk.focus(macBook, in: &state)
        setRules(&state, [rule(chrome, to: 2)], preferred: prefersTheMacBook ? [2: macBook] : [:])
        let desk = state.desk
        let focusedWindow = state.focusedWindow

        let effects = observe(&state, TwoDisplayDesk.apps + [chromeApp([Fixtures.window(31, chromeFrame)])])

        let chromeKey = try key(of: 31, in: state)
        let shown = try shownFrame(of: chromeKey, in: state)
        #expect(owner(of: chromeKey, in: state) == workspace2)
        #expect(externalDisplay.visibleFrame.rect.contains(shown.rect))
        #expect(state.windows[chromeKey]?.display == external)
        #expect(state.desk == desk)
        #expect(
            effects == [
                .restore(window: chromeKey, binding: chrome(31), frame: shown),
                .announce("com.google.Chrome opened in Workspace 2"),
            ])
        #expect(state.focusedDisplay == macBook)
        #expect(state.focusedWindow == focusedWindow)
    }

    @Test(arguments: [false, true])
    func
        `a switch rule's window opening on the MacBook moves to the AW2724HF that shows its workspace and takes the keyboard`(
            prefersTheMacBook: Bool
        ) throws
    {
        var state = TwoDisplayDesk.launched()
        TwoDisplayDesk.focus(macBook, in: &state)
        setRules(&state, [rule(chrome, to: 2, switch: true)], preferred: prefersTheMacBook ? [2: macBook] : [:])
        let desk = state.desk

        let effects = observe(&state, TwoDisplayDesk.apps + [chromeApp([Fixtures.window(31, chromeFrame)])])

        let chromeKey = try key(of: 31, in: state)
        let shown = try shownFrame(of: chromeKey, in: state)
        #expect(owner(of: chromeKey, in: state) == workspace2)
        #expect(externalDisplay.visibleFrame.rect.contains(shown.rect))
        guard case .free? = placement(of: chromeKey, in: state) else {
            Issue.record("Chrome's window is not placed free")
            return
        }
        #expect(state.desk == desk)
        #expect(
            effects == [
                .restore(window: chromeKey, binding: chrome(31), frame: shown),
                .focus(window: chromeKey, binding: chrome(31)),
            ])
        #expect(state.focusedDisplay == external)
    }

    // MARK: No rule applies

    @Test(arguments: [
        ("com.google.Chrome", [AppRule(app: BundleID(rawValue: "com.google.Chrome"), workspace: 2)], true),
        ("com.spotify.client", [AppRule(app: BundleID(rawValue: "com.google.Chrome"), workspace: 2)], false),
        ("com.google.Chrome", [AppRule(app: BundleID(rawValue: "com.google.Chrome"), workspace: 7)], false),
        ("", [AppRule(app: BundleID(rawValue: ""), workspace: 2)], false),
    ])
    func
        `a window shown where it opened, of an app with no rule, ruled to a missing number or with no bundle id joins where it opened`(
            bundleID: String, rules: [AppRule], opensOnTheExternal: Bool
        )
    {
        var withoutRules = TwoDisplayDesk.launched()
        TwoDisplayDesk.focus(macBook, in: &withoutRules)
        var state = withoutRules
        setRules(&state, rules)
        let window = Fixtures.window(31, opensOnTheExternal ? chromeOnTheExternal : chromeFrame)
        let apps = TwoDisplayDesk.apps + [Fixtures.app(pid: 601, bundleID: bundleID, windows: [window])]

        let expected = observe(&withoutRules, apps)
        let effects = observe(&state, apps)

        #expect(effects == [])
        #expect(expected == [])
        #expect(state.windows.count == 3)
        state.appRules = []
        #expect(state == withoutRules)
    }

    @Test func `no rule applies at a first launch: the rules come after it`() throws {
        var state = WorkspaceState()
        #expect(state.handle(.appRulesChanged(rules: [rule(chrome, to: 2)])) == [])
        state.prefer([2: external])

        _ = state.handle(
            Fixtures.firstLaunch(
                displays: Fixtures.arrangementA, apps: [terminal, chromeApp([Fixtures.window(31, chromeFrame)])]))

        expectInvariantsHold(state)
        #expect(state.appRules == [])
        #expect(state.displayProfiles == [])
        #expect(owner(of: try key(of: 31, in: state), in: state) == workspace1)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
    }

    @Test func `no rule applies at a relaunch, whose new windows join where they opened, and the rules are cleared`()
        throws
    {
        var persisted = desk()
        setRules(&persisted, [rule(chrome, to: 2)])
        var state = WorkspaceState()

        let effects = state.handle(
            .launched(
                persisted: persisted,
                observation: Fixtures.observation(
                    displays: Fixtures.arrangementA,
                    apps: [terminal, notes, chromeApp([Fixtures.window(31, chromeFrame)])]),
                bootSession: Fixtures.bootSession))

        expectInvariantsHold(state)
        let chromeKey = try key(of: 31, in: state)
        #expect(owner(of: chromeKey, in: state) == workspace1)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace3])
        #expect(!effects.contains { $0.window == chromeKey })
        #expect(state.appRules == [])
    }

    // MARK: Seats

    /// `desk()` with Chrome seated in zone 1 of Workspace 2's Halves: a
    /// Chrome window put there with `koko zone --seat` while the AW2724HF
    /// showed Workspace 2, then closed. Returns that zone.
    private func deskSeatingChrome(withWorkspace4: Bool = false) throws -> (WorkspaceState, ZoneID) {
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA, apps: [terminal])
        _ = observe(&state, [terminal, chromeApp([Fixtures.window(30, chromeOnTheExternal)])])
        _ = state.handle(.activated(pid: 601, focusedWindow: 30))
        _ = state.handle(.putFrontWindowInZone(1, seats: true))
        _ = observe(&state, [terminal])
        let configuration = state.currentConfiguration
        let arrangement = try #require(
            state.workspaces.first { $0.id == workspace2 }?.arrangements[configuration])
        let zone = try #require(arrangement.zoneLayout?.zones.first?.id)
        #expect(arrangement.seats[zone] == [chrome])
        TwoDisplayDesk.focus(external, in: &state)
        _ = state.handle(.newWorkspace)
        endPromptAndBuildMode(&state)
        _ = observe(&state, [terminal, notes])
        if withWorkspace4 {
            TwoDisplayDesk.focus(macBook, in: &state)
            _ = state.handle(.newWorkspace)
            endPromptAndBuildMode(&state)
            _ = state.handle(.switchTo(workspace1))
        }
        TwoDisplayDesk.focus(macBook, in: &state)
        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace3])
        return (state, zone)
    }

    @Test
    func `a switch rule's window goes to its app's seat in the workspace it joins, restored once after the switch`()
        throws
    {
        var (state, zone) = try deskSeatingChrome()
        setRules(&state, [rule(chrome, to: 2, switch: true)])

        let effects = observe(&state, [terminal, notes, chromeApp([Fixtures.window(31, chromeFrame)])])

        let chromeKey = try key(of: 31, in: state)
        let leftHalf = Frame(x: 0, y: 33, width: 735, height: 857)
        #expect(state.desk.shown[macBook] == workspace2)
        #expect(placement(of: chromeKey, in: state) == .zone(id: zone, display: macBook))
        #expect(
            effects.filter { $0.window == chromeKey && $0.isRestore } == [
                .restore(window: chromeKey, binding: chrome(31), frame: leftHalf)
            ])
        #expect(effects.last == .focus(window: chromeKey, binding: chrome(31)))
        #expect(state.windows[chromeKey]?.visibility == .shown(frame: leftHalf))
    }

    @Test
    func
        `two switch-rule windows opening in one observation where the rule's workspace will show take their places in its accordion seat, the last one focused`()
        throws
    {
        var (state, zone) = try deskSeatingChrome()
        let index = try #require(state.workspaces.firstIndex { $0.id == workspace2 })
        let zones = try #require(state.workspaces[index].arrangements[state.currentConfiguration]?.zoneLayout).zones
        let zoneIndex = try #require(zones.firstIndex { $0.id == zone })
        state.workspaces[index].arrangements[state.currentConfiguration]?.zoneLayout?.zones[zoneIndex].accordion =
            .vertical
        setRules(&state, [rule(chrome, to: 2, switch: true)])

        let effects = observe(
            &state,
            [
                terminal, notes,
                chromeApp([
                    Fixtures.window(31, chromeFrame),
                    Fixtures.window(32, Frame(x: 250, y: 150, width: 800, height: 500)),
                ]),
            ])

        #expect(state.desk.shown[macBook] == workspace2)
        let stacked: [(UInt32, Frame)] = [
            (31, Frame(x: 0, y: 33, width: 735, height: 827)), (32, Frame(x: 0, y: 63, width: 735, height: 827)),
        ]
        for (windowID, frame) in stacked {
            let key = try key(of: windowID, in: state)
            #expect(placement(of: key, in: state) == .zone(id: zone, display: macBook))
            #expect(
                effects.filter { $0.window == key && $0.isRestore } == [
                    .restore(window: key, binding: chrome(windowID), frame: frame)
                ])
            #expect(state.windows[key]?.visibility == .shown(frame: frame))
            #expect(state.windows[key]?.unansweredRestore == frame)
        }
        #expect(effects.last == .focus(window: try key(of: 32, in: state), binding: chrome(32)))
    }

    @Test(arguments: [false, true])
    func `a ruled window whose workspace stays hidden takes its seat and parks`(withASwitchRuleToo: Bool) throws {
        var (state, zone) = try deskSeatingChrome(withWorkspace4: withASwitchRuleToo)
        setRules(&state, [rule(chrome, to: 2)] + (withASwitchRuleToo ? [rule(spotify, to: 4, switch: true)] : []))
        let before = state.desk

        let effects = observe(
            &state,
            [terminal, notes, chromeApp([Fixtures.window(31, chromeFrame)])]
                + (withASwitchRuleToo ? [spotifyApp([Fixtures.window(41, spotifyFrame)])] : []))

        let chromeKey = try key(of: 31, in: state)
        #expect(state.desk.shown[macBook] == (withASwitchRuleToo ? workspace4 : workspace1))
        if !withASwitchRuleToo { #expect(state.desk == before) }
        #expect(owner(of: chromeKey, in: state) == workspace2)
        #expect(placement(of: chromeKey, in: state) == .zone(id: zone, display: macBook))
        #expect(state.windows[chromeKey]?.visibility == .parked(lastShown: chromeFrame))
        #expect(
            effects.filter { $0.window == chromeKey } == [
                .park(
                    window: chromeKey, binding: chrome(31),
                    position: parkPoint(on: macBookDisplay, app: chrome.rawValue, width: 800))
            ])
        #expect(effects.contains(.announce("com.google.Chrome opened in Workspace 2 (hidden)")))
    }

    @Test func `a ruled window goes to its app's seat in the workspace the other display shows, the keyboard staying`()
        throws
    {
        var state = desk()
        let index = try #require(state.workspaces.firstIndex { $0.id == workspace3 })
        let zone = try #require(
            state.workspaces[index].arrangements[state.currentConfiguration]?.zoneLayout?.zones.first?.id)
        state.workspaces[index].arrangements[state.currentConfiguration]?.seats = [zone: [chrome]]
        expectInvariantsHold(state)
        setRules(&state, [rule(chrome, to: 3)])
        let before = state.desk

        let effects = observe(&state, [terminal, notes, chromeApp([Fixtures.window(31, chromeFrame)])])

        let chromeKey = try key(of: 31, in: state)
        let shown = try shownFrame(of: chromeKey, in: state)
        #expect(owner(of: chromeKey, in: state) == workspace3)
        #expect(placement(of: chromeKey, in: state) == .zone(id: zone, display: external))
        #expect(externalDisplay.visibleFrame.rect.contains(shown.rect))
        #expect(
            effects == [
                .restore(window: chromeKey, binding: chrome(31), frame: shown),
                .announce("com.google.Chrome opened in Workspace 3"),
            ])
        #expect(state.desk == before)
        #expect(state.focusedDisplay == macBook)
    }

    /// `desk()` with Chrome seated in zone 1 of Workspace 3, which the
    /// AW2724HF shows and which has no Chrome window. A rule to Workspace 1
    /// is one whose workspace is shown where the window opens.
    @Test(arguments: [2, 1])
    func `an app rule wins over a seat in the workspace the other display shows`(ruledTo number: Int) throws {
        var state = desk()
        let index = try #require(state.workspaces.firstIndex { $0.id == workspace3 })
        let zone = try #require(
            state.workspaces[index].arrangements[state.currentConfiguration]?.zoneLayout?.zones.first?.id)
        state.workspaces[index].arrangements[state.currentConfiguration]?.seats = [zone: [chrome]]
        expectInvariantsHold(state)
        setRules(&state, [rule(chrome, to: number)])

        let effects = observe(&state, [terminal, notes, chromeApp([Fixtures.window(31, chromeFrame)])])

        let chromeKey = try key(of: 31, in: state)
        #expect(!state.workspaces[index].members.values.contains { $0.app == chrome })
        #expect(state.desk.shown == [macBook: workspace1, external: workspace3])
        if number == 2 {
            #expect(owner(of: chromeKey, in: state) == workspace2)
            #expect(state.windows[chromeKey]?.visibility == .parked(lastShown: chromeFrame))
        } else {
            #expect(owner(of: chromeKey, in: state) == workspace1)
            #expect(placement(of: chromeKey, in: state) == .free(frame: chromeFrame, display: macBook))
            #expect(effects == [])
        }
    }

    /// As for any seated newcomer left alone (`seatNewcomer`), the window gets
    /// the zone and is not moved, not even when it comes back.
    @Test func `a ruled window that opens left alone gets its seat's zone and keeps it through its comeback`()
        throws
    {
        var (state, zone) = try deskSeatingChrome()
        setRules(&state, [rule(chrome, to: 2)])

        let effects = observe(
            &state, [terminal, notes, chromeApp([Fixtures.window(31, chromeFrame, isAppHidden: true)])])

        let chromeKey = try key(of: 31, in: state)
        #expect(effects == [])
        #expect(owner(of: chromeKey, in: state) == workspace2)
        #expect(placement(of: chromeKey, in: state) == .zone(id: zone, display: macBook))

        _ = observe(&state, [terminal, notes, chromeApp([Fixtures.window(31, chromeFrame)])])

        #expect(state.desk.shown[macBook] == workspace2)
        #expect(placement(of: chromeKey, in: state) == .zone(id: zone, display: macBook))
    }

    // MARK: Existing windows

    @Test(arguments: ["switch", "send", "crossing", "activation"])
    func `an existing window is never moved by a rule`(action: String) throws {
        var withoutRules = desk()
        _ = observe(&withoutRules, [terminal, notes, chromeApp([Fixtures.window(31, chromeFrame)])])
        var state = withoutRules
        setRules(&state, [rule(chrome, to: 2)])

        func act(_ state: inout WorkspaceState) -> [Effect] {
            switch action {
            case "switch":
                return state.handle(.switchTo(workspace2))
            case "send":
                _ = state.handle(.activated(pid: 601, focusedWindow: 31))
                return state.handle(.sendFrontWindow(toNumber: 3))
            case "crossing":
                return observe(&state, [terminal, notes, chromeApp([Fixtures.window(31, chromeOnTheExternal)])])
            default:
                return state.handle(.activated(pid: 601, focusedWindow: 31))
            }
        }
        let expected = act(&withoutRules)
        let effects = act(&state)

        expectInvariantsHold(state)
        #expect(effects == expected)
        state.appRules = []
        #expect(state == withoutRules)
    }

    // MARK: When no rule switches

    @Test(arguments: ["build mode", "show all", "display change"])
    func `in build mode, during show all and with the displays changing, a ruled window joins where it opened`(
        when: String
    ) throws {
        var state = desk()
        setRules(&state, [rule(chrome, to: 2)])
        var displays = Fixtures.arrangementA
        switch when {
        case "build mode": _ = state.handle(.setBuildMode(true))
        case "show all": _ = state.handle(.showAll)
        default: displays = [macBookDisplay]
        }
        let view = state.desk.view

        _ = observe(&state, [terminal, notes, chromeApp([Fixtures.window(31, chromeFrame)])], displays: displays)

        #expect(owner(of: try key(of: 31, in: state), in: state) == workspace1)
        #expect(state.desk.shown[macBook] == workspace1)
        #expect(state.desk.view == view)
    }

    @Test func `a ruled window rescued onto the main display joins the workspace shown there`() throws {
        var state = desk()
        setRules(&state, [rule(chrome, to: 2)])
        let before = state.desk

        _ = observe(
            &state,
            [terminal, notes, chromeApp([Fixtures.window(31, Frame(x: 9_000, y: 9_000, width: 800, height: 500))])])

        let chromeKey = try key(of: 31, in: state)
        #expect(state.windows[chromeKey]?.display == macBook)
        #expect(owner(of: chromeKey, in: state) == workspace1)
        #expect(state.desk == before)
    }

    @Test func `while the left button is down a ruled window waits, then joins by the rule once it is up`() throws {
        var state = desk()
        setRules(&state, [rule(chrome, to: 2)])
        let apps = [terminal, notes, chromeApp([Fixtures.window(31, chromeFrame)])]

        #expect(observe(&state, apps, isLeftMouseDown: true) == [])
        #expect(state.windows.count == 2)
        #expect(state.desk.shown[macBook] == workspace1)

        _ = observe(&state, apps)
        let chromeKey = try key(of: 31, in: state)
        #expect(owner(of: chromeKey, in: state) == workspace2)
        #expect(state.windows[chromeKey]?.visibility == .parked(lastShown: chromeFrame))
        #expect(state.desk.shown[macBook] == workspace1)
    }

    // MARK: Several at once, left alone

    /// Chrome's rule switches or not; Spotify's does.
    @Test(arguments: [true, false])
    func `of two ruled windows in one observation the last switch rule's decides the switch and the other parks`(
        chromeSwitches: Bool
    ) throws {
        var state = desk(withWorkspace4: true)
        setRules(&state, [rule(chrome, to: 2, switch: chromeSwitches), rule(spotify, to: 4, switch: true)])

        let effects = observe(
            &state,
            [
                terminal, notes, chromeApp([Fixtures.window(31, chromeFrame)]),
                spotifyApp([Fixtures.window(41, spotifyFrame)]),
            ])

        let chromeKey = try key(of: 31, in: state)
        let spotifyKey = try key(of: 41, in: state)
        #expect(state.desk.shown == [macBook: workspace4, external: workspace3])
        #expect(owner(of: chromeKey, in: state) == workspace2)
        #expect(owner(of: spotifyKey, in: state) == workspace4)
        #expect(state.windows[chromeKey]?.visibility == .parked(lastShown: chromeFrame))
        #expect(state.windows[spotifyKey]?.visibility == .shown(frame: spotifyFrame))
        // The announcement, when Chrome's rule is quiet, comes after the focus.
        #expect(
            effects.last { if case .announce = $0 { false } else { true } }
                == .focus(window: spotifyKey, binding: spotify(41)))
        #expect(
            effects.filter { $0.window == chromeKey } == [
                .park(
                    window: chromeKey, binding: chrome(31),
                    position: parkPoint(on: macBookDisplay, app: chrome.rawValue, width: 800))
            ])
        #expect(
            effects.filter { $0.window == nil }
                == (chromeSwitches ? [] : [.announce("com.google.Chrome opened in Workspace 2 (hidden)")]))
    }

    @Test func `a ruled window that opens left alone joins its workspace, and its comeback shows that workspace`()
        throws
    {
        var state = desk()
        setRules(&state, [rule(chrome, to: 2)])
        let before = state.desk

        let effects = observe(
            &state, [terminal, notes, chromeApp([Fixtures.window(31, chromeFrame, isAppHidden: true)])])

        let chromeKey = try key(of: 31, in: state)
        #expect(effects == [])
        #expect(owner(of: chromeKey, in: state) == workspace2)
        #expect(state.desk == before)

        let comeback = observe(&state, [terminal, notes, chromeApp([Fixtures.window(31, chromeFrame)])])

        #expect(state.desk.shown[macBook] == workspace2)
        #expect(comeback.last == .focus(window: chromeKey, binding: chrome(31)))
    }
}

extension Effect {
    fileprivate var window: WindowKey? {
        switch self {
        case .restore(let window, _, _), .park(let window, _, _), .focus(let window, _): window
        case .activateKoko, .movePointer, .announce: nil
        }
    }

    fileprivate var isRestore: Bool {
        if case .restore = self { true } else { false }
    }
}
