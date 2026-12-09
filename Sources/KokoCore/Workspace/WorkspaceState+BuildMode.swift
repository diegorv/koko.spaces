import Foundation

extension WorkspaceState {
    /// The zone rects of the active variant's layout of the workspace shown
    /// on the build display, for the current display configuration, in
    /// layout order: what the build-mode panel compares with the templates
    /// and what Save as template keeps. Nil outside build mode or while that
    /// workspace has no layout.
    package var activeZonesOnBuildDisplay: [ZoneRect]? {
        desk.buildDisplay.flatMap(activeZones(on:))
    }

    /// The accordion marks of that same layout, by zone number: what the
    /// panel compares with the templates' and Save as template keeps. Empty
    /// outside build mode or without marks.
    package var activeAccordionsOnBuildDisplay: [TemplateAccordion] {
        desk.buildDisplay.map(activeAccordions(on:)) ?? []
    }

    /// The zone rects of the active variant's layout of the workspace shown
    /// on `display`, for the current display configuration, in layout
    /// order: what `koko save` keeps. Nil when the display shows no
    /// workspace or that workspace has no layout.
    package func activeZones(on display: DisplayID) -> [ZoneRect]? {
        shownWorkspace(on: display)?.arrangements[currentConfiguration]?.zoneLayout?.zones.map(\.rect)
    }

    /// The accordion marks of that same layout, by zone number. Empty when
    /// there is no layout or no mark.
    package func activeAccordions(on display: DisplayID) -> [TemplateAccordion] {
        guard let zones = shownWorkspace(on: display)?.arrangements[currentConfiguration]?.zoneLayout?.zones
        else { return [] }
        return TemplateAccordion.marks(of: zones)
    }

    /// The `setBuildMode` rule: entering sets the building view on the
    /// target display, which becomes the build display, and leaving it sets
    /// the normal view, and neither moves a window. Entering while already
    /// building keeps the build display ("Arrange this workspace" stays in
    /// the menu while building). Entering from show all ends it, so the
    /// windows of hidden workspaces are parked again on every display;
    /// leaving when not building changes nothing, so show all goes on.
    /// Leaving closes the name prompt and keeps the new workspace.
    /// Before the first launch, or with no target display, nothing changes.
    mutating func setBuildMode(_ isOn: Bool) -> [Effect] {
        guard isLaunched else { return [] }
        guard isOn else {
            endBuildMode()
            return []
        }
        guard desk.view != .building, let display = targetDisplay else { return [] }
        let wasShowingAll = desk.view == .showingAll
        desk.view = .building
        desk.buildDisplay = display
        guard wasShowingAll else { return [] }
        return reassertEveryDisplay()
    }

    /// The HUD line of show all, and of ⌃⌥⌘N on another display, refused
    /// while building.
    static let finishBuildModeFirst = Effect.announce("Finish build mode first (⌃⌥⌘M)")

    /// Leaves build mode as `setBuildMode(false)` does: the normal view,
    /// no build display and the name prompt closed, keeping the new
    /// workspace. Outside build mode only the prompt closes.
    mutating func endBuildMode() {
        if desk.view == .building { desk.view = .normal }
        desk.buildDisplay = nil
        namePrompt = nil
    }

    /// The `chooseTemplate` rule, the build-mode panel's picker:
    /// `applyTemplate` to the workspace shown on `display` when it is the
    /// build display. Any other display (outside build mode there is none)
    /// changes nothing.
    mutating func chooseTemplate(_ template: Template, on display: DisplayID) -> [Effect] {
        guard display == desk.buildDisplay, let workspace = desk.shown[display] else { return [] }
        return applyTemplate(template, to: workspace)
    }

    /// The `applyTemplate` rule (`koko template`, and the body of
    /// `chooseTemplate`): a copy of `template` with new zone ids and the
    /// template's accordion marks replaces the zone layout, and its marks,
    /// of the active variant of workspace `id`, for the current display
    /// configuration only (UX-8). Each member in a zone, whatever display
    /// its placement names, moves to the new zone that overlaps its old one
    /// most (the first of those equal within a tolerance,
    /// `ZoneLayout.zone(overlappingMost:)`). When a display shows the
    /// workspace, a shown window that is not left alone is restored to its
    /// `zoneFrame` there in that display's visible frame, in window-key
    /// order; a hidden workspace gets no effect, and its next switch
    /// restores its windows in the new zones. Free placements stay. Build
    /// mode is neither needed nor entered. A template with no zones, or one
    /// with a zone off the unit square or without a positive size, a
    /// workspace that does not exist, or show all while a display shows
    /// the workspace changes nothing.
    mutating func applyTemplate(_ template: Template, to id: WorkspaceID) -> [Effect] {
        let shownOn = desk.shown.first { $0.value == id }?.key
        guard !template.zones.isEmpty, template.zones.allSatisfy(\.isInsideUnitSquare),
            shownOn == nil || desk.view != .showingAll,
            let workspace = workspaces.firstIndex(where: { $0.id == id })
        else { return [] }
        let configuration = currentConfiguration
        var arrangement =
            workspaces[workspace].arrangements[configuration] ?? Arrangement(zoneLayout: nil, placements: [:])
        let zones = arrangement.replaceZones(with: template.zones, accordions: template.accordions, ids: &nextIDs)
        workspaces[workspace].arrangements[configuration] = arrangement
        guard let shown = displays.first(where: { $0.id == shownOn }) else { return [] }

        // After the new arrangement is stored, so accordion counts come from the new layout.
        var moved: [WindowKey: Frame] = [:]
        for (member, zone) in zones {
            guard let key = workspaces[workspace].members[member]?.window else { continue }
            moved[key] = zoneFrame(of: key, in: zone, of: workspaces[workspace], on: shown)
        }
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
