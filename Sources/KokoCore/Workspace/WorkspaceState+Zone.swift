extension WorkspaceState {
    /// The `putFrontWindowInZone` rule: ⌃⌥⌘ and F-n snap the front window to
    /// zone n of the workspace shown on the target display, as a drop on that
    /// zone would. Zone n is the n-th zone of the layout, the number build
    /// mode draws on it. During show all nothing happens. A layout with fewer
    /// than n zones, or none, is announced and nothing changes, whether or
    /// not there is a front window. The front window is the most recently
    /// focused member of that workspace, as for a send and ⌃⌥⌘C; when it is
    /// not a shown window that is not left alone, nothing changes. Otherwise
    /// it is snapped to the zone, joining any windows stacked there, and
    /// focused, so it comes in front of them.
    mutating func putFrontWindowInZone(_ number: Int) -> [Effect] {
        guard let display = targetDisplay, desk.view != .showingAll else { return [] }
        let zones = zones(on: display)
        guard zones.indices.contains(number - 1) else { return [.announce("No zone \(number)")] }
        guard let index = workspaces.firstIndex(where: { $0.id == desk.shown[display] }),
            let member = workspaces[index].lastFocused,
            let key = workspaces[index].members[member]?.window, let window = windows[key], !window.isLeftAlone,
            case .shown = window.visibility
        else { return [] }
        let restore = snap(key, member: member, ofWorkspaceAt: index, to: zones[number - 1], on: display)
        return restore + focusShownMember(ofWorkspaceAt: index, preferring: [member])
    }

    /// Snaps the window `key`, member `member` of the workspace at `index`,
    /// to `zone` of `display`'s layout: its placement for the current display
    /// configuration becomes that zone, naming `display`, and it is shown and
    /// restored at its `zoneFrame` there, which in an accordion zone is its
    /// place in the stack it joins. A drop on a zone and ⌃⌥⌘F-n both snap
    /// here, and `recordsSeat` seats the member's app in the zone
    /// (`seatApp`); a window that goes to its app's seat already keeps the
    /// seat as it is.
    mutating func snap(
        _ key: WindowKey, member: MemberID, ofWorkspaceAt index: Int, to zone: (id: ZoneID, frame: Frame),
        on display: DisplayID, recordsSeat: Bool = true
    ) -> [Effect] {
        guard let binding = windows[key]?.binding else { return [] }
        workspaces[index].arrangements[currentConfiguration]?.placements[member] = .zone(id: zone.id, display: display)
        if recordsSeat, let app = workspaces[index].members[member]?.app {
            seatApp(app, in: zone.id, ofWorkspaceAt: index)
        }
        let frame =
            workspaces[index].arrangements[currentConfiguration]?.zoneLayout?.zones.first { $0.id == zone.id }
            .flatMap { placed in
                displays.first { $0.id == display }.map {
                    zoneFrame(of: key, in: placed, of: workspaces[index], on: $0)
                }
            } ?? zone.frame
        windows[key]?.visibility = .shown(frame: frame)
        return [.restore(window: key, binding: binding, frame: frame)]
    }
}
