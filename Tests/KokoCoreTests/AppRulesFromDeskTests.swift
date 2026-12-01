import KokoCore
import Testing

/// The app rules a save writes: the current ones, each app whose windows are
/// all in one numbered workspace updated in place to name it (keeping its
/// `switch`) or appended, the appended ones sorted by workspace then bundle
/// id; every other rule kept as it is.
struct AppRulesFromDeskTests {
    private let github = BundleID(rawValue: "com.github.GitHubClient")
    private let herdr = BundleID(rawValue: "dev.herdr.app")
    private let live = BundleID(rawValue: "com.ableton.live")
    private let spotify = BundleID(rawValue: "com.spotify.client")
    private let chrome = BundleID(rawValue: "com.google.Chrome")
    private let slack = BundleID(rawValue: "com.tinyspeck.slackmacgap")

    /// The id of the unnumbered workspace `desk` adds: no minted one has it.
    private let unnumbered = WorkspaceID(rawValue: 99)

    private func app(_ pid: Int32, _ bundleID: BundleID, _ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: pid, bundleID: bundleID.rawValue, windows: windows)
    }

    private func window(_ windowID: UInt32, isMinimized: Bool = false) -> WindowCandidate {
        Fixtures.window(windowID, Frame(x: 40, y: 60, width: 800, height: 500), isMinimized: isMinimized)
    }

    /// A desk on one display with `apps`, numbered workspaces 1 to
    /// `highest`, and with `withUnnumbered` an unnumbered one too; each
    /// window of `sent` goes to the workspace numbered its value, 0 for the
    /// unnumbered one, and every other window stays in workspace 1. Then
    /// `apps` are observed again as `observedAfter` gives them, when set.
    private func desk(
        _ apps: [ObservedApp], highest: Int, withUnnumbered: Bool = false, sent: [UInt32: Int],
        observedAfter: [ObservedApp]? = nil
    ) throws -> WorkspaceState {
        var state = Fixtures.launchedState(apps: apps)
        for _ in 1..<highest { _ = state.handle(.createWorkspace(name: nil, display: nil)) }
        if withUnnumbered {
            state.workspaces.append(
                Workspace(
                    id: unnumbered, number: nil, name: "Overflow",
                    arrangements: [state.currentConfiguration: Arrangement(zoneLayout: nil, placements: [:])]))
        }
        for (windowID, number) in sent {
            let key = try #require(state.windows.values.first { $0.binding.windowID == windowID }?.key)
            let target = try #require(
                number == 0 ? unnumbered : state.workspaces.first { $0.number == number }?.id)
            _ = state.handle(.sendWindow(key, to: target))
        }
        if let observedAfter { _ = state.handle(.observed(Fixtures.observation(apps: observedAfter))) }
        expectInvariantsHold(state)
        return state
    }

    private func numberOfWorkspace(holding windowID: UInt32, in state: WorkspaceState) -> Int? {
        let key = state.windows.values.first { $0.binding.windowID == windowID }?.key
        return state.workspaces.first { $0.members.values.contains { $0.window == key } }?.number
    }

    @Test func `each app alone in a numbered workspace gets a rule for it, sorted by workspace then bundle id`() throws
    {
        let apps = [
            app(601, spotify, [window(61)]), app(602, herdr, [window(41)]), app(603, live, [window(51)]),
            app(604, github, [window(31)]),
        ]
        let state = try desk(apps, highest: 5, sent: [31: 2, 41: 2, 51: 4, 61: 5])
        #expect(numberOfWorkspace(holding: 31, in: state) == 2)
        #expect(numberOfWorkspace(holding: 61, in: state) == 5)

        #expect(
            state.appRulesFromDesk(mergedInto: []) == [
                AppRule(app: github, workspace: 2), AppRule(app: herdr, workspace: 2),
                AppRule(app: live, workspace: 4), AppRule(app: spotify, workspace: 5),
            ])
    }

    @Test func `an app with windows in two workspaces gets no rule`() throws {
        let state = try desk(
            [app(601, chrome, [window(11), window(12)]), app(602, spotify, [window(21)])], highest: 3,
            sent: [11: 1, 12: 3, 21: 3])
        #expect(numberOfWorkspace(holding: 11, in: state) == 1)
        #expect(numberOfWorkspace(holding: 12, in: state) == 3)

        #expect(state.appRulesFromDesk(mergedInto: []) == [AppRule(app: spotify, workspace: 3)])
    }

    @Test func `an app in an unnumbered workspace gets no rule, alone there or also in a numbered one`() throws {
        let state = try desk(
            [
                app(601, chrome, [window(11)]), app(602, spotify, [window(21), window(22)]),
                app(603, live, [window(31)]),
            ],
            highest: 2, withUnnumbered: true, sent: [11: 0, 21: 2, 22: 0, 31: 2])
        #expect(state.workspaces.first { $0.id == unnumbered }?.members.count == 2)

        #expect(state.appRulesFromDesk(mergedInto: []) == [AppRule(app: live, workspace: 2)])
    }

    @Test func `an app with no bundle id gets no rule`() throws {
        let nameless = BundleID(rawValue: "")
        let state = try desk(
            [app(601, nameless, [window(11)]), app(602, spotify, [window(21)])], highest: 2, sent: [11: 2, 21: 2])
        #expect(numberOfWorkspace(holding: 11, in: state) == 2)

        #expect(state.appRulesFromDesk(mergedInto: []) == [AppRule(app: spotify, workspace: 2)])
    }

    @Test func `an app whose windows closed gets no new rule, and its current rule is kept`() throws {
        let spotifyApp = app(602, spotify, [window(21)])
        let state = try desk(
            [app(601, chrome, [window(11)]), spotifyApp], highest: 2, sent: [11: 2, 21: 2],
            observedAfter: [spotifyApp])
        #expect(!state.windows.values.contains { $0.binding.windowID == 11 })

        #expect(
            state.appRulesFromDesk(mergedInto: [AppRule(app: chrome, workspace: 2, switch: true)]) == [
                AppRule(app: chrome, workspace: 2, switch: true), AppRule(app: spotify, workspace: 2),
            ])
    }

    @Test func `a minimized window counts: alone it gives a rule, beside a visible one elsewhere it splits its app`()
        throws
    {
        let state = try desk(
            [app(601, chrome, [window(11)]), app(602, spotify, [window(21), window(22)])], highest: 3,
            sent: [11: 2, 21: 2, 22: 3],
            observedAfter: [
                app(601, chrome, [window(11, isMinimized: true)]),
                app(602, spotify, [window(21), window(22, isMinimized: true)]),
            ])
        #expect(state.windows.values.filter(\.isLeftAlone).map(\.binding.windowID).sorted() == [11, 22])
        #expect(numberOfWorkspace(holding: 22, in: state) == 3)

        #expect(state.appRulesFromDesk(mergedInto: []) == [AppRule(app: chrome, workspace: 2)])
    }

    @Test func `a moved rule keeps its switch, a new one has none, and a closed app's rule stays as it is`()
        throws
    {
        let state = try desk(
            [app(601, spotify, [window(61)]), app(602, live, [window(51)])], highest: 5, sent: [51: 4, 61: 5])
        let current = [
            AppRule(app: spotify, workspace: 3, switch: true), AppRule(app: chrome, workspace: 1, switch: true),
        ]

        #expect(
            state.appRulesFromDesk(mergedInto: current) == [
                AppRule(app: spotify, workspace: 5, switch: true), AppRule(app: chrome, workspace: 1, switch: true),
                AppRule(app: live, workspace: 4),
            ])
    }

    @Test func `a rule of an app not running is kept with its switch, and a ruled app on the desk follows its window`()
        throws
    {
        let state = try desk([app(601, spotify, [window(41)])], highest: 4, sent: [41: 4])
        let current = [AppRule(app: spotify, workspace: 5), AppRule(app: slack, workspace: 3, switch: true)]

        #expect(
            state.appRulesFromDesk(mergedInto: current) == [
                AppRule(app: spotify, workspace: 4), AppRule(app: slack, workspace: 3, switch: true),
            ])
    }

    @Test func `an app split across workspaces keeps its rule, and an app on the desk with none gets one, appended`()
        throws
    {
        let state = try desk(
            [app(601, chrome, [window(11), window(12)]), app(602, live, [window(21)])], highest: 3,
            sent: [11: 2, 12: 3, 21: 2])
        #expect(numberOfWorkspace(holding: 11, in: state) == 2)
        #expect(numberOfWorkspace(holding: 12, in: state) == 3)
        let current = [AppRule(app: herdr, workspace: 5), AppRule(app: chrome, workspace: 1, switch: true)]

        #expect(
            state.appRulesFromDesk(mergedInto: current) == [
                AppRule(app: herdr, workspace: 5), AppRule(app: chrome, workspace: 1, switch: true),
                AppRule(app: live, workspace: 2),
            ])
    }

    // MARK: Waiting places (ADR-0015)

    @Test func `an app with a window in workspace 2 and a place in workspace 4 gets no rule, and its rule is kept`()
        throws
    {
        // Two Chrome processes; the second, with window 12 in workspace 4, quits.
        let state = try desk(
            [app(601, chrome, [window(11)]), app(602, chrome, [window(12)]), app(603, spotify, [window(21)])],
            highest: 4, sent: [11: 2, 12: 4, 21: 2],
            observedAfter: [app(601, chrome, [window(11)]), app(603, spotify, [window(21)])])
        #expect(numberOfWorkspace(holding: 11, in: state) == 2)
        #expect(state.waitingPlaces.map(\.bundleID) == [chrome])
        #expect(state.waitingPlaces.map(\.workspace) == state.workspaces.filter { $0.number == 4 }.map(\.id))
        let current = [AppRule(app: chrome, workspace: 1, switch: true)]

        #expect(
            state.appRulesFromDesk(mergedInto: current) == [
                AppRule(app: chrome, workspace: 1, switch: true), AppRule(app: spotify, workspace: 2),
            ])
    }

    @Test func `an app with only places gets no rule`() throws {
        let state = try desk(
            [app(601, chrome, [window(11), window(12)]), app(602, spotify, [window(21)])], highest: 3,
            sent: [11: 2, 12: 3, 21: 3], observedAfter: [app(602, spotify, [window(21)])])
        #expect(state.waitingPlaces.map(\.bundleID) == [chrome, chrome])

        #expect(state.appRulesFromDesk(mergedInto: []) == [AppRule(app: spotify, workspace: 3)])
    }

    @Test func `an app with a window and a place both in workspace 2 gets a rule for it`() throws {
        let state = try desk(
            [app(601, chrome, [window(11)]), app(602, chrome, [window(12)])], highest: 3, sent: [11: 2, 12: 2],
            observedAfter: [app(601, chrome, [window(11)])])
        #expect(numberOfWorkspace(holding: 11, in: state) == 2)
        #expect(state.waitingPlaces.map(\.workspace) == state.workspaces.filter { $0.number == 2 }.map(\.id))

        #expect(state.appRulesFromDesk(mergedInto: []) == [AppRule(app: chrome, workspace: 2)])
    }
}
