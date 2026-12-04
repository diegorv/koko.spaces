import Foundation
import KokoCore
import Testing

struct RuntimeStateCodecTests {
    private let main = Fixtures.mainDisplay
    private let side = Fixtures.sideDisplay

    /// Two workspaces with a member each, both placement kinds, two display
    /// configurations, one parked window, a vertical accordion zone, and
    /// Terminal seated in that zone.
    private var state: WorkspaceState {
        var state = WorkspaceState()
        state.bootSession = Fixtures.bootSession
        state.displays = [main, side]
        let laptopOnly = DisplayConfigurationID(displays: [main.id])
        let withSide = DisplayConfigurationID(displays: [main.id, side.id])
        let halves = ZoneLayout(zones: [
            Zone(id: ZoneID(rawValue: 1), rect: ZoneRect(0, 0, 0.5, 1)),
            Zone(id: ZoneID(rawValue: 2), rect: ZoneRect(0.5, 0, 0.5, 1), accordion: .vertical),
        ])
        let terminal = BundleID(rawValue: "com.apple.Terminal")
        let shownFrame = Frame(x: 40, y: 60, width: 800, height: 500)
        let parkedFrame = Frame(x: 600, y: 200, width: 700, height: 400)
        state.windows = [
            WindowKey(rawValue: 1): TrackedWindow(
                key: WindowKey(rawValue: 1), binding: LiveBinding(pid: 501, processStart: 5_010.25, windowID: 11),
                fingerprint: Fingerprint(app: terminal, title: "~"), display: main.id,
                visibility: .shown(frame: shownFrame), isLeftAlone: false),
            WindowKey(rawValue: 2): TrackedWindow(
                key: WindowKey(rawValue: 2), binding: LiveBinding(pid: 501, processStart: 5_010.25, windowID: 12),
                fingerprint: Fingerprint(app: terminal, title: nil), display: main.id,
                visibility: .parked(lastShown: parkedFrame), isLeftAlone: true),
        ]
        state.workspaces = [
            Workspace(
                id: WorkspaceID(rawValue: 1), number: 1, name: "Workspace 1",
                members: [
                    MemberID(rawValue: 1): Member(
                        id: MemberID(rawValue: 1), app: terminal, window: WindowKey(rawValue: 1))
                ],
                arrangements: [
                    laptopOnly: Arrangement(
                        zoneLayout: halves,
                        placements: [MemberID(rawValue: 1): .zone(id: ZoneID(rawValue: 2), display: main.id)],
                        seats: [ZoneID(rawValue: 2): [terminal]]),
                    withSide: Arrangement(
                        zoneLayout: halves,
                        placements: [MemberID(rawValue: 1): .free(frame: shownFrame, display: main.id)]),
                ],
                lastFocused: MemberID(rawValue: 1)),
            Workspace(
                id: WorkspaceID(rawValue: 2), number: 2, name: "Music",
                members: [
                    MemberID(rawValue: 2): Member(
                        id: MemberID(rawValue: 2), app: terminal, window: WindowKey(rawValue: 2))
                ],
                arrangements: [
                    withSide: Arrangement(
                        zoneLayout: halves,
                        placements: [MemberID(rawValue: 2): .free(frame: parkedFrame, display: main.id)])
                ]),
        ]
        state.desk = Desk(
            shown: [main.id: WorkspaceID(rawValue: 1)], previous: [main.id: WorkspaceID(rawValue: 2)],
            returning: [side.id: WorkspaceID(rawValue: 2)], view: .building, buildDisplay: main.id)
        state.nextIDs.nextWorkspace = 3
        state.nextIDs.nextMember = 3
        state.nextIDs.nextWindowKey = 3
        state.nextIDs.nextZone = 3
        return state
    }

    private func object(_ data: Data) throws -> [String: Any] {
        try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func data(_ object: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: object)
    }

    @Test func `a state with two workspaces, both placement kinds, two configurations and a parked window round-trips`()
        throws
    {
        let decoded = try RuntimeStateCodec.decode(RuntimeStateCodec.encode(state))

        #expect(decoded == state)
    }

    @Test func `the JSON has a top-level schema version, sorted keys and pretty printing`() throws {
        let data = try RuntimeStateCodec.encode(state)
        let text = try #require(String(data: data, encoding: .utf8))

        #expect(try object(data)["schemaVersion"] as? Int == RuntimeStateCodec.currentSchemaVersion)
        let keys = [
            "bootSession", "cleanShutdown", "desk", "displays", "nextIDs", "schemaVersion", "windows", "workspaces",
        ]
        let positions = try keys.map { key in
            try #require(text.range(of: "\n  \"\(key)\" : ")).lowerBound
        }
        #expect(positions == positions.sorted())
    }

    @Test func `every dictionary is a JSON object with string keys, and no _0 key appears`() throws {
        let data = try RuntimeStateCodec.encode(state)
        let text = try #require(String(data: data, encoding: .utf8))

        /// The name of every key whose value is a JSON array: a dictionary
        /// encoded as `[key, value, …]` would add its own name here.
        func arrayKeys(in value: Any, under key: String) -> Set<String> {
            if let array = value as? [Any] {
                return array.reduce([key]) { $0.union(arrayKeys(in: $1, under: key)) }
            }
            if let object = value as? [String: Any] {
                return object.reduce([]) { $0.union(arrayKeys(in: $1.value, under: $1.key)) }
            }
            return []
        }
        // "2" is the seated zone's list of apps, a value of the `seats` object;
        // `waitingPlaces` is a list, written even when empty.
        #expect(
            arrayKeys(in: try object(data), under: "")
                == ["workspaces", "displays", "variants", "zones", "2", "waitingPlaces"])
        #expect(!text.contains("\"_0\""))

        let root = try object(data)
        let windows = try #require(root["windows"] as? [String: Any])
        #expect(Set(windows.keys) == ["1", "2"])
        let workspaces = try #require(root["workspaces"] as? [[String: Any]])
        let variants = try #require(workspaces.first?["variants"] as? [[String: Any]])
        let arrangements = try #require(variants.first?["arrangements"] as? [String: Any])
        #expect(Set(arrangements.keys) == ["\(main.id.key)", "\(main.id.key),\(side.id.key)"])
        let laptopOnly = try #require(arrangements[main.id.key] as? [String: Any])
        let zoneLayout = try #require(laptopOnly["zoneLayout"] as? [String: Any])
        #expect((zoneLayout["zones"] as? [[String: Any]])?.count == 2)
        let placements = try #require(laptopOnly["placements"] as? [String: Any])
        let placement = try #require(placements["1"] as? [String: Any])
        let zone = try #require(placement["zone"] as? [String: Any])
        #expect(zone["id"] as? Int == 2)
    }

    @Test func `ids encode as plain values and enum cases with their labels`() throws {
        let root = try object(RuntimeStateCodec.encode(state))

        let windows = try #require(root["windows"] as? [String: Any])
        let parked = try #require(windows["2"] as? [String: Any])
        #expect(parked["key"] as? Int == 2)
        let visibility = try #require(parked["visibility"] as? [String: Any])
        let lastShown = try #require((visibility["parked"] as? [String: Any])?["lastShown"] as? [String: Any])
        #expect(lastShown["x"] as? Double == 600)
        let fingerprint = try #require(parked["fingerprint"] as? [String: Any])
        #expect(fingerprint["app"] as? String == "com.apple.Terminal")
        #expect(root["bootSession"] as? Int64 == Fixtures.bootSession.rawValue)
        let desk = try #require(root["desk"] as? [String: Any])
        #expect((desk["shown"] as? [String: Any])?[main.id.key] as? Int == 1)
        #expect(desk["view"] as? String == "building")
        let workspaces = try #require(root["workspaces"] as? [[String: Any]])
        #expect(workspaces.first?["closedAppPolicy"] as? String == "showMissing")
    }

    @Test func `the drag state and the eligibility decisions are not in the JSON`() throws {
        let root = try object(RuntimeStateCodec.encode(state))

        #expect(root["drag"] == nil)
        #expect(root["eligibility"] == nil)
    }

    @Test func `the focused window is not in the JSON and a decoded state has none`() throws {
        var focused = state
        focused.focusedWindow = WindowKey(rawValue: 1)
        let data = try RuntimeStateCodec.encode(focused)

        #expect(try object(data)["focusedWindow"] == nil)
        #expect(try RuntimeStateCodec.decode(data) == state)
    }

    @Test func `a change to the focused window alone is no runtime state change`() {
        var focused = state
        focused.focusedWindow = WindowKey(rawValue: 1)

        #expect(state.runtimeStateChange(to: focused) == .none)
        #expect(focused.runtimeStateChange(to: state) == .none)
    }

    @Test func `the closed focused window is not in the JSON, a decoded state has none, and recording it is no change`()
        throws
    {
        var closed = state
        closed.closedFocus = ClosedFocus(window: WindowKey(rawValue: 3), pid: 501, display: side.id)
        let data = try RuntimeStateCodec.encode(closed)

        #expect(try object(data)["closedFocus"] == nil)
        #expect(try RuntimeStateCodec.decode(data) == state)
        #expect(closed != state)
        #expect(state.runtimeStateChange(to: closed) == .none)
        #expect(closed.runtimeStateChange(to: state) == .none)
    }

    @Test func `restore bursts are not in the JSON, a decoded state has none, and a change to them alone is no change`()
        throws
    {
        var bursting = state
        bursting.restoreBursts = RestoreBursts(
            startedAt: [RestoreBursts.Key(pid: 701, processStart: 7_010): .seconds(1_000)],
            none: [RestoreBursts.Key(pid: 501, processStart: 5_010)])
        let data = try RuntimeStateCodec.encode(bursting)

        #expect(try object(data)["restoreBursts"] == nil)
        #expect(try RuntimeStateCodec.decode(data) == state)
        #expect(bursting != state)
        #expect(state.runtimeStateChange(to: bursting) == .none)
        #expect(bursting.runtimeStateChange(to: state) == .none)
    }

    @Test func `the focused display is not in the JSON and a decoded state has none`() throws {
        var focused = state
        focused.focusedDisplay = side.id
        let data = try RuntimeStateCodec.encode(focused)

        #expect(try object(data)["focusedDisplay"] == nil)
        #expect(try RuntimeStateCodec.decode(data) == state)
    }

    @Test func `a change to the focused display alone is no runtime state change`() {
        var focused = state
        focused.focusedDisplay = side.id
        var refocused = focused
        refocused.focusedDisplay = main.id

        #expect(state.runtimeStateChange(to: focused) == .none)
        #expect(focused.runtimeStateChange(to: refocused) == .none)
        #expect(focused.runtimeStateChange(to: state) == .none)
    }

    @Test func `the accordion padding is not in the JSON and a change to it alone is no runtime state change`() throws {
        var padded = state
        padded.accordionPadding = 20
        let data = try RuntimeStateCodec.encode(padded)

        #expect(try object(data)["accordionPadding"] == nil)
        #expect(try RuntimeStateCodec.decode(data).accordionPadding == AccordionPadding.defaultPoints)
        #expect(state.runtimeStateChange(to: padded) == .none)
    }

    /// `state` with a waiting place for member 7 and a provisional one for
    /// member 8, both of workspace 1, and their clock entries.
    private var stateWithPlaces: WorkspaceState {
        var state = state
        let terminal = BundleID(rawValue: "com.apple.Terminal")
        let frame = Frame(x: 40, y: 60, width: 800, height: 500)
        state.waitingPlaces = [
            WaitingPlace(
                member: MemberID(rawValue: 7), bundleID: terminal, workspace: WorkspaceID(rawValue: 1), pid: 501,
                processStart: 5_010.25, frame: frame, display: main.id, title: "~", isProvisional: false),
            WaitingPlace(
                member: MemberID(rawValue: 8), bundleID: terminal, workspace: WorkspaceID(rawValue: 1), pid: 501,
                processStart: 5_010.25, frame: frame, display: main.id, title: nil, isProvisional: true),
        ]
        state.placeClock = PlaceClock(
            validUntil: [MemberID(rawValue: 7): .seconds(600)], closedAt: [MemberID(rawValue: 8): .seconds(3)])
        return state
    }

    @Test func `a schema-6 file without waiting places decodes with none and keeps its workspaces`() throws {
        var root = try object(RuntimeStateCodec.encode(stateWithPlaces))
        #expect(root["schemaVersion"] as? Int == 6)
        root["waitingPlaces"] = nil

        let decoded = try RuntimeStateCodec.decode(data(root))

        #expect(decoded.waitingPlaces.isEmpty)
        #expect(decoded.workspaces == state.workspaces)
    }

    @Test func `a schema-6 file in the old shape, with a closed-app policy and null fingerprints, decodes`() throws {
        var root = try object(RuntimeStateCodec.encode(state))
        #expect(root["schemaVersion"] as? Int == 6)
        root["waitingPlaces"] = nil
        var workspaces = try #require(root["workspaces"] as? [[String: Any]])
        for index in workspaces.indices {
            workspaces[index]["closedAppPolicy"] = "forget"
            let members = try #require(workspaces[index]["members"] as? [String: [String: Any]])
            workspaces[index]["members"] = members.mapValues { $0.merging(["fingerprint": NSNull()]) { $1 } }
        }
        root["workspaces"] = workspaces

        let decoded = try RuntimeStateCodec.decode(data(root))

        #expect(decoded.workspaces.map(\.id) == state.workspaces.map(\.id))
        #expect(
            decoded.workspaces.map { $0.members.mapValues(\.app) }
                == state.workspaces.map { $0.members.mapValues(\.app) })
        #expect(
            decoded.workspaces.map { $0.members.mapValues(\.window) }
                == state.workspaces.map { $0.members.mapValues(\.window) })
        #expect(decoded.workspaces.map(\.variants) == state.workspaces.map(\.variants))
        #expect(decoded.waitingPlaces.isEmpty)
    }

    @Test func `every workspace writes the closed-app constant, and no member a fingerprint or a null key`()
        throws
    {
        var unnumbered = state
        unnumbered.workspaces[1].number = nil
        let root = try object(RuntimeStateCodec.encode(unnumbered))

        let workspaces = try #require(root["workspaces"] as? [[String: Any]])
        #expect(workspaces.count == 2)
        #expect(workspaces.allSatisfy { $0["closedAppPolicy"] as? String == "showMissing" })
        let members = try workspaces.flatMap { try #require($0["members"] as? [String: [String: Any]]).values }
        #expect(members.count == 2)
        #expect(members.allSatisfy { $0["fingerprint"] == nil })
        #expect(workspaces[0]["number"] as? Int == 1)
        #expect(workspaces[0]["lastFocused"] as? Int == 1)
        #expect(workspaces[1]["number"] == nil)
        #expect(workspaces[1]["lastFocused"] == nil)
    }

    @Test func `a malformed waiting place is dropped and the others are kept`() throws {
        var root = try object(RuntimeStateCodec.encode(stateWithPlaces))
        var places = try #require(root["waitingPlaces"] as? [[String: Any]])
        places.insert(["member": "seven", "pid": 501], at: 0)
        places[2]["isProvisional"] = nil
        root["waitingPlaces"] = places

        let decoded = try RuntimeStateCodec.decode(data(root))

        #expect(decoded.waitingPlaces == [stateWithPlaces.waitingPlaces[0]])
        #expect(decoded.workspaces == state.workspaces)
    }

    @Test func `waiting places are written with their flag, the clock is not, and a decoded state has an empty clock`()
        throws
    {
        let encoded = try RuntimeStateCodec.encode(stateWithPlaces)
        let root = try object(encoded)
        let places = try #require(root["waitingPlaces"] as? [[String: Any]])

        #expect(places.map { $0["isProvisional"] as? Bool } == [false, true])
        #expect(root["placeClock"] == nil)
        #expect(root["waitingPlaceSettings"] == nil)
        let decoded = try RuntimeStateCodec.decode(encoded)
        #expect(decoded.waitingPlaces == stateWithPlaces.waitingPlaces)
        #expect(decoded.placeClock == PlaceClock())
        #expect(try (object(RuntimeStateCodec.encode(state))["waitingPlaces"] as? [Any])?.isEmpty == true)
    }

    @Test func `a change to the place clock alone is no runtime state change, and an added place is`() {
        var reclocked = stateWithPlaces
        reclocked.placeClock = PlaceClock()
        var added = stateWithPlaces
        added.waitingPlaces.removeLast()

        #expect(stateWithPlaces.runtimeStateChange(to: reclocked) == .none)
        #expect(added.runtimeStateChange(to: stateWithPlaces) == .other)
    }

    @Test func `a bare-desktop click and the readings after it are no runtime state change`() {
        var clicked = state
        clicked.desktopClickDisplay = side.id
        var read = clicked
        read.desktopClickSawNoTrackedFront = true

        #expect(state.runtimeStateChange(to: clicked) == .none)
        #expect(clicked.runtimeStateChange(to: read) == .none)
        #expect(read.runtimeStateChange(to: state) == .none)
    }

    @Test
    func `a parked window's reported top-left round-trips, and a state saved before it was kept loads without one`()
        throws
    {
        var withPosition = state
        withPosition.windows[WindowKey(rawValue: 2)]?.parkedTopLeft = CGPoint(x: 1511, y: 941)
        #expect(try RuntimeStateCodec.decode(RuntimeStateCodec.encode(withPosition)) == withPosition)

        var root = try object(RuntimeStateCodec.encode(withPosition))
        var windows = try #require(root["windows"] as? [String: Any])
        var parked = try #require(windows["2"] as? [String: Any])
        #expect(parked["parkedTopLeft"] != nil)
        parked["parkedTopLeft"] = nil
        windows["2"] = parked
        root["windows"] = windows

        #expect(try RuntimeStateCodec.decode(data(root)) == state)
    }

    @Test func `an unknown extra field is ignored`() throws {
        var root = try object(RuntimeStateCodec.encode(state))
        root["comesInALaterMVP"] = ["anything": true]
        var workspaces = try #require(root["workspaces"] as? [[String: Any]])
        workspaces[0]["colour"] = "teal"
        root["workspaces"] = workspaces

        #expect(try RuntimeStateCodec.decode(data(root)) == state)
    }

    @Test func `a missing optional field decodes to its default`() throws {
        var root = try object(RuntimeStateCodec.encode(state))
        var desk = try #require(root["desk"] as? [String: Any])
        desk["previous"] = nil
        root["desk"] = desk
        var workspaces = try #require(root["workspaces"] as? [[String: Any]])
        workspaces[0]["lastFocused"] = nil
        root["workspaces"] = workspaces

        let decoded = try RuntimeStateCodec.decode(data(root))

        #expect(decoded.desk.previous == [:])
        #expect(decoded.workspaces.first?.lastFocused == nil)
        #expect(decoded.workspaces.first?.name == "Workspace 1")
    }

    @Test(arguments: [0, 1, 2, 3, 4, 5, 7, 99])
    func `a schema version other than the current one, with no migration to it, is undecodable`(version: Int) throws {
        var root = try object(RuntimeStateCodec.encode(state))
        root["schemaVersion"] = version

        #expect(throws: RuntimeStateError.unsupportedSchemaVersion(version)) {
            try RuntimeStateCodec.decode(data(root))
        }
    }

    /// A state as MVP 02 wrote it: schema 1, with one active and one
    /// previous workspace on the desk.
    private func version1File() throws -> Data {
        var root = try object(RuntimeStateCodec.encode(state))
        root["schemaVersion"] = 1
        root["desk"] = ["active": 1, "previous": 2, "view": "building"]
        return try data(root)
    }

    @Test func `a schema 1 file, an MVP 02 state, is undecodable`() throws {
        #expect(throws: RuntimeStateError.unsupportedSchemaVersion(1)) {
            try RuntimeStateCodec.decode(version1File())
        }
    }

    /// A state as MVP 03 Issue 12 to daily-workflow-gaps Issue 06 wrote it:
    /// schema 3, with one set of arrangements per workspace and no variants.
    private func version3Object() throws -> [String: Any] {
        var root = try object(RuntimeStateCodec.encode(state))
        root["schemaVersion"] = 3
        var workspaces = try #require(root["workspaces"] as? [[String: Any]])
        for index in workspaces.indices {
            let variants = try #require(workspaces[index]["variants"] as? [[String: Any]])
            workspaces[index]["arrangements"] = variants.first?["arrangements"]
            workspaces[index]["variants"] = nil
            workspaces[index]["activeVariant"] = nil
        }
        root["workspaces"] = workspaces
        return root
    }

    /// A state as MVP 03 Issues 02 to 11 wrote it: schema 2, with a zone
    /// layout per display in each arrangement.
    private func version2File() throws -> Data {
        var root = try version3Object()
        root["schemaVersion"] = 2
        var workspaces = try #require(root["workspaces"] as? [[String: Any]])
        for index in workspaces.indices {
            var arrangements = try #require(workspaces[index]["arrangements"] as? [String: [String: Any]])
            for (configuration, var arrangement) in arrangements {
                let layout = try #require(arrangement["zoneLayout"])
                arrangement["zoneLayout"] = nil
                arrangement["zoneLayouts"] = [main.id.key: layout]
                arrangements[configuration] = arrangement
            }
            workspaces[index]["arrangements"] = arrangements
        }
        root["workspaces"] = workspaces
        return try data(root)
    }

    @Test func `a schema 2 file, an Issue 02 to 11 state, is undecodable`() throws {
        #expect(throws: RuntimeStateError.unsupportedSchemaVersion(2)) {
            try RuntimeStateCodec.decode(version2File())
        }
    }

    @Test func `a schema 3 file, with arrangements and no variants, is undecodable`() throws {
        #expect(throws: RuntimeStateError.unsupportedSchemaVersion(3)) {
            try RuntimeStateCodec.decode(data(version3Object()))
        }
    }

    @Test func `a schema 4 file, from before accordion zones, is undecodable`() throws {
        var root = try object(RuntimeStateCodec.encode(state))
        root["schemaVersion"] = 4

        #expect(throws: RuntimeStateError.unsupportedSchemaVersion(4)) {
            try RuntimeStateCodec.decode(data(root))
        }
    }

    @Test func `this build writes schema 6, and a schema 5 file, from before seats, is undecodable`() throws {
        #expect(RuntimeStateCodec.currentSchemaVersion == 6)
        #expect(try object(RuntimeStateCodec.encode(state))["schemaVersion"] as? Int == 6)
        var root = try object(RuntimeStateCodec.encode(state))
        root["schemaVersion"] = 5

        #expect(throws: RuntimeStateError.unsupportedSchemaVersion(5)) {
            try RuntimeStateCodec.decode(data(root))
        }
    }

    @Test func `a remembered placement round-trips, and an arrangement written without one remembers nothing`() throws {
        var remembering = state
        remembering.workspaces[0].arrangements[DisplayConfigurationID(displays: [main.id])]?
            .remembered[MemberID(rawValue: 9)] = .zone(id: ZoneID(rawValue: 1), display: main.id)
        #expect(try RuntimeStateCodec.decode(RuntimeStateCodec.encode(remembering)) == remembering)

        var root = try object(RuntimeStateCodec.encode(state))
        var workspaces = try #require(root["workspaces"] as? [[String: Any]])
        var variants = try #require(workspaces[0]["variants"] as? [[String: Any]])
        var arrangements = try #require(variants[0]["arrangements"] as? [String: [String: Any]])
        for key in arrangements.keys { arrangements[key]?["remembered"] = nil }
        variants[0]["arrangements"] = arrangements
        workspaces[0]["variants"] = variants
        root["workspaces"] = workspaces

        #expect(try RuntimeStateCodec.decode(data(root)) == state)
    }

    @Test func `seats are written as zone id to bundle ids, an empty object when nothing is seated`() throws {
        let root = try object(RuntimeStateCodec.encode(state))
        let workspaces = try #require(root["workspaces"] as? [[String: Any]])
        func arrangements(_ index: Int) throws -> [String: Any] {
            let variants = try #require(workspaces[index]["variants"] as? [[String: Any]])
            return try #require(variants.first?["arrangements"] as? [String: Any])
        }
        let laptopOnly = try #require(try arrangements(0)[main.id.key] as? [String: Any])
        #expect(laptopOnly["seats"] as? [String: [String]] == ["2": ["com.apple.Terminal"]])
        let withSide = try #require(try arrangements(1)["\(main.id.key),\(side.id.key)"] as? [String: Any])
        #expect(withSide["seats"] as? [String: [String]] == [:])
        #expect(try RuntimeStateCodec.decode(RuntimeStateCodec.encode(state)) == state)
    }

    @Test func `an accordion zone writes its direction and an ordinary zone has no accordion key`() throws {
        let data = try RuntimeStateCodec.encode(state)
        let workspaces = try #require(try object(data)["workspaces"] as? [[String: Any]])
        let variants = try #require(workspaces.first?["variants"] as? [[String: Any]])
        let arrangements = try #require(variants.first?["arrangements"] as? [String: [String: Any]])
        let layout = try #require(arrangements.values.first?["zoneLayout"] as? [String: Any])
        let zones = try #require(layout["zones"] as? [[String: Any]])

        #expect(zones.count == 2)
        #expect(zones[0].keys.sorted() == ["id", "rect"])
        #expect(zones[1]["accordion"] as? String == "vertical")
        let decoded = try RuntimeStateCodec.decode(data)
        #expect(
            decoded.workspaces[0].arrangements.values.allSatisfy {
                $0.zoneLayout?.zones.map(\.accordion) == [nil, .vertical]
            })
    }

    @Test func `a state with two variants and the second one active round-trips, with no arrangements key`() throws {
        var state = state
        var stacked = Variant(name: "stacked", arrangements: state.workspaces[0].arrangements)
        stacked.arrangements[DisplayConfigurationID(displays: [main.id])]?.zoneLayout = ZoneLayout(zones: [
            Zone(id: ZoneID(rawValue: 3), rect: ZoneRect(0, 0, 1, 1))
        ])
        stacked.arrangements[DisplayConfigurationID(displays: [main.id])]?.placements[MemberID(rawValue: 1)] = .zone(
            id: ZoneID(rawValue: 3), display: main.id)
        state.workspaces[0].variants.append(stacked)
        state.workspaces[0].activeVariant = 1
        state.nextIDs.nextZone = 4

        let data = try RuntimeStateCodec.encode(state)
        let workspaces = try #require(try object(data)["workspaces"] as? [[String: Any]])

        #expect(try RuntimeStateCodec.decode(data) == state)
        #expect(workspaces.allSatisfy { $0["arrangements"] == nil })
        #expect(workspaces.map { $0["activeVariant"] as? Int } == [1, 0])
        let variants = try #require(workspaces.first?["variants"] as? [[String: Any]])
        #expect(variants.map { $0["name"] as? String } == ["Variant 1", "stacked"])
    }

    @Test func `a schema 6 state round-trips with one zone layout per arrangement`() throws {
        let data = try RuntimeStateCodec.encode(state)
        let workspaces = try #require(try object(data)["workspaces"] as? [[String: Any]])
        let arrangements = try workspaces.flatMap { workspace in
            try #require(workspace["variants"] as? [[String: Any]]).flatMap { variant in
                try #require(variant["arrangements"] as? [String: [String: Any]]).values
            }
        }

        #expect(try RuntimeStateCodec.decode(data) == state)
        #expect(arrangements.count == 3)
        for arrangement in arrangements {
            #expect(arrangement["zoneLayouts"] == nil)
            let layout = try #require(arrangement["zoneLayout"] as? [String: Any])
            #expect((layout["zones"] as? [[String: Any]])?.compactMap { $0["id"] as? Int } == [1, 2])
        }
    }

    @Test func `a schema 2 desk round-trips with shown, previous and returning keyed by display id`() throws {
        let data = try RuntimeStateCodec.encode(state)
        let desk = try #require(try object(data)["desk"] as? [String: Any])

        #expect(try RuntimeStateCodec.decode(data) == state)
        #expect(desk["shown"] as? [String: Int] == ["\(main.id.uuid)#0": 1])
        #expect(desk["previous"] as? [String: Int] == ["\(main.id.uuid)#0": 2])
        #expect(desk["returning"] as? [String: Int] == ["\(side.id.uuid)#0": 2])
    }

    @Test(arguments: [DeskView.normal, .building, .showingAll])
    func `a schema 2 file round-trips in every view`(view: DeskView) throws {
        var state = state
        state.desk.view = view

        #expect(try RuntimeStateCodec.decode(RuntimeStateCodec.encode(state)) == state)
    }

    @Test func `a schema 2 desk with no previous or returning decodes them as empty maps`() throws {
        var root = try object(RuntimeStateCodec.encode(state))
        var desk = try #require(root["desk"] as? [String: Any])
        desk["previous"] = nil
        desk["returning"] = nil
        root["desk"] = desk

        let decoded = try RuntimeStateCodec.decode(data(root))

        #expect(
            decoded.desk == Desk(shown: [main.id: WorkspaceID(rawValue: 1)], view: .building, buildDisplay: main.id))
    }

    @Test func `the held workspaces round-trip keyed by display id and a desk without them decodes none`() throws {
        var state = state
        state.desk.held = [main.id: WorkspaceID(rawValue: 1)]
        let data = try RuntimeStateCodec.encode(state)
        var root = try object(data)
        var desk = try #require(root["desk"] as? [String: Any])

        #expect(try RuntimeStateCodec.decode(data) == state)
        #expect(desk["held"] as? [String: Int] == ["\(main.id.uuid)#0": 1])

        desk["held"] = nil
        root["desk"] = desk
        #expect(try RuntimeStateCodec.decode(self.data(root)).desk.held == [:])
    }

    @Test
    func
        `the saved arrangements round-trip, with the variant each workspace had, and a file without them decodes none`()
        throws
    {
        var state = state
        let layout = ZoneLayout(zones: [Zone(id: ZoneID(rawValue: 1), rect: ZoneRect(0, 0, 1, 1))])
        state.savedArrangements = [
            "trabalho": [
                "built-in,externo 01": SavedArrangement(
                    shown: ["built-in": WorkspaceID(rawValue: 1)], displays: ["built-in": main.id],
                    workspaces: [
                        SavedWorkspace(
                            id: WorkspaceID(rawValue: 1), name: "Workspace 1", variant: 1, variantName: "Stacked",
                            arrangement: Arrangement(
                                zoneLayout: layout,
                                placements: [MemberID(rawValue: 1): .zone(id: ZoneID(rawValue: 1), display: main.id)]))
                    ])
            ]
        ]
        let data = try RuntimeStateCodec.encode(state)
        var root = try object(data)

        #expect(try RuntimeStateCodec.decode(data) == state)
        #expect(root["savedArrangements"] != nil)

        root["savedArrangements"] = nil
        var without = state
        without.savedArrangements = [:]
        #expect(try RuntimeStateCodec.decode(self.data(root)) == without)
    }

    @Test
    func `a saved arrangement keeps its save time as an ISO 8601 UTC string, and one written without it has none`()
        throws
    {
        var state = state
        state.savedArrangements = [
            "trabalho": [
                "built-in": SavedArrangement(
                    shown: ["built-in": WorkspaceID(rawValue: 1)], displays: ["built-in": main.id], workspaces: [],
                    savedAt: Fixtures.savedAt)
            ]
        ]
        let data = try RuntimeStateCodec.encode(state)
        var root = try object(data)
        var saved = try #require((root["savedArrangements"] as? [String: [String: [String: Any]]]))

        #expect(try RuntimeStateCodec.decode(data) == state)
        #expect(saved["trabalho"]?["built-in"]?["savedAt"] as? String == "2026-11-28T23:20:05Z")
        #expect(root["schemaVersion"] as? Int == RuntimeStateCodec.currentSchemaVersion)
        #expect(RuntimeStateCodec.currentSchemaVersion == 6)

        saved["trabalho"]?["built-in"]?["savedAt"] = nil
        root["savedArrangements"] = saved
        var without = state
        without.savedArrangements["trabalho"]?["built-in"]?.savedAt = nil
        #expect(try RuntimeStateCodec.decode(self.data(root)) == without)
    }

    @Test func `the build display round-trips as a display id and a desk without one decodes with none`() throws {
        let encoded = try RuntimeStateCodec.encode(state)
        var root = try object(encoded)
        var desk = try #require(root["desk"] as? [String: Any])
        let buildDisplay = try #require(desk["buildDisplay"] as? [String: Any])

        #expect(try RuntimeStateCodec.decode(encoded).desk.buildDisplay == main.id)
        #expect(buildDisplay["uuid"] as? String == main.id.uuid)
        #expect(buildDisplay["index"] as? Int == 0)

        desk["buildDisplay"] = nil
        root["desk"] = desk
        let decoded = try RuntimeStateCodec.decode(data(root))

        #expect(decoded.desk.buildDisplay == nil)
        #expect(decoded.desk.view == .building)
    }

    @Test(arguments: [(DeskView.normal, "normal"), (.building, "building"), (.showingAll, "showingAll")])
    func `the desk view still encodes as its raw value`(view: DeskView, raw: String) throws {
        var state = state
        state.desk.view = view

        let desk = try #require(try object(RuntimeStateCodec.encode(state))["desk"] as? [String: Any])

        #expect(desk["view"] as? String == raw)
    }

    @Test func `content that is not a runtime state is undecodable`() {
        #expect(throws: (any Error).self) { try RuntimeStateCodec.decode(Data("not json".utf8)) }
        #expect(throws: (any Error).self) { try RuntimeStateCodec.decode(Data("{\"schemaVersion\": 1}".utf8)) }
    }

    /// Version 1 calls a workspace's name `title`; version 2 renames it to
    /// `name`; version 3 adds the clean-shutdown flag, set only when every
    /// workspace has a `name`, so it depends on the step before it.
    private let migrations: [RuntimeStateCodec.Migration] = [
        { object in
            var object = object
            let workspaces = object["workspaces"] as? [[String: Any]] ?? []
            object["workspaces"] = workspaces.map { workspace in
                var workspace = workspace
                workspace["name"] = workspace["title"]
                workspace["title"] = nil
                return workspace
            }
            return object
        },
        { object in
            var object = object
            let workspaces = object["workspaces"] as? [[String: Any]] ?? []
            object["cleanShutdown"] = workspaces.allSatisfy { $0["name"] is String }
            return object
        },
    ]

    @Test func `an older file goes through each migration step in order before it is decoded`() throws {
        var root = try object(RuntimeStateCodec.encode(state))
        root["schemaVersion"] = 1
        var workspaces = try #require(root["workspaces"] as? [[String: Any]])
        for index in workspaces.indices {
            workspaces[index]["title"] = workspaces[index]["name"]
            workspaces[index]["name"] = nil
        }
        root["workspaces"] = workspaces

        let decoded = try RuntimeStateCodec.decode(data(root), migrations: migrations)

        #expect(decoded.workspaces.map(\.name) == ["Workspace 1", "Music"])
        #expect(decoded.cleanShutdown)
        #expect(decoded.schemaVersion == 3)
    }

    @Test func `a file at a later version goes only through the steps after it`() throws {
        var root = try object(RuntimeStateCodec.encode(state))
        root["schemaVersion"] = 2

        let decoded = try RuntimeStateCodec.decode(data(root), migrations: migrations)

        #expect(decoded.workspaces.map(\.name) == ["Workspace 1", "Music"])
        #expect(decoded.cleanShutdown)
        #expect(decoded.schemaVersion == 3)
    }
}
