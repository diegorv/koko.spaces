import Foundation

/// What `koko state` prints for agents and scripts: a pure projection of the
/// runtime state in a shape of its own, versioned by `schemaVersion`, so the
/// runtime state can change without breaking readers. It never carries the
/// runtime state's own fields or types. Every key is always present: a
/// missing value is `null`, a list is always an array.
package struct ReadModel: Encodable, Equatable, Sendable {
    /// A rectangle in points, origin at the main display's top-left, y
    /// growing downward.
    package struct Frame: Encodable, Equatable, Sendable {
        package let x: Double
        package let y: Double
        package let width: Double
        package let height: Double
    }

    /// One connected display and the workspace it shows.
    package struct Display: Encodable, Equatable, Sendable {
        /// The display's key, `<uuid>#<index>`.
        package let id: String
        /// The display that carries the menu bar.
        package let isMain: Bool
        package let frame: Frame
        /// The frame less the menu bar and the Dock.
        package let visibleFrame: Frame
        /// The id of the workspace the display shows; nil, encoded as
        /// `null`, when it shows none.
        package let activeWorkspace: Int?

        private enum CodingKeys: String, CodingKey {
            case id, isMain, frame, visibleFrame, activeWorkspace
        }

        package func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(id, forKey: .id)
            try container.encode(isMain, forKey: .isMain)
            try container.encode(frame, forKey: .frame)
            try container.encode(visibleFrame, forKey: .visibleFrame)
            try container.encode(activeWorkspace, forKey: .activeWorkspace)
        }
    }

    /// One window of a workspace, from a member that has a tracked window.
    package struct Window: Encodable, Equatable, Sendable {
        /// Where the workspace puts the window on the current display configuration.
        package enum Placement: String, Encodable, Equatable, Sendable {
            case zone, free
        }

        /// The name macOS shows for the app; nil, encoded as `null`, when it cannot.
        package let app: String?
        package let bundleId: String
        /// The key of the display the window is shown on, or was last shown
        /// on while parked.
        package let display: String
        /// The last non-empty title koko saw; nil, encoded as `null`, before any.
        package let title: String?
        /// Nil, encoded as `null`, when the workspace has no placement for the window.
        package let placement: Placement?
        /// The zone's id for a zone placement, else nil, encoded as `null`.
        package let zone: Int?

        private enum CodingKeys: String, CodingKey {
            case app, bundleId, display, title, placement, zone
        }

        package func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(app, forKey: .app)
            try container.encode(bundleId, forKey: .bundleId)
            try container.encode(display, forKey: .display)
            try container.encode(title, forKey: .title)
            try container.encode(placement, forKey: .placement)
            try container.encode(zone, forKey: .zone)
        }
    }

    /// One zone, as fractions of the visible frame of the display showing
    /// its workspace, origin top-left.
    package struct Zone: Encodable, Equatable, Sendable {
        /// The key of the display showing the zone's workspace; nil, encoded
        /// as `null`, for a hidden workspace.
        package let display: String?
        package let id: Int
        package let x: Double
        package let y: Double
        package let width: Double
        package let height: Double
        /// `"horizontal"` or `"vertical"` for an accordion zone; nil, encoded
        /// as `null`, for an ordinary one.
        package let accordion: AccordionDirection?
        /// The bundle ids of the apps seated in the zone, in seat order;
        /// always an array.
        package let apps: [String]

        private enum CodingKeys: String, CodingKey {
            case display, id, x, y, width, height, accordion, apps
        }

        package func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(accordion, forKey: .accordion)
            try container.encode(apps, forKey: .apps)
            try container.encode(display, forKey: .display)
            try container.encode(id, forKey: .id)
            try container.encode(x, forKey: .x)
            try container.encode(y, forKey: .y)
            try container.encode(width, forKey: .width)
            try container.encode(height, forKey: .height)
        }
    }

    /// One workspace. `id`, `number` and `name` are independent values.
    package struct Workspace: Encodable, Equatable, Sendable {
        package let id: Int
        /// Nil for an unnumbered workspace, encoded as `null`.
        package let number: Int?
        package let name: String
        /// Ordered by member id, which is the order the windows joined.
        package let windows: [Window]
        /// The zones of the workspace's one layout for the current display
        /// configuration, in layout order.
        package let zones: [Zone]

        private enum CodingKeys: String, CodingKey {
            case id, number, name, windows, zones
        }

        package func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(id, forKey: .id)
            try container.encode(number, forKey: .number)
            try container.encode(name, forKey: .name)
            try container.encode(windows, forKey: .windows)
            try container.encode(zones, forKey: .zones)
        }
    }

    package static let currentSchemaVersion = 5

    package let schemaVersion: Int
    /// Every connected display, the main display first, then the others by
    /// frame (x, then y), as the bar snapshot lists them; empty before the
    /// first launch.
    package let displays: [Display]
    /// In the state's order: by number, then creation.
    package let workspaces: [Workspace]

    private enum CodingKeys: String, CodingKey {
        case schemaVersion, displays, workspaces
    }

    /// `appName` gives the name macOS shows for an app, or nil when it cannot.
    package init(state: WorkspaceState, appName: (BundleID) -> String?) {
        schemaVersion = Self.currentSchemaVersion
        displays = state.displaysInReadingOrder.map {
            Display(
                id: $0.id.key, isMain: $0.isMain, frame: Frame($0.frame), visibleFrame: Frame($0.visibleFrame),
                activeWorkspace: state.desk.shown[$0.id]?.rawValue)
        }
        let configuration = state.currentConfiguration
        workspaces = state.workspaces.map { workspace in
            let arrangement = workspace.arrangements[configuration]
            let members = workspace.members.values.sorted { $0.id.rawValue < $1.id.rawValue }
            let windows = members.compactMap { member -> Window? in
                guard let key = member.window, let window = state.windows[key] else { return nil }
                let placement: Window.Placement?
                let zone: Int?
                switch arrangement?.placements[member.id] {
                case .zone(let id, _):
                    (placement, zone) = (.zone, id.rawValue)
                case .free:
                    (placement, zone) = (.free, nil)
                case nil:
                    (placement, zone) = (nil, nil)
                }
                return Window(
                    app: appName(member.app), bundleId: member.app.rawValue, display: window.display.key,
                    title: window.fingerprint.title, placement: placement, zone: zone)
            }
            let shownOn = state.desk.shown.first { $0.value == workspace.id }?.key.key
            let zones = (arrangement?.zoneLayout?.zones ?? []).map {
                Zone(
                    display: shownOn, id: $0.id.rawValue, x: $0.rect.x, y: $0.rect.y, width: $0.rect.w,
                    height: $0.rect.h, accordion: $0.accordion,
                    apps: (arrangement?.seats[$0.id] ?? []).map(\.rawValue))
            }
            return Workspace(
                id: workspace.id.rawValue, number: workspace.number, name: workspace.name, windows: windows,
                zones: zones)
        }
    }

    /// What the Engine's revision compares: the read model of `state` with
    /// every title and app name nil, so a title change never moves the
    /// revision. It never looks up an app name, so building it on the
    /// Engine's loop stays cheap.
    package static func revisionKey(of state: WorkspaceState) -> ReadModel {
        var state = state
        for key in state.windows.keys {
            state.windows[key]?.fingerprint.title = nil
        }
        return ReadModel(state: state, appName: { _ in nil })
    }

    package func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(schemaVersion, forKey: .schemaVersion)
        try container.encode(displays, forKey: .displays)
        try container.encode(workspaces, forKey: .workspaces)
    }

    /// The JSON `koko state` prints, with sorted keys (SW-32).
    package func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }
}

extension ReadModel.Frame {
    /// The read model's copy of a runtime frame.
    init(_ frame: KokoCore.Frame) {
        self.init(x: frame.x, y: frame.y, width: frame.width, height: frame.height)
    }
}
