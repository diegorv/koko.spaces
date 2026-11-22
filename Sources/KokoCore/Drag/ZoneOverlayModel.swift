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
    /// Each zone's accordion mark, in `zones` order; nil for an ordinary zone.
    package var accordions: [AccordionDirection?]

    /// `accordions` nil marks no zone.
    package init(display: DisplayID?, zones: [Frame], highlighted: Int?, accordions: [AccordionDirection?]? = nil) {
        self.display = display
        self.zones = zones
        self.highlighted = highlighted
        self.accordions = accordions ?? zones.map { _ in nil }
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
        let marks = state.shownWorkspace(on: display)?.arrangements[state.currentConfiguration]?.zoneLayout?.zones
        self.init(
            display: display, zones: zones.map(\.frame),
            highlighted: snapping?.highlighted.flatMap { id in zones.firstIndex { $0.id == id } },
            accordions: zones.map { zone in marks?.first { $0.id == zone.id }?.accordion })
    }

    /// The number drawn on each zone, in `zones` order: its place in the zone layout, from 1.
    package var numbers: [Int] { zones.indices.map { $0 + 1 } }

    /// The label drawn on each zone, in `zones` order: its number, followed
    /// by ↔ or ↕ for an accordion zone.
    package var labels: [String] {
        zip(numbers, accordions).map { number, accordion in
            switch accordion {
            case nil: "\(number)"
            case .horizontal: "\(number) ↔"
            case .vertical: "\(number) ↕"
            }
        }
    }
}
