/// What the zone overlay draws: a projection of the state and its drag,
/// never an effect. While a shown window moves on the main display without
/// ⇧ and outside show all (OQ-4), the active workspace's zones on the main
/// display, with the one a drop would snap to highlighted; otherwise nothing.
package struct ZoneOverlayModel: Equatable, Sendable {
    /// Global frames (SW-41), in zone layout order.
    package var zones: [Frame]
    /// The index in `zones` of the highlighted zone.
    package var highlighted: Int?

    package init(zones: [Frame], highlighted: Int?) {
        self.zones = zones
        self.highlighted = highlighted
    }

    package init(_ state: WorkspaceState) {
        guard case .moving(let grab, let highlighted) = state.drag, !grab.isShiftDown,
            state.desk.view != .showingAll, case .shown = state.windows[grab.window]?.visibility,
            state.mainDisplay?.frame.rect.contains(grab.cursor) == true
        else {
            self.init(zones: [], highlighted: nil)
            return
        }
        let zones = state.mainDisplayZones()
        self.init(zones: zones.map(\.frame), highlighted: zones.firstIndex { $0.id == highlighted })
    }
}
