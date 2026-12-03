/// Why a switch event changed nothing: the guard of the switch rules that
/// stopped it. A `switchToNumber` refused for `noWorkspace` still announces
/// "No workspace N".
package enum SwitchRefusal: String, Error, Equatable, Sendable {
    /// Before the first launch, when `handle(_:)` answers no switch.
    case notLaunched = "not launched"
    case noWorkspace = "no workspace"
    /// A display the event names is not connected.
    case displayGone = "display gone"
    /// No display was named and there is no target display (`targetDisplay`),
    /// or no own display (`ownDisplay(of:)`) for a hidden workspace.
    case noTargetDisplay = "no target display"
    case noPrevious = "no previous"
    case displayShowsNothing = "display shows nothing"
}

/// The workspace a switch event acts on and the display its switch rule
/// switches (`switchDesk(to:on:)`'s display): the one that ends up showing
/// it, or, when another display shows it, the one whose switch only moves
/// the focus there.
package struct SwitchTarget: Equatable, Sendable {
    package var workspace: WorkspaceID
    package var display: DisplayID

    package init(workspace: WorkspaceID, display: DisplayID) {
        self.workspace = workspace
        self.display = display
    }
}

/// Which switch rule a switch event runs once the handler's own guards passed.
enum SwitchRoute {
    /// `switchTo(_:on:)`.
    case on(DisplayID, WorkspaceID)
    /// `switchToOwnDisplay(_:movesPointer:)`.
    case ownDisplay(Workspace, movesPointer: Bool)
    /// `switchToPrevious(on:)`.
    case previous(DisplayID)
}

extension WorkspaceState {
    /// The switch query: for a `switchTo`, `switchToNumber`,
    /// `switchToOwnDisplay` or `switchToPrevious` event, the workspace and
    /// display it acts on, or the guard that stops it, read from the guards
    /// the handler and the switch rules themselves run (`switchRoute(of:)`,
    /// `ownDisplayCheck(of:)`, `previousCheck(on:)`, `deskSwitchCheck(to:on:)`),
    /// in their order.
    /// Nil for any other event.
    package func switchTarget(of event: Event) -> Result<SwitchTarget, SwitchRefusal>? {
        guard let route = switchRoute(of: event) else { return nil }
        guard isLaunched else { return .failure(.notLaunched) }
        return route.flatMap { route in
            switch route {
            case .on(let display, let workspace):
                deskSwitchCheck(to: workspace, on: display).map { _ in
                    SwitchTarget(workspace: workspace, display: display)
                }
            case .ownDisplay(let workspace, _):
                ownDisplayCheck(of: workspace).flatMap { own in
                    deskSwitchCheck(to: workspace.id, on: own.display).map { _ in
                        SwitchTarget(workspace: workspace.id, display: own.display)
                    }
                }
            case .previous(let display):
                previousCheck(on: display).flatMap { previous in
                    deskSwitchCheck(to: previous, on: display).map { _ in
                        SwitchTarget(workspace: previous, display: display)
                    }
                }
            }
        }
    }

    /// The handler's part of the four switch events: the rule each runs, or
    /// the guard that stops it before any rule. A `switchTo` acts on the
    /// display it names, or the target display (`displayActedOn(naming:)`).
    /// A `switchToNumber` that names a display switches it to the workspace
    /// with that number, a gone display before the number, so it announces
    /// nothing; one that names none, a pill's or a number hotkey's, shows the
    /// workspace on its own display (`switchToOwnDisplay(_:movesPointer:)`),
    /// the number first, so a missing one is announced even with no display
    /// to switch. A `switchToOwnDisplay`, `koko switch` with no `--display`,
    /// places the same way and never moves the pointer. A `switchToPrevious`
    /// switches the target display to its `previous`. Nil for any other event.
    func switchRoute(of event: Event) -> Result<SwitchRoute, SwitchRefusal>? {
        switch event {
        case .switchTo(let workspace, let display):
            return displayActedOn(naming: display).map { .on($0, workspace) }
        case .switchToNumber(let number, let display):
            guard let display else { return numbered(number).map { .ownDisplay($0, movesPointer: true) } }
            guard let display = connected(display) else { return .failure(.displayGone) }
            return numbered(number).map { .on(display, $0.id) }
        case .switchToOwnDisplay(let id):
            guard let workspace = workspaces.first(where: { $0.id == id }) else { return .failure(.noWorkspace) }
            return .success(.ownDisplay(workspace, movesPointer: false))
        case .switchToPrevious:
            return targetDisplay.map { .success(.previous($0)) } ?? .failure(.noTargetDisplay)
        default:
            return nil
        }
    }

    /// The workspace numbered `number`.
    private func numbered(_ number: Int) -> Result<Workspace, SwitchRefusal> {
        workspaces.first { $0.number == number }.map { .success($0) } ?? .failure(.noWorkspace)
    }

    /// `switchDesk(to:on:)`'s guard: the workspace `display` shows, which a
    /// switch to `target` there replaces; a display that shows nothing
    /// switches nothing, and neither does a workspace that does not exist.
    func deskSwitchCheck(to target: WorkspaceID, on display: DisplayID) -> Result<WorkspaceID, SwitchRefusal> {
        guard let active = desk.shown[display] else { return .failure(.displayShowsNothing) }
        guard workspaces.contains(where: { $0.id == target }) else { return .failure(.noWorkspace) }
        return .success(active)
    }

    /// `switchToOwnDisplay(_:movesPointer:)`'s guard: the display its switch
    /// acts on and, for a workspace a display shows, that display. A shown
    /// workspace's switch acts on the target display; a hidden one's on its
    /// own display (`ownDisplay(of:)`).
    func ownDisplayCheck(of workspace: Workspace) -> Result<(display: DisplayID, shownOn: DisplayID?), SwitchRefusal> {
        if let shownOn = desk.shown.first(where: { $0.value == workspace.id })?.key {
            guard let target = targetDisplay else { return .failure(.noTargetDisplay) }
            return .success((target, shownOn))
        }
        guard let own = ownDisplay(of: workspace) else { return .failure(.noTargetDisplay) }
        return .success((own, nil))
    }

    /// `switchToPrevious(on:)`'s guard: the `previous` of `display`.
    func previousCheck(on display: DisplayID) -> Result<WorkspaceID, SwitchRefusal> {
        desk.previous[display].map { .success($0) } ?? .failure(.noPrevious)
    }
}
