import KokoCore
import os

/// The text of the `events` log lines: the steps a switch passes through,
/// from the URL or hotkey to the Engine, the HUD and the dispatcher. Written
/// public (SW-28): a line holds only event kinds, numbers, display and window
/// keys, never a title or a frame. A HUD text can name an app or a workspace,
/// so the HUD line keeps its screen public and writes the text private
/// (`oneLine`).
package enum EventLogLine {
    /// Why the dispatcher dropped a re-park.
    package enum DroppedParkReason: Sendable {
        /// The window already has a move pending or under way.
        case movePending
        /// The window's last move landed after the observation was taken.
        case landedAfterObservation
    }

    /// The first line of a run, in category `app`: which build ran, where and
    /// in which boot. A value the bundle does not state is `unknown`; a
    /// `swift run` build states none, and is `bundled n`.
    package static func launch(pid: Int32, version: AppVersion, macOS: String, boot: BootSessionID) -> String {
        let bundled = version.wireText == nil ? "n" : "y"
        return "launch pid \(pid) version \(version.shortVersion ?? "unknown") build \(version.build ?? "unknown")"
            + " commit \(version.gitCommit ?? "unknown") bundled \(bundled) macOS \(macOS) boot \(boot.rawValue)"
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
    /// to disk; `.debug` shows only while streaming. A line of an event that
    /// had effects, or where `shown` or the displays changed, is kept, and so
    /// is every event but the launch, an activation, a pointer event, an
    /// observation or a landed park.
    /// `displaysChanged` is read only for an `observed` event.
    package static func level(
        for event: Event, shownChanged: Bool, displaysChanged: Bool, hadEffects: Bool
    ) -> OSLogType {
        if shownChanged || hadEffects { return .default }
        switch event {
        case .observed: return displaysChanged ? .default : .debug
        case .launched, .parkLanded, .activated, .pointer: return .debug
        case .switchTo, .switchToNumber, .switchToOwnDisplay, .switchToPrevious, .cycleZone, .putFrontWindowInZone,
            .sendFrontWindow, .sendWindow, .putWindowInZone, .focusWindow, .focusDisplay, .newWorkspace,
            .createWorkspace,
            .cancelNewWorkspace, .setBuildMode, .toggleBuildMode, .chooseTemplate, .applyTemplate, .setAccordion,
            .setAccordionPadding, .setWaitingPlaceSettings, .setPointerFollowsDisplay, .appRulesChanged,
            .displayProfilesChanged, .saveArrangement, .applyArrangement,
            .removeArrangement, .cycleVariant, .moveShownWorkspace, .reorderWorkspace, .renumberWorkspace,
            .moveWorkspaceToDisplay, .swapShownWorkspaces, .chooseVariant,
            .applyVariant,
            .gather, .addVariant, .renameVariant, .deleteVariant, .createVariant, .nameVariant, .removeVariant,
            .seatApp, .unseatApp, .rename, .showAll, .delete, .quit:
            return .default
        }
    }

    /// What the core asked for on the `index`th event, written after its
    /// `processed` line: each kind in the order of `Effect`, with the keys of
    /// the windows it names, and a kind the event did not ask for left out.
    /// A kind's first `maxKeys` keys are listed, then `+<k>` for the rest. A
    /// HUD text, a frame and a point stay out.
    package static func effects(of index: Int, _ effects: [Effect]) -> String {
        var restore: [WindowKey] = []
        var park: [WindowKey] = []
        var focus: [WindowKey] = []
        var activateKoko = false
        var movePointer = false
        var announce = false
        for effect in effects {
            switch effect {
            case .restore(let window, _, _): restore.append(window)
            case .park(let window, _, _): park.append(window)
            case .focus(let window, _): focus.append(window)
            case .activateKoko: activateKoko = true
            case .movePointer: movePointer = true
            case .announce: announce = true
            }
        }
        var parts: [String] = []
        for (kind, keys) in [("restore", restore), ("park", park), ("focus", focus)] where !keys.isEmpty {
            var listed = keys.prefix(maxKeys).map { String($0.rawValue) }
            if keys.count > maxKeys { listed.append("+\(keys.count - maxKeys)") }
            parts.append("\(kind) \(listed.joined(separator: ","))")
        }
        if activateKoko { parts.append("activateKoko") }
        if movePointer { parts.append("movePointer") }
        if announce { parts.append("announce") }
        return "effects of \(index): \(parts.joined(separator: " "))"
    }

    /// How many window keys of one kind the effects line lists.
    private static let maxKeys = 20

    /// The `count` effects of the `index`th event that the effect dispatcher
    /// dropped because it was not running (Accessibility not granted, or
    /// revoked), written after the event's `effects of` line.
    package static func effectsDropped(of index: Int, count: Int) -> String {
        "effects of \(index) dropped: dispatcher stopped (\(count))"
    }

    /// The state broke `violation` after the `index`th event, `event`, named
    /// as on its `processed` line: that line is `.debug` for a quiet event,
    /// so this one says which event it follows. The detail is public: it
    /// holds ids, keys and a variant's index only.
    package static func invariantBroken(_ violation: InvariantViolation, index: Int, event: Event) -> String {
        "invariant broken \(violation.invariant) at #\(index) \(kind(event)): \(violation.detail)"
    }

    /// Which of `violations`, the state's now, to write: those not `open`
    /// after the last check, each once, in order; and the violations open now.
    /// A violation is not written again while it stays open, and one that
    /// clears and comes back is written again.
    package static func newlyBroken(_ violations: [InvariantViolation], open: Set<InvariantViolation>) -> (
        written: [InvariantViolation], open: Set<InvariantViolation>
    ) {
        var seen = open
        let written = violations.filter { seen.insert($0).inserted }
        return (written, Set(violations))
    }

    /// The `index`th event, an activation of `pid` whose focused window is
    /// `focusedWindow`: the key of the tracked window with that pid and
    /// window id, `untracked cg <id>` when no tracked window has them, and
    /// `none` when the app named no window.
    package static func activation(_ index: Int, pid: Int32, focusedWindow: UInt32?, tracked: WindowKey?) -> String {
        let untracked = focusedWindow.map { "untracked cg \($0)" } ?? "none"
        let window = tracked.map { String($0.rawValue) } ?? untracked
        return "activation \(index) pid \(pid) window \(window)"
    }

    /// The lines of the `index`th event, `observation`, handled into `state`:
    /// one per window of an answering app, listed, that `state` does not track
    /// and its eligibility refuses for good (`Eligibility.decision`, the
    /// decision `isManaged` made), unless its id is in `reported`. The bundle
    /// id is private. Returns the lines and the ids reported from now on: the
    /// listed ones of `reported` and those written, so an id that leaves the
    /// list and comes back is written again.
    package static func unmanaged(
        _ index: Int, in observation: Observation, state: WorkspaceState, reported: Set<UInt32>
    ) -> (lines: [EventChangeLines.Line], reported: Set<UInt32>) {
        let listed = Set(observation.windowList.map(\.windowID))
        var reported = reported.intersection(listed)
        var lines: [EventChangeLines.Line] = []
        for app in observation.apps {
            guard case .answered(let candidates) = app.answer else { continue }
            for candidate in candidates where listed.contains(candidate.windowID) {
                let isTracked = state.windows.values.contains {
                    $0.binding.pid == app.pid && $0.binding.windowID == candidate.windowID
                }
                guard !isTracked, !reported.contains(candidate.windowID),
                    case .unmanaged(let reason) = state.eligibility.decision(
                        for: candidate, of: app, at: observation.time)
                else { continue }
                reported.insert(candidate.windowID)
                lines.append(
                    EventChangeLines.Line(
                        "\(index) window pid \(app.pid) cg \(candidate.windowID) unmanaged: \(reason.rawValue)",
                        private: app.bundleID.rawValue))
            }
        }
        return (lines, reported)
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

    /// The dispatcher carried out a `movePointer` effect, or `skipped` it
    /// because the pointer was on the target display already. The point
    /// stays out: it is a window's centre, so it would tell a frame.
    package static func movePointer(skipped: Bool) -> String {
        skipped ? "movePointer skipped: already on the display" : "movePointer"
    }

    /// The event's case name alone, such as `pointer` or `activated`.
    package static func caseName(_ event: Event) -> String {
        String(kind(event).prefix { $0 != " " })
    }

    /// The event's case name, then the numbers, ids, display keys and
    /// directions it acts on, as the Engine resolved them: a zone is its id,
    /// a variant its index from 0. Never a name a user typed, a bundle id or
    /// a scan's reading.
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
        case .switchToOwnDisplay(let workspace): "switchToOwnDisplay \(workspace.rawValue)"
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
        case .createWorkspace(_, let display): "createWorkspace display \(display?.key ?? "none")"
        case .cancelNewWorkspace: "cancelNewWorkspace"
        case .setBuildMode(let isOn): "setBuildMode \(isOn)"
        case .toggleBuildMode: "toggleBuildMode"
        case .chooseTemplate(let template, let display):
            "chooseTemplate display \(display.key) zones \(template.zones.count)"
        case .applyTemplate(let template, let workspace):
            "applyTemplate to \(workspace.rawValue) zones \(template.zones.count)"
        case .setAccordion(let direction, let zone, _):
            "setAccordion zone id \(zone.rawValue) \(direction?.rawValue ?? "none")"
        case .setAccordionPadding(let points): "setAccordionPadding \(points)"
        case .setWaitingPlaceSettings(let settings): "setWaitingPlaceSettings \(settings.logText)"
        case .setPointerFollowsDisplay(let isOn): "setPointerFollowsDisplay \(isOn)"
        case .appRulesChanged(let rules): "appRulesChanged rules \(rules.count)"
        case .displayProfilesChanged(let profiles, let active):
            "displayProfilesChanged profiles \(profiles.count) active \(active == nil ? "none" : "set")"
        // The combination holds the owner's slot names, so it stays out.
        case .saveArrangement: "saveArrangement"
        case .applyArrangement: "applyArrangement"
        case .removeArrangement: "removeArrangement"
        case .cycleVariant: "cycleVariant"
        case .moveShownWorkspace(let direction): "moveShownWorkspace \(direction == .next ? "next" : "previous")"
        case .reorderWorkspace(let direction): "reorderWorkspace \(direction == .right ? "right" : "left")"
        case .renumberWorkspace(let workspace, let number): "renumberWorkspace \(workspace.rawValue) to \(number)"
        case .moveWorkspaceToDisplay(let source, let destination):
            "moveWorkspaceToDisplay from \(source.key) to \(destination.key)"
        case .swapShownWorkspaces(let source, let destination):
            "swapShownWorkspaces from \(source.key) to \(destination.key)"
        case .chooseVariant(let index, let display): "chooseVariant \(index) display \(display.key)"
        case .applyVariant(let index, let workspace): "applyVariant \(index) to \(workspace.rawValue)"
        case .gather(let display): "gather display \(display.key)"
        case .addVariant(_, let display): "addVariant display \(display.key)"
        case .renameVariant(let index, _, let display): "renameVariant \(index) display \(display.key)"
        case .deleteVariant(let index, let display): "deleteVariant \(index) display \(display.key)"
        case .createVariant(_, let workspace): "createVariant in \(workspace.rawValue)"
        case .nameVariant(let index, _, let workspace): "nameVariant \(index) in \(workspace.rawValue)"
        case .removeVariant(let index, let workspace): "removeVariant \(index) in \(workspace.rawValue)"
        case .seatApp(_, let zone, let variant, let workspace):
            "seatApp zone \(zone) variant \(variant) in \(workspace.rawValue)"
        case .unseatApp(_, let variant, let workspace): "unseatApp variant \(variant) in \(workspace.rawValue)"
        case .rename(let workspace, _): "rename \(workspace.rawValue)"
        case .showAll: "showAll"
        case .delete(let workspace, let display, let into):
            "delete \(workspace.rawValue) display \(display?.key ?? "none") into \(into.map { String($0.rawValue) } ?? "auto")"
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
        case .switchTo, .switchToNumber, .switchToOwnDisplay, .switchToPrevious: true
        case .launched, .observed, .parkLanded, .activated, .cycleZone, .putFrontWindowInZone, .sendFrontWindow,
            .sendWindow, .putWindowInZone, .focusWindow, .focusDisplay, .newWorkspace, .createWorkspace,
            .cancelNewWorkspace,
            .setBuildMode,
            .toggleBuildMode, .chooseTemplate, .applyTemplate, .setAccordion, .setAccordionPadding,
            .setWaitingPlaceSettings, .setPointerFollowsDisplay, .appRulesChanged,
            .displayProfilesChanged, .saveArrangement, .applyArrangement, .removeArrangement, .cycleVariant,
            .moveShownWorkspace, .reorderWorkspace, .renumberWorkspace, .moveWorkspaceToDisplay,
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
