import CoreGraphics
import Foundation
import KokoCore
import os

/// The `events` lines of a drag: when an armed drag becomes a move or a
/// resize, and what its drop did. The drop's outcome and reason come from
/// the core's report (`DropReport`, the pointer drop rule's own branch,
/// SW-48), and the highlight and the cursor from `report.drag`, the drag as
/// the mouse-up's own follow leaves it; the zone count and the layouts are
/// facts of the states before and after. Each starts with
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

    /// The lines of a mouse-up the core reported as `report`, which turned
    /// `before` into `after`; none with no report (an up before launch). The
    /// core's `.up` follows the cursor before it drops
    /// (`WorkspaceState.track`), so an armed drag can become a move or a
    /// resize on the up itself and the highlight can change there; both are
    /// read from `report.drag`, the drag the core dropped, with no re-run:
    /// the armed line, when the up made the move or resize, and the drop
    /// line, when one was under way.
    package static func mouseUp(
        _ report: DropReport?, before: WorkspaceState, after: WorkspaceState, index: Int
    ) -> (armed: String?, drop: (level: OSLogType, text: String)?) {
        guard let report else { return (nil, nil) }
        return (
            armed(before: before.drag, after: report.drag, index: index),
            drop(report, before: before, after: after, index: index)
        )
    }

    /// The drop the core reported as `report`, on the `index`th event, a
    /// mouse-up that turned `before` into `after`; nil when no move or
    /// resize was under way. The outcome and the reason are the core's
    /// (`report.outcome`), and the highlight and the cursor are
    /// `report.drag`'s. A free drop the workspace could not record, for lack
    /// of an arrangement for the configuration, is the one `.error` line.
    /// Each line names the zone the move highlighted and how many zones the
    /// display under the cursor had in `before`, which tell a drop that
    /// found no zone from one that found the wrong one. A divider drop whose
    /// layout came out as it was (the magnet or the minimum-width clamp)
    /// kept the dividers.
    package static func drop(_ report: DropReport, before: WorkspaceState, after: WorkspaceState, index: Int) -> (
        level: OSLogType, text: String
    )? {
        let kind: String
        let highlighted: ZoneID?
        let grab: Grab
        switch report.drag {
        case .idle, .armed: return nil
        case .moving(let held, let zone): (kind, highlighted, grab) = ("move", zone, held)
        case .resizing(let held): (kind, highlighted, grab) = ("resize", nil, held)
        }
        guard let outcome = report.outcome else { return nil }
        let head = "\(index) drop window \(grab.window.rawValue)"
        // A `.dragged` changes only `drag`, so `before` holds the layouts the drop's follow saw.
        let underCursor = before.displays.first { $0.frame.rect.contains(grab.cursor) }
        let zones =
            underCursor.flatMap {
                before.shownWorkspace(on: $0.id)?.arrangements[before.currentConfiguration]?.zoneLayout
            }?.zones.count ?? 0
        let found = "highlight \(highlighted.map { String($0.rawValue) } ?? "none") zones \(zones)"
        func line(_ outcome: String) -> (level: OSLogType, text: String) {
            (.default, "\(head) \(kind) shift \(grab.isShiftDown ? "y" : "n") \(found) -> \(outcome)")
        }

        switch outcome {
        case .stayed(let refusal):
            return line("stayed: \(refusal.rawValue)")
        case .snapped(let zone, let display):
            return line("snapped zone \(zone.rawValue) display \(display.key)")
        case .crossed(let display, let workspace):
            return line("crossed display \(display.key) ws \(workspace.rawValue)")
        case .movedDividers(let workspace):
            let configuration = after.currentConfiguration
            func layout(in state: WorkspaceState) -> ZoneLayout? {
                state.workspaces.first { $0.id == workspace }?.arrangements[configuration]?.zoneLayout
            }
            let (layoutBefore, layoutAfter) = (layout(in: before), layout(in: after))
            if layoutBefore == layoutAfter { return line("dividers kept layout \(describe(layoutAfter))") }
            return line("dividers moved layout \(describe(layoutBefore)) -> \(describe(layoutAfter))")
        case .free:
            return line("free")
        case .freeNotRecorded(let workspace, let configuration):
            return (
                .error,
                "\(head) free placement not recorded: ws \(workspace.rawValue)"
                    + " has no arrangement for \(configuration.rawValue); \(found)"
            )
        case .nothing:
            return line("nothing")
        }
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
}
