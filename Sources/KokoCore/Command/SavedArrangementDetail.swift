import Foundation

extension CommandReply {
    /// `koko arrangement show`'s answer, one saved arrangement in full:
    /// `{"combination", "profile", "savedAt", "shown", "workspaces"}`.
    /// Workspaces and members are named as they are now, and what was
    /// deleted since is `null`. Every key is always written: a missing value
    /// is `null`.
    package struct SavedArrangementDetail: Equatable, Sendable, Codable {
        package let combination: String
        package let profile: String
        /// The time of the save, written as `koko log` prints it
        /// (`2026-11-28T23:20:05Z`); nil for a save from before saves were stamped.
        package let savedAt: Date?
        /// By slot, the workspace that slot shows; nil for one deleted since.
        package let shown: [String: ShownWorkspace?]
        /// One per saved workspace, in the saved order.
        package let workspaces: [Workspace]

        /// A workspace a slot shows, by its id and its number and name now.
        package struct ShownWorkspace: Equatable, Sendable, Codable {
            package let id: Int
            package let number: Int?
            package let name: String

            package init(id: Int, number: Int?, name: String) {
                self.id = id
                self.number = number
                self.name = name
            }

            private enum CodingKeys: String, CodingKey {
                case id, number, name
            }

            package func encode(to encoder: any Encoder) throws {
                var container = encoder.container(keyedBy: CodingKeys.self)
                try container.encode(id, forKey: .id)
                try container.encode(number, forKey: .number)
                try container.encode(name, forKey: .name)
            }
        }

        /// One saved workspace: its number and name now (`number` nil and
        /// the saved name for one deleted since), the variant that was
        /// active at the save by its number from 1 and its name, and that
        /// variant's zones and placements.
        package struct Workspace: Equatable, Sendable, Codable {
            package let id: Int
            package let number: Int?
            package let name: String
            package let variant: Int
            package let variantName: String
            /// In layout order.
            package let zones: [Zone]
            /// One per placed member, by member id, the order they joined.
            package let windows: [Window]

            package init(
                id: Int, number: Int?, name: String, variant: Int, variantName: String, zones: [Zone],
                windows: [Window]
            ) {
                self.id = id
                self.number = number
                self.name = name
                self.variant = variant
                self.variantName = variantName
                self.zones = zones
                self.windows = windows
            }

            private enum CodingKeys: String, CodingKey {
                case id, number, name, variant, variantName, zones, windows
            }

            package func encode(to encoder: any Encoder) throws {
                var container = encoder.container(keyedBy: CodingKeys.self)
                try container.encode(id, forKey: .id)
                try container.encode(number, forKey: .number)
                try container.encode(name, forKey: .name)
                try container.encode(variant, forKey: .variant)
                try container.encode(variantName, forKey: .variantName)
                try container.encode(zones, forKey: .zones)
                try container.encode(windows, forKey: .windows)
            }
        }

        /// A zone with the keys of a `koko state` variant zone: its 1-based
        /// number in layout order, its rect as fractions of the visible
        /// frame, its accordion and its seated apps.
        package struct Zone: Equatable, Sendable, Codable {
            package let number: Int
            package let x: Double
            package let y: Double
            package let width: Double
            package let height: Double
            package let accordion: AccordionDirection?
            package let apps: [String]

            package init(
                number: Int, x: Double, y: Double, width: Double, height: Double, accordion: AccordionDirection?,
                apps: [String]
            ) {
                self.number = number
                self.x = x
                self.y = y
                self.width = width
                self.height = height
                self.accordion = accordion
                self.apps = apps
            }

            private enum CodingKeys: String, CodingKey {
                case number, x, y, width, height, accordion, apps
            }

            package func encode(to encoder: any Encoder) throws {
                var container = encoder.container(keyedBy: CodingKeys.self)
                try container.encode(number, forKey: .number)
                try container.encode(x, forKey: .x)
                try container.encode(y, forKey: .y)
                try container.encode(width, forKey: .width)
                try container.encode(height, forKey: .height)
                try container.encode(accordion, forKey: .accordion)
                try container.encode(apps, forKey: .apps)
            }
        }

        /// One saved placement. `app`, `bundleId`, `title` and `key` name the
        /// member as it is now, all nil for a member gone since; `key` and
        /// `title` are nil too while the member has no tracked window.
        package struct Window: Equatable, Sendable, Codable {
            package enum Placement: String, Equatable, Sendable, Codable {
                case zone, free
            }

            package let app: String?
            package let bundleId: String?
            package let title: String?
            package let key: Int?
            package let placement: Placement
            /// The zone's number in the saved layout, for a zone placement.
            package let zoneNumber: Int?
            /// The saved frame in points, for a free placement.
            package let frame: Frame?
            /// For a zone placement, the slot that showed the workspace at the
            /// save, nil when none did: a zone placement's display is where
            /// the zone was set, not where the workspace was shown. For a
            /// free one, the slot of the display the placement names, nil
            /// when the save names no slot for that display.
            package let slot: String?

            package init(
                app: String?, bundleId: String?, title: String?, key: Int?, placement: Placement, zoneNumber: Int?,
                frame: Frame?, slot: String?
            ) {
                self.app = app
                self.bundleId = bundleId
                self.title = title
                self.key = key
                self.placement = placement
                self.zoneNumber = zoneNumber
                self.frame = frame
                self.slot = slot
            }

            private enum CodingKeys: String, CodingKey {
                case app, bundleId, title, key, placement, zoneNumber, frame, slot
            }

            package func encode(to encoder: any Encoder) throws {
                var container = encoder.container(keyedBy: CodingKeys.self)
                try container.encode(app, forKey: .app)
                try container.encode(bundleId, forKey: .bundleId)
                try container.encode(title, forKey: .title)
                try container.encode(key, forKey: .key)
                try container.encode(placement, forKey: .placement)
                try container.encode(zoneNumber, forKey: .zoneNumber)
                try container.encode(frame, forKey: .frame)
                try container.encode(slot, forKey: .slot)
            }
        }

        package init(
            combination: String, profile: String, savedAt: Date?, shown: [String: ShownWorkspace?],
            workspaces: [Workspace]
        ) {
            self.combination = combination
            self.profile = profile
            self.savedAt = savedAt
            self.shown = shown
            self.workspaces = workspaces
        }

        /// `saved`, what `profile` saved for `combination`, named by `state`
        /// as it is now; `appName` gives the name macOS shows for an app.
        package init(
            _ saved: SavedArrangement, profile: String, combination: String, in state: WorkspaceState,
            appName: (BundleID) -> String?
        ) {
            let byID = Dictionary(state.workspaces.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            let slotOf = Dictionary(saved.displays.map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
            self.init(
                combination: combination, profile: profile, savedAt: saved.savedAt,
                shown: saved.shown.mapValues { id in
                    byID[id].map { ShownWorkspace(id: id.rawValue, number: $0.number, name: $0.name) }
                },
                workspaces: saved.workspaces.map { entry in
                    let now = byID[entry.id]
                    let shownBy = saved.shown.first { $0.value == entry.id }?.key
                    let arrangement = entry.arrangement
                    let layout = arrangement.zoneLayout?.zones ?? []
                    let zones = layout.enumerated().map { index, zone in
                        Zone(
                            number: index + 1, x: zone.rect.x, y: zone.rect.y, width: zone.rect.w,
                            height: zone.rect.h, accordion: zone.accordion,
                            apps: (arrangement.seats[zone.id] ?? []).map(\.rawValue))
                    }
                    let windows = arrangement.placements.sorted { $0.key.rawValue < $1.key.rawValue }.map {
                        member, placement in
                        let current = now?.members[member]
                        let window = current?.window
                        let title = window.flatMap { state.windows[$0]?.fingerprint.title }
                        switch placement {
                        case .zone(let zone, _):
                            return Window(
                                app: current.flatMap { appName($0.app) }, bundleId: current?.app.rawValue,
                                title: title, key: window?.rawValue, placement: .zone,
                                zoneNumber: layout.firstIndex { $0.id == zone }.map { $0 + 1 }, frame: nil,
                                slot: shownBy)
                        case .free(let frame, let display):
                            return Window(
                                app: current.flatMap { appName($0.app) }, bundleId: current?.app.rawValue,
                                title: title, key: window?.rawValue, placement: .free, zoneNumber: nil,
                                frame: frame, slot: slotOf[display])
                        }
                    }
                    return Workspace(
                        id: entry.id.rawValue, number: now?.number, name: now?.name ?? entry.name,
                        variant: entry.variant + 1, variantName: entry.variantName, zones: zones, windows: windows)
                })
        }

        private enum CodingKeys: String, CodingKey {
            case combination, profile, savedAt, shown, workspaces
        }

        package init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            combination = try container.decode(String.self, forKey: .combination)
            profile = try container.decode(String.self, forKey: .profile)
            savedAt = try container.decodeIfPresent(String.self, forKey: .savedAt).map {
                try Date($0, strategy: .iso8601)
            }
            shown = try container.decode([String: ShownWorkspace?].self, forKey: .shown)
            workspaces = try container.decode([Workspace].self, forKey: .workspaces)
        }

        package func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(combination, forKey: .combination)
            try container.encode(profile, forKey: .profile)
            try container.encode(savedAt?.formatted(.iso8601), forKey: .savedAt)
            try container.encode(shown, forKey: .shown)
            try container.encode(workspaces, forKey: .workspaces)
        }
    }
}
