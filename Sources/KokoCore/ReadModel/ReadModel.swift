import Foundation

/// What `koko state` prints for agents and scripts: a pure projection of the
/// runtime state in a shape of its own, versioned by `schemaVersion`, so the
/// runtime state can change without breaking readers. It never carries the
/// runtime state's own fields or types. Every key is always present: a
/// missing value is `null`, a list is always an array. The running app
/// builds it with `ReadModelLiveInputs`; from `state.json` the live-only
/// keys are `null`, and the preferred displays are those `settings.json`
/// gives, since the state file keeps none.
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
        /// The number of that workspace; nil, encoded as `null`, when it is
        /// unnumbered or the display shows none.
        package let activeWorkspaceNumber: Int?
        /// The name macOS gives the display; a live value, nil, encoded as
        /// `null`, from the file or when macOS gives none.
        package let name: String?
        /// The display's slot by the active profile's rules
        /// (`WorkspaceState.slots`), or `unclassified`; a live value, nil,
        /// encoded as `null`, from the file, which saves neither display
        /// names nor which panel is built in.
        package let slot: String?
        /// The display's CoreGraphics UUID, the `<uuid>` of `id`, which a
        /// `koko display-rule --uuid` rule names.
        package let uuid: String

        private enum CodingKeys: String, CodingKey {
            case id, isMain, frame, visibleFrame, activeWorkspace, activeWorkspaceNumber, name, slot, uuid
        }

        package func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(id, forKey: .id)
            try container.encode(isMain, forKey: .isMain)
            try container.encode(frame, forKey: .frame)
            try container.encode(visibleFrame, forKey: .visibleFrame)
            try container.encode(activeWorkspace, forKey: .activeWorkspace)
            try container.encode(activeWorkspaceNumber, forKey: .activeWorkspaceNumber)
            try container.encode(name, forKey: .name)
            try container.encode(slot, forKey: .slot)
            try container.encode(uuid, forKey: .uuid)
        }
    }

    /// One window of a workspace, from a member that has a tracked window.
    package struct Window: Encodable, Equatable, Sendable {
        /// Where the workspace puts the window on the current display configuration.
        package enum Placement: String, Encodable, Equatable, Sendable {
            case zone, free
        }

        /// Whether koko's record has the window parked: `parked` for a parked
        /// window, else `shown`. It is koko's belief, not a frame read.
        package enum Visibility: String, Encodable, Equatable, Sendable {
            case shown, parked

            init(_ visibility: KokoCore.Visibility) {
                switch visibility {
                case .shown: self = .shown
                case .parked: self = .parked
                }
            }
        }

        /// The window key's raw value: stable while koko tracks the window,
        /// across native-tab swaps too.
        package let key: Int
        /// The name macOS shows for the app; nil, encoded as `null`, when it cannot.
        package let app: String?
        package let bundleId: String
        /// The key of the display the window is shown on, or was last shown
        /// on while parked.
        package let display: String
        package let visibility: Visibility
        /// The last non-empty title koko saw; nil, encoded as `null`, before any.
        package let title: String?
        /// Nil, encoded as `null`, when the workspace has no placement for the window.
        package let placement: Placement?
        /// The zone's id for a zone placement, else nil, encoded as `null`.
        package let zone: Int?
        /// The zone's 1-based number in the workspace's layout, the number
        /// `zones[].number` gives it; nil, encoded as `null`, with no zone.
        package let zoneNumber: Int?
        /// The window is left alone: koko does not move it.
        package let leftAlone: Bool
        /// The CoreGraphics window id and the app's pid of the window's live
        /// binding. From the file they are the binding koko last saw, which a
        /// relaunch or a reboot makes stale.
        package let windowID: UInt32
        package let pid: Int32

        private enum CodingKeys: String, CodingKey {
            case key, app, bundleId, display, visibility, title, placement, zone, zoneNumber, leftAlone, windowID, pid
        }

        package func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(key, forKey: .key)
            try container.encode(app, forKey: .app)
            try container.encode(bundleId, forKey: .bundleId)
            try container.encode(display, forKey: .display)
            try container.encode(visibility, forKey: .visibility)
            try container.encode(title, forKey: .title)
            try container.encode(placement, forKey: .placement)
            try container.encode(zone, forKey: .zone)
            try container.encode(zoneNumber, forKey: .zoneNumber)
            try container.encode(leftAlone, forKey: .leftAlone)
            try container.encode(windowID, forKey: .windowID)
            try container.encode(pid, forKey: .pid)
        }
    }

    /// One zone, as fractions of the visible frame of the display showing
    /// its workspace, origin top-left.
    package struct Zone: Encodable, Equatable, Sendable {
        /// The key of the display showing the zone's workspace; nil, encoded
        /// as `null`, for a hidden workspace.
        package let display: String?
        package let id: Int
        /// The zone's 1-based position in layout order, the n of ⌃⌥⌘F-n.
        package let number: Int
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
            case display, id, number, x, y, width, height, accordion, apps
        }

        package func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(accordion, forKey: .accordion)
            try container.encode(apps, forKey: .apps)
            try container.encode(display, forKey: .display)
            try container.encode(id, forKey: .id)
            try container.encode(number, forKey: .number)
            try container.encode(x, forKey: .x)
            try container.encode(y, forKey: .y)
            try container.encode(width, forKey: .width)
            try container.encode(height, forKey: .height)
        }
    }

    /// One zone of a variant: a workspace zone without `id`, since zone ids
    /// are not selectors, and without `display`, since an inactive variant
    /// is shown nowhere.
    package struct VariantZone: Encodable, Equatable, Sendable {
        /// The zone's 1-based position in the variant's layout order.
        package let number: Int
        package let x: Double
        package let y: Double
        package let width: Double
        package let height: Double
        package let accordion: AccordionDirection?
        /// The bundle ids seated in the zone, in seat order.
        package let apps: [String]

        private enum CodingKeys: String, CodingKey {
            case number, x, y, width, height, accordion, apps
        }

        package func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(accordion, forKey: .accordion)
            try container.encode(apps, forKey: .apps)
            try container.encode(number, forKey: .number)
            try container.encode(x, forKey: .x)
            try container.encode(y, forKey: .y)
            try container.encode(width, forKey: .width)
            try container.encode(height, forKey: .height)
        }
    }

    /// One of a workspace's variants.
    package struct Variant: Encodable, Equatable, Sendable {
        /// True for the variant that arranges the workspace.
        package let active: Bool
        package let name: String
        /// The variant's 1-based position in the workspace's variants.
        package let number: Int
        /// The zones of the variant's layout for the current display
        /// configuration, in layout order; empty when it has none there.
        package let zones: [VariantZone]

        private enum CodingKeys: String, CodingKey {
            case active, name, number, zones
        }

        package func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(active, forKey: .active)
            try container.encode(name, forKey: .name)
            try container.encode(number, forKey: .number)
            try container.encode(zones, forKey: .zones)
        }
    }

    /// One waiting place of a workspace (apps-come-back spec, "Visibility").
    package struct Waiting: Encodable, Equatable, Sendable {
        /// The name macOS shows for the app; nil, encoded as `null`, when it cannot.
        package let app: String?
        package let bundleId: String
        /// The window's last non-empty title; nil, encoded as `null`, before any.
        package let title: String?

        private enum CodingKeys: String, CodingKey {
            case app, bundleId, title
        }

        package func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(app, forKey: .app)
            try container.encode(bundleId, forKey: .bundleId)
            try container.encode(title, forKey: .title)
        }
    }

    /// One workspace. `id`, `number` and `name` are independent values.
    package struct Workspace: Encodable, Equatable, Sendable {
        package let id: Int
        /// Nil for an unnumbered workspace, encoded as `null`.
        package let number: Int?
        /// The slot the workspace's number prefers in the active profile,
        /// connected or not; nil, encoded as `null`, for an unnumbered
        /// workspace, with no preference or with no active profile.
        package let preferredDisplay: String?
        package let name: String
        /// Ordered by member id, which is the order the windows joined.
        package let windows: [Window]
        /// The zones of the workspace's one layout for the current display
        /// configuration, in layout order.
        package let zones: [Zone]
        /// In the workspace's variant order.
        package let variants: [Variant]
        /// The waiting places whose owner is the workspace, ordered by member
        /// id; never a provisional place.
        package let waiting: [Waiting]

        private enum CodingKeys: String, CodingKey {
            case id, number, preferredDisplay, name, windows, zones, variants, waiting
        }

        package func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(id, forKey: .id)
            try container.encode(number, forKey: .number)
            try container.encode(preferredDisplay, forKey: .preferredDisplay)
            try container.encode(name, forKey: .name)
            try container.encode(windows, forKey: .windows)
            try container.encode(zones, forKey: .zones)
            try container.encode(variants, forKey: .variants)
            try container.encode(waiting, forKey: .waiting)
        }
    }

    /// The connected monitor combination and whether the active profile
    /// has a saved arrangement for it (`WorkspaceState.savedArrangement`).
    package struct Arrangement: Encodable, Equatable, Sendable {
        /// `WorkspaceState.combination`, such as `built-in,externo 01`.
        package let combination: String
        /// The active profile's name; nil, encoded as `null`, for none.
        package let profile: String?
        /// The active profile has a saved arrangement for `combination`;
        /// false with no active profile.
        package let saved: Bool

        package init(combination: String, profile: String?, saved: Bool) {
            self.combination = combination
            self.profile = profile
            self.saved = saved
        }

        private enum CodingKeys: String, CodingKey {
            case combination, profile, saved
        }

        package func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(combination, forKey: .combination)
            try container.encode(profile, forKey: .profile)
            try container.encode(saved, forKey: .saved)
        }
    }

    /// Where the model was built: in the running app, or from `state.json`.
    package enum Source: String, Encodable, Equatable, Sendable {
        case live, file
    }

    /// The read model's spelling of an Accessibility trust reading.
    package enum Trust: String, Encodable, Equatable, Sendable {
        case trusted, untrusted, revoked

        init(_ trust: AccessibilityTrust) {
            switch trust {
            case .trusted: self = .trusted
            case .untrusted: self = .untrusted
            case .revoked: self = .revoked
            }
        }
    }

    package static let currentSchemaVersion = 11

    package let schemaVersion: Int
    package let source: Source
    /// The live-only values, each nil, encoded as `null`, from the file:
    /// the Engine's revision token, its pid, its trust reading, and the key
    /// of the display a hotkey would act on, which koko never saves.
    package let revision: String?
    package let pid: Int32?
    package let trust: Trust?
    package let focusedDisplay: String?
    /// `state.isLaunched`: the first `launched` event gave koko its workspaces.
    package let ready: Bool
    /// The desk is in show all.
    package let showingAll: Bool
    /// Every connected display, the main display first, then the others by
    /// frame (x, then y), as the bar snapshot lists them; empty before the
    /// first launch.
    package let displays: [Display]
    /// In the state's order: by number, then creation.
    package let workspaces: [Workspace]
    /// A live value, nil, encoded as `null`, from the file, which knows
    /// neither the active profile nor which panel is built in; so it is not
    /// in the revision key either.
    package let arrangement: Arrangement?

    private enum CodingKeys: String, CodingKey {
        case schemaVersion, source, revision, pid, trust, focusedDisplay, ready, showingAll, displays, workspaces,
            arrangement
    }

    /// `appName` gives the name macOS shows for an app, or nil when it
    /// cannot. With no `live`, the model is the file's: `source` is
    /// `"file"` and every live-only value is nil. The focused display comes
    /// only with `live`, since a decoded state has no focus and its
    /// `targetDisplay` would silently be the main display.
    package init(state: WorkspaceState, appName: (BundleID) -> String?, live: ReadModelLiveInputs? = nil) {
        schemaVersion = Self.currentSchemaVersion
        source = live == nil ? .file : .live
        revision = live?.revision
        pid = live?.pid
        trust = live.map { Trust($0.trust) }
        focusedDisplay = live == nil ? nil : state.targetDisplay?.key
        ready = state.isLaunched
        showingAll = state.desk.view == .showingAll
        let slots = state.slots
        displays = state.displaysInReadingOrder.map {
            Display(
                id: $0.id.key, isMain: $0.isMain, frame: Frame($0.frame), visibleFrame: Frame($0.visibleFrame),
                activeWorkspace: state.desk.shown[$0.id]?.rawValue,
                activeWorkspaceNumber: state.shownWorkspace(on: $0.id)?.number, name: live?.displayNames[$0.id],
                slot: live == nil ? nil : slots[$0.id] ?? SlotRule.unclassified, uuid: $0.id.uuid)
        }
        arrangement =
            live == nil
            ? nil
            : Arrangement(
                combination: state.combination, profile: state.activeProfile,
                saved: state.savedArrangement != nil)
        let configuration = state.currentConfiguration
        workspaces = state.workspaces.map { workspace in
            let arrangement = workspace.arrangements[configuration]
            let members = workspace.members.values.sorted { $0.id.rawValue < $1.id.rawValue }
            let windows = members.compactMap { member -> Window? in
                guard let key = member.window, let window = state.windows[key] else { return nil }
                let placement: Window.Placement?
                let zone: ZoneID?
                switch arrangement?.placements[member.id] {
                case .zone(let id, _):
                    (placement, zone) = (.zone, id)
                case .free:
                    (placement, zone) = (.free, nil)
                case nil:
                    (placement, zone) = (nil, nil)
                }
                let zoneIndex = arrangement?.zoneLayout?.zones.firstIndex { $0.id == zone }
                return Window(
                    key: key.rawValue, app: appName(member.app), bundleId: member.app.rawValue,
                    display: window.display.key, visibility: Window.Visibility(window.visibility),
                    title: window.fingerprint.title, placement: placement, zone: zone?.rawValue,
                    zoneNumber: zoneIndex.map { $0 + 1 }, leftAlone: window.isLeftAlone,
                    windowID: window.binding.windowID, pid: window.binding.pid)
            }
            let shownOn = state.desk.shown.first { $0.value == workspace.id }?.key.key
            let zones = (arrangement?.zoneLayout?.zones ?? []).enumerated().map { index, zone in
                Zone(
                    display: shownOn, id: zone.id.rawValue, number: index + 1, x: zone.rect.x, y: zone.rect.y,
                    width: zone.rect.w, height: zone.rect.h, accordion: zone.accordion,
                    apps: (arrangement?.seats[zone.id] ?? []).map(\.rawValue))
            }
            let variants = workspace.variants.enumerated().map { index, variant in
                let arrangement = variant.arrangements[configuration]
                let zones = (arrangement?.zoneLayout?.zones ?? []).enumerated().map { number, zone in
                    VariantZone(
                        number: number + 1, x: zone.rect.x, y: zone.rect.y, width: zone.rect.w, height: zone.rect.h,
                        accordion: zone.accordion, apps: (arrangement?.seats[zone.id] ?? []).map(\.rawValue))
                }
                return Variant(
                    active: index == workspace.activeVariant, name: variant.name, number: index + 1, zones: zones)
            }
            let waiting = state.waitingPlaces
                .filter { $0.workspace == workspace.id && !$0.isProvisional }
                .sorted { $0.member.rawValue < $1.member.rawValue }
                .map { Waiting(app: appName($0.bundleID), bundleId: $0.bundleID.rawValue, title: $0.title) }
            return Workspace(
                id: workspace.id.rawValue, number: workspace.number,
                preferredDisplay: workspace.number.flatMap { state.preferredSlots[$0] }, name: workspace.name,
                windows: windows, zones: zones, variants: variants, waiting: waiting)
        }
    }

    /// What the Engine's revision compares: the file's read model of
    /// `state`, so no live-only value is in it, with every title of a
    /// window or a waiting place and every app name nil, and every window's
    /// binding zeroed, so neither a title change nor a native-tab swap that
    /// rebinds a window id moves the revision. It
    /// never looks up an app name, so building it on the Engine's loop stays
    /// cheap.
    package static func revisionKey(of state: WorkspaceState) -> ReadModel {
        var state = state
        for key in state.windows.keys {
            state.windows[key]?.fingerprint.title = nil
            state.windows[key]?.binding = LiveBinding(pid: 0, processStart: 0, windowID: 0)
        }
        for index in state.waitingPlaces.indices { state.waitingPlaces[index].title = nil }
        return ReadModel(state: state, appName: { _ in nil })
    }

    /// What a `revision_conflict` reply's `conflict.changed` lists: the parts
    /// of this revision key that differ from `earlier`, coarsely, with no
    /// title or name in them, so the list is safe to log. `"displays"`,
    /// `"showingAll"` and `"ready"` name those keys; `"workspaces"` a
    /// workspace created, deleted or moved in the order; for a workspace in
    /// both, `"workspace:id:<id>"` its number, name or preferred display, and
    /// that label with `.windows`, `.zones`, `.variants` or `.waiting` the
    /// list that changed. A workspace is named by its id, in the `id:<n>`
    /// selector form: its number may be missing or differ between the two
    /// keys.
    package func changedParts(since earlier: ReadModel) -> [String] {
        var parts: [String] = []
        if displays != earlier.displays { parts.append("displays") }
        if showingAll != earlier.showingAll { parts.append("showingAll") }
        if ready != earlier.ready { parts.append("ready") }
        if workspaces.map(\.id) != earlier.workspaces.map(\.id) { parts.append("workspaces") }
        for workspace in workspaces {
            guard let old = earlier.workspaces.first(where: { $0.id == workspace.id }) else { continue }
            let label = "workspace:id:\(workspace.id)"
            if (workspace.number, workspace.name, workspace.preferredDisplay)
                != (old.number, old.name, old.preferredDisplay)
            {
                parts.append(label)
            }
            if workspace.windows != old.windows { parts.append("\(label).windows") }
            if workspace.zones != old.zones { parts.append("\(label).zones") }
            if workspace.variants != old.variants { parts.append("\(label).variants") }
            if workspace.waiting != old.waiting { parts.append("\(label).waiting") }
        }
        return parts
    }

    package func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(schemaVersion, forKey: .schemaVersion)
        try container.encode(source, forKey: .source)
        try container.encode(revision, forKey: .revision)
        try container.encode(pid, forKey: .pid)
        try container.encode(trust, forKey: .trust)
        try container.encode(focusedDisplay, forKey: .focusedDisplay)
        try container.encode(ready, forKey: .ready)
        try container.encode(showingAll, forKey: .showingAll)
        try container.encode(displays, forKey: .displays)
        try container.encode(workspaces, forKey: .workspaces)
        try container.encode(arrangement, forKey: .arrangement)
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
