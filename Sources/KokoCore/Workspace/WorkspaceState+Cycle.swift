extension WorkspaceState {
    /// The `cycleZone` rule. The front window is the most recently focused
    /// member of the workspace shown on the target display, as for a send;
    /// its zone is its placement for the current display configuration. The
    /// zone's other members, whatever display their placement names, that are
    /// shown and not left alone are taken in ascending window key, a fixed
    /// order (members have no entry order), and the first one after the
    /// front window is focused, wrapping around to the lowest key. It becomes
    /// the most recently focused member. Nothing changes when the front
    /// window is missing, not tracked, free, or alone in its zone.
    mutating func cycleZone() -> [Effect] {
        guard let display = targetDisplay, let index = workspaces.firstIndex(where: { $0.id == desk.shown[display] }),
            let front = workspaces[index].lastFocused,
            let frontKey = workspaces[index].members[front]?.window, windows[frontKey] != nil,
            let placements = workspaces[index].arrangements[currentConfiguration]?.placements,
            case .zone(let zone, _)? = placements[front]
        else { return [] }
        let stacked = workspaces[index].members.values.compactMap { member -> (key: WindowKey, member: MemberID)? in
            guard member.id != front, case .zone(zone, _)? = placements[member.id],
                let key = member.window, let window = windows[key], !window.isLeftAlone,
                case .shown = window.visibility
            else { return nil }
            return (key, member.id)
        }
        .sorted { $0.key.rawValue < $1.key.rawValue }
        guard let next = stacked.first(where: { $0.key.rawValue > frontKey.rawValue }) ?? stacked.first else {
            return []
        }
        return focusShownMember(ofWorkspaceAt: index, preferring: [next.member])
    }
}
