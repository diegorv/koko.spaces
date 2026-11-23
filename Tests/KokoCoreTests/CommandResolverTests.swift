import KokoCore
import Testing

/// `koko switch`'s selectors resolved against the current desk: the
/// display first, then the workspace, into the hotkey's event or a refusal
/// with the valid choices.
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
        _ events: [Event], display: DisplayID, isFocusOnly: Bool = false
    ) -> Result<CommandResolver.Resolved, CommandReply.Failure> {
        .success(
            CommandResolver.Resolved(
                events: events, resolution: CommandResolution(display: display, isFocusOnly: isFocusOnly)))
    }

    private var connectedKeys: [String] { [macBook.key, external.key] }

    @Test func `switch 2 resolves to switchToNumber on the focused display`() {
        var state = desk()
        _ = state.handle(.switchToNumber(2, display: nil))
        expectInvariantsHold(state)
        #expect(state.focusedDisplay == external)

        let result = CommandResolver.resolveSwitch(workspace: "2", display: nil, in: state)

        #expect(result == resolved([.switchToNumber(2, display: external)], display: external))
        #expect((try? result.get())?.resolution.display?.key == external.key)
    }

    @Test(arguments: [
        ("main", Fixtures.macBookID), ("1", Fixtures.macBookID), ("focused", Fixtures.macBookID),
        ("2", Fixtures.externalID), (Fixtures.externalID.key, Fixtures.externalID),
    ])
    func `main, a reading-order ordinal and a key each name their display`(selector: String, display: DisplayID) {
        let result = CommandResolver.resolveSwitch(workspace: "3", display: selector, in: desk())

        #expect(result == resolved([.switchToNumber(3, display: display)], display: display))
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

        let result = CommandResolver.resolveSwitch(workspace: "1", display: nil, in: state)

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

        let one = CommandResolver.resolveSwitch(workspace: "mAIL", display: nil, in: state)
        _ = state.handle(.rename(workspace2, to: "MAIL"))
        let two = CommandResolver.resolveSwitch(workspace: "mail", display: nil, in: state)

        #expect(one == resolved([.switchToNumber(3, display: macBook)], display: macBook))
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

        #expect(result == resolved([.switchTo(workspace3, display: external)], display: external))
    }

    @Test func `id selects a numbered workspace too, which resolves to its number`() {
        let result = CommandResolver.resolveSwitch(workspace: "id:3", display: nil, in: desk())

        #expect(result == resolved([.switchToNumber(3, display: macBook)], display: macBook))
    }

    @Test func `a workspace the other display shows resolves with focusOnly and that display`() throws {
        var state = desk()
        let before = state

        let result = CommandResolver.resolveSwitch(workspace: "2", display: nil, in: state)
        for event in try result.get().events { _ = state.handle(event) }

        #expect(result == resolved([.switchToNumber(2, display: macBook)], display: external, isFocusOnly: true))
        expectInvariantsHold(state)
        #expect(state.desk.shown == before.desk.shown)
        #expect(state.focusedDisplay == external)
    }
}
