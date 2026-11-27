import KokoCore
import os

/// The text of the `events` log lines: the steps a switch passes through,
/// from the URL or hotkey to the Engine, the HUD and the dispatcher. Written
/// public (SW-28): a line holds only event kinds, numbers, display and window
/// keys, never a title or a frame. A HUD text can name an app or a workspace,
/// so the HUD line keeps its screen public and writes the text private
/// (`oneLine`).
package enum EventLogLine {
    /// Shared by every step, so one predicate on the category reads them all.
    package static let logger = Logger(subsystem: "dev.diegorv.koko-spaces", category: "events")

    /// Why the dispatcher dropped a re-park.
    package enum DroppedParkReason: Sendable {
        /// The window already has a move pending or under way.
        case movePending
        /// The window's last move landed after the observation was taken.
        case landedAfterObservation
    }

    /// A switch URL's event, sent to the Engine.
    package static func url(_ event: Event) -> String {
        "url \(kind(event))"
    }

    /// A hotkey binding's event, sent to the Engine.
    package static func hotkey(_ event: Event) -> String {
        "hotkey \(kind(event))"
    }

    /// The Engine handled `event`, the `index`th one, with `queued` events
    /// sent and not yet done, `event` included. A switch event always gives `shown` before
    /// and after, another event only when `shown` changed, so the event that
    /// puts a switch back can be named. A switch or a focus of a display
    /// naming a display that is not among `connected`, the displays before
    /// the event, says `not connected` after its key: it changed nothing.
    /// `displaysChanged` is read only for an `observed` event.
    package static func processed(
        _ event: Event, index: Int, queued: Int, shownBefore: [DisplayID: WorkspaceID],
        shownAfter: [DisplayID: WorkspaceID], connected: [DisplayID], displaysChanged: Bool, effects: Int
    ) -> String {
        var line = "#\(index) \(kind(event))"
        if let display = namedDisplay(event), !connected.contains(display) { line += " not connected" }
        line += " queued \(queued)"
        if case .observed = event { line += displaysChanged ? " displays changed" : " displays same" }
        if isSwitch(event) || shownBefore != shownAfter {
            line += " shown \(describe(shownBefore)) -> \(describe(shownAfter))"
        }
        return line + " effects \(effects)"
    }

    /// The level of a `processed` line. `.default` (Logger's `notice`) persists
    /// to disk; `.debug` shows only while streaming. A line where `shown` or the
    /// displays changed is kept, and so is every event but the launch, an
    /// activation, a pointer event, an observation or a landed park.
    /// `displaysChanged` is read only for an `observed` event.
    package static func level(for event: Event, shownChanged: Bool, displaysChanged: Bool) -> OSLogType {
        if shownChanged { return .default }
        switch event {
        case .observed: return displaysChanged ? .default : .debug
        case .launched, .parkLanded, .activated, .pointer: return .debug
        case .switchTo, .switchToNumber, .switchToPrevious, .cycleZone, .putFrontWindowInZone, .sendFrontWindow,
            .sendWindow, .putWindowInZone, .focusWindow, .focusDisplay, .newWorkspace, .createWorkspace,
            .cancelNewWorkspace, .setBuildMode, .toggleBuildMode, .chooseTemplate, .applyTemplate, .setAccordion,
            .setAccordionPadding, .appRulesChanged, .cycleVariant, .moveShownWorkspace, .reorderWorkspace,
            .renumberWorkspace, .moveWorkspaceToDisplay, .swapShownWorkspaces, .chooseVariant, .applyVariant,
            .gather, .addVariant, .renameVariant, .deleteVariant, .createVariant, .nameVariant, .removeVariant,
            .seatApp, .unseatApp, .rename, .showAll, .delete, .quit:
            return .default
        }
    }

    /// The public part of a HUD line: the screen named `screen` showed a text;
    /// nil when the HUD found no screen.
    package static func announced(on screen: String?) -> String {
        "announce on \(screen ?? "no screen")"
    }

    /// A HUD text as one log line, for the HUD line's private part: a
    /// multi-line text is joined with " / ".
    package static func oneLine(_ text: String) -> String {
        text.split(separator: "\n", omittingEmptySubsequences: false).joined(separator: " / ")
    }

    /// The dispatcher dropped a re-park of `window`.
    package static func droppedPark(_ window: WindowKey, reason: DroppedParkReason) -> String {
        let why =
            switch reason {
            case .movePending: "move pending"
            case .landedAfterObservation: "landed after the observation"
            }
        return "dropped park of window \(window.rawValue): \(why)"
    }

    /// The event's case name, with its workspace number and display key for
    /// a switch or a send, the display key for a focus of a display, and
    /// both display keys for a move or a swap, the direction for a reorder,
    /// and the workspace id and number for a renumber; nothing a user typed
    /// (names) or a scan read.
    private static func kind(_ event: Event) -> String {
        switch event {
        case .launched: "launched"
        case .observed: "observed"
        case .parkLanded: "parkLanded"
        case .activated: "activated"
        case .switchTo(let workspace, let display):
            if let display {
                "switchTo \(workspace.rawValue) display \(display.key)"
            } else {
                "switchTo \(workspace.rawValue)"
            }
        case .switchToNumber(let number, let display):
            if let display { "switchToNumber \(number) display \(display.key)" } else { "switchToNumber \(number)" }
        case .switchToPrevious: "switchToPrevious"
        case .cycleZone: "cycleZone"
        case .putFrontWindowInZone(let zone, let seats): "putFrontWindowInZone \(zone)\(seats ? " seat" : "")"
        case .sendFrontWindow(let number): "sendFrontWindow \(number)"
        case .sendWindow(let key, let workspace): "sendWindow \(key.rawValue) to \(workspace.rawValue)"
        case .putWindowInZone(let key, let zone, let seats):
            "putWindowInZone \(key.rawValue) zone \(zone)\(seats ? " seat" : "")"
        case .focusWindow(let key): "focusWindow \(key.rawValue)"
        case .focusDisplay(let display): "focusDisplay \(display.key)"
        case .newWorkspace: "newWorkspace"
        case .createWorkspace: "createWorkspace"
        case .cancelNewWorkspace: "cancelNewWorkspace"
        case .setBuildMode(let isOn): "setBuildMode \(isOn)"
        case .toggleBuildMode: "toggleBuildMode"
        case .chooseTemplate: "chooseTemplate"
        case .applyTemplate: "applyTemplate"
        case .setAccordion: "setAccordion"
        case .setAccordionPadding: "setAccordionPadding"
        case .appRulesChanged: "appRulesChanged"
        case .cycleVariant: "cycleVariant"
        case .moveShownWorkspace: "moveShownWorkspace"
        case .reorderWorkspace(let direction): "reorderWorkspace \(direction == .right ? "right" : "left")"
        case .renumberWorkspace(let workspace, let number): "renumberWorkspace \(workspace.rawValue) to \(number)"
        case .moveWorkspaceToDisplay(let source, let destination):
            "moveWorkspaceToDisplay from \(source.key) to \(destination.key)"
        case .swapShownWorkspaces(let source, let destination):
            "swapShownWorkspaces from \(source.key) to \(destination.key)"
        case .chooseVariant: "chooseVariant"
        case .applyVariant: "applyVariant"
        case .gather: "gather"
        case .addVariant: "addVariant"
        case .renameVariant: "renameVariant"
        case .deleteVariant: "deleteVariant"
        case .createVariant: "createVariant"
        case .nameVariant: "nameVariant"
        case .removeVariant: "removeVariant"
        case .seatApp: "seatApp"
        case .unseatApp: "unseatApp"
        case .rename: "rename"
        case .showAll: "showAll"
        case .delete: "delete"
        case .pointer: "pointer"
        case .quit: "quit"
        }
    }

    /// The display `kind` gives the key of for a switch or a focus of a
    /// display, which does nothing when it is not connected.
    private static func namedDisplay(_ event: Event) -> DisplayID? {
        switch event {
        case .switchTo(_, let display), .switchToNumber(_, let display): display
        case .focusDisplay(let display): display
        default: nil
        }
    }

    private static func isSwitch(_ event: Event) -> Bool {
        switch event {
        case .switchTo, .switchToNumber, .switchToPrevious: true
        case .launched, .observed, .parkLanded, .activated, .cycleZone, .putFrontWindowInZone, .sendFrontWindow,
            .sendWindow, .putWindowInZone, .focusWindow, .focusDisplay, .newWorkspace, .createWorkspace,
            .cancelNewWorkspace,
            .setBuildMode,
            .toggleBuildMode, .chooseTemplate, .applyTemplate, .setAccordion, .setAccordionPadding, .appRulesChanged,
            .cycleVariant, .moveShownWorkspace, .reorderWorkspace, .renumberWorkspace, .moveWorkspaceToDisplay,
            .swapShownWorkspaces, .chooseVariant,
            .applyVariant, .gather, .addVariant,
            .renameVariant,
            .deleteVariant, .createVariant, .nameVariant, .removeVariant, .seatApp, .unseatApp, .rename, .showAll,
            .delete, .pointer, .quit:
            false
        }
    }

    /// `[<display key>:<number> …]`, sorted by display key so the same desk
    /// always reads the same.
    private static func describe(_ shown: [DisplayID: WorkspaceID]) -> String {
        let pairs = shown.sorted { $0.key.key < $1.key.key }.map { "\($0.key.key):\($0.value.rawValue)" }
        return "[\(pairs.joined(separator: " "))]"
    }
}
