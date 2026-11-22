import KokoCore
import Testing

struct FirstLaunchTests {

    @Test func `a first launch on one display creates Workspace 1 with one Halves layout`() throws {
        var state = WorkspaceState()
        let effects = state.handle(Fixtures.firstLaunch())

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.workspaces.count == 1)
        let workspace = try #require(state.workspaces.first)
        #expect(workspace.number == 1)
        #expect(workspace.name == "Workspace 1")
        #expect(workspace.members.isEmpty)
        #expect(state.desk == Desk(shown: [Fixtures.mainDisplay.id: workspace.id], view: .normal))

        let configuration = DisplayConfigurationID(displays: [Fixtures.mainDisplay.id])
        #expect(state.currentConfiguration == configuration)
        #expect(Array(workspace.arrangements.keys) == [configuration])
        let arrangement = try #require(workspace.arrangements[configuration])
        #expect(arrangement.zoneLayout != nil)
        let halves = try #require(BuiltInTemplates.all.first { $0.name == "Halves" })
        #expect(arrangement.zoneLayout?.zones.map(\.rect) == halves.zones)
        #expect(arrangement.placements.isEmpty)
    }

    @Test
    func
        `a first launch with no main display shows Workspace 1 nowhere, and the next observation on the main display gives the MVP 02 result`()
        throws
    {
        let frames = [Frame(x: 40, y: 60, width: 800, height: 500), Frame(x: 600, y: 200, width: 800, height: 500)]
        let terminal = Fixtures.app(
            pid: 501, windows: [Fixtures.window(11, frames[0]), Fixtures.window(12, frames[1])])
        var state = WorkspaceState()

        let launch = state.handle(Fixtures.firstLaunch(displays: [], apps: [terminal]))

        expectInvariantsHold(state)
        #expect(launch == [])
        #expect(state.workspaces.map(\.name) == ["Workspace 1"])
        #expect(state.desk.shown == [:])
        let halves = BuiltInTemplates.all.first { $0.name == "Halves" }?.zones
        #expect(state.workspaces.first?.arrangements.values.first?.zoneLayout?.zones.map(\.rect) == halves)

        let observed = state.handle(.observed(Fixtures.observation(apps: [terminal])))

        expectInvariantsHold(state)
        #expect(observed == [])
        let workspace = try #require(state.workspaces.first)
        #expect(state.desk.shown == [Fixtures.mainDisplay.id: workspace.id])
        #expect(Set(workspace.members.values.compactMap(\.window)) == Set(state.windows.keys))
        #expect(
            state.windows.values.sorted { $0.key.rawValue < $1.key.rawValue }.map(\.visibility)
                == frames.map {
                    .shown(frame: $0)
                })
    }

    @Test func `Workspace 1 starts with one variant, "Variant 1", holding Halves`() throws {
        var state = WorkspaceState()
        _ = state.handle(Fixtures.firstLaunch())

        let workspace = try #require(state.workspaces.first)
        let halves = try #require(BuiltInTemplates.all.first { $0.name == "Halves" })
        #expect(workspace.variants.map(\.name) == ["Variant 1"])
        #expect(workspace.activeVariant == 0)
        #expect(
            workspace.variants[0].arrangements[state.currentConfiguration]?.zoneLayout?.zones.map(\.rect)
                == halves.zones)
    }

    @Test func `a first launch records the boot session and is not a clean shutdown`() {
        let state = Fixtures.launchedState()

        expectInvariantsHold(state)
        #expect(state.bootSession == Fixtures.bootSession)
        #expect(state.cleanShutdown == false)
        #expect(state.windows.isEmpty)
        #expect(state.displays == [Fixtures.mainDisplay])
    }

    @Test func `the main display comes first among the displays the state keeps`() {
        let state = Fixtures.launchedState(displays: [Fixtures.sideDisplay, Fixtures.mainDisplay])

        expectInvariantsHold(state)
        #expect(state.displays == [Fixtures.mainDisplay, Fixtures.sideDisplay])
        let configuration = DisplayConfigurationID(displays: [Fixtures.mainDisplay.id, Fixtures.sideDisplay.id])
        let halves = BuiltInTemplates.all.first { $0.name == "Halves" }?.zones
        #expect(state.workspaces.first?.arrangements[configuration]?.zoneLayout?.zones.map(\.rect) == halves)
    }

    @Test func `every zone copied into Workspace 1 gets its own id`() throws {
        let state = Fixtures.launchedState()
        let layout = try #require(
            state.workspaces.first?.arrangements[state.currentConfiguration]?.zoneLayout)

        #expect(Set(layout.zones.map(\.id)).count == layout.zones.count)
    }

    @Test func `changing the zone layout copied into a workspace leaves the built-in template unchanged`() throws {
        var state = Fixtures.launchedState()
        let halvesBefore = try #require(BuiltInTemplates.all.first { $0.name == "Halves" })
        let configuration = state.currentConfiguration

        state.workspaces[0].arrangements[configuration]?.zoneLayout?.zones[0].rect.w = 0.3
        state.workspaces[0].arrangements[configuration]?.zoneLayout?.zones.removeLast()

        #expect(state.workspaces[0].arrangements[configuration]?.zoneLayout?.zones.map(\.rect.w) == [0.3])
        #expect(BuiltInTemplates.all.first { $0.name == "Halves" } == halvesBefore)
        #expect(halvesBefore.zones.map(\.w) == [0.5, 0.5])
        let relaunched = Fixtures.launchedState()
        #expect(
            relaunched.workspaces[0].arrangements[configuration]?.zoneLayout?.zones.map(\.rect)
                == halvesBefore.zones)
    }

    @Test
    func
        `a first launch makes exactly the managed windows members of the workspace shown on their display, moving nothing`()
        throws
    {
        let terminal = Frame(x: 40, y: 60, width: 800, height: 500)
        let notes = Frame(x: 700, y: 300, width: 600, height: 400)
        let browser = Frame(x: 0, y: 33, width: 1512, height: 949)
        let onSideDisplay = Frame(x: 1800, y: 100, width: 900, height: 700)
        let dialog = WindowCandidate(
            role: "AXWindow", subrole: "AXDialog", windowID: 14, frame: Frame(x: 500, y: 400, width: 300, height: 200))
        let apps = [
            Fixtures.app(
                pid: 501, bundleID: "com.apple.Terminal",
                windows: [Fixtures.window(11, terminal, title: "~"), Fixtures.window(12, onSideDisplay), dialog]),
            Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, notes, title: "")]),
            Fixtures.app(pid: 503, bundleID: "com.google.Chrome", windows: [Fixtures.window(31, browser)]),
        ]

        var state = WorkspaceState()
        let effects = state.handle(
            Fixtures.firstLaunch(displays: [Fixtures.mainDisplay, Fixtures.sideDisplay], apps: apps))

        expectInvariantsHold(state)
        #expect(effects == [])
        let main = Fixtures.mainDisplay.id
        let side = Fixtures.sideDisplay.id
        func tracked(
            _ key: Int, pid: Int32, _ windowID: UInt32, _ app: String, _ title: String?, _ frame: Frame,
            on display: DisplayID
        ) -> TrackedWindow {
            TrackedWindow(
                key: WindowKey(rawValue: key),
                binding: LiveBinding(pid: pid, processStart: Double(pid) * 10, windowID: windowID),
                fingerprint: Fingerprint(app: BundleID(rawValue: app), title: title), display: display,
                visibility: .shown(frame: frame), isLeftAlone: false)
        }
        #expect(
            state.windows == [
                WindowKey(rawValue: 1): tracked(1, pid: 501, 11, "com.apple.Terminal", "~", terminal, on: main),
                WindowKey(rawValue: 2): tracked(2, pid: 501, 12, "com.apple.Terminal", nil, onSideDisplay, on: side),
                WindowKey(rawValue: 3): tracked(3, pid: 502, 21, "com.apple.Notes", nil, notes, on: main),
                WindowKey(rawValue: 4): tracked(4, pid: 503, 31, "com.google.Chrome", nil, browser, on: main),
            ])

        let workspace = try #require(state.workspaces.first)
        let sideWorkspace = try #require(state.workspaces.last)
        // The side display shows Workspace 2, which the launch gave it.
        #expect(state.workspaces.map(\.name) == ["Workspace 1", "Workspace 2"])
        #expect(state.desk.shown == [main: workspace.id, side: sideWorkspace.id])
        func member(_ id: Int, _ app: String) -> Member {
            Member(
                id: MemberID(rawValue: id), app: BundleID(rawValue: app), window: WindowKey(rawValue: id),
                fingerprint: nil)
        }
        #expect(
            workspace.members == [
                MemberID(rawValue: 1): member(1, "com.apple.Terminal"),
                MemberID(rawValue: 3): member(3, "com.apple.Notes"),
                MemberID(rawValue: 4): member(4, "com.google.Chrome"),
            ])
        #expect(
            workspace.arrangements[state.currentConfiguration]?.placements == [
                MemberID(rawValue: 1): .free(frame: terminal, display: main),
                MemberID(rawValue: 3): .free(frame: notes, display: main),
                MemberID(rawValue: 4): .free(frame: browser, display: main),
            ])
        #expect(sideWorkspace.members == [MemberID(rawValue: 2): member(2, "com.apple.Terminal")])
        #expect(
            sideWorkspace.arrangements[state.currentConfiguration]?.placements == [
                MemberID(rawValue: 2): .free(frame: onSideDisplay, display: side)
            ])
    }

    @Test func `at first launch windows of a hidden app and fullscreen windows are members left alone`() throws {
        let hidden = Frame(x: 40, y: 60, width: 800, height: 500)
        let fullscreen = Frame(x: 0, y: 0, width: 1512, height: 982)
        let apps = [
            Fixtures.app(pid: 501, windows: [Fixtures.window(11, hidden, isAppHidden: true)]),
            Fixtures.app(pid: 502, windows: [Fixtures.window(21, fullscreen, isFullscreen: true)]),
        ]

        let state = Fixtures.launchedState(apps: apps)

        expectInvariantsHold(state)
        let first = WindowKey(rawValue: 1)
        let second = WindowKey(rawValue: 2)
        #expect(state.windows[first]?.binding.windowID == 11)
        #expect(state.windows[first]?.isLeftAlone == true)
        #expect(state.windows[second]?.binding.windowID == 21)
        #expect(state.windows[second]?.isLeftAlone == true)
        let workspace = try #require(state.workspaces.first)
        #expect(workspace.members.mapValues(\.window) == [MemberID(rawValue: 1): first, MemberID(rawValue: 2): second])
        let main = Fixtures.mainDisplay.id
        #expect(
            workspace.arrangements[state.currentConfiguration]?.placements == [
                MemberID(rawValue: 1): .free(frame: hidden, display: main),
                MemberID(rawValue: 2): .free(frame: fullscreen, display: main),
            ])
    }

    @Test func `at first launch a minimized window is not tracked`() {
        let apps = [
            Fixtures.app(
                pid: 501,
                windows: [
                    Fixtures.window(11, Frame(x: 40, y: 60, width: 800, height: 500), isMinimized: true),
                    Fixtures.window(12, Frame(x: 200, y: 100, width: 800, height: 500)),
                ])
        ]

        let state = Fixtures.launchedState(apps: apps)

        expectInvariantsHold(state)
        #expect(state.windows.values.map(\.binding.windowID) == [12])
        #expect(state.workspaces.first?.members.count == 1)
    }

    @Test func `at first launch an app that is not answering adds no member`() {
        var notAnswering = Fixtures.app(pid: 501)
        notAnswering.answer = .notAnswering

        let state = Fixtures.launchedState(apps: [notAnswering])

        expectInvariantsHold(state)
        #expect(state.windows.isEmpty)
        #expect(state.workspaces.first?.members.isEmpty == true)
    }

    // MARK: Rescue

    @Test
    func `at first launch a managed window centred on no display is centred on the main display and joins Workspace 1`()
        throws
    {
        let terminal = Frame(x: 40, y: 60, width: 800, height: 500)
        let atParkPoint = Frame(x: 1511, y: 981, width: 600, height: 400)
        let centred = Frame(x: 456, y: 307.5, width: 600, height: 400)
        let apps = [
            Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: [Fixtures.window(11, terminal)]),
            Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, atParkPoint)]),
        ]

        var state = WorkspaceState()
        let effects = state.handle(Fixtures.firstLaunch(apps: apps))

        expectInvariantsHold(state)
        let rescued = WindowKey(rawValue: 2)
        #expect(
            effects == [
                .restore(
                    window: rescued, binding: LiveBinding(pid: 502, processStart: 5_020, windowID: 21), frame: centred)
            ])
        #expect(state.windows[rescued]?.visibility == .shown(frame: centred))
        let workspace = try #require(state.workspaces.first)
        #expect(
            workspace.arrangements[state.currentConfiguration]?.placements[MemberID(rawValue: 2)]
                == .free(frame: centred, display: Fixtures.mainDisplay.id))
    }
}
