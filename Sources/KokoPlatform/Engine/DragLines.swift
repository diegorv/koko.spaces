import CoreGraphics
import Foundation
import KokoCore
import os

/// The `events` lines of a drag: when an armed drag becomes a move or a
/// resize, and what its drop did (`WorkspaceState.drop`, the pointer drop
/// rule), read from the state before and after the event, the drag as the
/// mouse-up's own follow leaves it. Each starts with
/// the event's number without its `#`, so the e2e oracle reads it as
/// `other`. Keys and ids only, nothing private.
package enum DragLines {
    /// `<n> drag window <k> armed -> moving` (or `resizing`) when the `index`th
    /// event turned an armed drag into a move or a resize; nil otherwise. It
    /// reads the case of `drag` alone, so a mouse move costs no state diff.
    package static func armed(before: DragState, after: DragState, index: Int) -> String? {
        guard case .armed(let grab) = before else { return nil }
        let now: String
        switch after {
        case .moving: now = "moving"
        case .resizing: now = "resizing"
        case .idle, .armed: return nil
        }
        return "\(index) drag window \(grab.window.rawValue) armed -> \(now)"
    }

    /// The lines of a mouse-up at `location` with the window at `frame`, which
    /// turned `before` into `after`. The core's `.up` follows the cursor
    /// before it drops (`WorkspaceState.track`), so an armed drag can become a
    /// move or a resize on the up itself and the highlight can change there;
    /// both are read from `before` with that follow done (a `.dragged` changes
    /// only `drag`): the armed line, when the up made the move or resize, and
    /// the drop line, when one was under way.
    package static func mouseUp(
        before: WorkspaceState, location: CGPoint, frame: Frame, after: WorkspaceState, index: Int
    ) -> (armed: String?, drop: (level: OSLogType, text: String)?) {
        var settled = before
        _ = settled.handle(.pointer(.dragged(location: location, frame: frame)))
        return (
            armed(before: before.drag, after: settled.drag, index: index),
            drop(before: settled, after: after, index: index)
        )
    }

    /// The drop of the move or resize under way in `before`, which the
    /// `index`th event, a mouse-up, turned into `after`; nil when no move or
    /// resize was under way. A free drop the workspace could not record, for
    /// lack of an arrangement for the configuration, is the one `.error` line.
    /// Each line names the zone the move highlighted and how many zones the
    /// display under the cursor had, which tell a drop that found no zone
    /// from one that found the wrong one.
    package static func drop(before: WorkspaceState, after: WorkspaceState, index: Int) -> (
        level: OSLogType, text: String
    )? {
        let kind: String
        let highlighted: ZoneID?
        switch before.drag {
        case .idle, .armed: return nil
        case .moving(_, let zone): (kind, highlighted) = ("move", zone)
        case .resizing: (kind, highlighted) = ("resize", nil)
        }
        guard let grab = before.drag.grab else { return nil }
        let key = grab.window
        let head = "\(index) drop window \(key.rawValue)"
        let underCursor = before.displays.first { $0.frame.rect.contains(grab.cursor) }
        let zones =
            underCursor.flatMap {
                before.shownWorkspace(on: $0.id)?.arrangements[before.currentConfiguration]?.zoneLayout
            }?.zones.count ?? 0
        let found = "highlight \(highlighted.map { String($0.rawValue) } ?? "none") zones \(zones)"
        func line(_ outcome: String) -> (level: OSLogType, text: String) {
            (.default, "\(head) \(kind) shift \(grab.isShiftDown ? "y" : "n") \(found) -> \(outcome)")
        }

        // The drop rule's guard, in its order.
        let owner = owner(of: key, in: before)
        if before.desk.view == .showingAll { return line("stayed: show all") }
        guard let window = before.windows[key], case .shown = window.visibility else {
            return line("stayed: not shown")
        }
        guard let owner else { return line("stayed: no owner") }
        guard before.desk.shown.values.contains(owner.id) else { return line("stayed: hidden workspace") }

        let configuration = after.currentConfiguration
        let ownerAfter = self.owner(of: key, in: after)
        let placementBefore = placement(of: key, in: owner, for: configuration)
        let placementAfter = ownerAfter.flatMap { placement(of: key, in: $0, for: configuration) }
        let windowAfter = after.windows[key]
        if kind == "move", !grab.isShiftDown, case .zone(let zone, let display)? = placementAfter,
            zone == highlighted || placementAfter != placementBefore
        {
            return line("snapped zone \(zone.rawValue) display \(display.key)")
        }
        if window.display != windowAfter?.display || owner.id != ownerAfter?.id {
            return line(
                "crossed display \(windowAfter?.display.key ?? "none")"
                    + " ws \(ownerAfter.map { String($0.id.rawValue) } ?? "none")")
        }
        let layoutBefore = owner.arrangements[configuration]?.zoneLayout
        let layoutAfter = ownerAfter?.arrangements[configuration]?.zoneLayout
        if kind == "resize", layoutBefore != layoutAfter {
            return line("dividers moved layout \(describe(layoutBefore)) -> \(describe(layoutAfter))")
        }
        // The free branch of the rule records the dropped frame as the window's shown one.
        let frameChanged = window.visibility != windowAfter?.visibility
        if case .free(_, let display)? = placementAfter, display == windowAfter?.display,
            placementAfter != placementBefore || frameChanged
        {
            return line("free")
        }
        if frameChanged, let ownerAfter, ownerAfter.arrangements[configuration] == nil {
            return (
                .error,
                "\(head) free placement not recorded: ws \(ownerAfter.id.rawValue)"
                    + " has no arrangement for \(configuration.rawValue); \(found)"
            )
        }
        return line("nothing")
    }

    /// `[<zone id>:<x>,<y>,<w>,<h> …]`, each a fraction of the visible frame
    /// to 3 decimals; `none` with no layout.
    private static func describe(_ layout: ZoneLayout?) -> String {
        guard let layout else { return "none" }
        let zones = layout.zones.map { zone in
            let rect = [zone.rect.x, zone.rect.y, zone.rect.w, zone.rect.h]
            return "\(zone.id.rawValue):"
                + rect.map { String(format: "%g", ($0 * 1000).rounded() / 1000) }.joined(separator: ",")
        }
        return "[\(zones.joined(separator: " "))]"
    }

    /// The first workspace that has `key` as a member, as the core's own `owner(of:)`.
    private static func owner(of key: WindowKey, in state: WorkspaceState) -> Workspace? {
        state.workspaces.first { $0.members.values.contains { $0.window == key } }
    }

    private static func placement(
        of key: WindowKey, in workspace: Workspace, for configuration: DisplayConfigurationID
    ) -> Placement? {
        guard let member = workspace.members.values.first(where: { $0.window == key }) else { return nil }
        return workspace.arrangements[configuration]?.placements[member.id]
    }
}
