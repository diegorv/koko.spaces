import Foundation
import KokoCore
import Testing

/// A window that goes while its process still runs leaves a provisional
/// place (`.scratch/archived/apps-come-back/spec.md`, "Provisional places").
struct ProvisionalPlaceTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let vimFrame = Frame(x: 700, y: 300, width: 600, height: 400)
    private let main = Fixtures.mainDisplay.id
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let closedMember = MemberID(rawValue: 2)

    private func terminal(_ windows: [WindowCandidate], processStart: Double = 5_010) -> ObservedApp {
        var app = Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: windows)
        app.processStart = processStart
        return app
    }

    /// Terminal's window 11 alone: window 12 is closed.
    private var stillRunning: ObservedApp { terminal([Fixtures.window(11, terminalFrame, title: "~")]) }

    /// Whether any arrangement of any workspace, in any variant and
    /// configuration, places or remembers `member`.
    private func isKnown(_ state: WorkspaceState, _ member: MemberID) -> Bool {
        state.workspaces.contains { workspace in
            workspace.variants.contains { variant in
                variant.arrangements.values.contains { $0.placements[member] != nil || $0.remembered[member] != nil }
            }
        }
    }

    /// Workspace 1 with Terminal's windows 11 ("~", member 1) and 12 ("vim",
    /// member 2) and a second variant placing both, window 12 focused.
    private func launched() -> WorkspaceState {
        var state = Fixtures.launchedState(apps: [
            terminal([Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(12, vimFrame, title: "vim")])
        ])
        state.workspaces[0].variants.append(Variant(name: "stacked", arrangements: state.workspaces[0].arrangements))
        _ = state.handle(.activated(pid: 501, focusedWindow: 12))
        expectInvariantsHold(state)
        return state
    }

    /// `launched()` with window 12 closed at 10 s while Terminal runs.
    private func closedAtTen() -> WorkspaceState {
        var state = launched()
        _ = state.handle(.observed(Fixtures.observation(apps: [stillRunning], time: .seconds(10))))
        expectInvariantsHold(state)
        return state
    }

    // MARK: Capture

    @Test func `a window gone while its process runs with the same start leaves a provisional place`() throws {
        var state = launched()
        let before = state

        let effects = state.handle(.observed(Fixtures.observation(apps: [stillRunning], time: .seconds(10))))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(
            state.waitingPlaces == [
                WaitingPlace(
                    member: closedMember, bundleID: BundleID(rawValue: "com.apple.Terminal"), workspace: workspace1,
                    pid: 501, processStart: 5_010, frame: vimFrame, display: main, title: "vim", isProvisional: true)
            ])
        #expect(state.placeClock.closedAt == [closedMember: .seconds(10)])
        #expect(state.placeClock.validUntil.isEmpty)
        #expect(state.windows[WindowKey(rawValue: 2)] == nil)
        #expect(state.workspaces[0].members[closedMember] == nil)
        #expect(state.workspaces[0].lastFocused == nil)
        #expect(!state.focusHistory.contains(closedMember))
        for (index, variant) in state.workspaces[0].variants.enumerated() {
            for (configuration, arrangement) in variant.arrangements {
                let placed = before.workspaces[0].variants[index].arrangements[configuration]?.placements
                #expect(arrangement.placements[closedMember] == nil)
                #expect(arrangement.remembered[closedMember] == placed?[closedMember])
                #expect(arrangement.remembered[closedMember] != nil)
            }
        }
    }

    @Test func `a workspace the window crossed out of no longer remembers it`() throws {
        var state = launched()
        _ = state.handle(.createWorkspace(name: "Other", display: main))
        let configuration = state.currentConfiguration
        state.workspaces[1].arrangements[configuration]?.remembered[closedMember] = .free(
            frame: vimFrame, display: main)
        expectInvariantsHold(state)

        _ = state.handle(
            .observed(
                Fixtures.observation(
                    apps: [terminal([])], alsoListed: [Fixtures.listed(11, pid: 501, bounds: terminalFrame)],
                    time: .seconds(10))))

        expectInvariantsHold(state)
        #expect(state.waitingPlaces.map(\.member) == [closedMember])
        #expect(state.workspaces[1].arrangements[configuration]?.remembered[closedMember] == nil)
        #expect(state.workspaces[0].arrangements[configuration]?.remembered[closedMember] != nil)
    }

    @Test func `a codec round trip keeps a provisional place and its flag, and the clock is never encoded`() throws {
        let state = closedAtTen()

        let data = try RuntimeStateCodec.encode(state)
        let decoded = try RuntimeStateCodec.decode(data)

        #expect(decoded.waitingPlaces == state.waitingPlaces)
        #expect(decoded.waitingPlaces.first?.isProvisional == true)
        #expect(decoded.placeClock == PlaceClock())
        let json = try #require(String(data: data, encoding: .utf8))
        #expect(json.contains("isProvisional"))
        #expect(!json.contains("closedAt"))
        #expect(!json.contains("placeClock"))
    }

    @Test func `two states that differ only in a provisional place's close time need no write`() {
        let state = closedAtTen()
        var other = state
        other.placeClock.closedAt[closedMember] = .seconds(99)

        #expect(other != state)
        #expect(state.runtimeStateChange(to: other) == .none)
    }

    // MARK: Settling

    @Test func `the place becomes waiting when the pid is gone at an observation 0.1 s after the close`() {
        var state = closedAtTen()

        _ = state.handle(.observed(Fixtures.observation(apps: [], time: .milliseconds(10_100))))

        expectInvariantsHold(state)
        #expect(state.waitingPlaces.map(\.isProvisional) == [false, false])
        #expect(state.waitingPlaces.first?.member == closedMember)
        #expect(state.placeClock.validUntil[closedMember] == .milliseconds(610_100))
        #expect(state.placeClock.closedAt.isEmpty)
    }

    // Tailscale turns back into a menu-bar app as its Settings window closes,
    // so koko stops reading it while its process runs on.
    @Test
    func
        `an app that stops being a regular app leaves provisional places, deleted at 30.1 s`()
    {
        var state = launched()
        func accessory(at time: Duration) -> Observation {
            var observation = Fixtures.observation(
                apps: [],
                alsoListed: [
                    Fixtures.listed(11, pid: 501, bounds: terminalFrame),
                    Fixtures.listed(12, pid: 501, bounds: vimFrame),
                ],
                time: time)
            observation.runningPIDs = [501]
            return observation
        }

        _ = state.handle(.observed(accessory(at: .seconds(10))))

        expectInvariantsHold(state)
        #expect(state.windows.isEmpty)
        #expect(state.waitingPlaces.map(\.isProvisional) == [true, true])

        _ = state.handle(.observed(accessory(at: .seconds(40))))

        expectInvariantsHold(state)
        #expect(state.waitingPlaces.map(\.isProvisional) == [true, true])

        _ = state.handle(.observed(accessory(at: .milliseconds(40_100))))

        expectInvariantsHold(state)
        #expect(state.waitingPlaces.isEmpty)
        #expect(state.placeClock == PlaceClock())
    }

    @Test func `with the pid still running the place stays provisional at 29 s and is deleted at 30.1 s`() {
        var state = closedAtTen()

        _ = state.handle(.observed(Fixtures.observation(apps: [stillRunning], time: .seconds(39))))

        expectInvariantsHold(state)
        #expect(state.waitingPlaces.map(\.isProvisional) == [true])

        _ = state.handle(.observed(Fixtures.observation(apps: [stillRunning], time: .seconds(40))))
        #expect(state.waitingPlaces.map(\.isProvisional) == [true])

        _ = state.handle(.observed(Fixtures.observation(apps: [stillRunning], time: .milliseconds(40_100))))

        expectInvariantsHold(state)
        #expect(state.waitingPlaces.isEmpty)
        #expect(state.placeClock == PlaceClock())
        #expect(!isKnown(state, closedMember))
    }

    @Test(arguments: [7_210.0, 60.0])
    func `the place becomes waiting at the first observation that sees the pid gone, after a sleep or a check at 29 s`(
        goneAt: Double
    ) {
        var state = closedAtTen()
        if goneAt == 60 {
            _ = state.handle(.observed(Fixtures.observation(apps: [stillRunning], time: .seconds(39))))
            #expect(state.waitingPlaces.map(\.isProvisional) == [true])
        }

        _ = state.handle(.observed(Fixtures.observation(apps: [], time: .seconds(goneAt))))

        expectInvariantsHold(state)
        #expect(state.waitingPlaces.first { $0.member == closedMember }?.isProvisional == false)
        #expect(state.placeClock.validUntil[closedMember] == .seconds(goneAt + 600))
    }

    @Test func `a pid seen with a start more than 0.5 s away counts as gone`() {
        var state = closedAtTen()

        _ = state.handle(
            .observed(
                Fixtures.observation(
                    apps: [terminal([Fixtures.window(11, terminalFrame)], processStart: 5_010.6)],
                    time: .seconds(11))))

        expectInvariantsHold(state)
        #expect(state.waitingPlaces.first { $0.member == closedMember }?.isProvisional == false)
    }

    @Test func `a locked observation settles nothing`() {
        var state = closedAtTen()
        let before = state

        _ = state.handle(.observed(Fixtures.observation(apps: [], isSessionLocked: true, time: .seconds(100))))

        #expect(state == before)
    }

    @Test func `a provisional place is never expired`() {
        var state = closedAtTen()
        state.placeClock.validUntil[closedMember] = .seconds(11)

        _ = state.handle(.observed(Fixtures.observation(apps: [stillRunning], time: .seconds(20))))

        expectInvariantsHold(state)
        #expect(state.waitingPlaces.map(\.isProvisional) == [true])
    }

    @Test func `a place settled to waiting is not expired by the observation that settles it`() {
        var state = WorkspaceState()
        _ = state.handle(.setWaitingPlaceSettings(WaitingPlaceSettings(waitingPlaceSeconds: 0)))
        _ = state.handle(
            Fixtures.firstLaunch(apps: [
                terminal([Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(12, vimFrame, title: "vim")])
            ]))
        _ = state.handle(.observed(Fixtures.observation(apps: [stillRunning], time: .seconds(10))))

        _ = state.handle(.observed(Fixtures.observation(apps: [], time: .seconds(11))))

        expectInvariantsHold(state)
        #expect(state.waitingPlaces.first { $0.member == closedMember }?.isProvisional == false)
        #expect(state.placeClock.validUntil[closedMember] == .seconds(11))

        _ = state.handle(.observed(Fixtures.observation(apps: [], time: .seconds(12))))

        expectInvariantsHold(state)
        #expect(!state.waitingPlaces.contains { $0.member == closedMember })
    }
}
