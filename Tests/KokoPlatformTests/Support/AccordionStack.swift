import KokoCore

/// A runtime state with Terminal's windows 11 and 12 stacked in zone 2 of
/// Halves, marked vertical, on one display: what the Engine tests of the
/// accordion padding launch from.
enum AccordionStack {
    /// The state a first launch on `display` with `observation` gives, both
    /// members then placed in zone 2 and the zone marked vertical.
    static func persisted(
        on display: Display, observation: Observation, bootSession: BootSessionID
    ) throws -> WorkspaceState {
        var state = WorkspaceState()
        _ = state.handle(.launched(persisted: nil, observation: observation, bootSession: bootSession))
        let configuration = state.currentConfiguration
        guard let zone = state.workspaces.first?.arrangements[configuration]?.zoneLayout?.zones.last else {
            throw StackError.noZone
        }
        state.workspaces[0].arrangements[configuration]?.zoneLayout?.zones[1].accordion = .vertical
        for member in state.workspaces[0].members.keys {
            state.workspaces[0].arrangements[configuration]?.placements[member] = .zone(
                id: zone.id, display: display.id)
        }
        return state
    }

    /// The frame of the window at `index` of the two in zone 2 of Halves on
    /// `display`, offset vertically by `padding`.
    static func frame(_ index: Int, on display: Display, padding: Double) -> Frame {
        let visible = display.visibleFrame
        return Frame(
            x: visible.x + visible.width / 2, y: visible.y + Double(index) * padding, width: visible.width / 2,
            height: visible.height - padding)
    }

    enum StackError: Error {
        case noZone
    }
}
