/// What the zone overlay draws: a projection of the state and its drag,
/// never an effect. The active workspace's zones on the main display show
/// all through build mode, and otherwise while a shown window of the main
/// display moves on it without ⇧. Such a move highlights the zone a drop
/// would snap to. A drag of another display's window shows no zones, and
/// show all shows nothing (OQ-4).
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
        var isSnapping = false
        var highlighted: ZoneID?
        if case .moving(let grab, let zone) = state.drag, !grab.isShiftDown,
            case .shown = state.windows[grab.window]?.visibility, state.isSnappable(grab),
            state.mainDisplay?.frame.rect.contains(grab.cursor) == true
        {
            isSnapping = true
            highlighted = zone
        }
        let isShowing =
            switch state.desk.view {
            case .building: true
            case .normal: isSnapping
            case .showingAll: false
            }
        guard isShowing else {
            self.init(zones: [], highlighted: nil)
            return
        }
        let zones = state.mainDisplayZones()
        self.init(
            zones: zones.map(\.frame), highlighted: highlighted.flatMap { id in zones.firstIndex { $0.id == id } })
    }

    /// The number drawn on each zone, in `zones` order: its place in the zone layout, from 1.
    package var numbers: [Int] { zones.indices.map { $0 + 1 } }
}
