import KokoCore

/// The `events` lines that say what a switch did, and why a send or zone
/// hotkey did nothing. Each starts with the event's number without its `#`,
/// as `EventChangeLines` do, so the e2e oracle reads it as `other`. Ids and
/// display keys are public. Every refusal reason comes from the core's own
/// query (`WorkspaceState.switchTarget(of:)`, `frontWindowRefusal(of:)`),
/// which the rules' guards use, so no guard is tested again here.
package enum ActionLines {
    /// The line of the `index`th event when it is a `switchTo`,
    /// `switchToNumber`, `switchToOwnDisplay` or `switchToPrevious`, which
    /// turned `before` into `after`; nil for any other event. The outcome is
    /// read from the display the switch acted on: `switched` when the
    /// workspace it shows changed, with ` via preferred` or ` via other`
    /// when a switch by number, with or without a display, opened the
    /// workspace on its preferred display or not; `re-assert`
    /// when it showed the workspace already; `focus only` when another
    /// display shows it.
    package static func switchLine(
        _ event: Event, before: WorkspaceState, after: WorkspaceState, index: Int
    ) -> String? {
        guard let target = before.switchTarget(of: event) else { return nil }
        let switched: SwitchTarget
        switch target {
        case .failure(let refusal): return "\(index) switch refused: \(refusal.rawValue)"
        case .success(let target): switched = target
        }
        let display = switched.display
        let number = before.workspaces.first { $0.id == switched.workspace }?.number
        let workspace = "\(index) switch ws \(switched.workspace.rawValue) number \(number.map(String.init) ?? "none")"
        if before.desk.shown[display] != after.desk.shown[display] {
            return "\(workspace) switched on \(display.key)\(via(event, number: number, display: display, before))"
        }
        if before.desk.shown[display] == switched.workspace {
            return "\(workspace) already shown on \(display.key): re-assert"
        }
        let shownOn = before.desk.shown.first { $0.value == switched.workspace }?.key
        return "\(workspace) shown on \(shownOn?.key ?? "none"): focus only"
    }

    /// The line of the `index`th event when it is a `sendFrontWindow` or
    /// `putFrontWindowInZone` that had no effects; nil for any other event.
    package static func frontWindowLine(
        _ event: Event, before: WorkspaceState, hadEffects: Bool, index: Int
    ) -> String? {
        guard !hadEffects, let refusal = before.frontWindowRefusal(of: event) else { return nil }
        let family = if case .sendFrontWindow = event { "send" } else { "zone" }
        return "\(index) \(family) did nothing: \(refusal.rawValue)"
    }

    /// Whether a switch by number that opened a hidden workspace put it on
    /// its preferred display; empty for any other switch. Only called for a
    /// switch that changed the shown workspace, so the workspace was hidden.
    private static func via(_ event: Event, number: Int?, display: DisplayID, _ before: WorkspaceState) -> String {
        switch event {
        case .switchToNumber, .switchToOwnDisplay:
            let preferred = number.flatMap { before.preferredDisplays[$0] }
            return preferred == display ? " via preferred" : " via other"
        default:
            return ""
        }
    }
}
