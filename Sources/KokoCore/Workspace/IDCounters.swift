/// The counters every id and window key is minted from, so the core stays
/// deterministic (SW-43).
package struct IDCounters: Codable, Equatable, Sendable {
    package var nextWorkspace = 1
    package var nextMember = 1
    package var nextWindowKey = 1
    package var nextZone = 1

    package init() {}

    package mutating func mintWorkspaceID() -> WorkspaceID {
        defer { nextWorkspace += 1 }
        return WorkspaceID(rawValue: nextWorkspace)
    }

    package mutating func mintMemberID() -> MemberID {
        defer { nextMember += 1 }
        return MemberID(rawValue: nextMember)
    }

    package mutating func mintWindowKey() -> WindowKey {
        defer { nextWindowKey += 1 }
        return WindowKey(rawValue: nextWindowKey)
    }

    package mutating func mintZoneID() -> ZoneID {
        defer { nextZone += 1 }
        return ZoneID(rawValue: nextZone)
    }
}
