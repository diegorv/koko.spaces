/// What the zone overlay draws: a projection of the state and its drag,
/// never an effect. While a shown window moves without ⇧, it draws the zones
/// of the display under the cursor and highlights the zone a drop would snap
/// to, in the normal view and in build mode alike. In build mode with no
/// such move it draws the build display's zones. Otherwise it draws nothing,
/// and show all shows nothing (OQ-4). It draws one display at a time.
package struct ZoneOverlayModel: Equatable, Sendable {
    /// The one display whose zones are drawn; nil when hidden.
    package var display: DisplayID?
    /// Global frames (SW-41), in zone layout order.
    package var zones: [Frame]
    /// The index in `zones` of the highlighted zone.
    package var highlighted: Int?

    package init(display: DisplayID?, zones: [Frame], highlighted: Int?) {
        self.display = display
        self.zones = zones
        self.highlighted = highlighted
    }

    package init(_ state: WorkspaceState) {
        var snapping: (display: DisplayID, highlighted: ZoneID?)?
        if case .moving(let grab, let zone) = state.drag, !grab.isShiftDown,
            case .shown = state.windows[grab.window]?.visibility,
            let display = state.displays.first(where: { $0.frame.rect.contains(grab.cursor) })
        {
            snapping = (display.id, zone)
        }
        let display: DisplayID? =
            switch state.desk.view {
            case .building: snapping?.display ?? state.desk.buildDisplay
            case .normal: snapping?.display
            case .showingAll: nil
            }
        guard let display else {
            self.init(display: nil, zones: [], highlighted: nil)
            return
        }
        let zones = state.zones(on: display)
        self.init(
            display: display, zones: zones.map(\.frame),
            highlighted: snapping?.highlighted.flatMap { id in zones.firstIndex { $0.id == id } })
    }

    /// The number drawn on each zone, in `zones` order: its place in the zone layout, from 1.
    package var numbers: [Int] { zones.indices.map { $0 + 1 } }
}
