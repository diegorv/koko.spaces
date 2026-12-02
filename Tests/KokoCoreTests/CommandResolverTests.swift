import KokoCore
import Testing

/// `koko switch`, `send` and `zone` resolved against the current desk into
/// the hotkey's event or a refusal with the valid choices.
struct CommandResolverTests {
    private let macBook = Fixtures.macBookID
    private let external = Fixtures.externalID
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let workspace2 = WorkspaceID(rawValue: 2)
    private let workspace3 = WorkspaceID(rawValue: 3)

    /// Arrangement A: Workspace 1 on the MacBook, Workspace 2 on the
    /// AW2724HF, and Workspace 3 hidden, with the focus on the MacBook.
    private func desk() -> WorkspaceState {
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA)
        _ = state.handle(.newWorkspace)
        _ = state.handle(.switchTo(workspace1))
        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        #expect(state.targetDisplay == macBook)
        return state
    }

    private func resolved(
        _ events: [Event], display: DisplayID, isFocusOnly: Bool = false, messages: [String] = [],
        acted: CommandReply.Acted = CommandReply.Acted()
    ) -> Result<CommandResolver.Resolved, CommandReply.Failure> {
        .success(
            CommandResolver.Resolved(
                events: events, messages: messages,
                resolution: CommandResolution(display: display, isFocusOnly: isFocusOnly, acted: acted)))
    }

    /// The `acted` naming workspace `id` as `state` has it, with `window`
    /// and the variant at index `variant` when given.
    private func on(
        _ id: WorkspaceID, in state: WorkspaceState, window: CommandReply.Window? = nil, variant: Int? = nil
    ) -> CommandReply.Acted {
        let workspace = state.workspaces.first { $0.id == id }
        return CommandReply.Acted(
            workspace: workspace.map(CommandReply.Workspace.init), window: window,
            variant: variant.flatMap { index in
                workspace.map { CommandReply.Variant(number: index + 1, name: $0.variants[index].name) }
            })
    }

    /// The `acted` naming the workspace `selector` resolves to in `state`.
    private func on(_ selector: String, in state: WorkspaceState) throws -> CommandReply.Acted {
        CommandReply.Acted(workspace: CommandReply.Workspace(try CommandResolver.workspace(selector, in: state).get()))
    }

    private let terminalWindow = CommandReply.Window(key: 1, app: "com.apple.Terminal")
    private let notesWindow = CommandReply.Window(key: 2, app: "com.apple.Notes")

    private var connectedKeys: [String] { [macBook.key, external.key] }

    @Test func `switch 2 --display focused resolves to switchToNumber on the focused display`() {
        var state = desk()
        _ = state.handle(.switchToNumber(2, display: nil))
        expectInvariantsHold(state)
        #expect(state.focusedDisplay == external)

        let result = CommandResolver.resolveSwitch(workspace: "2", display: "focused", in: state)

        #expect(
            result
                == resolved(
                    [.switchToNumber(2, display: external)], display: external, acted: on(workspace2, in: state)))
        #expect((try? result.get())?.resolution.display?.key == external.key)
    }

    @Test(arguments: [
        ("main", Fixtures.macBookID), ("1", Fixtures.macBookID), ("focused", Fixtures.macBookID),
        ("2", Fixtures.externalID), (Fixtures.externalID.key, Fixtures.externalID),
    ])
    func `main, a reading-order ordinal and a key each name their display`(selector: String, display: DisplayID) {
        let result = CommandResolver.resolveSwitch(workspace: "3", display: selector, in: desk())

        #expect(
            result
                == resolved([.switchToNumber(3, display: display)], display: display, acted: on(workspace3, in: desk()))
        )
    }

    @Test func `an unknown number gives no such workspace with the selectors that exist`() throws {
        var state = desk()
        let index = try #require(state.workspaces.firstIndex { $0.id == workspace3 })
        state.workspaces[index].number = nil
        expectInvariantsHold(state)

        let result = CommandResolver.resolveSwitch(workspace: "7", display: nil, in: state)

        #expect(
            result
                == .failure(
                    CommandReply.Failure(
                        code: .noSuchWorkspace, message: "No workspace 7", choices: ["1", "2", "id:3"])))
    }

    @Test(arguments: ["8", "id:12", "Mail", "10", "0", "id:+3", "id:03", "id:-3"])
    func `a selector that matches no workspace gives no such workspace`(selector: String) {
        let result = CommandResolver.resolveSwitch(workspace: selector, display: nil, in: desk())

        #expect(
            result
                == .failure(
                    CommandReply.Failure(
                        code: .noSuchWorkspace, message: "No workspace \(selector)", choices: ["1", "2", "3"])))
    }

    @Test(arguments: [Fixtures.mainDisplay.id.key, "3", "0", "-1", "+1", "01", "not-a-key", "D4E2A7C9#x"])
    func `a display that is not connected gives no such display with the connected keys`(selector: String) {
        let result = CommandResolver.resolveSwitch(workspace: "1", display: selector, in: desk())

        #expect(
            result
                == .failure(
                    CommandReply.Failure(
                        code: .noSuchDisplay, message: "No display \(selector)", choices: connectedKeys)))
    }

    @Test func `with no main display known, the focused display is no such display`() {
        var state = desk()
        for index in state.displays.indices { state.displays[index].isMain = false }
        state.focusedDisplay = nil

        let result = CommandResolver.resolveSwitch(workspace: "1", display: "focused", in: state)

        // With no main display, reading order is by frame alone, and the AW2724HF is on the left.
        #expect(
            result
                == .failure(
                    CommandReply.Failure(
                        code: .noSuchDisplay, message: "No focused display", choices: [external.key, macBook.key])))
    }

    @Test func `a name is matched without case and a shared name is ambiguous`() {
        var state = desk()
        _ = state.handle(.rename(workspace3, to: "Mail"))
        expectInvariantsHold(state)

        let one = CommandResolver.resolveSwitch(workspace: "mAIL", display: "focused", in: state)
        _ = state.handle(.rename(workspace2, to: "MAIL"))
        let two = CommandResolver.resolveSwitch(workspace: "mail", display: "focused", in: state)

        #expect(
            one == resolved([.switchToNumber(3, display: macBook)], display: macBook, acted: on(workspace3, in: state)))
        #expect(
            two
                == .failure(
                    CommandReply.Failure(
                        code: .ambiguous, message: "2 workspaces are named mail", choices: ["id:2", "id:3"])))
    }

    @Test(arguments: ["id:3", "Spare"])
    func `an unnumbered workspace resolves to switchTo with its id and display`(selector: String) throws {
        var state = desk()
        _ = state.handle(.rename(workspace3, to: "Spare"))
        let index = try #require(state.workspaces.firstIndex { $0.id == workspace3 })
        state.workspaces[index].number = nil
        expectInvariantsHold(state)

        let result = CommandResolver.resolveSwitch(workspace: selector, display: "2", in: state)

        #expect(
            result
                == resolved(
                    [.switchTo(workspace3, display: external)], display: external, acted: on(workspace3, in: state)))
    }

    @Test func `id selects a numbered workspace too, which resolves to its number`() {
        let result = CommandResolver.resolveSwitch(workspace: "id:3", display: "focused", in: desk())

        #expect(
            result
                == resolved([.switchToNumber(3, display: macBook)], display: macBook, acted: on(workspace3, in: desk()))
        )
    }

    /// A display with no name is named by its key, as a move's announce names it.
    @Test(arguments: [false, true], ["main", "focused"])
    func `a workspace the other display shows is refused, naming move-workspace, swap and focus-display`(
        isNamed: Bool, selector: String
    ) {
        var state = desk()
        let (macBookName, externalName) =
            isNamed ? ("Built-in Retina Display", "AW2724HF") : (macBook.key, external.key)
        if isNamed {
            for index in state.displays.indices {
                state.displays[index].name = state.displays[index].id == macBook ? macBookName : externalName
            }
        }

        let result = CommandResolver.resolveSwitch(workspace: "2", display: selector, in: state)

        #expect(
            result
                == .failure(
                    CommandReply.Failure(
                        code: .refused,
                        message:
                            "Workspace 2 is shown on \(externalName); use koko move-workspace or koko swap to bring it to \(macBookName), or koko focus-display '\(external.key)' to go there",
                        choices: [])))
    }

    // MARK: switch with no --display

    @Test func `switch with no display sends a hidden workspace to its own display, the AW2724HF it prefers`() {
        var state = desk()
        state.prefer([3: external])
        #expect(state.targetDisplay == macBook)

        let result = CommandResolver.resolveSwitch(workspace: "3", display: nil, in: state)

        #expect(
            result
                == resolved([.switchToOwnDisplay(workspace3)], display: external, acted: on(workspace3, in: state)))
    }

    @Test func `switch with no display to a workspace the other display shows is not refused and names that display`() {
        let state = desk()

        let result = CommandResolver.resolveSwitch(workspace: "2", display: nil, in: state)

        #expect(
            result
                == resolved([.switchToOwnDisplay(workspace2)], display: external, acted: on(workspace2, in: state)))
    }

    @Test(arguments: ["id:3", "Spare"])
    func `switch with no display sends an empty unnumbered workspace to the main display`(selector: String) throws {
        var state = desk()
        _ = state.handle(.rename(workspace3, to: "Spare"))
        let index = try #require(state.workspaces.firstIndex { $0.id == workspace3 })
        state.workspaces[index].number = nil
        state.focusedDisplay = external
        expectInvariantsHold(state)

        let result = CommandResolver.resolveSwitch(workspace: selector, display: nil, in: state)

        #expect(
            result == resolved([.switchToOwnDisplay(workspace3)], display: macBook, acted: on(workspace3, in: state)))
    }

    // MARK: move-workspace

    private static let unnumbered = WorkspaceID(rawValue: 4)

    /// `desk()` with Workspace 4, hidden and without a number, and the focus
    /// on the AW2724HF when `focusOnAW`.
    private func moveDesk(focusOnAW: Bool) throws -> WorkspaceState {
        var state = desk()
        _ = state.handle(.newWorkspace)
        _ = state.handle(.switchTo(workspace1))
        let index = try #require(state.workspaces.firstIndex { $0.id == Self.unnumbered })
        state.workspaces[index].number = nil
        if focusOnAW { _ = state.handle(.switchToNumber(2, display: nil)) }
        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        #expect(state.targetDisplay == (focusOnAW ? external : macBook))
        return state
    }

    @Test(arguments: [
        (
            false, "2", "main", [Event.moveWorkspaceToDisplay(from: Fixtures.externalID, to: Fixtures.macBookID)],
            Fixtures.macBookID
        ),
        (
            false, "1", "2", [.moveWorkspaceToDisplay(from: Fixtures.macBookID, to: Fixtures.externalID)],
            Fixtures.externalID
        ),
        (
            false, "3", Fixtures.externalID.key, [.switchTo(WorkspaceID(rawValue: 3), display: Fixtures.externalID)],
            Fixtures.externalID
        ),
        (false, "id:4", "main", [.switchTo(unnumbered, display: Fixtures.macBookID)], Fixtures.macBookID),
        (false, "2", "2", [], Fixtures.externalID),
        (
            true, "1", "focused", [.moveWorkspaceToDisplay(from: Fixtures.macBookID, to: Fixtures.externalID)],
            Fixtures.externalID
        ),
        (true, "2", "focused", [], Fixtures.externalID),
    ])
    func `move-workspace moves, switches or does nothing by where the workspace is shown`(
        focusOnAW: Bool, workspace: String, display: String, events: [Event], destination: DisplayID
    ) throws {
        let state = try moveDesk(focusOnAW: focusOnAW)

        let result = CommandResolver.resolveMoveWorkspace(workspace: workspace, display: display, in: state)

        #expect(result == resolved(events, display: destination, acted: try on(workspace, in: state)))
    }

    @Test func `with one display, move-workspace switches a hidden workspace there or does nothing`() {
        var state = Fixtures.launchedState(displays: Fixtures.lidClosed)
        _ = state.handle(.newWorkspace)
        _ = state.handle(.switchTo(workspace1))
        expectInvariantsHold(state)
        #expect(state.desk.shown == [external: workspace1])
        #expect(state.workspaces.map(\.id) == [workspace1, workspace2])

        let shown = CommandResolver.resolveMoveWorkspace(workspace: "1", display: "main", in: state)
        let hidden = CommandResolver.resolveMoveWorkspace(workspace: "2", display: "main", in: state)

        #expect(shown == resolved([], display: external, acted: on(workspace1, in: state)))
        #expect(
            hidden
                == resolved(
                    [.switchTo(workspace2, display: external)], display: external, acted: on(workspace2, in: state)))
    }

    @Test(arguments: [
        (
            "7", "main",
            CommandReply.Failure(code: .noSuchWorkspace, message: "No workspace 7", choices: ["1", "2", "3"])
        ),
        (
            "2", "3",
            CommandReply.Failure(
                code: .noSuchDisplay, message: "No display 3",
                choices: [Fixtures.macBookID.key, Fixtures.externalID.key])
        ),
        (
            "2", "0",
            CommandReply.Failure(
                code: .noSuchDisplay, message: "No display 0",
                choices: [Fixtures.macBookID.key, Fixtures.externalID.key])
        ),
        (
            "2", Fixtures.mainDisplay.id.key,
            CommandReply.Failure(
                code: .noSuchDisplay, message: "No display \(Fixtures.mainDisplay.id.key)",
                choices: [Fixtures.macBookID.key, Fixtures.externalID.key])
        ),
        (
            "mail", "main",
            CommandReply.Failure(code: .ambiguous, message: "2 workspaces are named mail", choices: ["id:2", "id:3"])
        ),
    ])
    func `move-workspace and swap refuse an unknown workspace or display with Issue 04's codes and choices`(
        workspace: String, display: String, failure: CommandReply.Failure
    ) {
        var state = desk()
        _ = state.handle(.rename(workspace2, to: "Mail"))
        _ = state.handle(.rename(workspace3, to: "MAIL"))
        expectInvariantsHold(state)

        let result = CommandResolver.resolveMoveWorkspace(workspace: workspace, display: display, in: state)
        let swap = CommandResolver.resolveSwap(workspace: workspace, display: display, in: state)

        #expect(result == .failure(failure))
        #expect(swap == .failure(failure))
    }

    // MARK: swap

    @Test(arguments: [
        (
            false, "2", "main", [Event.swapShownWorkspaces(from: Fixtures.externalID, to: Fixtures.macBookID)],
            Fixtures.macBookID
        ),
        (
            false, "1", "2", [.swapShownWorkspaces(from: Fixtures.macBookID, to: Fixtures.externalID)],
            Fixtures.externalID
        ),
        (false, "2", "2", [], Fixtures.externalID),
        (
            true, "1", "focused", [.swapShownWorkspaces(from: Fixtures.macBookID, to: Fixtures.externalID)],
            Fixtures.externalID
        ),
        (true, "2", "focused", [], Fixtures.externalID),
    ])
    func
        `swap exchanges a workspace another display shows with the named display's, and does nothing when that display shows it`(
            focusOnAW: Bool, workspace: String, display: String, events: [Event], destination: DisplayID
        ) throws
    {
        let state = try moveDesk(focusOnAW: focusOnAW)

        let result = CommandResolver.resolveSwap(workspace: workspace, display: display, in: state)

        #expect(result == resolved(events, display: destination, acted: try on(workspace, in: state)))
    }

    @Test(arguments: [("3", "Workspace 3"), ("id:4", "Workspace 4")])
    func `swap refuses a workspace no display shows and names move-workspace`(workspace: String, name: String) throws {
        let state = try moveDesk(focusOnAW: false)

        let result = CommandResolver.resolveSwap(workspace: workspace, display: "main", in: state)

        #expect(
            result
                == .failure(
                    CommandReply.Failure(
                        code: .refused,
                        message: "workspace \(name) is not shown on any display; use koko move-workspace",
                        choices: [])))
    }

    // MARK: send and zone

    /// Arrangement A with Terminal's window 11 in Workspace 1 on the MacBook
    /// and Notes' window 21 in Workspace 2 on the AW2724HF, then
    /// `extraWorkspaces` hidden empty workspaces from Workspace 3 on, the
    /// last one named `lastName`. Notes' window gets the focus last, so the
    /// AW2724HF is the focused display and window 21 its front window.
    private func frontDesk(extraWorkspaces: Int = 1, lastName: String = "") -> WorkspaceState {
        var state = TwoDisplayDesk.launched()
        for count in 1...extraWorkspaces {
            _ = state.handle(.newWorkspace)
            if let prompt = state.namePrompt {
                _ = state.handle(.rename(prompt, to: count == extraWorkspaces ? lastName : ""))
            }
        }
        _ = state.handle(.switchTo(workspace1))
        _ = state.handle(.activated(pid: 502, focusedWindow: 21))
        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        #expect(state.targetDisplay == external)
        #expect(state.targetWorkspace?.lastFocused == MemberID(rawValue: 2))
        return state
    }

    private func refused(_ message: String) -> Result<CommandResolver.Resolved, CommandReply.Failure> {
        .failure(CommandReply.Failure(code: .refused, message: message, choices: []))
    }

    private let showAllIsOn = "show all is on; run koko show-all --off first"

    @Test func `send 3 resolves to sendFrontWindow and zone 2 to putFrontWindowInZone`() {
        let state = frontDesk()

        #expect(
            CommandResolver.resolveSend(workspace: "3", in: state)
                == resolved(
                    [.sendFrontWindow(toNumber: 3)], display: external,
                    acted: on(workspace3, in: state, window: notesWindow)))
        #expect(
            CommandResolver.resolveZone(2, in: state)
                == resolved(
                    [.putFrontWindowInZone(2)], display: external, acted: on(workspace2, in: state, window: notesWindow)
                ))
    }

    @Test func `zone --seat sends the snap with seating and names the active variant it seats`() throws {
        var state = frontDesk()
        let index = try #require(state.workspaces.firstIndex { $0.id == workspace2 })
        state.workspaces[index].variants.append(state.workspaces[index].variants[0])
        state.workspaces[index].variants[1].name = "B"
        state.workspaces[index].activeVariant = 1
        expectInvariantsHold(state)

        #expect(
            CommandResolver.resolveZone(2, seats: true, in: state)
                == resolved(
                    [.putFrontWindowInZone(2, seats: true)], display: external,
                    acted: on(workspace2, in: state, window: notesWindow, variant: 1)))
        #expect(
            CommandResolver.resolveZone(1, window: 2, seats: true, in: state)
                == resolved(
                    [.putWindowInZone(WindowKey(rawValue: 2), zone: 1, seats: true)], display: external,
                    acted: on(workspace2, in: state, window: notesWindow, variant: 1)))
    }

    @Test func `a plain zone while building on the build display names the active variant it seats`() throws {
        var state = frontDesk()
        let index = try #require(state.workspaces.firstIndex { $0.id == workspace2 })
        state.workspaces[index].variants.append(state.workspaces[index].variants[0])
        state.workspaces[index].variants[1].name = "B"
        state.workspaces[index].activeVariant = 1
        _ = state.handle(.setBuildMode(true))
        expectInvariantsHold(state)
        #expect(state.desk.buildDisplay == external)

        #expect(
            CommandResolver.resolveZone(2, in: state)
                == resolved(
                    [.putFrontWindowInZone(2)], display: external,
                    acted: on(workspace2, in: state, window: notesWindow, variant: 1)))
        #expect(
            CommandResolver.resolveZone(1, window: 2, in: state)
                == resolved(
                    [.putWindowInZone(WindowKey(rawValue: 2), zone: 1, seats: false)], display: external,
                    acted: on(workspace2, in: state, window: notesWindow, variant: 1)))
    }

    enum NoFrontWindow: CaseIterable {
        case noMostRecentlyFocusedMember, leftAlone
    }

    @Test(arguments: NoFrontWindow.allCases)
    func `send or zone with no front window is refused`(_ situation: NoFrontWindow) throws {
        var state = frontDesk()
        let index = try #require(state.workspaces.firstIndex { $0.id == workspace2 })
        switch situation {
        case .noMostRecentlyFocusedMember: state.workspaces[index].lastFocused = nil
        case .leftAlone: state.windows[WindowKey(rawValue: 2)]?.isLeftAlone = true
        }
        expectInvariantsHold(state)

        #expect(CommandResolver.resolveSend(workspace: "3", in: state) == refused("no front window"))
        #expect(CommandResolver.resolveZone(1, in: state) == refused("no front window"))
    }

    @Test func `zone past the layout gives no such zone with the zone numbers`() throws {
        var state = frontDesk()
        let noSuchZone = { (choices: [String]) -> Result<CommandResolver.Resolved, CommandReply.Failure> in
            .failure(CommandReply.Failure(code: .noSuchZone, message: "No zone 3", choices: choices))
        }

        #expect(CommandResolver.resolveZone(3, in: state) == noSuchZone(["1", "2"]))
        let index = try #require(state.workspaces.firstIndex { $0.id == workspace2 })
        state.workspaces[index].lastFocused = nil
        #expect(CommandResolver.resolveZone(3, in: state) == noSuchZone(["1", "2"]))
        state.workspaces[index].arrangements[state.currentConfiguration]?.zoneLayout = nil
        expectInvariantsHold(state)
        #expect(CommandResolver.resolveZone(3, in: state) == noSuchZone([]))
    }

    /// The socket decodes any `Int`, so a zone below 1 reaches the resolver.
    @Test(arguments: [0, -1, Int.min])
    func `zone below 1 gives no such zone`(number: Int) {
        #expect(
            CommandResolver.resolveZone(number, in: frontDesk())
                == .failure(CommandReply.Failure(code: .noSuchZone, message: "No zone \(number)", choices: ["1", "2"])))
    }

    @Test func `zone and send during show all are refused`() {
        var state = frontDesk()
        _ = state.handle(.showAll)
        expectInvariantsHold(state)
        #expect(state.desk.view == .showingAll)

        #expect(CommandResolver.resolveZone(1, in: state) == refused(showAllIsOn))
        #expect(CommandResolver.resolveZone(9, in: state) == refused(showAllIsOn))
        #expect(CommandResolver.resolveSend(workspace: "3", in: state) == refused(showAllIsOn))
    }

    /// A CLI command that would move windows, each valid on `moveDesk()`.
    enum MoveCommand: CaseIterable, Sendable {
        case `switch`, moveWorkspace, swap, send, sendWindow, new, delete, template, variant, variantDeleteActive,
            zone, zoneWindow
    }

    /// `frontDesk()` with a second variant on Workspace 2, the AW2724HF's.
    private func moveDesk() throws -> WorkspaceState {
        var state = frontDesk()
        let index = try #require(state.workspaces.firstIndex { $0.id == workspace2 })
        state.workspaces[index].variants.append(
            Variant(name: "stacked", arrangements: state.workspaces[index].variants[0].arrangements))
        expectInvariantsHold(state)
        return state
    }

    private func resolve(
        _ command: MoveCommand, in state: WorkspaceState
    ) -> Result<CommandResolver.Resolved, CommandReply.Failure> {
        switch command {
        case .switch: CommandResolver.resolveSwitch(workspace: "3", display: nil, in: state)
        case .moveWorkspace: CommandResolver.resolveMoveWorkspace(workspace: "3", display: "main", in: state)
        case .swap: CommandResolver.resolveSwap(workspace: "2", display: "main", in: state)
        case .send: CommandResolver.resolveSend(workspace: "3", in: state)
        case .sendWindow: CommandResolver.resolveSend(window: 1, workspace: "3", in: state)
        case .new: CommandResolver.resolveNew(name: "Mail", display: nil, in: state)
        case .delete:
            CommandResolver.resolveDelete(
                workspace: "3", into: "1", display: nil, rules: [], profiles: [], in: state)
        case .template:
            CommandResolver.resolveTemplate(name: "Halves", workspace: "2", templates: templates, in: state)
        case .variant: CommandResolver.resolveVariant("2", workspace: "2", in: state)
        case .variantDeleteActive: CommandResolver.resolveVariantDelete("1", workspace: "2", in: state)
        case .zone: CommandResolver.resolveZone(1, in: state)
        case .zoneWindow: CommandResolver.resolveZone(1, window: 1, in: state)
        }
    }

    @Test(arguments: MoveCommand.allCases)
    func `a command that would move windows resolves in the normal view and is refused during show all`(
        _ command: MoveCommand
    ) throws {
        var state = try moveDesk()
        #expect((try? resolve(command, in: state).get()) != nil)

        _ = state.handle(.showAll)
        expectInvariantsHold(state)

        #expect(resolve(command, in: state) == refused(showAllIsOn))
    }

    @Test(arguments: ["id:10", "spare"])
    func `send to an unnumbered workspace is refused`(selector: String) {
        let state = frontDesk(extraWorkspaces: 8, lastName: "Spare")
        #expect(state.workspaces.count == 10)
        #expect(state.workspaces.last?.id == WorkspaceID(rawValue: 10))
        #expect(state.workspaces.last?.number == nil)

        #expect(
            CommandResolver.resolveSend(workspace: selector, in: state) == refused("send needs a numbered workspace"))
    }

    @Test func `send to an unknown workspace names it before the front window is checked`() throws {
        var state = frontDesk()
        let index = try #require(state.workspaces.firstIndex { $0.id == workspace2 })
        state.workspaces[index].lastFocused = nil

        #expect(
            CommandResolver.resolveSend(workspace: "7", in: state)
                == .failure(
                    CommandReply.Failure(code: .noSuchWorkspace, message: "No workspace 7", choices: ["1", "2", "3"])))
    }

    @Test func `send to the window's own workspace answers changed false`() {
        let state = frontDesk()
        var sent = state

        let result = CommandResolver.resolveSend(workspace: "2", in: state)
        _ = sent.handle(.sendFrontWindow(toNumber: 2))

        #expect(result == resolved([], display: external, acted: on(workspace2, in: state, window: notesWindow)))
        #expect(sent == state)
    }

    // MARK: send and zone with --window

    /// A resolution whose display may be nil, as `send --window` gives for
    /// a window that ends up parked.
    private func resolved(
        _ events: [Event], endingOn display: DisplayID?, messages: [String] = [],
        acted: CommandReply.Acted = CommandReply.Acted()
    ) -> Result<CommandResolver.Resolved, CommandReply.Failure> {
        .success(
            CommandResolver.Resolved(
                events: events, messages: messages,
                resolution: CommandResolution(display: display, isFocusOnly: false, acted: acted)))
    }

    private let terminal = WindowKey(rawValue: 1)

    @Test func `an unknown key gives no such window with the tracked keys`() {
        var state = frontDesk()
        state.windows[terminal]?.isLeftAlone = true
        let noSuchWindow = Result<CommandResolver.Resolved, CommandReply.Failure>.failure(
            CommandReply.Failure(code: .noSuchWindow, message: "No window 9", choices: ["1", "2"]))

        #expect(CommandResolver.resolveSend(window: 9, workspace: "7", in: state) == noSuchWindow)
        #expect(CommandResolver.resolveZone(1, window: 9, in: state) == noSuchWindow)
    }

    @Test func `a left-alone window is refused for send and zone`() {
        var state = frontDesk()
        state.windows[terminal]?.isLeftAlone = true
        expectInvariantsHold(state)

        #expect(CommandResolver.resolveSend(window: 1, workspace: "7", in: state) == refused("window 1 is left alone"))
        #expect(CommandResolver.resolveZone(9, window: 1, in: state) == refused("window 1 is left alone"))
    }

    @Test func `zone for a window in a hidden workspace is refused`() {
        var state = frontDesk()
        _ = state.handle(.sendWindow(terminal, to: workspace3))
        expectInvariantsHold(state)

        #expect(
            CommandResolver.resolveZone(1, window: 1, in: state)
                == refused("window 1 is not shown; switch to its workspace first"))
        #expect(
            CommandResolver.resolveZone(9, window: 1, in: state)
                == refused("window 1 is not shown; switch to its workspace first"))
    }

    @Test func `zone with a key past the layout gives no such zone, and during show all is refused`() throws {
        var state = frontDesk()
        let noSuchZone = { (number: Int, choices: [String]) -> Result<CommandResolver.Resolved, CommandReply.Failure> in
            .failure(CommandReply.Failure(code: .noSuchZone, message: "No zone \(number)", choices: choices))
        }

        // The window's own display, not the focused one.
        #expect(
            CommandResolver.resolveZone(2, window: 1, in: state)
                == resolved(
                    [.putWindowInZone(terminal, zone: 2)], endingOn: macBook,
                    acted: on(workspace1, in: state, window: terminalWindow)))
        #expect(CommandResolver.resolveZone(3, window: 1, in: state) == noSuchZone(3, ["1", "2"]))
        #expect(CommandResolver.resolveZone(0, window: 1, in: state) == noSuchZone(0, ["1", "2"]))
        var noLayout = state
        let index = try #require(noLayout.workspaces.firstIndex { $0.id == workspace1 })
        noLayout.workspaces[index].arrangements[noLayout.currentConfiguration]?.zoneLayout = nil
        expectInvariantsHold(noLayout)
        #expect(CommandResolver.resolveZone(1, window: 1, in: noLayout) == noSuchZone(1, []))

        _ = state.handle(.showAll)
        expectInvariantsHold(state)
        #expect(CommandResolver.resolveZone(1, window: 1, in: state) == refused(showAllIsOn))
    }

    @Test
    func `send with a key reaches an unnumbered workspace by id and names the display the window ends on`() {
        var state = frontDesk(extraWorkspaces: 8, lastName: "Spare")
        let spare = WorkspaceID(rawValue: 10)
        #expect(state.workspaces.last?.id == spare)
        #expect(state.workspaces.last?.number == nil)

        let toSpare = on(spare, in: state, window: terminalWindow)
        let toTwo = on(workspace2, in: state, window: terminalWindow)
        #expect(
            CommandResolver.resolveSend(window: 1, workspace: "id:10", in: state)
                == resolved([.sendWindow(terminal, to: spare)], endingOn: nil, acted: toSpare))
        #expect(
            CommandResolver.resolveSend(window: 1, workspace: "spare", in: state)
                == resolved([.sendWindow(terminal, to: spare)], endingOn: nil, acted: toSpare))
        #expect(
            CommandResolver.resolveSend(window: 1, workspace: "2", in: state)
                == resolved([.sendWindow(terminal, to: workspace2)], endingOn: external, acted: toTwo))
        #expect(
            CommandResolver.resolveSend(window: 1, workspace: "Nope", in: state)
                == .failure(
                    CommandReply.Failure(
                        code: .noSuchWorkspace, message: "No workspace Nope",
                        choices: ["1", "2", "3", "4", "5", "6", "7", "8", "9", "id:10"])))

        _ = state.handle(.showAll)
        expectInvariantsHold(state)
        #expect(CommandResolver.resolveSend(window: 1, workspace: "id:10", in: state) == refused(showAllIsOn))
    }

    @Test func `send with a key to the window's own workspace answers changed false`() {
        let state = frontDesk()
        var sent = state

        let result = CommandResolver.resolveSend(window: 1, workspace: "1", in: state)
        _ = sent.handle(.sendWindow(terminal, to: workspace1))

        #expect(result == resolved([], endingOn: macBook, acted: on(workspace1, in: state, window: terminalWindow)))
        #expect(sent == state)
    }

    // MARK: focus

    private let notesKey = WindowKey(rawValue: 2)

    /// `frontDesk()` with the focus moved to the MacBook by a click on its bare desktop.
    private func focusDesk() -> WorkspaceState {
        var state = frontDesk()
        TwoDisplayDesk.focus(macBook, in: &state)
        expectInvariantsHold(state)
        #expect(state.focusedDisplay == macBook)
        return state
    }

    private func focusResolved(_ key: WindowKey, on display: DisplayID) -> Result<
        CommandResolver.Resolved, CommandReply.Failure
    > {
        let app = key == notesKey ? "com.apple.Notes" : "com.apple.Terminal"
        return .success(
            CommandResolver.Resolved(
                events: [.focusWindow(key)],
                resolution: CommandResolution(
                    display: display, isFocusOnly: true,
                    acted: CommandReply.Acted(window: CommandReply.Window(key: key.rawValue, app: app)))))
    }

    @Test func `focus resolves a shown window to focusWindow with its display and focusOnly`() throws {
        let result = CommandResolver.resolveFocus(window: 2, in: focusDesk())

        #expect(result == focusResolved(notesKey, on: external))
        let resolved = try result.get()
        #expect(resolved.messages == [])
        #expect(resolved.resolution.workspace == nil)
    }

    enum Unfocusable: CaseIterable, Sendable {
        case unknown, leftAlone, hidden
    }

    @Test(arguments: Unfocusable.allCases)
    func `focus refuses an unknown, left-alone or hidden window as listed`(_ situation: Unfocusable) {
        var state = focusDesk()
        let key: Int
        let expected: CommandReply.Failure
        switch situation {
        case .unknown:
            key = 9
            expected = CommandReply.Failure(code: .noSuchWindow, message: "No window 9", choices: ["1", "2"])
        case .leftAlone:
            _ = state.handle(
                .observed(
                    Fixtures.observation(
                        displays: Fixtures.arrangementA,
                        apps: [
                            Fixtures.app(pid: 501, windows: [Fixtures.window(11, TwoDisplayDesk.terminalFrame)]),
                            Fixtures.app(
                                pid: 502, bundleID: "com.apple.Notes",
                                windows: [Fixtures.window(21, TwoDisplayDesk.notesFrame, isMinimized: true)]),
                        ])))
            #expect(state.windows[notesKey]?.isLeftAlone == true)
            key = 2
            expected = CommandReply.Failure(code: .refused, message: "window 2 is left alone", choices: [])
        case .hidden:
            _ = state.handle(.sendWindow(notesKey, to: workspace3))
            guard case .parked = state.windows[notesKey]?.visibility else {
                Issue.record("window 2 is not parked")
                return
            }
            key = 2
            expected = CommandReply.Failure(
                code: .refused, message: "window 2 is not shown; switch to its workspace first", choices: [])
        }
        expectInvariantsHold(state)

        #expect(CommandResolver.resolveFocus(window: key, in: state) == .failure(expected))
    }

    @Test func `focus during show all resolves a window of a hidden workspace`() {
        var state = focusDesk()
        _ = state.handle(.sendWindow(notesKey, to: workspace3))
        _ = state.handle(.showAll)
        expectInvariantsHold(state)

        #expect(CommandResolver.resolveFocus(window: 2, in: state) == focusResolved(notesKey, on: external))
    }

    // MARK: focus-display

    @Test(arguments: [
        ("focused", Fixtures.macBookID), ("main", Fixtures.macBookID), ("1", Fixtures.macBookID),
        ("2", Fixtures.externalID), (Fixtures.externalID.key, Fixtures.externalID),
    ])
    func `focus-display resolves each kind of selector to focusDisplay with that display and focusOnly`(
        selector: String, display: DisplayID
    ) {
        let result = CommandResolver.resolveFocusDisplay(display: selector, in: desk())

        #expect(result == resolved([.focusDisplay(display)], display: display, isFocusOnly: true))
    }

    @Test func `focus-display during show all and in build mode resolves as in the normal view`() {
        var showingAll = desk()
        _ = showingAll.handle(.showAll)
        var building = desk()
        _ = building.handle(.setBuildMode(true))

        for state in [showingAll, building] {
            expectInvariantsHold(state)
            #expect(
                CommandResolver.resolveFocusDisplay(display: "2", in: state)
                    == resolved([.focusDisplay(external)], display: external, isFocusOnly: true))
        }
    }

    @Test(arguments: ["3", "GONE#0", "not-a-key"])
    func `focus-display of a display that is not connected gives no such display with the connected keys`(
        selector: String
    ) {
        let result = CommandResolver.resolveFocusDisplay(display: selector, in: desk())

        #expect(
            result
                == .failure(
                    CommandReply.Failure(
                        code: .noSuchDisplay, message: "No display \(selector)", choices: connectedKeys)))
    }

    // MARK: rename, delete and show-all

    /// A resolution with no display, as `rename` and `show-all` give.
    private func displayless(
        _ events: [Event], acted: CommandReply.Acted = CommandReply.Acted()
    ) -> Result<CommandResolver.Resolved, CommandReply.Failure> {
        .success(
            CommandResolver.Resolved(
                events: events, resolution: CommandResolution(display: nil, isFocusOnly: false, acted: acted)))
    }

    @Test(arguments: ["2", "id:2", "workspace 2"])
    func `rename resolves to rename with the workspace id`(selector: String) {
        #expect(
            CommandResolver.resolveRename(workspace: selector, name: " Mail ", in: desk())
                == displayless([.rename(workspace2, to: " Mail ")], acted: on(workspace2, in: desk())))
    }

    @Test func `rename of an unknown workspace or to a blank name is refused`() {
        #expect(
            CommandResolver.resolveRename(workspace: "7", name: "Mail", in: desk())
                == .failure(
                    CommandReply.Failure(code: .noSuchWorkspace, message: "No workspace 7", choices: ["1", "2", "3"])))
        #expect(
            CommandResolver.resolveRename(workspace: "2", name: " \n", in: desk()) == refused("rename needs a name"))
    }

    @Test(arguments: ["2", "id:2", "workspace 2"])
    func `renumber resolves to renumberWorkspace with the workspace id and names it`(selector: String) {
        #expect(
            CommandResolver.resolveRenumber(workspace: selector, number: 3, in: desk())
                == displayless([.renumberWorkspace(workspace2, to: 3)], acted: on(workspace2, in: desk())))
    }

    @Test func `renumber to the number the workspace has resolves to no events`() {
        #expect(
            CommandResolver.resolveRenumber(workspace: "2", number: 2, in: desk())
                == displayless([], acted: on(workspace2, in: desk())))
    }

    @Test func `renumber of an unknown workspace lists the choices, and a number outside 1 to 9 is refused`() {
        #expect(
            CommandResolver.resolveRenumber(workspace: "Mail", number: 1, in: desk())
                == .failure(
                    CommandReply.Failure(
                        code: .noSuchWorkspace, message: "No workspace Mail", choices: ["1", "2", "3"])))
        #expect(
            CommandResolver.resolveRenumber(workspace: "2", number: 10, in: desk())
                == refused("renumber needs a number from 1 to 9: 10"))
    }

    @Test func `show-all and show-all --off send showAll only when it changes the view`() {
        let normal = desk()
        var showingAll = desk()
        _ = showingAll.handle(.showAll)

        #expect(CommandResolver.resolveShowAll(off: false, in: normal) == displayless([.showAll]))
        #expect(CommandResolver.resolveShowAll(off: true, in: normal) == displayless([]))
        #expect(CommandResolver.resolveShowAll(off: false, in: showingAll) == displayless([]))
        #expect(CommandResolver.resolveShowAll(off: true, in: showingAll) == displayless([.showAll]))
    }

    private let buildModeIsOn = "build mode is on; finish it first (⌃⌥⌘M)"

    @Test(arguments: ["build mode", "name prompt"])
    func `show-all while building is refused, and show-all --off changes nothing`(mode: String) {
        var state = desk()
        _ = state.handle(mode == "build mode" ? .setBuildMode(true) : .newWorkspace)

        #expect(CommandResolver.resolveShowAll(off: false, in: state) == refused(buildModeIsOn))
        #expect(CommandResolver.resolveShowAll(off: true, in: state) == displayless([]))
    }

    @Test func `new on another display is refused while the build display's name prompt is open, and runs there`() {
        var prompting = desk()
        _ = prompting.handle(.newWorkspace)
        #expect(prompting.desk.buildDisplay == macBook)
        var building = desk()
        _ = building.handle(.setBuildMode(true))

        #expect(
            CommandResolver.resolveNew(name: "Mail", display: external.key, in: prompting) == refused(buildModeIsOn))
        #expect(
            CommandResolver.resolveNew(name: "Mail", display: "main", in: prompting)
                == resolved([.createWorkspace(name: "Mail", display: macBook)], display: macBook))
        #expect(
            CommandResolver.resolveNew(name: "Mail", display: external.key, in: building)
                == resolved([.createWorkspace(name: "Mail", display: external)], display: external))
    }

    /// Arrangement A with Workspace 3 "Mail" made on the AW2724HF, which
    /// keeps the focus: Workspace 1 on the MacBook, with `apps`' windows
    /// on the MacBook, Workspace 3 on the AW2724HF, and Workspace 2 hidden,
    /// the AW2724HF's `previous`.
    private func mailOnTheExternal(apps: [ObservedApp] = []) -> WorkspaceState {
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA, apps: apps)
        TwoDisplayDesk.focus(external, in: &state)
        _ = state.handle(.newWorkspace)
        _ = state.handle(.rename(workspace3, to: "Mail"))
        _ = state.handle(.setBuildMode(false))
        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace3])
        #expect(state.desk.previous[external] == workspace2)
        #expect(state.targetDisplay == external)
        return state
    }

    enum RefusedDelete: CaseIterable {
        case asManyWorkspacesAsDisplays, theWorkspaceCancelReturnsTo, anotherDisplaysWhenOnlyCancelsIsHidden
    }

    @Test(arguments: RefusedDelete.allCases)
    func `a delete koko refuses gives the reason`(_ situation: RefusedDelete) {
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA)
        if situation != .asManyWorkspacesAsDisplays {
            TwoDisplayDesk.focus(external, in: &state)
            _ = state.handle(.newWorkspace)
            expectInvariantsHold(state)
            #expect(state.namePrompt == workspace3)
            #expect(state.desk.buildDisplay == external)
            #expect(state.desk.previous[external] == workspace2)
        }
        let deleting = situation == .anotherDisplaysWhenOnlyCancelsIsHidden ? workspace1 : workspace2
        let display = state.targetDisplay ?? macBook
        #expect(state.deleteDestination(of: deleting, on: display) == nil)

        let result = CommandResolver.resolveDelete(
            workspace: deleting == workspace1 ? "1" : "2", into: deleting == workspace1 ? "2" : "1", display: nil,
            rules: [], profiles: [], in: state)

        #expect(
            result
                == refused(
                    situation == .asManyWorkspacesAsDisplays
                        ? "koko keeps at least one workspace per display"
                        : "the name prompt is open; name or cancel the new workspace first"))
    }

    @Test func `a delete of an unknown workspace is no such workspace, before the refusal`() {
        let state = Fixtures.launchedState(displays: Fixtures.arrangementA)

        #expect(
            CommandResolver.resolveDelete(
                workspace: "7", into: "8", display: nil, rules: [], profiles: [], in: state)
                == .failure(
                    CommandReply.Failure(code: .noSuchWorkspace, message: "No workspace 7", choices: ["1", "2"])))
    }

    @Test func `a delete into an unknown workspace is no such workspace, and into itself is refused`() {
        let state = mailOnTheExternal()

        #expect(
            CommandResolver.resolveDelete(
                workspace: "3", into: "7", display: nil, rules: [], profiles: [], in: state)
                == .failure(
                    CommandReply.Failure(code: .noSuchWorkspace, message: "No workspace 7", choices: ["1", "2", "3"])))
        #expect(
            CommandResolver.resolveDelete(
                workspace: "3", into: "id:3", display: nil, rules: [], profiles: [], in: state)
                == refused("delete --into names the workspace being deleted: id:3"))
    }

    @Test(
        arguments: [
            (1, "1", "Mail", nil, Fixtures.externalID, "1 window moved to Mail"),
            (2, "1", "3", "main", Fixtures.macBookID, "2 windows moved to Mail"),
            (2, "2", "Workspace 1", "main", Fixtures.macBookID, "0 windows moved to Workspace 1"),
        ] as [(Int, String, String, String?, DisplayID, String)])
    func `a delete sends the workspace --into names and counts the windows that join it`(
        windows: Int, deleting: String, into: String, displaySelector: String?, display: DisplayID, line: String
    ) throws {
        let terminal = Fixtures.app(
            pid: 501, bundleID: "com.apple.Terminal",
            windows: (1...windows).map {
                Fixtures.window(UInt32(10 + $0), Frame(x: 40, y: 60, width: 800, height: 500))
            })
        let state = mailOnTheExternal(apps: [terminal])
        let workspace = try #require(state.workspaces.first { $0.number == Int(deleting) })
        let destination = try #require(state.workspaces.first { $0.name == into || String($0.number ?? 0) == into })

        let result = CommandResolver.resolveDelete(
            workspace: deleting, into: into, display: displaySelector, rules: [], profiles: [], in: state)

        #expect(
            result
                == .success(
                    CommandResolver.Resolved(
                        events: [.delete(workspace.id, display: display, into: destination.id)], messages: [line],
                        resolution: CommandResolution(
                            display: display, isFocusOnly: false, acted: on(workspace.id, in: state)))))
    }

    @Test func `a delete lists the rules and each profile's preferred display it removes, from the settings`() {
        var state = mailOnTheExternal()
        let (slack, spotify, chrome) = (
            BundleID(rawValue: "com.tinyspeck.slackmacgap"), BundleID(rawValue: "com.spotify.client"),
            BundleID(rawValue: "com.google.Chrome")
        )
        let rules = [
            AppRule(app: slack, workspace: 3), AppRule(app: chrome, workspace: 1), AppRule(app: spotify, workspace: 3),
        ]
        // The state's own copy is not what the reply reads.
        state.appRules = []

        let profiles = [
            DisplayProfile(name: "trabalho", preferredDisplays: [3: "externo 01", 1: "built-in"]),
            DisplayProfile(name: "viagem", preferredDisplays: [1: "built-in"]),
            DisplayProfile(name: "casa", preferredDisplays: [3: "built-in"]),
        ]

        let result = CommandResolver.resolveDelete(
            workspace: "3", into: "2", display: nil, rules: rules, profiles: profiles, in: state)

        #expect(
            result
                == .success(
                    CommandResolver.Resolved(
                        events: [.delete(workspace3, display: external, into: workspace2)],
                        messages: [
                            "0 windows moved to Workspace 2",
                            "removed rule com.tinyspeck.slackmacgap → 3", "removed rule com.spotify.client → 3",
                            "removed preferred display externo 01 for 3 in trabalho",
                            "removed preferred display built-in for 3 in casa",
                        ],
                        resolution: CommandResolution(
                            display: external, isFocusOnly: false, wroteSettings: true,
                            acted: on(workspace3, in: state)))))
    }

    // MARK: new

    @Test func `the workspace added since a state is found by id, and none gives nil`() {
        let state = desk()
        var copy = state
        _ = copy.handle(.createWorkspace(name: "Mail", display: macBook))

        #expect(
            CommandReply.Workspace.added(before: state, after: copy)
                == CommandReply.Workspace(id: 4, number: 4, name: "Mail"))
        #expect(CommandReply.Workspace.added(before: state, after: state) == nil)
    }

    @Test func `new resolves to createWorkspace on the chosen display`() {
        var state = desk()
        TwoDisplayDesk.focus(external, in: &state)
        #expect(state.targetDisplay == external)

        #expect(
            CommandResolver.resolveNew(name: "Mail", display: "main", in: state)
                == resolved([.createWorkspace(name: "Mail", display: macBook)], display: macBook))
        #expect(
            CommandResolver.resolveNew(name: nil, display: nil, in: state)
                == resolved([.createWorkspace(name: nil, display: external)], display: external))
        #expect(
            CommandResolver.resolveNew(name: nil, display: "GONE#0", in: state)
                == .failure(
                    CommandReply.Failure(code: .noSuchDisplay, message: "No display GONE#0", choices: connectedKeys)))
    }

    // MARK: template and variant

    private let zoneIDsChanged = ["Zone ids changed; read koko state again."]
    private let reading = Template(name: "Reading", zones: [ZoneRect(0.2, 0, 0.6, 1)])
    private var templates: [Template] { BuiltInTemplates.all + [reading] }

    private func applied(
        _ event: Event, display: DisplayID?, acted: CommandReply.Acted
    ) -> Result<CommandResolver.Resolved, CommandReply.Failure> {
        .success(
            CommandResolver.Resolved(
                events: [event], messages: zoneIDsChanged,
                resolution: CommandResolution(display: display, isFocusOnly: false, acted: acted)))
    }

    private func template(_ name: String) throws -> Template {
        try #require(BuiltInTemplates.all.first { $0.name == name })
    }

    /// `desk()` with the MacBook's workspace in two variants, "side by
    /// side" (active) and "stacked".
    private func twoVariants() throws -> WorkspaceState {
        var state = desk()
        let index = try #require(state.workspaces.firstIndex { $0.id == workspace1 })
        state.workspaces[index].variants[0].name = "side by side"
        state.workspaces[index].variants.append(
            Variant(name: "stacked", arrangements: state.workspaces[index].variants[0].arrangements))
        expectInvariantsHold(state)
        return state
    }

    @Test func `a template name is matched without case and an unknown one lists the names`() throws {
        let state = desk()
        let thirds = try template("Thirds")

        #expect(
            CommandResolver.resolveTemplate(name: "thirds", workspace: "1", templates: templates, in: state)
                == applied(.applyTemplate(thirds, to: workspace1), display: macBook, acted: on(workspace1, in: state)))
        #expect(
            CommandResolver.resolveTemplate(name: " READING ", workspace: "1", templates: templates, in: state)
                == applied(.applyTemplate(reading, to: workspace1), display: macBook, acted: on(workspace1, in: state)))
        #expect(
            CommandResolver.resolveTemplate(name: "Nope", workspace: "1", templates: templates, in: state)
                == .failure(
                    CommandReply.Failure(
                        code: .noSuchTemplate, message: "No template Nope", choices: templates.map(\.name))))
        #expect(
            CommandResolver.resolveTemplate(name: " Nope ", workspace: "1", templates: templates, in: state)
                == .failure(
                    CommandReply.Failure(
                        code: .noSuchTemplate, message: "No template Nope", choices: templates.map(\.name))))
        #expect(templates.map(\.name).last == "Reading")
    }

    /// Variant names are unique under `caseInsensitiveCompare`, so the
    /// selector matches by the same rule: "STRASSE" finds "Straße".
    @Test func `a variant name matches the way variant names are kept unique`() throws {
        var state = try twoVariants()
        let index = try #require(state.workspaces.firstIndex { $0.id == workspace1 })
        state.workspaces[index].variants[1].name = "Straße"
        #expect(state.workspaces[index].refusal(forVariantName: "STRASSE") != nil)

        #expect(
            CommandResolver.resolveVariant("STRASSE", workspace: "1", in: state)
                == applied(
                    .applyVariant(1, to: workspace1), display: macBook, acted: on(workspace1, in: state, variant: 1)))
    }

    @Test func `a variant is matched by number or name and an unknown one lists them`() throws {
        let state = try twoVariants()

        for selector in ["2", "STACKED"] {
            #expect(
                CommandResolver.resolveVariant(selector, workspace: "1", in: state)
                    == applied(
                        .applyVariant(1, to: workspace1), display: macBook, acted: on(workspace1, in: state, variant: 1)
                    ))
        }
        for selector in ["5", "wide", "0", "99999999999999999999"] {
            #expect(
                CommandResolver.resolveVariant(selector, workspace: "1", in: state)
                    == .failure(
                        CommandReply.Failure(
                            code: .noSuchVariant, message: "No variant \(selector)",
                            choices: ["1", "2", "side by side", "stacked"])))
        }
    }

    @Test func `template or variant resolves with build mode on either display`() throws {
        var state = try twoVariants()
        TwoDisplayDesk.focus(external, in: &state)
        _ = state.handle(.setBuildMode(true))
        #expect(state.desk.buildDisplay == external)
        let halves = try template("Halves")

        for (selector, display, workspace) in [("1", macBook, workspace1), ("2", external, workspace2)] {
            #expect(
                CommandResolver.resolveTemplate(name: "Halves", workspace: selector, templates: templates, in: state)
                    == applied(.applyTemplate(halves, to: workspace), display: display, acted: on(workspace, in: state))
            )
            #expect(
                CommandResolver.resolveVariant("1", workspace: selector, in: state)
                    == applied(
                        .applyVariant(0, to: workspace), display: display, acted: on(workspace, in: state, variant: 0)))
        }
    }

    @Test
    func
        `variant --gather adds the gather after the variant and a line per window it would take from a hidden workspace`()
        throws
    {
        let notes = BundleID(rawValue: "com.apple.Notes")
        var state = Fixtures.launchedState(
            displays: Fixtures.arrangementA,
            apps: [
                Fixtures.app(pid: 501, windows: [Fixtures.window(11, TwoDisplayDesk.terminalFrame)]),
                Fixtures.app(
                    pid: 502, bundleID: notes.rawValue,
                    windows: [Fixtures.window(21, Frame(x: 100, y: 100, width: 600, height: 400))]),
            ])
        _ = state.handle(.newWorkspace)
        _ = state.handle(.switchTo(workspace1))
        _ = state.handle(.activated(pid: 502, focusedWindow: 21))
        _ = state.handle(.sendFrontWindow(toNumber: 3))
        let index = try #require(state.workspaces.firstIndex { $0.id == workspace1 })
        state.workspaces[index].variants.append(
            Variant(name: "stacked", arrangements: state.workspaces[index].variants[0].arrangements))
        _ = state.handle(.seatApp(notes, zone: 1, variant: 1, in: workspace1))
        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        #expect(state.workspaces.first { $0.id == workspace3 }?.members.values.map(\.app) == [notes])
        let acted = on(workspace1, in: state, variant: 1)

        #expect(
            CommandResolver.resolveVariant("stacked", workspace: "1", gathers: true, in: state)
                == resolved(
                    [.applyVariant(1, to: workspace1), .gather(on: macBook)], display: macBook,
                    messages: zoneIDsChanged + ["gathered window 2 (com.apple.Notes) from Workspace 3"], acted: acted))
        #expect(
            CommandResolver.resolveVariant("stacked", workspace: "1", in: state)
                == applied(.applyVariant(1, to: workspace1), display: macBook, acted: acted))
        #expect(
            CommandResolver.resolveVariant("1", workspace: "1", gathers: true, in: state)
                == resolved(
                    [.applyVariant(0, to: workspace1), .gather(on: macBook)], display: macBook,
                    messages: zoneIDsChanged, acted: on(workspace1, in: state, variant: 0)))
    }

    @Test func `template or variant of a workspace a display shows during show all, or of no workspace, is refused`()
        throws
    {
        var showingAll = try twoVariants()
        _ = showingAll.handle(.showAll)
        let showAllOn = CommandReply.Failure(code: .refused, message: showAllIsOn, choices: [])

        for selector in ["1", "2"] {
            #expect(
                CommandResolver.resolveTemplate(
                    name: "Halves", workspace: selector, templates: templates, in: showingAll) == .failure(showAllOn))
            #expect(CommandResolver.resolveVariant("1", workspace: selector, in: showingAll) == .failure(showAllOn))
        }
        for selector in ["7", "Mail", "id:9"] {
            #expect(
                CommandResolver.resolveVariant("1", workspace: selector, in: showingAll)
                    == .failure(
                        CommandReply.Failure(
                            code: .noSuchWorkspace, message: "No workspace \(selector)", choices: ["1", "2", "3"])))
        }
    }

    @Test func `template and variant of a hidden workspace resolve with no display, during show all too`() throws {
        var state = desk()
        let halves = try template("Halves")

        for showsAll in [false, true] {
            if showsAll { _ = state.handle(.showAll) }
            #expect(
                CommandResolver.resolveTemplate(name: "Halves", workspace: "3", templates: templates, in: state)
                    == applied(.applyTemplate(halves, to: workspace3), display: nil, acted: on(workspace3, in: state)))
            #expect(
                CommandResolver.resolveVariant("1", workspace: "id:3", in: state)
                    == applied(
                        .applyVariant(0, to: workspace3), display: nil, acted: on(workspace3, in: state, variant: 0)))
        }
        #expect(
            CommandResolver.resolveVariant("1", workspace: "3", gathers: true, in: state)
                == refusal("Workspace 3 is not shown; --gather brings windows into a shown workspace"))
    }

    // MARK: rule-set, rule-remove and prefer

    private let slack = BundleID(rawValue: "com.tinyspeck.slackmacgap")
    private let spotify = BundleID(rawValue: "com.spotify.client")
    private let terminalApp = BundleID(rawValue: "com.apple.Terminal")
    private let chrome = BundleID(rawValue: "com.google.Chrome")

    private var contextRules: [AppRule] {
        [AppRule(app: spotify, workspace: 5), AppRule(app: terminalApp, workspace: 1)]
    }

    /// Fixture A launched, so Workspaces 1 and 2, plus Workspace 3 named
    /// "Mail" added with `createWorkspace`.
    private func mailDesk() throws -> (state: WorkspaceState, mail: Workspace) {
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA)
        _ = state.handle(.createWorkspace(name: "Mail", display: nil))
        expectInvariantsHold(state)
        let mail = try #require(state.workspaces.first { $0.name == "Mail" })
        #expect(mail.number == 3)
        return (state, mail)
    }

    /// A rule command's resolution: `appRulesChanged` with the list, or
    /// no event when `isChanged` is false.
    private func ruled(
        _ rules: [AppRule], isChanged: Bool = true
    ) -> Result<CommandResolver.Resolved, CommandReply.Failure> {
        .success(
            CommandResolver.Resolved(
                events: isChanged ? [.appRulesChanged(rules: rules)] : [],
                resolution: CommandResolution(display: nil, isFocusOnly: false, wroteSettings: isChanged)))
    }

    /// The settings' profiles a `prefer` reads: `trabalho`, active, with a
    /// rule for the AW2724HF and workspace 4 preferring it, and `casa`.
    private var contextProfiles: [DisplayProfile] {
        [
            DisplayProfile(
                name: "trabalho", rules: [SlotRule(slot: "externo 01", uuids: [external.uuid])],
                preferredDisplays: [4: "externo 01"]),
            DisplayProfile(name: "casa", preferredDisplays: [4: "built-in"]),
        ]
    }

    /// A `prefer` resolution: `displayProfilesChanged` with `trabalho`'s
    /// preferences set to `preferred`, or no event when `isChanged` is false.
    private func preferred(
        _ preferred: [Int: String], isChanged: Bool = true
    ) -> Result<CommandResolver.Resolved, CommandReply.Failure> {
        var profiles = contextProfiles
        profiles[0].preferredDisplays = preferred
        return .success(
            CommandResolver.Resolved(
                events: isChanged ? [.displayProfilesChanged(profiles: profiles, active: "trabalho")] : [],
                resolution: CommandResolution(display: nil, isFocusOnly: false, wroteSettings: isChanged)))
    }

    @Test func `rule-set resolves a numbered workspace to the new rules and stores its number`() throws {
        let (state, mail) = try mailDesk()

        for selector in ["3", "Mail", "id:\(mail.id.rawValue)"] {
            #expect(
                CommandResolver.resolveRuleSet(
                    app: slack.rawValue, workspace: selector, rules: contextRules, in: state)
                    == ruled(contextRules + [AppRule(app: slack, workspace: 3)]), "\(selector)")
        }
        #expect(
            CommandResolver.resolveRuleSet(
                app: spotify.rawValue, workspace: "2", rules: contextRules,
                in: state)
                == ruled(
                    [AppRule(app: spotify, workspace: 2), AppRule(app: terminalApp, workspace: 1)]))
    }

    @Test func `rule-set --switch sets the rule's switch, and rule-set without it clears it`() throws {
        let (state, _) = try mailDesk()
        let switching = [AppRule(app: spotify, workspace: 5), AppRule(app: terminalApp, workspace: 1, switch: true)]

        #expect(
            CommandResolver.resolveRuleSet(
                app: terminalApp.rawValue, workspace: "1", switch: true, rules: contextRules, in: state)
                == ruled(switching))
        #expect(
            CommandResolver.resolveRuleSet(
                app: slack.rawValue, workspace: "3", switch: true, rules: contextRules, in: state)
                == ruled(contextRules + [AppRule(app: slack, workspace: 3, switch: true)]))
        #expect(
            CommandResolver.resolveRuleSet(
                app: terminalApp.rawValue, workspace: "1", rules: switching,
                in: state) == ruled(contextRules))
        #expect(
            CommandResolver.resolveRuleSet(
                app: terminalApp.rawValue, workspace: "1", switch: true, rules: switching, in: state)
                == ruled(switching, isChanged: false))
    }

    @Test func `rule-set with the rule it already has gives no events and wroteSettings false`() throws {
        let (state, _) = try mailDesk()

        #expect(
            CommandResolver.resolveRuleSet(
                app: terminalApp.rawValue, workspace: "1", rules: contextRules,
                in: state) == ruled(contextRules, isChanged: false))
    }

    /// A workspace selector a rule command cannot store.
    enum UnstorableWorkspace: CaseIterable, Sendable {
        /// Numbers 1-9 taken and one more workspace, "Scratch", with none.
        case unnumbered
        /// Only 1, 2 and 3, and the selector `7`.
        case unknown
        /// Two workspaces named "Web".
        case shared
    }

    @Test(arguments: UnstorableWorkspace.allCases)
    func `rule-set and prefer refuse an unnumbered workspace, an unknown one and a shared name`(
        _ situation: UnstorableWorkspace
    ) throws {
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA)
        let selector: String
        let failure: CommandReply.Failure
        switch situation {
        case .unnumbered:
            for _ in 3...9 { _ = state.handle(.createWorkspace(name: nil, display: nil)) }
            _ = state.handle(.createWorkspace(name: "Scratch", display: nil))
            #expect(state.workspaces.first { $0.name == "Scratch" }?.number == nil)
            selector = "Scratch"
            failure = CommandReply.Failure(code: .refused, message: "workspace Scratch has no number", choices: [])
        case .unknown:
            _ = state.handle(.createWorkspace(name: nil, display: nil))
            selector = "7"
            failure = CommandReply.Failure(code: .noSuchWorkspace, message: "No workspace 7", choices: ["1", "2", "3"])
        case .shared:
            _ = state.handle(.createWorkspace(name: "Web", display: nil))
            _ = state.handle(.createWorkspace(name: "Web", display: nil))
            let ids = state.workspaces.filter { $0.name == "Web" }.map(\.id.rawValue).sorted()
            #expect(ids.count == 2)
            selector = "Web"
            failure = CommandReply.Failure(
                code: .ambiguous, message: "2 workspaces are named Web", choices: ids.map { "id:\($0)" })
        }
        expectInvariantsHold(state)

        #expect(
            CommandResolver.resolveRuleSet(
                app: slack.rawValue, workspace: selector, rules: contextRules,
                in: state) == .failure(failure))
        #expect(
            CommandResolver.resolvePrefer(
                workspace: selector, slot: "built-in", profiles: contextProfiles, active: "trabalho", in: state)
                == .failure(failure))
        #expect(
            CommandResolver.resolvePrefer(
                workspace: selector, slot: nil, profiles: contextProfiles, active: "trabalho", in: state)
                == .failure(failure))
    }

    @Test func `rule-remove drops the app's rule, and an app with no rule gives no events`() {
        #expect(
            CommandResolver.resolveRuleRemove(
                app: spotify.rawValue, rules: contextRules)
                == ruled([AppRule(app: terminalApp, workspace: 1)]))
        #expect(
            CommandResolver.resolveRuleRemove(
                app: "COM.SPOTIFY.CLIENT", rules: contextRules)
                == ruled(contextRules, isChanged: false))
    }

    @Test(arguments: ["", " \n"])
    func `rule-set and rule-remove refuse a blank bundle id`(app: String) throws {
        let (state, _) = try mailDesk()

        #expect(
            CommandResolver.resolveRuleSet(
                app: app, workspace: "3", rules: contextRules, in: state)
                == refused("rule-set needs a bundle id"))
        #expect(
            CommandResolver.resolveRuleRemove(app: app, rules: contextRules)
                == refused("rule-remove needs a bundle id"))
    }

    @Test(
        arguments: [
            ("externo 01", "externo 01"), (" EXTERNO 01 ", "externo 01"), ("built-in", "built-in"),
            ("Built-In", "built-in"), ("externo 02", nil), ("unclassified", nil), (Fixtures.externalID.key, nil),
        ] as [(String, String?)])
    func `prefer stores a slot of the active profile as spelled there and refuses one it does not have`(
        typed: String, slot: String?
    ) {
        let state = TwoDisplayDesk.focusedOnTheExternal()

        let result = CommandResolver.resolvePrefer(
            workspace: "2", slot: typed, profiles: contextProfiles, active: "trabalho", in: state)

        if let slot {
            #expect(result == preferred([4: "externo 01", 2: slot]))
        } else {
            #expect(
                result
                    == .failure(
                        CommandReply.Failure(
                            code: .usage,
                            message: "trabalho has no slot \(typed.trimmingCharacters(in: .whitespaces))",
                            choices: ["built-in", "externo 01"])))
        }
    }

    @Test func `prefer offers the slot of each connected display, two monitors of one rule apart by position`() {
        var state = TwoDisplayDesk.focusedOnTheExternal()
        // The MacBook takes the AW2724HF's rule too.
        let both = [
            DisplayProfile(
                name: "trabalho", rules: [SlotRule(slot: "externo 01", uuids: [external.uuid, macBook.uuid])])
        ]
        _ = state.handle(.displayProfilesChanged(profiles: both, active: "trabalho"))

        #expect(
            CommandResolver.resolvePrefer(
                workspace: "2", slot: "nope", profiles: both, active: "trabalho", in: state)
                == .failure(
                    CommandReply.Failure(
                        code: .usage, message: "trabalho has no slot nope",
                        // In koko state's order: the MacBook, main, is the one on the right.
                        choices: ["built-in", "externo 01", "externo 01#1", "externo 01#0"])))
        var changed = both
        changed[0].preferredDisplays = [2: "externo 01#1"]
        #expect(
            CommandResolver.resolvePrefer(
                workspace: "2", slot: "externo 01#1", profiles: both, active: "trabalho", in: state)
                == .success(
                    CommandResolver.Resolved(
                        events: [.displayProfilesChanged(profiles: changed, active: "trabalho")],
                        resolution: CommandResolution(display: nil, isFocusOnly: false, wroteSettings: true))))
    }

    @Test(arguments: [nil, "casa-gone"] as [String?])
    func `prefer with no active profile is refused`(active: String?) {
        let state = TwoDisplayDesk.focusedOnTheExternal()

        for slot in ["built-in", nil] as [String?] {
            #expect(
                CommandResolver.resolvePrefer(
                    workspace: "2", slot: slot, profiles: contextProfiles, active: active, in: state)
                    == refused("no active profile; koko profile use <name> chooses one"))
        }
    }

    @Test
    func `prefer --clear removes the preference, and a number with none or the same slot again gives no events`()
        throws
    {
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA)
        for _ in 3...4 { _ = state.handle(.createWorkspace(name: nil, display: nil)) }
        expectInvariantsHold(state)

        #expect(
            CommandResolver.resolvePrefer(
                workspace: "4", slot: nil, profiles: contextProfiles, active: "trabalho", in: state)
                == preferred([:]))
        #expect(
            CommandResolver.resolvePrefer(
                workspace: "3", slot: nil, profiles: contextProfiles, active: "trabalho", in: state)
                == preferred([4: "externo 01"], isChanged: false))
        #expect(
            CommandResolver.resolvePrefer(
                workspace: "4", slot: "Externo 01", profiles: contextProfiles, active: "trabalho", in: state)
                == preferred([4: "externo 01"], isChanged: false))
    }

    /// A desk that is busy in a way that does not refuse a rule command.
    enum Busy: CaseIterable, Sendable {
        case showAll, buildMode, namePrompt
    }

    @Test(arguments: Busy.allCases)
    func `the rule commands resolve during show all, in build mode and with the name prompt open`(_ busy: Busy) throws {
        let (normal, _) = try mailDesk()
        var state = normal
        switch busy {
        case .showAll:
            _ = state.handle(.showAll)
            #expect(state.desk.view == .showingAll)
        case .buildMode:
            _ = state.handle(.setBuildMode(true))
            #expect(state.desk.view == .building)
        case .namePrompt:
            _ = state.handle(.newWorkspace)
            #expect(state.namePrompt != nil)
        }
        expectInvariantsHold(state)

        for desk in [normal, state] {
            #expect(
                CommandResolver.resolveRuleSet(
                    app: slack.rawValue, workspace: "3", rules: contextRules,
                    in: desk) == ruled(contextRules + [AppRule(app: slack, workspace: 3)]))
            #expect(
                CommandResolver.resolvePrefer(
                    workspace: "1", slot: "built-in", profiles: contextProfiles, active: "trabalho", in: desk)
                    == preferred([1: "built-in", 4: "externo 01"]))
        }
        #expect(
            CommandResolver.resolveRuleRemove(
                app: terminalApp.rawValue, rules: contextRules)
                == ruled([AppRule(app: spotify, workspace: 5)]))
    }

    @Test func `the rule commands compute from the settings in the context, not from the state's copy`() throws {
        var (state, _) = try mailDesk()
        _ = state.handle(.appRulesChanged(rules: [AppRule(app: chrome, workspace: 1)]))
        _ = state.handle(
            .displayProfilesChanged(
                profiles: [DisplayProfile(name: "trabalho", preferredDisplays: [2: "built-in"])], active: "trabalho"))
        #expect(state.appRules == [AppRule(app: chrome, workspace: 1)])

        #expect(
            CommandResolver.resolveRuleSet(
                app: chrome.rawValue, workspace: "1", rules: [], in: state)
                == ruled([AppRule(app: chrome, workspace: 1)]))
        #expect(
            CommandResolver.resolvePrefer(
                workspace: "2", slot: nil, profiles: [DisplayProfile(name: "trabalho")], active: "trabalho", in: state)
                == .success(
                    CommandResolver.Resolved(
                        events: [],
                        resolution: CommandResolution(display: nil, isFocusOnly: false, wroteSettings: false))))
    }

    // MARK: variant-add, variant-rename and variant-delete

    /// `twoVariants()` with "stacked" (2) active, and the AW2724HF's
    /// workspace in two variants as well, "Variant 1" and "wide" (active).
    private func stackedActive() throws -> WorkspaceState {
        var state = try twoVariants()
        let macBookIndex = try #require(state.workspaces.firstIndex { $0.id == workspace1 })
        state.workspaces[macBookIndex].activeVariant = 1
        let externalIndex = try #require(state.workspaces.firstIndex { $0.id == workspace2 })
        state.workspaces[externalIndex].variants.append(
            Variant(name: "wide", arrangements: state.workspaces[externalIndex].variants[0].arrangements))
        state.workspaces[externalIndex].activeVariant = 1
        expectInvariantsHold(state)
        return state
    }

    private func edited(
        _ event: Event, display: DisplayID?, messages: [String] = [], acted: CommandReply.Acted
    ) -> Result<CommandResolver.Resolved, CommandReply.Failure> {
        .success(
            CommandResolver.Resolved(
                events: [event], messages: messages,
                resolution: CommandResolution(display: display, isFocusOnly: false, acted: acted)))
    }

    /// The `acted` of a `variant-add` of `name` to workspace `id`: the new
    /// variant, numbered after the last one.
    private func added(_ name: String, to id: WorkspaceID, in state: WorkspaceState) -> CommandReply.Acted {
        var acted = on(id, in: state)
        let count = state.workspaces.first { $0.id == id }?.variants.count ?? 0
        acted.variant = CommandReply.Variant(number: count + 1, name: name)
        return acted
    }

    private func refusal(_ message: String) -> Result<CommandResolver.Resolved, CommandReply.Failure> {
        .failure(CommandReply.Failure(code: .refused, message: message, choices: []))
    }

    /// Where a variant command is sent: the desk and the `--workspace`
    /// selector, and the workspace and display it must resolve to.
    enum VariantTarget: CaseIterable {
        case focusedNotBuilding, onTheOtherDisplay, hidden, mainWhileBuildingOnTheExternal,
            mainWhileBuildingOnTheMacBook
    }

    @Test(arguments: VariantTarget.allCases)
    func
        `variant-add, variant-rename and variant-delete resolve on the workspace named, shown or hidden, with build mode on either display or off`(
            target: VariantTarget
        ) throws
    {
        var state = try stackedActive()
        let selector: String
        let workspace: WorkspaceID
        let display: DisplayID?
        switch target {
        case .focusedNotBuilding:
            (selector, workspace, display) = ("1", workspace1, macBook)
        case .onTheOtherDisplay:
            (selector, workspace, display) = ("Workspace 2", workspace2, external)
        case .hidden:
            let index = try #require(state.workspaces.firstIndex { $0.id == workspace3 })
            state.workspaces[index].variants.append(
                Variant(name: "wide", arrangements: state.workspaces[index].variants[0].arrangements))
            state.workspaces[index].activeVariant = 1
            (selector, workspace, display) = ("id:3", workspace3, nil)
        case .mainWhileBuildingOnTheExternal:
            TwoDisplayDesk.focus(external, in: &state)
            _ = state.handle(.setBuildMode(true))
            #expect(state.desk.buildDisplay == external)
            (selector, workspace, display) = ("1", workspace1, macBook)
        case .mainWhileBuildingOnTheMacBook:
            _ = state.handle(.setBuildMode(true))
            #expect(state.desk.buildDisplay == macBook)
            (selector, workspace, display) = ("1", workspace1, macBook)
        }
        expectInvariantsHold(state)

        #expect(
            CommandResolver.resolveVariantAdd(name: "tall", workspace: selector, in: state)
                == edited(
                    .createVariant(named: "tall", in: workspace), display: display,
                    acted: added("tall", to: workspace, in: state)))
        #expect(
            CommandResolver.resolveVariantRename("1", to: "first", workspace: selector, in: state)
                == edited(
                    .nameVariant(0, to: "first", in: workspace), display: display,
                    acted: on(workspace, in: state, variant: 0)))
        #expect(
            CommandResolver.resolveVariantDelete("1", workspace: selector, in: state)
                == edited(
                    .removeVariant(0, in: workspace), display: display, acted: on(workspace, in: state, variant: 0))
        )
    }

    @Test func `variant-add, variant-rename and variant-delete name a workspace that does not exist or is ambiguous`()
        throws
    {
        var state = try stackedActive()
        let noSuchWorkspace: Result<CommandResolver.Resolved, CommandReply.Failure> = .failure(
            CommandReply.Failure(code: .noSuchWorkspace, message: "No workspace 7", choices: ["1", "2", "3"]))

        #expect(CommandResolver.resolveVariantAdd(name: "wide", workspace: "7", in: state) == noSuchWorkspace)
        #expect(CommandResolver.resolveVariantRename("1", to: "a", workspace: "7", in: state) == noSuchWorkspace)
        #expect(CommandResolver.resolveVariantDelete("1", workspace: "7", in: state) == noSuchWorkspace)

        _ = state.handle(.rename(workspace2, to: "Mail"))
        _ = state.handle(.rename(workspace3, to: "Mail"))
        let ambiguous: Result<CommandResolver.Resolved, CommandReply.Failure> = .failure(
            CommandReply.Failure(code: .ambiguous, message: "2 workspaces are named mail", choices: ["id:2", "id:3"]))
        #expect(CommandResolver.resolveVariantAdd(name: "wide", workspace: "mail", in: state) == ambiguous)
        #expect(CommandResolver.resolveVariantRename("1", to: "a", workspace: "mail", in: state) == ambiguous)
        #expect(CommandResolver.resolveVariantDelete("1", workspace: "mail", in: state) == ambiguous)
    }

    @Test func `variant-rename and variant-delete take a number or a name, and an unknown one lists the variants`()
        throws
    {
        let state = try stackedActive()

        for selector in ["2", "STACKED"] {
            #expect(
                CommandResolver.resolveVariantRename(selector, to: "tall", workspace: "1", in: state)
                    == edited(
                        .nameVariant(1, to: "tall", in: workspace1), display: macBook,
                        acted: on(workspace1, in: state, variant: 1)))
            #expect(
                CommandResolver.resolveVariantDelete(selector, workspace: "1", in: state)
                    == edited(
                        .removeVariant(1, in: workspace1), display: macBook, messages: zoneIDsChanged,
                        acted: on(workspace1, in: state, variant: 1)))
        }
        for selector in ["5", "0", "wide"] {
            let noSuchVariant: Result<CommandResolver.Resolved, CommandReply.Failure> = .failure(
                CommandReply.Failure(
                    code: .noSuchVariant, message: "No variant \(selector)",
                    choices: ["1", "2", "side by side", "stacked"]))
            #expect(
                CommandResolver.resolveVariantRename(selector, to: "tall", workspace: "1", in: state) == noSuchVariant)
            #expect(CommandResolver.resolveVariantDelete(selector, workspace: "1", in: state) == noSuchVariant)
        }
    }

    @Test func `variant-add refuses a taken name and a tenth variant`() throws {
        var state = try stackedActive()

        #expect(
            CommandResolver.resolveVariantAdd(name: " ", workspace: "1", in: state)
                == refusal("a variant needs a name"))
        #expect(
            CommandResolver.resolveVariantAdd(name: " STACKED ", workspace: "1", in: state)
                == refusal("variant STACKED exists"))

        let index = try #require(state.workspaces.firstIndex { $0.id == workspace1 })
        for number in 3...Workspace.maximumVariants {
            state.workspaces[index].variants.append(
                Variant(name: "v\(number)", arrangements: state.workspaces[index].variants[0].arrangements))
        }
        expectInvariantsHold(state)
        #expect(
            CommandResolver.resolveVariantAdd(name: "ten", workspace: "1", in: state)
                == refusal("a workspace has at most 9 variants"))
    }

    @Test func `variant-rename refuses another variant's name and allows its own in another case`() throws {
        let state = try stackedActive()

        #expect(
            CommandResolver.resolveVariantRename("1", to: " ", workspace: "1", in: state)
                == refusal("a variant needs a name"))
        #expect(
            CommandResolver.resolveVariantRename("1", to: " Stacked ", workspace: "1", in: state)
                == refusal("variant Stacked exists"))
        #expect(
            CommandResolver.resolveVariantRename("stacked", to: " STACKED ", workspace: "1", in: state)
                == edited(
                    .nameVariant(1, to: " STACKED ", in: workspace1), display: macBook,
                    acted: on(workspace1, in: state, variant: 1)))
        #expect(
            CommandResolver.resolveVariantRename("2", to: "stacked", workspace: "1", in: state)
                == edited(
                    .nameVariant(1, to: "stacked", in: workspace1), display: macBook,
                    acted: on(workspace1, in: state, variant: 1)))
    }

    @Test func `variant-delete refuses the last variant, and the active one during show all`() throws {
        #expect(
            CommandResolver.resolveVariantDelete("1", workspace: "1", in: desk())
                == refusal("a workspace keeps one variant"))

        var showingAll = try stackedActive()
        _ = showingAll.handle(.showAll)
        #expect(showingAll.desk.view == .showingAll)

        #expect(CommandResolver.resolveVariantDelete("2", workspace: "1", in: showingAll) == refusal(showAllIsOn))
        #expect(
            CommandResolver.resolveVariantDelete("1", workspace: "1", in: showingAll)
                == edited(
                    .removeVariant(0, in: workspace1), display: macBook,
                    acted: on(workspace1, in: showingAll, variant: 0))
        )
        #expect(
            CommandResolver.resolveVariantAdd(name: "wide", workspace: "1", in: showingAll)
                == edited(
                    .createVariant(named: "wide", in: workspace1), display: macBook,
                    acted: added("wide", to: workspace1, in: showingAll)))
        #expect(
            CommandResolver.resolveVariantRename("2", to: "tall", workspace: "1", in: showingAll)
                == edited(
                    .nameVariant(1, to: "tall", in: workspace1), display: macBook,
                    acted: on(workspace1, in: showingAll, variant: 1)))
    }

    @Test func `variant-delete of the active variant says zone ids changed, and every other success says nothing`()
        throws
    {
        let state = try stackedActive()

        #expect(
            try CommandResolver.resolveVariantDelete("stacked", workspace: "1", in: state).get().messages
                == zoneIDsChanged)
        #expect(try CommandResolver.resolveVariantDelete("1", workspace: "1", in: state).get().messages == [])
        #expect(try CommandResolver.resolveVariantAdd(name: "wide", workspace: "1", in: state).get().messages == [])
        #expect(
            try CommandResolver.resolveVariantRename("2", to: "tall", workspace: "1", in: state).get().messages == [])
    }

    // MARK: seat and unseat

    private let notes = BundleID(rawValue: "com.apple.Notes")
    private let slackID = "com.tinyspeck.slackmacgap"

    /// `TwoDisplayDesk` focused on the AW2724HF, whose workspace (Notes'
    /// window 21, key 2) has two variants, "side by side" (active, Halves)
    /// and "stacked", a copy.
    private func seatDesk() throws -> WorkspaceState {
        var state = TwoDisplayDesk.focusedOnTheExternal()
        let index = try #require(state.workspaces.firstIndex { $0.id == state.desk.shown[external] })
        state.workspaces[index].variants[0].name = "side by side"
        state.workspaces[index].variants.append(
            Variant(name: "stacked", arrangements: state.workspaces[index].variants[0].arrangements))
        expectInvariantsHold(state)
        #expect(state.targetDisplay == external)
        return state
    }

    private func seated(
        _ event: Event, display: DisplayID?, messages: [String] = [], acted: CommandReply.Acted
    ) -> Result<CommandResolver.Resolved, CommandReply.Failure> {
        .success(
            CommandResolver.Resolved(
                events: [event], messages: messages,
                resolution: CommandResolution(display: display, isFocusOnly: false, acted: acted)))
    }

    @Test func `seat resolves the workspace, the variant and the zone number to seatApp`() throws {
        let state = try seatDesk()
        let slack = BundleID(rawValue: slackID)

        let result = CommandResolver.resolveSeat(app: slackID, zone: 2, variant: nil, workspace: "2", in: state)
        #expect(
            result
                == seated(
                    .seatApp(slack, zone: 2, variant: 0, in: workspace2), display: external,
                    acted: on(workspace2, in: state, variant: 0)))
        #expect((try? result.get())?.resolution.display?.key == external.key)
        for selector in ["2", "STACKED"] {
            #expect(
                CommandResolver.resolveSeat(app: slackID, zone: 2, variant: selector, workspace: "2", in: state)
                    == seated(
                        .seatApp(slack, zone: 2, variant: 1, in: workspace2), display: external,
                        acted: on(workspace2, in: state, variant: 1)))
        }
        #expect(
            CommandResolver.resolveSeat(app: slackID, zone: 1, variant: nil, workspace: "1", in: state)
                == seated(
                    .seatApp(slack, zone: 1, variant: 0, in: workspace1), display: macBook,
                    acted: on(workspace1, in: state, variant: 0)))
    }

    @Test func `seat checks the zone against the named variant's layout, not the active one`() throws {
        var state = try seatDesk()
        let thirds = try template("Thirds")
        _ = state.handle(.applyVariant(1, to: workspace2))
        _ = state.handle(.applyTemplate(thirds, to: workspace2))
        _ = state.handle(.applyVariant(0, to: workspace2))
        expectInvariantsHold(state)
        let slack = BundleID(rawValue: slackID)

        #expect(
            CommandResolver.resolveSeat(app: slackID, zone: 3, variant: "2", workspace: "2", in: state)
                == seated(
                    .seatApp(slack, zone: 3, variant: 1, in: workspace2), display: external,
                    acted: on(workspace2, in: state, variant: 1)))
        #expect(
            CommandResolver.resolveSeat(app: slackID, zone: 3, variant: nil, workspace: "2", in: state)
                == .failure(
                    CommandReply.Failure(
                        code: .noSuchZone, message: "No zone 3 in variant side by side", choices: ["1", "2"])))

        let index = try #require(state.workspaces.firstIndex { $0.id == state.desk.shown[external] })
        state.workspaces[index].variants[1].arrangements[state.currentConfiguration]?.zoneLayout = nil
        #expect(
            CommandResolver.resolveSeat(app: slackID, zone: 1, variant: "stacked", workspace: "2", in: state)
                == .failure(
                    CommandReply.Failure(code: .noSuchZone, message: "No zone 1 in variant stacked", choices: [])))
    }

    @Test
    func
        `seat and unseat refuse an unknown variant and a workspace that does not exist, and reach a hidden workspace`()
        throws
    {
        let state = try seatDesk()

        for selector in ["5", "wide"] {
            let noSuchVariant: Result<CommandResolver.Resolved, CommandReply.Failure> = .failure(
                CommandReply.Failure(
                    code: .noSuchVariant, message: "No variant \(selector)",
                    choices: ["1", "2", "side by side", "stacked"]))
            #expect(
                CommandResolver.resolveSeat(app: slackID, zone: 1, variant: selector, workspace: "2", in: state)
                    == noSuchVariant)
            #expect(
                CommandResolver.resolveUnseat(app: slackID, variant: selector, workspace: "2", in: state)
                    == noSuchVariant
            )
        }
        let noSuchWorkspace: Result<CommandResolver.Resolved, CommandReply.Failure> = .failure(
            CommandReply.Failure(code: .noSuchWorkspace, message: "No workspace 3", choices: ["1", "2"]))
        #expect(
            CommandResolver.resolveSeat(app: slackID, zone: 1, variant: nil, workspace: "3", in: state)
                == noSuchWorkspace)
        #expect(
            CommandResolver.resolveUnseat(app: slackID, variant: nil, workspace: "3", in: state) == noSuchWorkspace)

        let hidden = desk()
        let slack = BundleID(rawValue: slackID)
        let acted = on(workspace3, in: hidden, variant: 0)
        #expect(
            CommandResolver.resolveSeat(app: slackID, zone: 1, variant: nil, workspace: "3", in: hidden)
                == seated(.seatApp(slack, zone: 1, variant: 0, in: workspace3), display: nil, acted: acted))
        #expect(
            CommandResolver.resolveUnseat(app: slackID, variant: "1", workspace: "3", in: hidden)
                == seated(.unseatApp(slack, variant: 0, in: workspace3), display: nil, acted: acted))
    }

    @Test func `seat and unseat refuse a blank bundle id that only a raw request can carry`() throws {
        let state = try seatDesk()

        #expect(
            CommandResolver.resolveSeat(app: " ", zone: 1, variant: nil, workspace: "2", in: state)
                == refusal("seat needs a bundle id"))
        #expect(
            CommandResolver.resolveUnseat(app: "", variant: nil, workspace: "2", in: state)
                == refusal("unseat needs a bundle id"))
    }

    enum OpenWindow: CaseIterable {
        case activeVariant, inactiveVariant, leftAlone, noWindow, missingMember, unseat
    }

    @Test(arguments: OpenWindow.allCases)
    func `seat with an open window of the app adds the line for its variant, and unseat adds none`(row: OpenWindow)
        throws
    {
        var state = try seatDesk()
        let index = try #require(state.workspaces.firstIndex { $0.id == state.desk.shown[external] })
        let member = try #require(state.workspaces[index].members.values.first { $0.app == notes })
        let active = "A window of com.apple.Notes is open and stays where it is; use koko zone --window to move it."
        let inactive =
            "A window of com.apple.Notes is open and stays where it is; applying variant stacked puts it in this seat only when that variant has no place for it yet."
        var app = notes.rawValue
        var variant: String?
        let expected: [String]
        switch row {
        case .activeVariant: expected = [active]
        case .inactiveVariant: (variant, expected) = ("2", [inactive])
        case .leftAlone:
            state.windows[member.window]?.isLeftAlone = true
            expected = [active]
        case .noWindow: (app, expected) = (slackID, [])
        case .missingMember:
            state.workspaces[index].members[member.id] = nil
            expected = []
        case .unseat: expected = []
        }

        let result =
            row == .unseat
            ? CommandResolver.resolveUnseat(app: app, variant: variant, workspace: "2", in: state)
            : CommandResolver.resolveSeat(app: app, zone: 1, variant: variant, workspace: "2", in: state)

        #expect((try result.get()).messages == expected)
    }

    @Test(arguments: ["show all", "build mode on the MacBook", "build mode on the AW2724HF"])
    func `seat and unseat resolve during show all and in build mode on either display`(row: String) throws {
        var state = try seatDesk()
        switch row {
        case "show all": _ = state.handle(.showAll)
        case "build mode on the MacBook":
            TwoDisplayDesk.focus(macBook, in: &state)
            _ = state.handle(.setBuildMode(true))
        default: _ = state.handle(.setBuildMode(true))
        }
        let slack = BundleID(rawValue: slackID)

        for (selector, display, workspace) in [("1", macBook, workspace1), ("2", external, workspace2)] {
            let acted = on(workspace, in: state, variant: 0)
            #expect(
                CommandResolver.resolveSeat(app: slackID, zone: 1, variant: "1", workspace: selector, in: state)
                    == seated(.seatApp(slack, zone: 1, variant: 0, in: workspace), display: display, acted: acted))
            #expect(
                CommandResolver.resolveUnseat(app: slackID, variant: "1", workspace: selector, in: state)
                    == seated(.unseatApp(slack, variant: 0, in: workspace), display: display, acted: acted))
        }
    }

    @Test func `unseat resolves to unseatApp with the variant and needs no zone`() throws {
        var state = try seatDesk()
        let index = try #require(state.workspaces.firstIndex { $0.id == state.desk.shown[external] })
        state.workspaces[index].variants[1].arrangements[state.currentConfiguration]?.zoneLayout = nil
        let slack = BundleID(rawValue: slackID)

        #expect(
            CommandResolver.resolveUnseat(app: slackID, variant: nil, workspace: "2", in: state)
                == seated(
                    .unseatApp(slack, variant: 0, in: workspace2), display: external,
                    acted: on(workspace2, in: state, variant: 0)))
        #expect(
            CommandResolver.resolveUnseat(app: slackID, variant: "stacked", workspace: "2", in: state)
                == seated(
                    .unseatApp(slack, variant: 1, in: workspace2), display: external,
                    acted: on(workspace2, in: state, variant: 1)))
    }

    // MARK: acted

    private func acted(_ result: Result<CommandResolver.Resolved, CommandReply.Failure>) throws -> CommandReply.Acted {
        try result.get().resolution.acted
    }

    private func workspace(_ id: Int, _ number: Int?, _ name: String) -> CommandReply.Workspace {
        CommandReply.Workspace(id: id, number: number, name: name)
    }

    @Test func `switch, move-workspace, swap, rename and delete name the workspace they were given`() throws {
        var state = desk()
        let two = CommandReply.Acted(workspace: workspace(2, 2, "Workspace 2"))

        #expect(
            try acted(CommandResolver.resolveSwitch(workspace: "3", display: "main", in: state))
                == CommandReply.Acted(workspace: workspace(3, 3, "Workspace 3")))
        #expect(try acted(CommandResolver.resolveMoveWorkspace(workspace: "2", display: "main", in: state)) == two)
        #expect(try acted(CommandResolver.resolveSwap(workspace: "2", display: "main", in: state)) == two)
        // The name the workspace has when the command is resolved.
        #expect(try acted(CommandResolver.resolveRename(workspace: "2", name: "Mail", in: state)) == two)
        #expect(
            try acted(
                CommandResolver.resolveDelete(
                    workspace: "3", into: "2", display: nil, rules: [], profiles: [],
                    in: mailOnTheExternal()))
                == CommandReply.Acted(workspace: workspace(3, 3, "Mail")))

        let index = try #require(state.workspaces.firstIndex { $0.id == workspace3 })
        state.workspaces[index].number = nil
        #expect(
            try acted(CommandResolver.resolveSwitch(workspace: "id:3", display: "main", in: state))
                == CommandReply.Acted(workspace: workspace(3, nil, "Workspace 3")))
    }

    @Test func `template, variant and the variant edits name the shown workspace and the variant they change`() throws {
        let state = try twoVariants()
        let one = workspace(1, 1, "Workspace 1")
        let stacked = CommandReply.Acted(workspace: one, variant: CommandReply.Variant(number: 2, name: "stacked"))

        #expect(
            try acted(CommandResolver.resolveTemplate(name: "Halves", workspace: "1", templates: templates, in: state))
                == CommandReply.Acted(workspace: one))
        #expect(try acted(CommandResolver.resolveVariant("stacked", workspace: "1", in: state)) == stacked)
        #expect(
            try acted(CommandResolver.resolveVariantAdd(name: " tall ", workspace: "1", in: state))
                == CommandReply.Acted(workspace: one, variant: CommandReply.Variant(number: 3, name: "tall")))
        #expect(try acted(CommandResolver.resolveVariantRename("2", to: "tall", workspace: "1", in: state)) == stacked)
        #expect(try acted(CommandResolver.resolveVariantDelete("STACKED", workspace: "1", in: state)) == stacked)
    }

    @Test func `seat and unseat name the shown workspace and the variant, the active one by default`() throws {
        let state = try seatDesk()
        let two = workspace(2, 2, "Workspace 2")
        let sideBySide = CommandReply.Acted(
            workspace: two, variant: CommandReply.Variant(number: 1, name: "side by side"))
        let stacked = CommandReply.Acted(workspace: two, variant: CommandReply.Variant(number: 2, name: "stacked"))

        #expect(
            try acted(CommandResolver.resolveSeat(app: slackID, zone: 1, variant: nil, workspace: "2", in: state))
                == sideBySide)
        #expect(
            try acted(CommandResolver.resolveSeat(app: slackID, zone: 1, variant: "2", workspace: "2", in: state))
                == stacked)
        #expect(
            try acted(CommandResolver.resolveUnseat(app: slackID, variant: nil, workspace: "2", in: state))
                == sideBySide)
        #expect(
            try acted(CommandResolver.resolveUnseat(app: slackID, variant: "stacked", workspace: "2", in: state))
                == stacked)
    }

    @Test func `send, zone and focus name the window, send its target workspace and zone the window's own`() throws {
        let state = frontDesk()

        #expect(
            try acted(CommandResolver.resolveSend(workspace: "3", in: state))
                == CommandReply.Acted(workspace: workspace(3, 3, "Workspace 3"), window: notesWindow))
        #expect(
            try acted(CommandResolver.resolveZone(1, in: state))
                == CommandReply.Acted(workspace: workspace(2, 2, "Workspace 2"), window: notesWindow))
        #expect(
            try acted(CommandResolver.resolveSend(window: 1, workspace: "3", in: state))
                == CommandReply.Acted(workspace: workspace(3, 3, "Workspace 3"), window: terminalWindow))
        #expect(
            try acted(CommandResolver.resolveSend(window: 1, workspace: "1", in: state))
                == CommandReply.Acted(workspace: workspace(1, 1, "Workspace 1"), window: terminalWindow))
        #expect(
            try acted(CommandResolver.resolveZone(2, window: 1, in: state))
                == CommandReply.Acted(workspace: workspace(1, 1, "Workspace 1"), window: terminalWindow))
        #expect(
            try acted(CommandResolver.resolveFocus(window: 2, in: state)) == CommandReply.Acted(window: notesWindow))
    }

    @Test func `show-all, focus-display and the rule commands name nothing`() throws {
        let state = desk()

        #expect(try acted(CommandResolver.resolveShowAll(off: false, in: state)) == CommandReply.Acted())
        #expect(try acted(CommandResolver.resolveFocusDisplay(display: "main", in: state)) == CommandReply.Acted())
        #expect(
            try acted(
                CommandResolver.resolveRuleSet(
                    app: slackID, workspace: "2", rules: [], in: state))
                == CommandReply.Acted())
        #expect(
            try acted(CommandResolver.resolveRuleRemove(app: slackID, rules: []))
                == CommandReply.Acted())
        #expect(
            try acted(
                CommandResolver.resolvePrefer(
                    workspace: "2", slot: "built-in", profiles: [DisplayProfile(name: "trabalho")], active: "trabalho",
                    in: state))
                == CommandReply.Acted())
    }

    @Test(arguments: [(1, Fixtures.macBookID), (2, Fixtures.externalID), (3, nil)] as [(Int, DisplayID?)])
    func `save takes the zones of the workspace named, shown on either display or hidden`(
        id: Int, display: DisplayID?
    ) throws {
        var state = frontDesk()
        let index = try #require(state.workspaces.firstIndex { $0.id.rawValue == id })
        let configuration = state.currentConfiguration
        let thirds = try template("Thirds")
        _ = state.handle(.applyTemplate(thirds, to: WorkspaceID(rawValue: id)))
        let layout = try #require(state.workspaces[index].arrangements[configuration]?.zoneLayout)

        let save = try CommandResolver.resolveSave(
            name: "Mine", overwrite: false, workspace: "id:\(id)", settings: UserSettings(), in: state
        ).get()

        #expect(save.workspace == workspace(id, id, "Workspace \(id)"))
        #expect(save.display == display)
        #expect(save.zones == thirds.zones)
        #expect(save.accordions == TemplateAccordion.marks(of: layout.zones))

        state.workspaces[index].arrangements[configuration]?.zoneLayout = nil
        #expect(
            CommandResolver.resolveSave(
                name: "Mine", overwrite: false, workspace: "id:\(id)", settings: UserSettings(), in: state)
                == .failure(CommandReply.Failure(code: .refused, message: "no zones to save", choices: [])))
    }

    @Test func `a send to a workspace shown on another display leaves the moved line to the send rule`() throws {
        var state = frontDesk()
        let index = try #require(state.displays.firstIndex { $0.id == external })
        state.displays[index].name = "AW2724HF"
        func announces(_ resolved: CommandResolver.Resolved) -> [Effect] {
            var sent = state
            return resolved.events.flatMap { sent.handle($0) }.filter { if case .announce = $0 { true } else { false } }
        }

        let byKey = try CommandResolver.resolveSend(window: 1, workspace: "2", in: state).get()
        #expect(byKey.messages == [])
        #expect(announces(byKey) == [.announce("com.apple.Terminal moved to AW2724HF")])
        let front = try CommandResolver.resolveSend(workspace: "1", in: state).get()
        #expect(front.messages == [])
        #expect(announces(front) == [.announce("com.apple.Notes moved to \(macBook.key)")])
        for resolved in [
            try CommandResolver.resolveSend(window: 1, workspace: "3", in: state).get(),
            try CommandResolver.resolveSend(window: 1, workspace: "1", in: state).get(),
            try CommandResolver.resolveSend(workspace: "3", in: state).get(),
        ] {
            #expect(resolved.messages == [])
            #expect(announces(resolved) == [])
        }
    }

    @Test func `koko arrangement is refused with no active profile, for each action, and produces no event`() {
        let state = desk()
        #expect(state.activeProfile == nil)

        for action in [
            ArrangementAction.save, .apply(combination: nil), .remove(combination: nil),
            .apply(combination: "built-in"),
        ] {
            #expect(
                CommandResolver.resolveArrangement(action, in: state, rules: [], at: Fixtures.savedAt)
                    == .failure(
                        CommandReply.Failure(
                            code: .refused, message: "no active profile; koko profile use <name> chooses one",
                            choices: [])))
        }
    }

    @Test func `koko arrangement apply of a saved combination that is not the connected one is refused`() {
        var state = desk()
        _ = state.handle(.displayProfilesChanged(profiles: [DisplayProfile(name: "work", rules: [])], active: nil))
        _ = state.handle(.displayProfilesChanged(profiles: [DisplayProfile(name: "work", rules: [])], active: "work"))
        let current = state.combination
        let elsewhere = "externo 09"
        #expect(current != elsewhere)
        state.savedArrangements = [
            "work": [elsewhere: SavedArrangement(shown: [:], displays: [:], workspaces: [])]
        ]

        #expect(
            CommandResolver.resolveArrangement(
                .apply(combination: elsewhere), in: state, rules: [], at: Fixtures.savedAt)
                == .failure(
                    CommandReply.Failure(
                        code: .refused,
                        message:
                            "\(elsewhere) is not the connected combination (\(current)); an arrangement applies "
                            + "only to its own",
                        choices: [])))
        #expect(state.savedArrangements["work"]?[elsewhere] != nil)
    }

    /// `koko arrangement save` on `savedHome()`, or on `state` when given,
    /// with the settings' rules `rules`.
    private func save(_ state: WorkspaceState? = nil, rules: [AppRule]) throws -> CommandResolver.Resolved {
        try CommandResolver.resolveArrangement(
            .save, in: state ?? savedHome().state, rules: rules, at: Fixtures.savedAt
        )
        .get()
    }

    private var savedHomeLine: String { "Saved the arrangement of Alienware,built-in in profile home" }
    private var homeRules: [AppRule] {
        [AppRule(app: notes, workspace: 2), AppRule(app: terminalApp, workspace: 2)]
    }

    @Test func `koko arrangement save also writes the desk's app rules and counts them`() throws {
        let saved = try save(rules: [])

        #expect(saved.events == [.saveArrangement(at: Fixtures.savedAt), .appRulesChanged(rules: homeRules)])
        #expect(saved.messages == [savedHomeLine, "App rules: 2 from the desk"])
        #expect(saved.resolution.wroteSettings)
    }

    @Test func `koko arrangement save over the desk's own rules writes none and still counts them`() throws {
        let saved = try save(rules: homeRules)

        #expect(saved.events == [.saveArrangement(at: Fixtures.savedAt)])
        #expect(saved.messages == [savedHomeLine, "App rules: 2 from the desk"])
        #expect(!saved.resolution.wroteSettings)
    }

    @Test func `koko arrangement save updates a moved app's rule in place and keeps the rules of apps not on the desk`()
        throws
    {
        let saved = try save(rules: [
            AppRule(app: terminalApp, workspace: 3, switch: true), AppRule(app: chrome, workspace: 1),
            AppRule(app: spotify, workspace: 4),
        ])

        #expect(
            saved.events == [
                .saveArrangement(at: Fixtures.savedAt),
                .appRulesChanged(rules: [
                    AppRule(app: terminalApp, workspace: 2, switch: true), AppRule(app: chrome, workspace: 1),
                    AppRule(app: spotify, workspace: 4), AppRule(app: notes, workspace: 2),
                ]),
            ])
        #expect(saved.messages == [savedHomeLine, "App rules: 2 from the desk"])
        #expect(saved.resolution.wroteSettings)
    }

    @Test func `koko arrangement save of a desk that gives no rule keeps every rule`() throws {
        var state = savedHome().state
        state.workspaces[0].number = nil
        expectInvariantsHold(state)

        let saved = try save(state, rules: homeRules + [AppRule(app: chrome, workspace: 1)])

        #expect(saved.events == [.saveArrangement(at: Fixtures.savedAt)])
        #expect(saved.messages == [savedHomeLine, "App rules: 0 from the desk"])
        #expect(!saved.resolution.wroteSettings)
    }

    @Test func `koko arrangement apply and remove ignore the rules`() throws {
        let (state, _, _) = savedHome()
        for action in [ArrangementAction.apply(combination: nil), .remove(combination: nil)] {
            let resolved = try CommandResolver.resolveArrangement(
                action, in: state, rules: [AppRule(app: chrome, workspace: 1)], at: Fixtures.savedAt
            ).get()
            #expect(resolved.events.count == 1)
            #expect(!resolved.events.contains { if case .appRulesChanged = $0 { true } else { false } })
            #expect(resolved.messages.count == 1)
            #expect(!resolved.resolution.wroteSettings)
        }
    }

    /// `home` active on the built-in panel and the Alienware, with
    /// workspace 2 on the Alienware holding Terminal in zone 1 and Notes in
    /// zone 2 of Halves, and workspace 5 on the panel, saved at
    /// `Fixtures.savedAt`.
    private func savedHome() -> (state: WorkspaceState, panel: Display, alienware: Display) {
        let panel = Display(
            id: Fixtures.macBookID, frame: Frame(x: 0, y: 0, width: 1470, height: 956),
            visibleFrame: Frame(x: 0, y: 33, width: 1470, height: 857), isMain: true,
            name: "Built-in Retina Display", isBuiltIn: true)
        let alienware = Display(
            id: Fixtures.externalID, frame: Frame(x: -242, y: -1080, width: 1920, height: 1080),
            visibleFrame: Frame(x: -242, y: -1050, width: 1920, height: 1050), isMain: false, name: "AW2724HF")
        let terminal = BundleID(rawValue: "com.apple.Terminal")
        let notes = BundleID(rawValue: "com.apple.Notes")
        let configuration = DisplayConfigurationID(displays: [panel.id, alienware.id])
        let halves = ZoneLayout(zones: [
            Zone(id: ZoneID(rawValue: 1), rect: ZoneRect(0, 0, 0.5, 1)),
            Zone(id: ZoneID(rawValue: 2), rect: ZoneRect(0.5, 0, 0.5, 1), accordion: .vertical),
        ])
        let onAlienware = Frame(x: -200, y: -1000, width: 800, height: 600)
        var state = WorkspaceState()
        state.bootSession = Fixtures.bootSession
        state.displays = [panel, alienware]
        state.windows = [
            WindowKey(rawValue: 1): TrackedWindow(
                key: WindowKey(rawValue: 1), binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 11),
                fingerprint: Fingerprint(app: terminal, title: "~"), display: alienware.id,
                visibility: .shown(frame: onAlienware), isLeftAlone: false),
            WindowKey(rawValue: 2): TrackedWindow(
                key: WindowKey(rawValue: 2), binding: LiveBinding(pid: 502, processStart: 5_020, windowID: 21),
                fingerprint: Fingerprint(app: notes, title: "Groceries"), display: alienware.id,
                visibility: .shown(frame: onAlienware), isLeftAlone: false),
        ]
        state.workspaces = [
            Workspace(
                id: workspace2, number: 2, name: "Workspace 2",
                members: [
                    MemberID(rawValue: 1): Member(
                        id: MemberID(rawValue: 1), app: terminal, window: WindowKey(rawValue: 1)),
                    MemberID(rawValue: 2): Member(
                        id: MemberID(rawValue: 2), app: notes, window: WindowKey(rawValue: 2)),
                ],
                arrangements: [
                    configuration: Arrangement(
                        zoneLayout: halves,
                        placements: [
                            MemberID(rawValue: 1): .zone(id: ZoneID(rawValue: 1), display: alienware.id),
                            MemberID(rawValue: 2): .zone(id: ZoneID(rawValue: 2), display: alienware.id),
                        ],
                        seats: [ZoneID(rawValue: 1): [terminal]])
                ]),
            Workspace(
                id: WorkspaceID(rawValue: 5), number: 5, name: "Workspace 5", arrangements: [:]),
        ]
        state.desk = Desk(shown: [alienware.id: workspace2, panel.id: WorkspaceID(rawValue: 5)], view: .normal)
        state.nextIDs.nextWorkspace = 6
        state.nextIDs.nextMember = 3
        state.nextIDs.nextWindowKey = 3
        state.nextIDs.nextZone = 3
        let home = DisplayProfile(name: "home", rules: [SlotRule(slot: "Alienware", nameContains: "AW2724")])
        _ = state.handle(.displayProfilesChanged(profiles: [home], active: nil))
        _ = state.handle(.displayProfilesChanged(profiles: [home], active: "home"))
        #expect(state.combination == "Alienware,built-in")
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        expectInvariantsHold(state)
        return (state, panel, alienware)
    }

    @Test func `koko arrangement show gives each slot's workspace and each saved window's zone number and slot`()
        throws
    {
        let (state, _, _) = savedHome()
        let names = ["com.apple.Terminal": "Terminal", "com.apple.Notes": "Notes"]

        let detail = try CommandResolver.resolveArrangementShow(
            combination: nil, in: state, appName: { names[$0.rawValue] }
        ).get()

        #expect(
            detail
                == CommandReply.SavedArrangementDetail(
                    combination: "Alienware,built-in", profile: "home", savedAt: Fixtures.savedAt,
                    shown: [
                        "Alienware": .init(id: 2, number: 2, name: "Workspace 2"),
                        "built-in": .init(id: 5, number: 5, name: "Workspace 5"),
                    ],
                    workspaces: [
                        .init(
                            id: 2, number: 2, name: "Workspace 2", variant: 1, variantName: "Variant 1",
                            zones: [
                                .init(
                                    number: 1, x: 0, y: 0, width: 0.5, height: 1, accordion: nil,
                                    apps: ["com.apple.Terminal"]),
                                .init(number: 2, x: 0.5, y: 0, width: 0.5, height: 1, accordion: .vertical, apps: []),
                            ],
                            windows: [
                                .init(
                                    app: "Terminal", bundleId: "com.apple.Terminal", title: "~", key: 1,
                                    placement: .zone, zoneNumber: 1, frame: nil, slot: "Alienware"),
                                .init(
                                    app: "Notes", bundleId: "com.apple.Notes", title: "Groceries", key: 2,
                                    placement: .zone, zoneNumber: 2, frame: nil, slot: "Alienware"),
                            ]),
                        .init(
                            id: 5, number: 5, name: "Workspace 5", variant: 1, variantName: "Variant 1", zones: [],
                            windows: []),
                    ]))
        #expect(
            try CommandResolver.resolveArrangementShow(
                combination: " Alienware,built-in ", in: state, appName: { names[$0.rawValue] }
            ).get() == detail)
    }

    @Test func `koko arrangement show names workspaces and members as they are now`() throws {
        var (state, panel, _) = savedHome()
        // Since the save: workspace 2 renamed, Notes gone from it, and
        // workspace 5 deleted, the panel showing a new workspace 6.
        state.workspaces[0].name = "Code"
        state.workspaces[0].members[MemberID(rawValue: 2)] = nil
        state.workspaces[0].forgetPlacements(of: MemberID(rawValue: 2))
        state.windows[WindowKey(rawValue: 2)] = nil
        state.workspaces[1] = Workspace(id: WorkspaceID(rawValue: 6), number: 6, name: "Later", arrangements: [:])
        state.desk.shown[panel.id] = WorkspaceID(rawValue: 6)
        state.nextIDs.nextWorkspace = 7
        expectInvariantsHold(state)

        let detail = try CommandResolver.resolveArrangementShow(combination: nil, in: state, appName: { _ in nil })
            .get()

        #expect(detail.shown == ["Alienware": .init(id: 2, number: 2, name: "Code"), "built-in": nil])
        #expect(detail.workspaces.map(\.name) == ["Code", "Workspace 5"])
        #expect(detail.workspaces.map(\.number) == [2, nil])
        #expect(
            detail.workspaces[0].windows.map(\.bundleId) == ["com.apple.Terminal", nil])
        let gone = try #require(detail.workspaces[0].windows.last)
        #expect((gone.app, gone.title, gone.key) == (nil, nil, nil))
        #expect((gone.placement, gone.zoneNumber, gone.slot) == (.zone, 2, "Alienware"))
    }

    @Test func `koko arrangement show gives a zone window the slot that showed its workspace, null when hidden`()
        throws
    {
        var (state, panel, alienware) = savedHome()
        // A snap on the Alienware, then workspace 2 shown on the panel: its zone placements still name the Alienware.
        for event in [
            Event.putWindowInZone(WindowKey(rawValue: 1), zone: 1), .createWorkspace(name: nil, display: alienware.id),
            .switchTo(workspace2, display: panel.id), .saveArrangement(at: Fixtures.savedAt),
        ] {
            _ = state.handle(event)
            expectInvariantsHold(state)
        }
        let saved = try #require(
            state.savedArrangements["home"]?["Alienware,built-in"]?.workspaces.first { $0.id == workspace2 })
        try #require(
            saved.arrangement.placements[MemberID(rawValue: 1)]
                == .zone(id: ZoneID(rawValue: 1), display: alienware.id))
        func slots() throws -> [String?]? {
            try CommandResolver.resolveArrangementShow(combination: nil, in: state, appName: { _ in nil }).get()
                .workspaces.first { $0.id == workspace2.rawValue }?.windows.map(\.slot)
        }

        let onThePanel = try slots()
        #expect(onThePanel == ["built-in", "built-in"])

        for event in [
            Event.switchTo(WorkspaceID(rawValue: 5), display: panel.id), .saveArrangement(at: Fixtures.savedAt),
        ] {
            _ = state.handle(event)
            expectInvariantsHold(state)
        }

        let hidden = try slots()
        #expect(hidden == [nil, nil])
    }

    @Test func `koko arrangement show is refused with no active profile and fails on a combination not saved`() {
        var (state, _, _) = savedHome()

        #expect(
            CommandResolver.resolveArrangementShow(combination: "built-in", in: state, appName: { _ in nil })
                == .failure(
                    CommandReply.Failure(
                        code: .usage, message: "No saved arrangement for built-in in profile home",
                        choices: ["Alienware,built-in"])))

        _ = state.handle(.displayProfilesChanged(profiles: state.displayProfiles, active: nil))
        #expect(
            CommandResolver.resolveArrangementShow(combination: nil, in: state, appName: { _ in nil })
                == .failure(
                    CommandReply.Failure(
                        code: .refused, message: "no active profile; koko profile use <name> chooses one",
                        choices: [])))
    }
}
