/// What a resolved command hands back for its reply, beside its events.
package struct CommandResolution: Equatable, Sendable {
    /// The display the command acted on; nil for a command with none.
    package var display: DisplayID?
    /// True when the command only moves the focus to the display that
    /// already shows the workspace; `display` is then that display.
    package var isFocusOnly: Bool
    /// The workspace a command created; nil for every other command.
    package var workspace: CommandReply.Workspace?

    package init(display: DisplayID?, isFocusOnly: Bool, workspace: CommandReply.Workspace? = nil) {
        self.display = display
        self.isFocusOnly = isFocusOnly
        self.workspace = workspace
    }
}

/// Turns a command's selectors, against the current state, into the events
/// its hotkey sends, or into a refusal with the valid choices. It runs on the
/// Engine's loop right before the events are handled. It checks up front
/// what the reducer would ignore silently (an unknown workspace or display),
/// and never relies on the core's fallback to the target display. It reads
/// no busy state: the events go to the reducer as the hotkey's do.
package enum CommandResolver {
    package struct Resolved: Equatable, Sendable {
        package var events: [Event]
        /// The command layer's lines, which the HUD never shows.
        package var messages: [String]
        package var resolution: CommandResolution

        package init(events: [Event], messages: [String] = [], resolution: CommandResolution) {
            self.events = events
            self.messages = messages
            self.resolution = resolution
        }
    }

    /// `koko switch`: the display first, then the workspace. A numbered
    /// workspace becomes `switchToNumber`, any other `switchTo`, both on the
    /// resolved display. A workspace another display shows gets the
    /// hotkey's focus-only move, reported with that display.
    package static func resolveSwitch(
        workspace workspaceSelector: String, display displaySelector: String?, in state: WorkspaceState
    ) -> Result<Resolved, CommandReply.Failure> {
        let display: DisplayID
        let workspace: Workspace
        switch self.display(displaySelector, in: state) {
        case .success(let resolved): display = resolved
        case .failure(let failure): return .failure(failure)
        }
        switch self.workspace(workspaceSelector, in: state) {
        case .success(let resolved): workspace = resolved
        case .failure(let failure): return .failure(failure)
        }
        let event: Event =
            if let number = workspace.number {
                .switchToNumber(number, display: display)
            } else {
                .switchTo(workspace.id, display: display)
            }
        let other = state.desk.shown.first { $0.key != display && $0.value == workspace.id }?.key
        return .success(
            Resolved(
                events: [event], resolution: CommandResolution(display: other ?? display, isFocusOnly: other != nil)))
    }

    /// `koko send`: the workspace first, so a typo is named even with no
    /// front window, which the hotkey stays silent on; then its number, then
    /// the front window of the target display (`frontWindow(on:)`, the
    /// rule's own guard). A send to the front window's own workspace
    /// resolves to no events. During show all a send goes through, as the
    /// hotkey's does. `display` is the target display, also when the window
    /// lands on another one.
    package static func resolveSend(
        workspace workspaceSelector: String, in state: WorkspaceState
    ) -> Result<Resolved, CommandReply.Failure> {
        let workspace: Workspace
        switch self.workspace(workspaceSelector, in: state) {
        case .success(let resolved): workspace = resolved
        case .failure(let failure): return .failure(failure)
        }
        guard let number = workspace.number else { return .failure(refused("send needs a numbered workspace")) }
        guard let display = state.targetDisplay, let front = state.frontWindow(on: display) else {
            return .failure(refused("no front window"))
        }
        let events: [Event] =
            state.workspaces[front.workspace].id == workspace.id ? [] : [.sendFrontWindow(toNumber: number)]
        return .success(Resolved(events: events, resolution: CommandResolution(display: display, isFocusOnly: false)))
    }

    /// `koko zone`: in the order of the `putFrontWindowInZone` rule, so the
    /// CLI and the hotkey refuse the same case first: show all, then zone
    /// `number` in the layout of the target display's workspace, then the
    /// front window. `no_such_zone` lists the zone numbers there.
    package static func resolveZone(_ number: Int, in state: WorkspaceState) -> Result<Resolved, CommandReply.Failure> {
        guard state.desk.view != .showingAll else { return .failure(refused("show all is on")) }
        let zones = state.targetDisplay.map(state.zones(on:)) ?? []
        // `number >= 1` first: the socket decodes any Int, and `Int.min - 1` traps.
        guard number >= 1, zones.indices.contains(number - 1) else {
            return .failure(
                CommandReply.Failure(
                    code: .noSuchZone, message: "No zone \(number)", choices: zones.indices.map { String($0 + 1) }))
        }
        guard let display = state.targetDisplay, state.frontWindow(on: display) != nil else {
            return .failure(refused("no front window"))
        }
        return .success(
            Resolved(
                events: [.putFrontWindowInZone(number)],
                resolution: CommandResolution(display: display, isFocusOnly: false)))
    }

    private static func refused(_ message: String) -> CommandReply.Failure {
        CommandReply.Failure(code: .refused, message: message, choices: [])
    }

    /// `focused` (and nil) is the target display, `main` the main display,
    /// `1`...`n` counts `displaysInReadingOrder`, and anything else is a
    /// display key. Each must name a connected display.
    package static func display(_ selector: String?, in state: WorkspaceState) -> Result<
        DisplayID, CommandReply.Failure
    > {
        let ordered = state.displaysInReadingOrder.map(\.id)
        let selector = selector ?? "focused"
        let found: DisplayID? =
            switch selector {
            case "focused": state.targetDisplay
            case "main": state.mainDisplay?.id
            default:
                if let ordinal = plainNumber(selector) {
                    ordered.indices.contains(ordinal - 1) ? ordered[ordinal - 1] : nil
                } else {
                    DisplayID(key: selector)
                }
            }
        guard let found, ordered.contains(found) else {
            let message = selector == "focused" ? "No focused display" : "No display \(selector)"
            return .failure(CommandReply.Failure(code: .noSuchDisplay, message: message, choices: ordered.map(\.key)))
        }
        return .success(found)
    }

    /// `1`...`9` is a workspace number, `id:<n>` a workspace id, and anything
    /// else a name, matched exactly but without case.
    package static func workspace(_ selector: String, in state: WorkspaceState) -> Result<
        Workspace, CommandReply.Failure
    > {
        let matches: [Workspace]
        if selector.count == 1, let number = Int(selector), number >= 1 {
            matches = state.workspaces.filter { $0.number == number }
        } else if selector.hasPrefix("id:"), let id = plainNumber(selector.dropFirst(3)) {
            matches = state.workspaces.filter { $0.id.rawValue == id }
        } else {
            matches = state.workspaces.filter { $0.name.lowercased() == selector.lowercased() }
        }
        switch matches.count {
        case 1:
            return .success(matches[0])
        case 0:
            return .failure(
                CommandReply.Failure(
                    code: .noSuchWorkspace, message: "No workspace \(selector)", choices: workspaceChoices(in: state)))
        default:
            let choices = matches.map(\.id.rawValue).sorted().map { "id:\($0)" }
            return .failure(
                CommandReply.Failure(
                    code: .ambiguous, message: "\(matches.count) workspaces are named \(selector)", choices: choices))
        }
    }

    /// ASCII digits with no sign and no leading zero, so `+1`, `01` and
    /// `id:03` are not other spellings a script could come to rely on.
    private static func plainNumber(_ text: some StringProtocol) -> Int? {
        guard text.first != "0", text.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        return Int(text, radix: 10)
    }

    /// Each workspace's number, or `id:<n>` when it has none: the numbered
    /// ones by number, then the others by id.
    private static func workspaceChoices(in state: WorkspaceState) -> [String] {
        let numbered = state.workspaces.compactMap(\.number).sorted().map(String.init)
        let unnumbered = state.workspaces.filter { $0.number == nil }.map(\.id.rawValue).sorted().map { "id:\($0)" }
        return numbered + unnumbered
    }
}
