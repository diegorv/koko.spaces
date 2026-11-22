import Foundation

/// What the status bar reads from `snapshot.json`: a pure projection of the
/// state, in the exact shape of the bar bridge's Contract
/// (`.scratch/bar-bridge/spec.md`, ADR-0009). An export that koko never reads
/// back, versioned by `protocolVersion` alone. Changing a key is a change in
/// the bar's repository too.
package struct BarSnapshot: Codable, Equatable, Sendable {
    /// One distinct app among a workspace's members.
    package struct App: Codable, Equatable, Sendable {
        package let bundleId: String
        /// The name macOS shows for the app, which the bar keys its icons by.
        package let appName: String

        package init(bundleId: String, appName: String) {
            self.bundleId = bundleId
            self.appName = appName
        }
    }

    /// One workspace. `id`, `number` and `name` are independent values.
    package struct Workspace: Codable, Equatable, Sendable {
        package let id: Int
        /// Nil for an unnumbered workspace, encoded as `null`.
        package let number: Int?
        package let name: String
        /// One entry per bundle id among the members that have a window,
        /// ordered by bundle id so an unchanged desk encodes the same bytes.
        package let apps: [App]

        package init(id: Int, number: Int?, name: String, apps: [App]) {
            self.id = id
            self.number = number
            self.name = name
            self.apps = apps
        }

        /// Writes `null` for a nil `number`; the synthesized encoder would
        /// leave the key out.
        package func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(id, forKey: .id)
            try container.encode(number, forKey: .number)
            try container.encode(name, forKey: .name)
            try container.encode(apps, forKey: .apps)
        }
    }

    package static let currentProtocolVersion = 1

    package let protocolVersion: Int
    /// koko's process id: the bar treats a snapshot whose pid is not running as offline.
    package let pid: Int32
    /// False until the first `launched` event; the bar ignores a snapshot
    /// that is not ready.
    package let ready: Bool
    /// The active workspace's id, not its number; nil, encoded as `null`,
    /// while not ready or while no main display is known. The main display's
    /// workspace, not the focused display's, until MVP 03 Issue 11.
    package let active: Int?
    /// In the state's order: by number, then creation.
    package let workspaces: [Workspace]

    /// `appName` gives the name macOS shows for an app, or nil when it cannot;
    /// the app's bundle id stands in for a missing name.
    package init(state: WorkspaceState, pid: Int32, appName: (BundleID) -> String?) {
        protocolVersion = Self.currentProtocolVersion
        self.pid = pid
        ready = state.isLaunched
        active = state.mainDisplay.flatMap { state.desk.shown[$0.id] }?.rawValue
        workspaces = state.workspaces.map { workspace in
            let bundleIDs = Set(workspace.members.values.filter { $0.window != nil }.map(\.app))
            return Workspace(
                id: workspace.id.rawValue, number: workspace.number, name: workspace.name,
                apps: bundleIDs.sorted { $0.rawValue < $1.rawValue }.map {
                    App(bundleId: $0.rawValue, appName: appName($0) ?? $0.rawValue)
                })
        }
    }

    /// Writes `null` for a nil `active`; the synthesized encoder would leave the key out.
    package func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(protocolVersion, forKey: .protocolVersion)
        try container.encode(pid, forKey: .pid)
        try container.encode(ready, forKey: .ready)
        try container.encode(active, forKey: .active)
        try container.encode(workspaces, forKey: .workspaces)
    }

    /// The bytes of `snapshot.json`, with sorted keys (SW-32).
    package func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }
}
