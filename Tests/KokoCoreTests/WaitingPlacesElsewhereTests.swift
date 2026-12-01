import Foundation
import KokoCore
import Testing

/// A workspace with a waiting or provisional place is not empty: a display
/// change, a workspace move and a new display leave it to its windows that
/// are coming back, and a save carries each place's placement
/// (`.scratch/archived/apps-come-back/spec.md`, "Places elsewhere in koko",
/// ADR-0015). On the owner's MacBook and AW2724HF, arrangement A.
struct WaitingPlacesElsewhereTests {
    private let macBook = Fixtures.macBookID
    private let external = Fixtures.externalID
    private let macBookAlone = [Fixtures.arrangementA[0]]
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let workspace2 = WorkspaceID(rawValue: 2)
    private let workspace3 = WorkspaceID(rawValue: 3)
    private let workspace4 = WorkspaceID(rawValue: 4)

    /// Terminal's window 11 and Mail's 31 on the MacBook, Notes' 21 on the
    /// AW2724HF.
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let mailFrame = Frame(x: 500, y: 300, width: 600, height: 400)
    private let notesFrame = Frame(x: -142, y: -950, width: 960, height: 630)
    /// Where macOS puts Notes when the AW2724HF goes away.
    private let notesMovedOntoTheMacBook = Frame(x: 100, y: 100, width: 960, height: 630)

    /// The windows macOS shows, by CoreGraphics id, as the effects leave
    /// them, and the processes that run: an app runs while it has a window
    /// or is in `windowless`.
    private struct World {
        var frames: [UInt32: Frame]
        var windowless: Set<Int32> = []

        mutating func apply(_ effects: [Effect]) {
            for effect in effects {
                switch effect {
                case .restore(_, let binding, let frame):
                    frames[binding.windowID] = frame
                case .park(_, let binding, let position):
                    guard let frame = frames[binding.windowID] else { continue }
                    frames[binding.windowID] = Frame(
                        x: position.x, y: position.y, width: frame.width, height: frame.height)
                case .focus, .activateKoko, .movePointer, .announce:
                    break
                }
            }
        }
    }

    /// Terminal's next process, 601, opens window 61.
    private static let apps: [(pid: Int32, bundleID: String, windows: [UInt32])] = [
        (501, "com.apple.Terminal", [11]), (502, "com.apple.Notes", [21]), (503, "com.apple.mail", [31]),
        (601, "com.apple.Terminal", [61]),
    ]

    private func observation(_ displays: [Display], _ world: World, at time: Duration = .zero) -> Observation {
        let apps = Self.apps.compactMap { app -> ObservedApp? in
            let windows = app.windows.compactMap { id in world.frames[id].map { Fixtures.window(id, $0) } }
            guard !windows.isEmpty || world.windowless.contains(app.pid) else { return nil }
            return Fixtures.app(pid: app.pid, bundleID: app.bundleID, windows: windows)
        }
        return Fixtures.observation(displays: displays, apps: apps, time: time)
    }

    private func launch(_ displays: [Display], _ world: World) -> WorkspaceState {
        let state = Fixtures.launchedState(displays: displays, apps: observation(displays, world).apps)
        expectInvariantsHold(state)
        return state
    }

    /// One observation of `world` on `displays`, whose effects `world` then carries out.
    @discardableResult
    private func observe(
        _ state: inout WorkspaceState, _ displays: [Display], _ world: inout World, at time: Duration = .zero
    ) -> [Effect] {
        let effects = state.handle(.observed(observation(displays, world, at: time)))
        expectInvariantsHold(state)
        world.apply(effects)
        return effects
    }

    private func run(_ state: inout WorkspaceState, _ event: Event, _ world: inout World) {
        world.apply(state.handle(event))
        expectInvariantsHold(state)
    }

    private func key(_ state: WorkspaceState, _ windowID: UInt32) throws -> WindowKey {
        try #require(state.windows.values.first { $0.binding.windowID == windowID }?.key)
    }

    private func member(_ state: WorkspaceState, _ windowID: UInt32) throws -> MemberID {
        let key = try key(state, windowID)
        let id = state.workspaces.compactMap { $0.members.values.first { $0.window == key }?.id }.first
        return try #require(id)
    }

    private func workspace(_ state: WorkspaceState, _ id: WorkspaceID) throws -> Workspace {
        try #require(state.workspaces.first { $0.id == id })
    }

    // MARK: The survivor of an unplug

    @Test(arguments: [true, false])
    func `an unplug leaves the MacBook its workspace with a waiting place, and the AW2724HF's workspace hides`(
        hasPlace: Bool
    ) throws {
        var world = World(frames: hasPlace ? [11: terminalFrame, 21: notesFrame] : [21: notesFrame])
        var state = launch(Fixtures.arrangementA, world)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        if hasPlace {
            // ⌘Q on Terminal: its window leaves a waiting place in Workspace 1.
            world.frames[11] = nil
            observe(&state, Fixtures.arrangementA, &world, at: .seconds(10))
            #expect(state.waitingPlaces.map(\.workspace) == [workspace1])
        }
        #expect(try workspace(state, workspace1).members.isEmpty)
        world.frames[21] = notesMovedOntoTheMacBook

        observe(&state, macBookAlone, &world, at: .seconds(20))

        if hasPlace {
            #expect(state.desk.shown == [macBook: workspace1])
            #expect(state.desk.held == [:])
        } else {
            #expect(state.desk.shown == [macBook: workspace2])
            #expect(state.desk.held == [macBook: workspace2])
        }
        #expect(state.desk.returning == [external: workspace2])
    }

    // MARK: A display that arrives

    /// Terminal's window 11 on the MacBook alone, in Workspace 1. The
    /// MacBook then shows a new Workspace 2, and window 11 closes while
    /// Terminal runs, so hidden Workspace 1 has no members and one
    /// provisional place. With `withEmpty`, an empty Workspace 3 is hidden too.
    private func macBookWithAPlace(withEmpty: Bool, _ world: inout World) throws -> WorkspaceState {
        var state = launch(macBookAlone, world)
        run(&state, .createWorkspace(name: nil, display: macBook), &world)
        if withEmpty {
            run(&state, .createWorkspace(name: nil, display: macBook), &world)
            run(&state, .switchTo(workspace2, display: macBook), &world)
        }
        world.frames[11] = nil
        world.windowless.insert(501)
        observe(&state, macBookAlone, &world, at: .seconds(10))
        #expect(state.desk.shown == [macBook: workspace2])
        #expect(state.waitingPlaces.map(\.workspace) == [workspace1])
        #expect(state.waitingPlaces.map(\.isProvisional) == [true])
        #expect(try workspace(state, workspace1).members.isEmpty)
        #expect(state.workspaces.map(\.number) == (withEmpty ? [1, 2, 3] : [1, 2]))
        return state
    }

    @Test(arguments: [true, false])
    func `a plugged-in AW2724HF passes over a hidden workspace whose only place is provisional`(withEmpty: Bool)
        throws
    {
        var world = World(frames: [11: terminalFrame])
        var state = try macBookWithAPlace(withEmpty: withEmpty, &world)

        observe(&state, Fixtures.arrangementA, &world, at: .seconds(11))

        let shown = try #require(state.desk.shown[external])
        #expect(shown == workspace3)
        #expect(try workspace(state, shown).number == 3)
        #expect(state.desk.shown[macBook] == workspace2)
        #expect(state.waitingPlaces.map(\.workspace) == [workspace1])
    }

    @Test(arguments: [true, false])
    func `a relaunch with the AW2724HF plugged in passes over a hidden workspace whose only member left a place`(
        withEmpty: Bool
    ) throws {
        var world = World(frames: [11: terminalFrame])
        let saved = try RuntimeStateCodec.decode(
            RuntimeStateCodec.encode(try macBookWithAPlace(withEmpty: withEmpty, &world)))
        var state = WorkspaceState()

        // Terminal is gone at the relaunch, so its place waits.
        _ = state.handle(
            .launched(
                persisted: saved, observation: Fixtures.observation(displays: Fixtures.arrangementA, apps: []),
                bootSession: Fixtures.bootSession))

        expectInvariantsHold(state)
        #expect(state.waitingPlaces.map(\.workspace) == [workspace1])
        #expect(state.waitingPlaces.map(\.isProvisional) == [false])
        let shown = try #require(state.desk.shown[external])
        #expect(shown == workspace3)
        #expect(try workspace(state, shown).number == 3)
        #expect(state.desk.shown[macBook] == workspace2)
    }

    // MARK: A workspace move's filler

    @Test(arguments: [true, false])
    func `a workspace move fills the MacBook with an empty workspace, never one whose only member left a place`(
        withEmpty: Bool
    ) throws {
        var world = World(frames: [11: terminalFrame, 21: notesFrame, 31: mailFrame])
        var state = launch(Fixtures.arrangementA, world)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        // Mail goes to a new Workspace 3, hidden once the MacBook shows Workspace 1 again.
        run(&state, .createWorkspace(name: nil, display: macBook), &world)
        run(&state, .sendWindow(try key(state, 31), to: workspace3), &world)
        if withEmpty { run(&state, .createWorkspace(name: nil, display: macBook), &world) }
        run(&state, .switchTo(workspace1, display: macBook), &world)
        // ⌘Q on Mail: hidden Workspace 3 has no members and one waiting place.
        world.frames[31] = nil
        observe(&state, Fixtures.arrangementA, &world, at: .seconds(10))
        #expect(state.waitingPlaces.map(\.workspace) == [workspace3])
        #expect(try workspace(state, workspace3).members.isEmpty)

        run(&state, .moveWorkspaceToDisplay(from: macBook, to: external), &world)

        #expect(state.desk.shown[external] == workspace1)
        let filler = try #require(state.desk.shown[macBook])
        #expect(filler != workspace3)
        #expect(try workspace(state, filler).number == 4)
        if withEmpty { #expect(filler == workspace4) }
        #expect(try workspace(state, filler).members.isEmpty)
    }

    // MARK: Saved arrangements

    private let casa = DisplayProfile(name: "casa")

    /// Arrangement A in profile casa: Terminal's window 11 in zone 1 and
    /// Mail's 31 free on the MacBook in Workspace 1, Notes' 21 on the
    /// AW2724HF.
    private func casaDesk(_ world: inout World) throws -> WorkspaceState {
        var state = launch(Fixtures.arrangementA, world)
        run(&state, .displayProfilesChanged(profiles: [casa], active: nil), &world)
        run(&state, .displayProfilesChanged(profiles: [casa], active: "casa"), &world)
        run(&state, .putWindowInZone(try key(state, 11), zone: 1), &world)
        let arrangement = try #require(try workspace(state, workspace1).arrangements[state.currentConfiguration])
        guard case .zone = try #require(arrangement.placements[try member(state, 11)]) else {
            Issue.record("Terminal is not in a zone")
            return state
        }
        guard case .free = try #require(arrangement.placements[try member(state, 31)]) else {
            Issue.record("Mail is not free")
            return state
        }
        return state
    }

    /// Workspace 1's arrangement for the current configuration in the saved
    /// arrangement of the connected combination.
    private func saved(_ state: WorkspaceState) throws -> Arrangement {
        let saved = try #require(state.savedArrangement)
        return try #require(saved.workspaces.first { $0.id == workspace1 }?.arrangement)
    }

    @Test(arguments: ["save", "quit"])
    func `a save and koko's quit carry each place's zone and free placement`(by: String) throws {
        var world = World(frames: [11: terminalFrame, 21: notesFrame, 31: mailFrame])
        var state = try casaDesk(&world)
        let terminal = try member(state, 11)
        let mail = try member(state, 31)
        let placed = try #require(try workspace(state, workspace1).arrangements[state.currentConfiguration])
        // The quit replaces only a combination already saved.
        if by == "quit" { run(&state, .saveArrangement(at: Fixtures.savedAt), &world) }
        // ⌘Q on Terminal and on Mail; Notes keeps a window on the desk.
        world.frames[11] = nil
        world.frames[31] = nil
        observe(&state, Fixtures.arrangementA, &world, at: .seconds(10))
        #expect(state.waitingPlaces.map(\.member).sorted { $0.rawValue < $1.rawValue } == [terminal, mail])
        let remembered = try #require(try workspace(state, workspace1).arrangements[state.currentConfiguration])
            .remembered

        let later = Fixtures.savedAt.addingTimeInterval(60)
        run(&state, by == "quit" ? .quit(at: later) : .saveArrangement(at: later), &world)

        // The arrangement read below comes from this save, or the quit's own one.
        #expect(state.savedArrangement?.savedAt == later)
        let arrangement = try saved(state)
        #expect(arrangement.placements[terminal] == remembered[terminal])
        #expect(arrangement.placements[mail] == remembered[mail])
        #expect(arrangement.placements[terminal] == placed.placements[terminal])
        #expect(arrangement.placements[mail] == placed.placements[mail])
    }

    @Test
    func `applying a save over a waiting place keeps it and shows an empty row, then seats its window`()
        throws
    {
        var world = World(frames: [11: terminalFrame, 21: notesFrame, 31: mailFrame])
        var state = try casaDesk(&world)
        let terminal = try member(state, 11)
        let zoneFrame = try #require(world.frames[11])
        world.frames[11] = nil
        observe(&state, Fixtures.arrangementA, &world, at: .seconds(10))
        run(&state, .saveArrangement(at: Fixtures.savedAt), &world)
        let zone = try #require(try saved(state).placements[terminal])
        let configuration = state.currentConfiguration

        run(&state, .applyArrangement, &world)

        #expect(state.waitingPlaces.map(\.member) == [terminal])
        let applied = try #require(try workspace(state, workspace1).arrangements[configuration])
        #expect(applied.placements[terminal] == nil)
        #expect(applied.remembered[terminal] == zone)
        let detail = try CommandResolver.resolveArrangementShow(combination: nil, in: state, appName: { _ in "App" })
            .get()
        let rows = try #require(detail.workspaces.first { $0.id == workspace1.rawValue }?.windows)
        let row = try #require(rows.first { $0.placement == .zone })
        #expect(row.app == nil)
        #expect(row.bundleId == nil)
        #expect(row.title == nil)
        #expect(row.key == nil)

        // Terminal reopens its window inside its restore burst: it fills the
        // place, member `terminal` again, and is moved to zone 2.
        world.frames[61] = Frame(x: 60, y: 80, width: 800, height: 500)
        observe(&state, Fixtures.arrangementA, &world, at: .seconds(13))
        let reopened = try key(state, 61)
        #expect(try member(state, 61) == terminal)
        run(&state, .putWindowInZone(reopened, zone: 2), &world)
        #expect(try workspace(state, workspace1).arrangements[configuration]?.placements[terminal] != zone)

        run(&state, .applyArrangement, &world)

        #expect(try workspace(state, workspace1).arrangements[configuration]?.placements[terminal] == zone)
        #expect(world.frames[61] == zoneFrame)
        #expect(state.windows[reopened]?.visibility == .shown(frame: zoneFrame))
    }
}
