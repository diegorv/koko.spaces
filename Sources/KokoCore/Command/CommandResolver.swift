import Foundation

/// What a resolved command hands back for its reply, beside its events.
package struct CommandResolution: Equatable, Sendable {
    /// The display the command acted on, or for a workspace-scoped command
    /// the display that shows its workspace; nil for a command with none
    /// and for a hidden workspace.
    package var display: DisplayID?
    /// True when the command only moves the focus: to a window (`focus`),
    /// or to a display (`focus-display`); `display` is then the window's
    /// display, or that display. `switch` never sets it.
    package var isFocusOnly: Bool
    /// The workspace a command created; nil for every other command.
    package var workspace: CommandReply.Workspace?
    /// True when the command wrote the settings, or for a dry run would
    /// have: the reply's `changed` is then true, though a settings write
    /// never moves the revision.
    package var wroteSettings: Bool
    /// True when the command saved or removed a saved arrangement, or for
    /// a dry run would have: the reply's `changed` is then true, though the
    /// revision does not hold the saved arrangements. The Engine fills it
    /// from the state before and after the events.
    package var changedSavedArrangements = false
    /// The reply's `acted`: what the command acted on, as the resolver read it.
    package var acted: CommandReply.Acted
    /// The reply's `ended`. The resolver leaves it empty: the Engine fills
    /// it from the state before and after the events.
    package var ended: [String] = []

    package init(
        display: DisplayID?, isFocusOnly: Bool, workspace: CommandReply.Workspace? = nil, wroteSettings: Bool = false,
        acted: CommandReply.Acted = CommandReply.Acted()
    ) {
        self.display = display
        self.isFocusOnly = isFocusOnly
        self.workspace = workspace
        self.wroteSettings = wroteSettings
        self.acted = acted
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
    /// resolved display. A workspace another display shows is refused, naming
    /// the commands that do each thing the hotkey's focus-only move could
    /// have meant: `move-workspace` or `swap` to bring it here,
    /// `focus-display` to go there. The hotkey keeps that move: the reducer
    /// still makes it, so only the CLI refuses here. Show all refuses it
    /// first (`showAllIsOn`), as it refuses every command that would move
    /// windows.
    ///
    /// With no display (`koko switch` without `--display`) only the
    /// workspace is resolved, and it becomes `switchToOwnDisplay`: a
    /// workspace a display shows stays there, nothing is refused, and a
    /// hidden one goes to its own display (ADR-0017). `display` is the
    /// display that shows it, else its own display.
    package static func resolveSwitch(
        workspace workspaceSelector: String, display displaySelector: String?, in state: WorkspaceState
    ) -> Result<Resolved, CommandReply.Failure> {
        if let refusal = showAllRefusal(in: state) { return .failure(refusal) }
        guard let displaySelector else {
            return self.workspace(workspaceSelector, in: state).map { workspace in
                let shownOn = state.desk.shown.first { $0.value == workspace.id }?.key
                return Resolved(
                    events: [.switchToOwnDisplay(workspace.id)],
                    resolution: CommandResolution(
                        display: shownOn ?? state.ownDisplay(of: workspace), isFocusOnly: false,
                        acted: acted(workspace)))
            }
        }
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
        if let other = state.display(otherThan: display, showing: workspace.id) {
            return .failure(
                refused(
                    "\(workspace.name) is shown on \(displayName(other, in: state)); use koko move-workspace or koko swap to bring it to \(displayName(display, in: state)), or koko focus-display '\(other.key)' to go there"
                ))
        }
        let event: Event =
            if let number = workspace.number {
                .switchToNumber(number, display: display)
            } else {
                .switchTo(workspace.id, display: display)
            }
        return .success(
            Resolved(
                events: [event],
                resolution: CommandResolution(display: display, isFocusOnly: false, acted: acted(workspace))))
    }

    /// The name macOS gives `display` (`Display.name`), else its key, as a
    /// move's announce names it.
    private static func displayName(_ display: DisplayID, in state: WorkspaceState) -> String {
        state.displays.first { $0.id == display }?.name ?? display.key
    }

    /// `koko move-workspace`: show all first (`showAllIsOn`), then the
    /// display, then the workspace, then where the workspace is shown. On
    /// that display already: no events, so build mode and the name prompt
    /// stay and no focus moves. On
    /// no display: `switchTo` there, a numbered workspace too, as
    /// `koko switch` does to a hidden workspace. On another display:
    /// `moveWorkspaceToDisplay` from that display to this one, whose
    /// announce of what that display then shows becomes a line of the
    /// reply's `messages`. `display` is the named display in every case.
    package static func resolveMoveWorkspace(
        workspace workspaceSelector: String, display displaySelector: String, in state: WorkspaceState
    ) -> Result<Resolved, CommandReply.Failure> {
        if let refusal = showAllRefusal(in: state) { return .failure(refusal) }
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
        let events: [Event] =
            if state.desk.shown[display] == workspace.id {
                []
            } else if let source = state.display(otherThan: display, showing: workspace.id) {
                [.moveWorkspaceToDisplay(from: source, to: display)]
            } else {
                [.switchTo(workspace.id, display: display)]
            }
        return .success(
            Resolved(
                events: events,
                resolution: CommandResolution(display: display, isFocusOnly: false, acted: acted(workspace))))
    }

    /// `koko swap`: show all, the display, the workspace, then where the
    /// workspace is shown, as `move-workspace` resolves them. On that
    /// display already: no events. On another display:
    /// `swapShownWorkspaces` from that display to this one. On no display:
    /// refused, since there is nothing to swap with; `move-workspace` shows
    /// it. `display` is the named display.
    package static func resolveSwap(
        workspace workspaceSelector: String, display displaySelector: String, in state: WorkspaceState
    ) -> Result<Resolved, CommandReply.Failure> {
        if let refusal = showAllRefusal(in: state) { return .failure(refusal) }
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
        let events: [Event]
        if state.desk.shown[display] == workspace.id {
            events = []
        } else if let source = state.display(otherThan: display, showing: workspace.id) {
            events = [.swapShownWorkspaces(from: source, to: display)]
        } else {
            return .failure(
                refused("workspace \(workspace.name) is not shown on any display; use koko move-workspace"))
        }
        return .success(
            Resolved(
                events: events,
                resolution: CommandResolution(display: display, isFocusOnly: false, acted: acted(workspace))))
    }

    /// `koko send`: show all first (`showAllIsOn`; the hotkey's send goes
    /// through), then the workspace, so a typo is named even with no front
    /// window, which the hotkey stays silent on; then its number, then the
    /// front window of the target display (`frontWindow(on:)`, the rule's
    /// own guard). A send to the front window's own workspace resolves to
    /// no events. `display` is the target display, also when the window
    /// lands on another one, which the rule itself announces.
    package static func resolveSend(
        workspace workspaceSelector: String, in state: WorkspaceState
    ) -> Result<Resolved, CommandReply.Failure> {
        if let refusal = showAllRefusal(in: state) { return .failure(refusal) }
        let workspace: Workspace
        switch self.workspace(workspaceSelector, in: state) {
        case .success(let resolved): workspace = resolved
        case .failure(let failure): return .failure(failure)
        }
        guard let number = workspace.number else { return .failure(refused("send needs a numbered workspace")) }
        guard let display = state.targetDisplay, let front = state.frontWindow(on: display) else {
            return .failure(refused("no front window"))
        }
        let isOwnWorkspace = state.workspaces[front.workspace].id == workspace.id
        let window = CommandReply.Window(key: front.window.key.rawValue, app: front.member.app.rawValue)
        return .success(
            Resolved(
                events: isOwnWorkspace ? [] : [.sendFrontWindow(toNumber: number)],
                resolution: CommandResolution(
                    display: display, isFocusOnly: false, acted: acted(workspace, window: window))))
    }

    /// `koko zone`: in the order of the `putFrontWindowInZone` rule, so the
    /// CLI and the hotkey refuse the same case first: show all, then zone
    /// `number` in the layout of the target display's workspace, then the
    /// front window. `no_such_zone` lists the zone numbers there. With
    /// `seats` (`--seat`), or while building on that display, the snap also
    /// seats the app, and `acted.variant` names the active variant it seats in.
    package static func resolveZone(
        _ number: Int, seats: Bool = false, in state: WorkspaceState
    ) -> Result<Resolved, CommandReply.Failure> {
        if let refusal = showAllRefusal(in: state) { return .failure(refusal) }
        guard let display = state.targetDisplay, state.zone(number, on: display) != nil else {
            return .failure(noSuchZone(number, on: state.targetDisplay, in: state))
        }
        guard let front = state.frontWindow(on: display) else {
            return .failure(refused("no front window"))
        }
        let window = CommandReply.Window(key: front.window.key.rawValue, app: front.member.app.rawValue)
        let workspace = state.workspaces[front.workspace]
        return .success(
            Resolved(
                events: [.putFrontWindowInZone(number, seats: seats)],
                resolution: CommandResolution(
                    display: display, isFocusOnly: false,
                    acted: acted(
                        workspace, window: window,
                        variant: seats || state.seatsOnSnap(on: display) ? workspace.activeVariant : nil))))
    }

    /// `koko send --window`: show all first, as for `send`, then the window
    /// `key` (`no_such_window` lists every tracked key, ascending; a window
    /// left alone is refused), then
    /// the workspace, by any selector, so an unnumbered workspace is reached
    /// by `id:`. A send to the window's own workspace resolves to no events.
    /// `display` is the display that shows the window afterwards
    /// (`displayAfterSend`), nil when it ends up parked; the rule itself
    /// announces a display other than the window's own.
    package static func resolveSend(
        window key: Int, workspace workspaceSelector: String, in state: WorkspaceState
    ) -> Result<Resolved, CommandReply.Failure> {
        if let refusal = showAllRefusal(in: state) { return .failure(refusal) }
        let source: Int
        let member: Member
        switch window(key, in: state) {
        case .success(let resolved): (source, member) = resolved
        case .failure(let failure): return .failure(failure)
        }
        let workspace: Workspace
        switch self.workspace(workspaceSelector, in: state) {
        case .success(let resolved): workspace = resolved
        case .failure(let failure): return .failure(failure)
        }
        let windowKey = WindowKey(rawValue: key)
        guard let target = state.workspaces.firstIndex(where: { $0.id == workspace.id }) else {
            return .failure(
                CommandReply.Failure(
                    code: .noSuchWorkspace, message: "No workspace \(workspaceSelector)",
                    choices: workspaceChoices(in: state)))
        }
        let isOwnWorkspace = target == source
        let window = CommandReply.Window(key: key, app: member.app.rawValue)
        return .success(
            Resolved(
                events: isOwnWorkspace ? [] : [.sendWindow(windowKey, to: workspace.id)],
                resolution: CommandResolution(
                    display: state.displayAfterSend(of: windowKey, toWorkspaceAt: target), isFocusOnly: false,
                    acted: acted(workspace, window: window))))
    }

    /// `koko zone --window`: the window `key` as for `send --window`, then,
    /// in the order of the `putWindowInZone` rule, show all, a workspace no
    /// display shows (the agent switches to it first), and zone `number` in
    /// the layout on the display that shows it. `display` is that display.
    /// `seats` as for the front window.
    package static func resolveZone(
        _ number: Int, window key: Int, seats: Bool = false, in state: WorkspaceState
    ) -> Result<Resolved, CommandReply.Failure> {
        let member: Member
        switch window(key, in: state) {
        case .success(let resolved): member = resolved.member
        case .failure(let failure): return .failure(failure)
        }
        if let refusal = showAllRefusal(in: state) { return .failure(refusal) }
        let windowKey = WindowKey(rawValue: key)
        guard let target = state.zoneTarget(of: windowKey) else {
            return .failure(refused("window \(key) is not shown; switch to its workspace first"))
        }
        guard state.zone(number, on: target.display) != nil else {
            return .failure(noSuchZone(number, on: target.display, in: state))
        }
        let workspace = state.workspaces[target.workspace]
        return .success(
            Resolved(
                events: [.putWindowInZone(windowKey, zone: number, seats: seats)],
                resolution: CommandResolution(
                    display: target.display, isFocusOnly: false,
                    acted: acted(
                        workspace, window: CommandReply.Window(key: key, app: member.app.rawValue),
                        variant: seats || state.seatsOnSnap(on: target.display) ? workspace.activeVariant : nil))))
    }

    /// `koko focus`: the window `key` as for `send --window`, then whether
    /// it is shown (`isShown`, the `focusWindow` rule's own test), so a
    /// request that passes never becomes a silent no-op. No busy check: a
    /// focus goes to the reducer during a drag or a prompt, as ⌃⌥⌘C's does.
    /// `display` is the window's own display.
    package static func resolveFocus(window key: Int, in state: WorkspaceState) -> Result<
        Resolved, CommandReply.Failure
    > {
        let member: Member
        switch window(key, in: state) {
        case .success(let resolved): member = resolved.member
        case .failure(let failure): return .failure(failure)
        }
        let windowKey = WindowKey(rawValue: key)
        guard state.isShown(windowKey), let window = state.windows[windowKey] else {
            return .failure(refused("window \(key) is not shown; switch to its workspace first"))
        }
        return .success(
            Resolved(
                events: [.focusWindow(windowKey)],
                resolution: CommandResolution(
                    display: window.display, isFocusOnly: true,
                    acted: CommandReply.Acted(window: CommandReply.Window(key: key, app: member.app.rawValue)))
            ))
    }

    /// `koko focus-display`: the display, by any display selector, then
    /// `focusDisplay` there. No view or busy state refuses it: the rule ends
    /// no mode. `display` is that display.
    package static func resolveFocusDisplay(
        display displaySelector: String, in state: WorkspaceState
    ) -> Result<Resolved, CommandReply.Failure> {
        display(displaySelector, in: state).map { display in
            Resolved(
                events: [.focusDisplay(display)], resolution: CommandResolution(display: display, isFocusOnly: true))
        }
    }

    /// The index of the workspace the window `key` belongs to and its
    /// member, when it is tracked and not left alone (`sendable(_:)`, the
    /// rules' own check).
    private static func window(
        _ key: Int, in state: WorkspaceState
    ) -> Result<(workspace: Int, member: Member), CommandReply.Failure> {
        let windowKey = WindowKey(rawValue: key)
        guard state.windows[windowKey] != nil else {
            let choices = state.windows.keys.map(\.rawValue).sorted().map(String.init)
            return .failure(CommandReply.Failure(code: .noSuchWindow, message: "No window \(key)", choices: choices))
        }
        guard let sendable = state.sendable(windowKey) else {
            return .failure(refused("window \(key) is left alone"))
        }
        return .success(sendable)
    }

    /// The reply's `acted` for `workspace`, as the state names it, with
    /// `window` and `variant` when the command has them.
    private static func acted(
        _ workspace: Workspace, window: CommandReply.Window? = nil, variant: Int? = nil
    ) -> CommandReply.Acted {
        CommandReply.Acted(
            workspace: CommandReply.Workspace(workspace), window: window,
            variant: variant.map { CommandReply.Variant(number: $0 + 1, name: workspace.variants[$0].name) })
    }

    /// `no_such_zone` for zone `number` of the layout on `display`, with
    /// that layout's zone numbers as choices.
    private static func noSuchZone(
        _ number: Int, on display: DisplayID?, in state: WorkspaceState
    ) -> CommandReply.Failure {
        let zones = display.map(state.zones(on:)) ?? []
        return CommandReply.Failure(
            code: .noSuchZone, message: "No zone \(number)", choices: zones.indices.map { String($0 + 1) })
    }

    /// `koko rename`: the workspace by any selector, the name as typed for
    /// the core to trim. A blank name the client let through (only a raw
    /// socket request can carry one) is refused rather than dropped by the
    /// rule. The core lets names repeat. No display.
    package static func resolveRename(
        workspace workspaceSelector: String, name: String, in state: WorkspaceState
    ) -> Result<Resolved, CommandReply.Failure> {
        let workspace: Workspace
        switch self.workspace(workspaceSelector, in: state) {
        case .success(let resolved): workspace = resolved
        case .failure(let failure): return .failure(failure)
        }
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .failure(refused("rename needs a name"))
        }
        return .success(
            Resolved(
                events: [.rename(workspace.id, to: name)],
                resolution: CommandResolution(display: nil, isFocusOnly: false, acted: acted(workspace))))
    }

    /// `koko renumber`: the workspace by any selector, then
    /// `renumberWorkspace` to `number`, or no events when it has that number
    /// already. A number outside 1-9 the client let through (only a raw
    /// socket request can carry one) is refused rather than dropped by the
    /// rule. No display: the number belongs to the workspace.
    package static func resolveRenumber(
        workspace workspaceSelector: String, number: Int, in state: WorkspaceState
    ) -> Result<Resolved, CommandReply.Failure> {
        let workspace: Workspace
        switch self.workspace(workspaceSelector, in: state) {
        case .success(let resolved): workspace = resolved
        case .failure(let failure): return .failure(failure)
        }
        guard AppRule.numbers.contains(number) else {
            return .failure(refused("renumber needs a number from 1 to 9: \(number)"))
        }
        return .success(
            Resolved(
                events: workspace.number == number ? [] : [.renumberWorkspace(workspace.id, to: number)],
                resolution: CommandResolution(display: nil, isFocusOnly: false, acted: acted(workspace))))
    }

    /// `koko delete`: show all first (`showAllIsOn`), then the display,
    /// then the workspace, then `into`, the workspace its windows join
    /// (`no_such_workspace` or `ambiguous` as any selector; the deleted
    /// workspace itself is `refused`, as the parser refuses the same
    /// selector), then `deleteDestination` from that display, which still
    /// decides what a display showing the deleted workspace switches to and
    /// is nil when the delete is refused: no more
    /// workspaces than displays (`keepsOnePerDisplay`), or, while the name
    /// prompt is open (`namePromptIsOpen`), the workspace its Cancel returns
    /// to, or another display's workspace when that one is the only hidden
    /// workspace. The reply's first message counts the windows that join
    /// `into`. The Engine removes the workspace number's rules and
    /// preferred displays from the settings after the delete
    /// (`Engine.renumberRuleSettings`), so the next messages list them from
    /// the settings' `rules` and `profiles`, not the state's copy: each rule
    /// in order, then each profile's preferred slot, in profile order.
    package static func resolveDelete(
        workspace workspaceSelector: String, into intoSelector: String, display displaySelector: String?,
        rules: [AppRule], profiles: [DisplayProfile], in state: WorkspaceState
    ) -> Result<Resolved, CommandReply.Failure> {
        if let refusal = showAllRefusal(in: state) { return .failure(refusal) }
        let display: DisplayID
        let workspace: Workspace
        let into: Workspace
        switch self.display(displaySelector, in: state) {
        case .success(let resolved): display = resolved
        case .failure(let failure): return .failure(failure)
        }
        switch self.workspace(workspaceSelector, in: state) {
        case .success(let resolved): workspace = resolved
        case .failure(let failure): return .failure(failure)
        }
        switch self.workspace(intoSelector, in: state) {
        case .success(let resolved): into = resolved
        case .failure(let failure): return .failure(failure)
        }
        guard into.id != workspace.id else {
            return .failure(refused("delete --into names the workspace being deleted: \(intoSelector)"))
        }
        guard state.deleteDestination(of: workspace.id, on: display) != nil else {
            let keepsOne = state.workspaces.count <= state.displays.count
            return .failure(refused(state.namePrompt == nil || keepsOne ? keepsOnePerDisplay : namePromptIsOpen))
        }
        let count = workspace.members.values.filter { state.windows[$0.window] != nil }.count
        let moved = "\(count) \(count == 1 ? "window" : "windows") moved to \(into.name)"
        var removed: [String] = []
        if let number = workspace.number {
            removed = rules.filter { $0.workspace == number }.map { "removed rule \($0.app.rawValue) → \(number)" }
            removed += profiles.compactMap { profile in
                profile.preferredDisplays[number].map {
                    "removed preferred display \($0) for \(number) in \(profile.name)"
                }
            }
        }
        return .success(
            Resolved(
                events: [.delete(workspace.id, display: display, into: into.id)], messages: [moved] + removed,
                resolution: CommandResolution(
                    display: display, isFocusOnly: false, wroteSettings: !removed.isEmpty, acted: acted(workspace))))
    }

    /// `koko show-all`, and with `off` (`--off`) its end: the `showAll`
    /// event, which toggles, only when it changes the view; otherwise no
    /// events, so the reply is `changed: false`. Turning it on while
    /// building is refused (`buildModeIsOn`): build mode ends only when
    /// asked. No display.
    package static func resolveShowAll(off: Bool, in state: WorkspaceState) -> Result<Resolved, CommandReply.Failure> {
        let isShowingAll = state.desk.view == .showingAll
        if !off, state.desk.view == .building { return .failure(refused(buildModeIsOn)) }
        return .success(
            Resolved(
                events: off == isShowingAll ? [.showAll] : [],
                resolution: CommandResolution(display: nil, isFocusOnly: false)))
    }

    /// `koko new`: show all first (`showAllIsOn`), then the display, which
    /// is refused (`buildModeIsOn`) when it is not the build display while
    /// the name prompt is open, then `createWorkspace` on it with the name
    /// as typed, for the core to trim; a nil or blank name gives
    /// "Workspace n". The core lets names repeat. The reply's `workspace`
    /// is not known until the events ran: the Engine fills it in with
    /// `CommandReply.Workspace.added(before:after:)`.
    package static func resolveNew(
        name: String?, display displaySelector: String?, in state: WorkspaceState
    ) -> Result<Resolved, CommandReply.Failure> {
        if let refusal = showAllRefusal(in: state) { return .failure(refusal) }
        let display: DisplayID
        switch self.display(displaySelector, in: state) {
        case .success(let resolved): display = resolved
        case .failure(let failure): return .failure(failure)
        }
        if state.namePrompt != nil, display != state.desk.buildDisplay { return .failure(refused(buildModeIsOn)) }
        return .success(
            Resolved(
                events: [.createWorkspace(name: name, display: display)],
                resolution: CommandResolution(display: display, isFocusOnly: false)))
    }

    /// The command-layer line of `template`, `variant` and a
    /// `variant-delete` of the active variant: each mints new zone ids.
    package static let zoneIDsChanged = "Zone ids changed; read koko state again."

    /// `koko template`: the workspace, shown or hidden, then show all when
    /// a display shows it, then `name` once trimmed against `templates` (the
    /// built-ins, then the owner's, as the build panel lists them), without
    /// case. Build mode on any display does not refuse it. `display` is the
    /// display that shows the workspace, nil when it is hidden.
    package static func resolveTemplate(
        name: String, workspace workspaceSelector: String, templates: [Template], in state: WorkspaceState
    ) -> Result<Resolved, CommandReply.Failure> {
        let display: DisplayID?
        let workspace: Workspace
        switch workspaceTarget(workspaceSelector, in: state) {
        case .success(let resolved): (workspace, display) = resolved
        case .failure(let failure): return .failure(failure)
        }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let template = templates.first(where: { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }) else {
            return .failure(
                CommandReply.Failure(
                    code: .noSuchTemplate, message: "No template \(trimmed)", choices: templates.map(\.name)))
        }
        return .success(
            Resolved(
                events: [.applyTemplate(template, to: workspace.id)], messages: [zoneIDsChanged],
                resolution: CommandResolution(display: display, isFocusOnly: false, acted: acted(workspace))))
    }

    /// `koko variant`: checked as `template` is, then the selector: digits
    /// only is a 1-based variant number, anything else a variant name
    /// without case. `no_such_variant` lists the numbers, then the names.
    /// With `gathers` (`--gather`) the variant is followed by `gather` on
    /// the display that shows the workspace, and each window that gather
    /// takes, read from the state once the variant is applied, adds a line
    /// after the zone ids one; a hidden workspace is refused, since a
    /// gather moves windows into a shown one.
    package static func resolveVariant(
        _ selector: String, workspace workspaceSelector: String, gathers: Bool = false, in state: WorkspaceState
    ) -> Result<Resolved, CommandReply.Failure> {
        let display: DisplayID?
        let workspace: Workspace
        switch workspaceTarget(workspaceSelector, in: state) {
        case .success(let resolved): (workspace, display) = resolved
        case .failure(let failure): return .failure(failure)
        }
        let index: Int
        switch variantIndex(selector, in: workspace) {
        case .success(let resolved): index = resolved
        case .failure(let failure): return .failure(failure)
        }
        var events: [Event] = [.applyVariant(index, to: workspace.id)]
        var messages = [zoneIDsChanged]
        if gathers {
            guard let display else {
                return .failure(
                    refused("\(workspace.name) is not shown; --gather brings windows into a shown workspace"))
            }
            events.append(.gather(on: display))
            var applied = state
            _ = applied.handle(.applyVariant(index, to: workspace.id))
            messages += applied.gatherable(on: display).map { window in
                let source = state.workspaces.first { $0.id == window.source }?.name ?? ""
                return "gathered window \(window.window.rawValue) (\(window.app.rawValue)) from \(source)"
            }
        }
        return .success(
            Resolved(
                events: events, messages: messages,
                resolution: CommandResolution(
                    display: display, isFocusOnly: false, acted: acted(workspace, variant: index))))
    }

    /// `koko variant-add`: the workspace, as `variant` checks it but with
    /// show all allowed, then the variant limit, then `name` by the
    /// workspace's name rule. Build mode on any display does not refuse it.
    package static func resolveVariantAdd(
        name: String, workspace workspaceSelector: String, in state: WorkspaceState
    ) -> Result<Resolved, CommandReply.Failure> {
        let display: DisplayID?
        let workspace: Workspace
        switch workspaceTarget(workspaceSelector, in: state, refusesShowAll: false) {
        case .success(let resolved): (workspace, display) = resolved
        case .failure(let failure): return .failure(failure)
        }
        guard workspace.variants.count < Workspace.maximumVariants else {
            return .failure(refused("a workspace has at most \(Workspace.maximumVariants) variants"))
        }
        if let problem = variantNameProblem(workspace.refusal(forVariantName: name), name: name) {
            return .failure(problem)
        }
        return .success(
            Resolved(
                events: [.createVariant(named: name, in: workspace.id)],
                resolution: CommandResolution(
                    display: display, isFocusOnly: false,
                    acted: CommandReply.Acted(
                        workspace: CommandReply.Workspace(workspace),
                        variant: CommandReply.Variant(
                            number: workspace.variants.count + 1,
                            name: name.trimmingCharacters(in: .whitespacesAndNewlines))))))
    }

    /// `koko variant-rename`: checked as `variant-add`, then the variant
    /// by `variant`'s selector, then `name`; the variant may keep its own
    /// name in another case.
    package static func resolveVariantRename(
        _ selector: String, to name: String, workspace workspaceSelector: String, in state: WorkspaceState
    ) -> Result<Resolved, CommandReply.Failure> {
        let display: DisplayID?
        let workspace: Workspace
        switch workspaceTarget(workspaceSelector, in: state, refusesShowAll: false) {
        case .success(let resolved): (workspace, display) = resolved
        case .failure(let failure): return .failure(failure)
        }
        let index: Int
        switch variantIndex(selector, in: workspace) {
        case .success(let resolved): index = resolved
        case .failure(let failure): return .failure(failure)
        }
        if let problem = variantNameProblem(workspace.refusal(forVariantName: name, renaming: index), name: name) {
            return .failure(problem)
        }
        return .success(
            Resolved(
                events: [.nameVariant(index, to: name, in: workspace.id)],
                resolution: CommandResolution(
                    display: display, isFocusOnly: false, acted: acted(workspace, variant: index))))
    }

    /// `koko variant-delete`: checked as `variant-rename`, then the last
    /// variant, then show all, which refuses only a delete of the active
    /// variant of a workspace a display shows, since only that arranges the
    /// windows. Deleting the active variant says the zone ids changed.
    package static func resolveVariantDelete(
        _ selector: String, workspace workspaceSelector: String, in state: WorkspaceState
    ) -> Result<Resolved, CommandReply.Failure> {
        let display: DisplayID?
        let workspace: Workspace
        switch workspaceTarget(workspaceSelector, in: state, refusesShowAll: false) {
        case .success(let resolved): (workspace, display) = resolved
        case .failure(let failure): return .failure(failure)
        }
        let index: Int
        switch variantIndex(selector, in: workspace) {
        case .success(let resolved): index = resolved
        case .failure(let failure): return .failure(failure)
        }
        guard workspace.variants.count > 1 else { return .failure(refused("a workspace keeps one variant")) }
        let isActive = index == workspace.activeVariant
        if isActive, display != nil, let refusal = showAllRefusal(in: state) { return .failure(refusal) }
        return .success(
            Resolved(
                events: [.removeVariant(index, in: workspace.id)], messages: isActive ? [zoneIDsChanged] : [],
                resolution: CommandResolution(
                    display: display, isFocusOnly: false, acted: acted(workspace, variant: index))))
    }

    /// `koko seat`: the workspace, as `variant-add` checks it, with no busy
    /// state refusing it, since nothing moves; then the variant, by
    /// `variantSelector` or the active one; then zone `number` among that
    /// variant's zones for the current display configuration, which need
    /// not be the ones on screen. With a tracked window of `app` in the
    /// workspace, the reply says it stays where it is.
    package static func resolveSeat(
        app: String, zone number: Int, variant variantSelector: String?, workspace workspaceSelector: String,
        in state: WorkspaceState
    ) -> Result<Resolved, CommandReply.Failure> {
        let display: DisplayID?
        let workspace: Workspace
        let variant: Int
        switch seatTarget(variantSelector, workspace: workspaceSelector, in: state) {
        case .success(let resolved): (workspace, display, variant) = resolved
        case .failure(let failure): return .failure(failure)
        }
        let name = workspace.variants[variant].name
        let index = state.workspaces.firstIndex { $0.id == workspace.id }
        let zones = index.flatMap { state.variantZones(ofWorkspaceAt: $0, variant: variant) } ?? []
        guard number > 0, number <= zones.count else {
            return .failure(
                CommandReply.Failure(
                    code: .noSuchZone, message: "No zone \(number) in variant \(name)",
                    choices: zones.indices.map { String($0 + 1) }))
        }
        guard !isBlank(app) else { return .failure(refused("seat needs a bundle id")) }
        let bundleID = BundleID(rawValue: app)
        let isOpen = workspace.members.values.contains { $0.app == bundleID }
        let advice =
            variant == workspace.activeVariant
            ? "use koko zone --window to move it."
            : "applying variant \(name) puts it in this seat only when that variant has no place for it yet."
        return .success(
            Resolved(
                events: [.seatApp(bundleID, zone: number, variant: variant, in: workspace.id)],
                messages: isOpen ? ["A window of \(app) is open and stays where it is; \(advice)"] : [],
                resolution: CommandResolution(
                    display: display, isFocusOnly: false, acted: acted(workspace, variant: variant))))
    }

    /// `koko unseat`: checked as `seat`, with no zone. It adds no line.
    package static func resolveUnseat(
        app: String, variant variantSelector: String?, workspace workspaceSelector: String, in state: WorkspaceState
    ) -> Result<Resolved, CommandReply.Failure> {
        let display: DisplayID?
        let workspace: Workspace
        let variant: Int
        switch seatTarget(variantSelector, workspace: workspaceSelector, in: state) {
        case .success(let resolved): (workspace, display, variant) = resolved
        case .failure(let failure): return .failure(failure)
        }
        guard !isBlank(app) else { return .failure(refused("unseat needs a bundle id")) }
        return .success(
            Resolved(
                events: [.unseatApp(BundleID(rawValue: app), variant: variant, in: workspace.id)],
                resolution: CommandResolution(
                    display: display, isFocusOnly: false, acted: acted(workspace, variant: variant))))
    }

    /// The workspace, the display that shows it (nil when hidden) and the
    /// variant index a `seat` or `unseat` acts on: show all does not refuse
    /// it, and no selector means the active variant.
    private static func seatTarget(
        _ variantSelector: String?, workspace workspaceSelector: String, in state: WorkspaceState
    ) -> Result<(workspace: Workspace, display: DisplayID?, variant: Int), CommandReply.Failure> {
        let display: DisplayID?
        let workspace: Workspace
        switch workspaceTarget(workspaceSelector, in: state, refusesShowAll: false) {
        case .success(let resolved): (workspace, display) = resolved
        case .failure(let failure): return .failure(failure)
        }
        guard let variantSelector else { return .success((workspace, display, workspace.activeVariant)) }
        return variantIndex(variantSelector, in: workspace).map { (workspace, display, $0) }
    }

    /// The index of the variant `selector` names in `workspace`: digits
    /// only is a 1-based number, anything else a name without case.
    /// `no_such_variant` lists the numbers, then the names.
    private static func variantIndex(
        _ selector: String, in workspace: Workspace
    ) -> Result<Int, CommandReply.Failure> {
        let variants = workspace.variants
        let index: Int? =
            if !selector.isEmpty, selector.allSatisfy({ $0.isASCII && $0.isNumber }) {
                Int(selector, radix: 10).map { $0 - 1 }.flatMap { variants.indices.contains($0) ? $0 : nil }
            } else {
                variants.firstIndex { $0.name.caseInsensitiveCompare(selector) == .orderedSame }
            }
        guard let index else {
            let choices = variants.indices.map { String($0 + 1) } + variants.map(\.name)
            return .failure(
                CommandReply.Failure(code: .noSuchVariant, message: "No variant \(selector)", choices: choices))
        }
        return .success(index)
    }

    /// The refusal for a variant name the workspace's name rule refused,
    /// nil when it did not. The client rejects a blank name, so only a raw
    /// socket request can carry one.
    private static func variantNameProblem(_ refusal: TemplateNameRefusal?, name: String) -> CommandReply.Failure? {
        switch refusal {
        case nil: nil
        case .blank?: refused("a variant needs a name")
        case .taken?: refused("variant \(name.trimmingCharacters(in: .whitespacesAndNewlines)) exists")
        }
    }

    /// What `koko save` writes, once `resolveSave` let it through.
    package struct Save: Equatable, Sendable {
        /// The display that shows the workspace; nil when it is hidden.
        package var display: DisplayID?
        /// The workspace whose zones are saved.
        package var workspace: CommandReply.Workspace
        /// The name as typed; the settings trim it.
        package var name: String
        package var zones: [ZoneRect]
        package var accordions: [TemplateAccordion]
        /// True replaces the zones of the owner's template of that name;
        /// false adds a new template.
        package var overwrites: Bool
    }

    /// `koko save`: the workspace, shown or hidden, the name, the zones of
    /// its active variant for the current display configuration, then the
    /// name against `settings`' templates. A name a template has, ignoring
    /// case, is refused, unless `overwrite` names one of the owner's; a
    /// built-in is never overwritten. `--overwrite` with a new name saves a
    /// new template. Show all does not refuse it: it moves nothing.
    package static func resolveSave(
        name: String, overwrite: Bool, workspace workspaceSelector: String, settings: UserSettings,
        in state: WorkspaceState
    ) -> Result<Save, CommandReply.Failure> {
        let display: DisplayID?
        let target: Workspace
        switch workspaceTarget(workspaceSelector, in: state, refusesShowAll: false) {
        case .success(let resolved): (target, display) = resolved
        case .failure(let failure): return .failure(failure)
        }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .failure(refused("save needs a name")) }
        guard let layout = target.arrangements[state.currentConfiguration]?.zoneLayout?.zones, !layout.isEmpty else {
            return .failure(refused("no zones to save"))
        }
        let workspace = CommandReply.Workspace(target)
        let zones = layout.map(\.rect)
        let accordions = TemplateAccordion.marks(of: layout)
        guard settings.refusal(forTemplateName: name) == .taken else {
            return .success(
                Save(
                    display: display, workspace: workspace, name: name, zones: zones, accordions: accordions,
                    overwrites: false))
        }
        guard overwrite else { return .failure(refused("template \(trimmed) exists")) }
        // Your templates never share a name with a built-in, so a taken name none of yours has is a built-in's.
        guard settings.indexOfTemplate(named: trimmed) != nil else {
            return .failure(refused("a built-in template cannot be overwritten"))
        }
        return .success(
            Save(
                display: display, workspace: workspace, name: trimmed, zones: zones, accordions: accordions,
                overwrites: true))
    }

    /// `koko rule-set`: the workspace, which must have a number, then `app`'s
    /// rule set to it and to `switch` in `rules`, the settings' list
    /// (`AppRule.rules`): without `--switch` the rule does not switch. It
    /// reads no busy state and moves no window. A blank bundle id the client
    /// let through (only a raw socket request can carry one) is refused, since
    /// the settings would drop its rule on the next launch.
    package static func resolveRuleSet(
        app: String, workspace workspaceSelector: String, switch: Bool = false, rules: [AppRule],
        in state: WorkspaceState
    ) -> Result<Resolved, CommandReply.Failure> {
        let number: Int
        switch self.number(of: workspaceSelector, in: state) {
        case .success(let resolved): number = resolved
        case .failure(let failure): return .failure(failure)
        }
        guard !isBlank(app) else { return .failure(refused("rule-set needs a bundle id")) }
        return .success(
            ruleChange(
                rules: rules, to: AppRule.rules(rules, setting: BundleID(rawValue: app), to: number, switch: `switch`)))
    }

    /// `koko rule-remove`: `app`'s rule dropped from `rules`. It resolves
    /// nothing from the desk. A blank bundle id is refused as `rule-set`
    /// refuses it.
    package static func resolveRuleRemove(app: String, rules: [AppRule]) -> Result<Resolved, CommandReply.Failure> {
        guard !isBlank(app) else { return .failure(refused("rule-remove needs a bundle id")) }
        return .success(ruleChange(rules: rules, to: AppRule.rules(rules, setting: BundleID(rawValue: app), to: nil)))
    }

    /// `koko prefer`: the workspace, which must have a number, then `slot`
    /// set as its preference in the active profile of `profiles`, the
    /// settings' own; a nil `slot` (`--clear`) removes the preference. The
    /// known slots are `built-in`, the profile's rule slots and those of the
    /// connected displays (`externo 01#1`), matched without case and stored
    /// as spelled there. No active profile is refused, and an unknown slot is
    /// a `usage` failure whose choices are the known slots. It moves no
    /// window: the preference decides the workspace of a monitor that arrives.
    package static func resolvePrefer(
        workspace workspaceSelector: String, slot: String?, profiles: [DisplayProfile], active: String?,
        in state: WorkspaceState
    ) -> Result<Resolved, CommandReply.Failure> {
        guard let index = profiles.firstIndex(where: { $0.name == active }) else {
            return .failure(refused("no active profile; koko profile use <name> chooses one"))
        }
        let number: Int
        switch self.number(of: workspaceSelector, in: state) {
        case .success(let resolved): number = resolved
        case .failure(let failure): return .failure(failure)
        }
        var changed = profiles
        if let slot {
            let known = SlotRule.preferable(rules: profiles[index].rules, displays: state.displaysInReadingOrder)
            let typed = slot.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let match = known.first(where: { $0.caseInsensitiveCompare(typed) == .orderedSame }) else {
                return .failure(
                    CommandReply.Failure(
                        code: .usage, message: "\(profiles[index].name) has no slot \(typed)", choices: known))
            }
            changed[index].preferredDisplays[number] = match
        } else {
            changed[index].preferredDisplays[number] = nil
        }
        let isChanged = changed != profiles
        return .success(
            Resolved(
                events: isChanged ? [.displayProfilesChanged(profiles: changed, active: active)] : [],
                resolution: CommandResolution(display: nil, isFocusOnly: false, wroteSettings: isChanged)))
    }

    /// `koko profile` and `koko display-rule`: `change` made to the
    /// settings' profiles and active profile (`ProfileChange.applied`). It
    /// reads nothing from the desk and moves no window: the core
    /// re-classifies the displays when `displayProfilesChanged` arrives,
    /// sent, and the settings written, exactly when either differs.
    package static func resolveProfileChange(
        _ change: ProfileChange, profiles: [DisplayProfile], active: String?
    ) -> Result<Resolved, CommandReply.Failure> {
        change.applied(to: profiles, active: active).map { changed in
            let isChanged = changed.profiles != profiles || changed.active != active
            return Resolved(
                events: isChanged ? [.displayProfilesChanged(profiles: changed.profiles, active: changed.active)] : [],
                resolution: CommandResolution(display: nil, isFocusOnly: false, wroteSettings: isChanged))
        }
    }

    /// `koko arrangement save`, `apply` and `remove`, for the active profile:
    /// none active is refused. `save` of a desk with no window is a `usage`
    /// failure. `apply` and `remove` take the connected combination when
    /// they name none; one the profile has not saved is a `usage` failure
    /// whose choices are the combinations it has. `apply` of another than
    /// the connected combination is refused: nothing is copied from another
    /// combination. A save is stamped with `time`, the wall-clock time it
    /// was asked at, and also merges the rules the desk gives into `rules`,
    /// the settings' app rules (`appRulesFromDesk`), as `rule-set` writes
    /// them, keeping the rules of the apps the desk gives none; its second
    /// message counts the desk's rules. `apply` and `remove` ignore `rules`.
    package static func resolveArrangement(
        _ action: ArrangementAction, in state: WorkspaceState, rules: [AppRule], at time: Date
    ) -> Result<Resolved, CommandReply.Failure> {
        guard let profile = state.activeProfile else { return .failure(refused(noActiveProfile)) }
        let current = state.combination
        func savedCombination(_ named: String?) -> Result<String, CommandReply.Failure> {
            savedArrangement(named, in: state).map(\.combination)
        }
        let event: Event
        let message: String
        switch action {
        case .save:
            guard !state.windows.isEmpty else {
                return .failure(
                    CommandReply.Failure(
                        code: .usage, message: "the desk is empty: there is no window to save", choices: []))
            }
            let fromDesk = state.appRulesFromDesk(mergedInto: []).count
            let change = ruleChange(rules: rules, to: state.appRulesFromDesk(mergedInto: rules))
            return .success(
                Resolved(
                    events: [.saveArrangement(at: time)] + change.events,
                    messages: [
                        savedArrangementLine(current, profile: profile), "App rules: \(fromDesk) from the desk",
                    ], resolution: change.resolution))
        case .apply(let named):
            switch savedCombination(named) {
            case .success(let combination):
                guard combination == current else {
                    return .failure(
                        refused(
                            "\(combination) is not the connected combination (\(current)); an arrangement applies "
                                + "only to its own"))
                }
            case .failure(let failure): return .failure(failure)
            }
            event = .applyArrangement
            message = "Applied the arrangement of \(current) in profile \(profile)"
        case .remove(let named):
            switch savedCombination(named) {
            case .success(let combination):
                event = .removeArrangement(combination: combination)
                message = "Removed the arrangement of \(combination) from profile \(profile)"
            case .failure(let failure): return .failure(failure)
            }
        }
        return .success(
            Resolved(
                events: [event], messages: [message], resolution: CommandResolution(display: nil, isFocusOnly: false)))
    }

    /// `koko arrangement show [<combination>]`: what the active profile
    /// saved for `combination`, the connected one when nil, refused and
    /// failed as `apply` is (`savedArrangement(_:in:)`). `appName` names the
    /// apps of the members it places.
    package static func resolveArrangementShow(
        combination: String?, in state: WorkspaceState, appName: (BundleID) -> String?
    ) -> Result<CommandReply.SavedArrangementDetail, CommandReply.Failure> {
        savedArrangement(combination, in: state).map { profile, combination, saved in
            CommandReply.SavedArrangementDetail(
                saved, profile: profile, combination: combination, in: state, appName: appName)
        }
    }

    /// The first message of `koko arrangement save`, naming `combination`
    /// in `profile`; the status menu's Save shows it with the combination's
    /// screen title (`WorkspaceState.combinationTitle`).
    package static func savedArrangementLine(_ combination: String, profile: String) -> String {
        "Saved the arrangement of \(combination) in profile \(profile)"
    }

    private static let noActiveProfile = "no active profile; koko profile use <name> chooses one"

    /// What the active profile saved for `named`, the connected combination
    /// when nil: none active is refused, and a combination it has not saved
    /// is a `usage` failure whose choices are the combinations it has.
    private static func savedArrangement(
        _ named: String?, in state: WorkspaceState
    ) -> Result<(profile: String, combination: String, saved: SavedArrangement), CommandReply.Failure> {
        guard let profile = state.activeProfile else { return .failure(refused(noActiveProfile)) }
        let combination = named?.trimmingCharacters(in: .whitespacesAndNewlines) ?? state.combination
        let saved = state.savedArrangements[profile] ?? [:]
        guard let arrangement = saved[combination] else {
            return .failure(
                CommandReply.Failure(
                    code: .usage, message: "No saved arrangement for \(combination) in profile \(profile)",
                    choices: saved.keys.sorted()))
        }
        return .success((profile, combination, arrangement))
    }

    private static func isBlank(_ app: String) -> Bool {
        app.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// The number of the workspace `selector` names, which a rule and a
    /// preferred display are kept by; a workspace with none is refused.
    private static func number(of selector: String, in state: WorkspaceState) -> Result<Int, CommandReply.Failure> {
        switch workspace(selector, in: state) {
        case .success(let workspace):
            guard let number = workspace.number else {
                return .failure(refused("workspace \(workspace.name) has no number"))
            }
            return .success(number)
        case .failure(let failure): return .failure(failure)
        }
    }

    /// `appRulesChanged` with the new list when it differs from the
    /// settings' own, else no event; the settings are written exactly then.
    private static func ruleChange(rules: [AppRule], to newRules: [AppRule]) -> Resolved {
        let isChanged = newRules != rules
        return Resolved(
            events: isChanged ? [.appRulesChanged(rules: newRules)] : [],
            resolution: CommandResolution(display: nil, isFocusOnly: false, wroteSettings: isChanged))
    }

    /// The workspace a workspace-scoped command (`template`, `variant`,
    /// `save`, a variant edit, `seat`, `unseat`) acts on, by `selector` as
    /// `switch` reads it, shown or hidden, and the display that shows it,
    /// nil when none does. Show all refuses it when `refusesShowAll` and a
    /// display shows it, since only then would windows move.
    private static func workspaceTarget(
        _ selector: String, in state: WorkspaceState, refusesShowAll: Bool = true
    ) -> Result<(workspace: Workspace, display: DisplayID?), CommandReply.Failure> {
        let workspace: Workspace
        switch self.workspace(selector, in: state) {
        case .success(let resolved): workspace = resolved
        case .failure(let failure): return .failure(failure)
        }
        let display = state.desk.shown.first { $0.value == workspace.id }?.key
        if refusesShowAll, display != nil, let refusal = showAllRefusal(in: state) { return .failure(refusal) }
        return .success((workspace, display))
    }

    private static func refused(_ message: String) -> CommandReply.Failure {
        CommandReply.Failure(code: .refused, message: message, choices: [])
    }

    /// The refusal of a command that would move windows during show all
    /// (`switch`, `move-workspace`, `swap`, `new`, `delete`, `send`,
    /// `zone`, and `template`, `variant` or an active `variant-delete` on a
    /// shown workspace), naming the way out; nil outside show all. Hotkeys
    /// still end show all; only the CLI asks for it to end first.
    private static func showAllRefusal(in state: WorkspaceState) -> CommandReply.Failure? {
        state.desk.view == .showingAll ? refused(showAllIsOn) : nil
    }

    private static let showAllIsOn = "show all is on; run koko show-all --off first"

    /// The refusal of `show-all` while building and of `new` on another
    /// display while the name prompt is open; the CLI cannot end build mode.
    private static let buildModeIsOn = "build mode is on; finish it first (⌃⌥⌘M)"

    private static let keepsOnePerDisplay = "koko keeps at least one workspace per display"

    /// The refusal of a `delete` that would take the workspace the name
    /// prompt's Cancel switches the build display back to.
    private static let namePromptIsOpen = "the name prompt is open; name or cancel the new workspace first"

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

extension CommandReply.Workspace {
    /// The workspace in `after` whose id `before` does not have, as `new`
    /// replies it; nil when none was added.
    package static func added(before: WorkspaceState, after: WorkspaceState) -> Self? {
        let known = Set(before.workspaces.map(\.id))
        return after.workspaces.first { !known.contains($0.id) }.map {
            Self(id: $0.id.rawValue, number: $0.number, name: $0.name)
        }
    }
}
