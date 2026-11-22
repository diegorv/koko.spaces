import Foundation

extension WorkspaceState {
    /// The zone rects of the one layout of the workspace shown on the main
    /// display, for the current display configuration, in layout order: what
    /// the build-mode panel compares with the templates and what Save as
    /// template keeps. Nil while no workspace is shown there, no main display
    /// is observed or the workspace has no layout.
    package var activeZonesOnMainDisplay: [ZoneRect]? {
        guard let main = mainDisplay else { return nil }
        return shownWorkspace(on: main.id)?.arrangements[currentConfiguration]?.zoneLayout?.zones.map(\.rect)
    }

    /// The `setBuildMode` rule: entering sets the building view and leaving
    /// it sets the normal one, and neither moves a window. Build mode works
    /// on the main display's workspace, not the focused display's, until
    /// MVP 03 Issue 14. Entering from show
    /// all ends it, so the windows of hidden workspaces are parked again on
    /// every display;
    /// leaving when not building changes nothing, so show all goes on.
    /// Leaving closes the name prompt and keeps the new workspace.
    /// Before the first launch nothing changes.
    mutating func setBuildMode(_ isOn: Bool) -> [Effect] {
        guard isLaunched else { return [] }
        guard isOn else {
            if desk.view == .building { desk.view = .normal }
            namePrompt = nil
            return []
        }
        let wasShowingAll = desk.view == .showingAll
        desk.view = .building
        guard wasShowingAll else { return [] }
        return reassertEveryDisplay()
    }

    /// The `chooseTemplate` rule: a copy of `template` with new zone ids
    /// replaces the zone layout of the workspace shown on `display`, for the
    /// current display configuration only (UX-8). Each member in a zone,
    /// whatever display its placement names, moves to the new zone that
    /// overlaps its old one most (the first of them on a tie), and a shown
    /// window that is not left alone is restored there in `display`'s
    /// visible frame, in window-key order. Free placements stay. A template
    /// with no zones, or a display other than the main one (build mode works
    /// on the main display until MVP 03 Issue 14), changes nothing.
    mutating func chooseTemplate(_ template: Template, on display: DisplayID) -> [Effect] {
        guard !template.zones.isEmpty, let main = mainDisplay, display == main.id,
            let workspace = workspaces.firstIndex(where: { $0.id == desk.shown[main.id] })
        else { return [] }
        let configuration = currentConfiguration
        let empty = Arrangement(zoneLayout: nil, placements: [:])
        var arrangement = workspaces[workspace].arrangements[configuration] ?? empty
        let old = arrangement.zoneLayout?.zones ?? []
        let layout = ZoneLayout(copying: template, ids: &nextIDs)
        arrangement.zoneLayout = layout

        var moved: [WindowKey: Frame] = [:]
        for (member, placement) in arrangement.placements {
            // `max(by:)` keeps the first of equal elements.
            guard case .zone(let id, let placedFrom) = placement, let from = old.first(where: { $0.id == id }),
                let to = layout.zones.max(by: { overlap($0.rect, from.rect) < overlap($1.rect, from.rect) })
            else { continue }
            arrangement.placements[member] = .zone(id: to.id, display: placedFrom)
            if let key = workspaces[workspace].members[member]?.window {
                moved[key] = Frame(ZoneGeometry.frame(for: to.rect.fraction, in: main.visibleFrame.rect))
            }
        }
        workspaces[workspace].arrangements[configuration] = arrangement

        var restores: [Effect] = []
        for key in moved.keys.sorted(by: { $0.rawValue < $1.rawValue }) {
            guard let window = windows[key], let frame = moved[key], !window.isLeftAlone,
                case .shown = window.visibility
            else { continue }
            windows[key]?.visibility = .shown(frame: frame)
            restores.append(.restore(window: key, binding: window.binding, frame: frame))
        }
        return restores
    }

    /// The area two zones share, in fractions of the display.
    private func overlap(_ a: ZoneRect, _ b: ZoneRect) -> Double {
        let width = min(a.x + a.w, b.x + b.w) - max(a.x, b.x)
        let height = min(a.y + a.h, b.y + b.h) - max(a.y, b.y)
        return max(width, 0) * max(height, 0)
    }

    /// The `rename` rule: the name loses its surrounding whitespace and
    /// newlines and the number stays (UX-6). A name left empty, or a
    /// workspace that does not exist, changes nothing. Nothing moves.
    /// Renaming the workspace the name prompt asks about confirms it and
    /// closes the prompt, even with a blank name, which keeps "Workspace n".
    mutating func rename(_ workspace: WorkspaceID, to name: String) -> [Effect] {
        if namePrompt == workspace { namePrompt = nil }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let index = workspaces.firstIndex(where: { $0.id == workspace }) else { return [] }
        workspaces[index].name = trimmed
        return []
    }
}
