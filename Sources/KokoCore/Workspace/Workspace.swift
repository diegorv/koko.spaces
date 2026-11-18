/// A named, numbered group of windows and how they are arranged on each
/// display configuration. Live state: there is no save step.
package struct Workspace: Codable, Equatable, Identifiable, Sendable {
    package let id: WorkspaceID
    /// 1...9, fixed at creation; nil when all nine were taken.
    package var number: Int?
    package var name: String
    package var members: [MemberID: Member]
    package var arrangements: [DisplayConfigurationID: Arrangement]
    package var closedAppPolicy: ClosedAppPolicy
    package var lastFocused: MemberID?

    package init(
        id: WorkspaceID, number: Int?, name: String, members: [MemberID: Member] = [:],
        arrangements: [DisplayConfigurationID: Arrangement], closedAppPolicy: ClosedAppPolicy = .showMissing,
        lastFocused: MemberID? = nil
    ) {
        self.id = id
        self.number = number
        self.name = name
        self.members = members
        self.arrangements = arrangements
        self.closedAppPolicy = closedAppPolicy
        self.lastFocused = lastFocused
    }
}
