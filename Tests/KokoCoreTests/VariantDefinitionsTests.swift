import KokoCore
import Testing

/// The settings.json copy of the variants: `variantDefinitions`, which koko
/// writes, and `adoptVariantDefinitions`, which reads them back at launch.
struct VariantDefinitionsTests {
    private let main = Fixtures.mainDisplay.id
    private let halves = [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)]
    private let full = [ZoneRect(0, 0, 1, 1)]
    private let wide = [ZoneRect(0, 0, 0.6, 1), ZoneRect(0.6, 0, 0.4, 1)]
    private let thirds = [
        ZoneRect(0, 0, 1.0 / 3, 1), ZoneRect(1.0 / 3, 0, 1.0 / 3, 1), ZoneRect(2.0 / 3, 0, 1.0 / 3, 1),
    ]
    private let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    private let terminal12 = LiveBinding(pid: 501, processStart: 5_010, windowID: 12)
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let vimFrame = Frame(x: 800, y: 200, width: 600, height: 500)
    /// The seats `desk()` leaves, as koko writes them: Terminal in the right
    /// half of "side by side", where window 12 was put last, and in the one
    /// zone of "stacked".
    private let sideBySideSeats = [VariantSeat(zone: 2, apps: [BundleID(rawValue: "com.apple.Terminal")])]
    private let stackedSeats = [VariantSeat(zone: 1, apps: [BundleID(rawValue: "com.apple.Terminal")])]

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }
    private func member(_ rawValue: Int) -> MemberID { MemberID(rawValue: rawValue) }

    private var apps: [ObservedApp] {
        [Fixtures.app(pid: 501, windows: [Fixtures.window(11, terminalFrame), Fixtures.window(12, vimFrame)])]
    }

    private func template(_ name: String) throws -> Template {
        try #require(BuiltInTemplates.all.first { $0.name == name })
    }

    /// Workspace 1 on the main display with Terminal's windows 11 (key and
    /// member 1) in the left half and 12 (key and member 2) in the right half
    /// of "side by side" (Halves), then "stacked" (Full) added and active.
    private func desk() throws -> WorkspaceState {
        var state = Fixtures.launchedState(apps: apps)
        for event: Event in [
            .activated(pid: 501, focusedWindow: 11), .putFrontWindowInZone(1, seats: true),
            .activated(pid: 501, focusedWindow: 12), .putFrontWindowInZone(2, seats: true), .setBuildMode(true),
            .renameVariant(0, to: "side by side", on: main), .addVariant(named: "stacked", on: main),
            .chooseTemplate(try template("Full"), on: main), .setBuildMode(false),
        ] {
            _ = state.handle(event)
        }
        expectInvariantsHold(state)
        return state
    }

    /// `state` read back by a relaunch in the same boot on `displays`, with
    /// `variants` from settings.json.
    private func relaunched(
        _ state: WorkspaceState, variants: [Int: [VariantDefinition]],
        displays: [Display] = [Fixtures.mainDisplay]
    ) -> (
        state: WorkspaceState, effects: [Effect]
    ) {
        var relaunched = WorkspaceState()
        let effects = relaunched.handle(
            .launched(
                persisted: state,
                observation: Fixtures.observation(
                    displays: displays,
                    apps: [
                        Fixtures.app(
                            pid: 501,
                            windows: [
                                Fixtures.window(11, frame(of: 1, in: state)),
                                Fixtures.window(12, frame(of: 2, in: state)),
                            ])
                    ]), bootSession: Fixtures.bootSession, variants: variants))
        return (relaunched, effects)
    }

    private func frame(of rawValue: Int, in state: WorkspaceState) -> Frame {
        guard case .shown(let frame)? = state.windows[key(rawValue)]?.visibility else { return terminalFrame }
        return frame
    }

    private func rects(_ variant: Variant, _ configuration: DisplayConfigurationID) -> [ZoneRect]? {
        variant.arrangements[configuration]?.zoneLayout?.zones.map(\.rect)
    }

    // MARK: variantDefinitions

    @Test func `the definitions list each numbered workspace's variants in order, with the current zones`() throws {
        var state = try desk()
        state.workspaces.append(
            Workspace(
                id: state.nextIDs.mintWorkspaceID(), number: nil, name: "Workspace 10",
                arrangements: [state.currentConfiguration: Arrangement(zoneLayout: nil, placements: [:])]))
        state.workspaces[0].variants.append(
            Variant(
                name: "free", arrangements: [state.currentConfiguration: Arrangement(zoneLayout: nil, placements: [:])])
        )
        state.workspaces[0].variants[0].arrangements[DisplayConfigurationID(rawValue: "elsewhere")] = Arrangement(
            zoneLayout: ZoneLayout(zones: [Zone(id: ZoneID(rawValue: 90), rect: ZoneRect(0, 0, 0.3, 1))]),
            placements: [:])

        #expect(
            state.variantDefinitions == [
                1: [
                    VariantDefinition(name: "side by side", zones: halves, seats: sideBySideSeats),
                    VariantDefinition(name: "stacked", zones: full, seats: stackedSeats),
                    VariantDefinition(name: "free", zones: []),
                ]
            ])
        #expect(WorkspaceState().variantDefinitions == [:])
    }

    @Test func `the definitions list a variant's accordion marks by zone number`() throws {
        var state = try desk()
        let configuration = state.currentConfiguration
        state.workspaces[0].variants[0].arrangements[configuration]?.zoneLayout?.zones[1].accordion = .vertical

        #expect(
            state.variantDefinitions[1]?.map(\.accordions) == [[TemplateAccordion(zone: 2, direction: .vertical)], []])
    }

    @Test func `the definitions list each variant's seats by zone number, in the current configuration`() throws {
        var state = try desk()
        let elsewhere = DisplayConfigurationID(rawValue: "elsewhere")
        var other = try #require(state.workspaces[0].variants[0].arrangements[state.currentConfiguration])
        other.seats = [:]
        state.workspaces[0].variants[0].arrangements[elsewhere] = other

        #expect(state.variantDefinitions[1]?.map(\.seats) == [sideBySideSeats, stackedSeats])
    }

    // MARK: adoptVariantDefinitions on a relaunch

    @Test func `a variant matched by name, ignoring case, keeps its placements and takes the entry's name`() throws {
        let before = try desk()

        let (state, _) = relaunched(
            before,
            variants: [
                1: [
                    VariantDefinition(name: "SIDE BY SIDE", zones: halves, seats: sideBySideSeats),
                    VariantDefinition(name: "Stacked", zones: full, seats: stackedSeats),
                ]
            ])

        expectInvariantsHold(state)
        let workspace = try #require(state.workspaces.first)
        #expect(workspace.variants.map(\.name) == ["SIDE BY SIDE", "Stacked"])
        #expect(workspace.variants[0].arrangements == before.workspaces[0].variants[0].arrangements)
        #expect(workspace.variants[1].arrangements == before.workspaces[0].variants[1].arrangements)
        #expect(workspace.activeVariant == 0)
    }

    @Test func `a hand-edited mark is applied to that variant, its members keeping their zones`() throws {
        let before = try desk()

        let (state, _) = relaunched(
            before,
            variants: [
                1: [
                    VariantDefinition(
                        name: "side by side", zones: halves,
                        accordions: [TemplateAccordion(zone: 1, direction: .horizontal)], seats: sideBySideSeats),
                    VariantDefinition(name: "stacked", zones: full, seats: stackedSeats),
                ]
            ])

        expectInvariantsHold(state)
        let variant = try #require(state.workspaces.first?.variants.first)
        let layout = try #require(variant.arrangements[state.currentConfiguration]?.zoneLayout)
        #expect(layout.zones.map(\.rect) == halves)
        #expect(layout.zones.map(\.accordion) == [.horizontal, nil])
        #expect(
            variant.arrangements[state.currentConfiguration]?.placements[member(1)]
                == .zone(id: layout.zones[0].id, display: main))
        #expect(state.workspaces.first?.variants[1] == before.workspaces[0].variants[1])
    }

    @Test
    func `hand-edited seats replace the variant's seats in every configuration, zone n being its n-th zone`() throws {
        var before = try desk()
        let elsewhere = DisplayConfigurationID(rawValue: "elsewhere")
        before.workspaces[0].variants[0].arrangements[elsewhere] = Arrangement(
            zoneLayout: ZoneLayout(zones: [Zone(id: ZoneID(rawValue: 90), rect: ZoneRect(0, 0, 1, 1))]),
            placements: [:])
        expectInvariantsHold(before)
        let chrome = BundleID(rawValue: "com.google.Chrome")
        let notes = BundleID(rawValue: "com.apple.Notes")

        let (state, _) = relaunched(
            before,
            variants: [
                1: [
                    VariantDefinition(
                        name: "side by side", zones: halves,
                        seats: [VariantSeat(zone: 2, apps: [chrome]), VariantSeat(zone: 1, apps: [notes])]),
                    VariantDefinition(name: "stacked", zones: full, seats: stackedSeats),
                ]
            ])

        expectInvariantsHold(state)
        let variant = try #require(state.workspaces.first?.variants.first)
        let zones = try #require(variant.arrangements[state.currentConfiguration]?.zoneLayout).zones
        #expect(
            variant.arrangements[state.currentConfiguration]?.seats == [zones[1].id: [chrome], zones[0].id: [notes]])
        #expect(variant.arrangements[elsewhere]?.seats == [ZoneID(rawValue: 90): [notes]])
        #expect(state.workspaces.first?.variants[1] == before.workspaces[0].variants[1])
    }

    @Test func `hand-edited zones replace the variant's layout in every configuration, by the overlap rule`() throws {
        var before = try desk()
        let elsewhere = DisplayConfigurationID(rawValue: "elsewhere")
        before.workspaces[0].variants[0].arrangements[elsewhere] =
            before.workspaces[0].variants[0].arrangements[before.currentConfiguration]
        expectInvariantsHold(before)

        let (state, effects) = relaunched(
            before,
            variants: [
                1: [
                    VariantDefinition(name: "side by side", zones: thirds),
                    VariantDefinition(name: "stacked", zones: full),
                ]
            ])

        expectInvariantsHold(state)
        let variant = try #require(state.workspaces.first?.variants.first)
        #expect(rects(variant, state.currentConfiguration) == thirds)
        #expect(rects(variant, elsewhere) == thirds)
        let zones = try #require(variant.arrangements[state.currentConfiguration]?.zoneLayout).zones
        // Left half → the first third; right half → the last third.
        #expect(
            variant.arrangements[state.currentConfiguration]?.placements[member(1)]
                == .zone(id: zones[0].id, display: main))
        #expect(
            variant.arrangements[state.currentConfiguration]?.placements[member(2)]
                == .zone(id: zones[2].id, display: main))
        let visible = Fixtures.mainDisplay.visibleFrame.rect
        #expect(
            effects.prefix(2) == [
                .restore(
                    window: key(1), binding: terminal11,
                    frame: Frame(ZoneGeometry.frame(for: thirds[0].fraction, in: visible))),
                .restore(
                    window: key(2), binding: terminal12,
                    frame: Frame(ZoneGeometry.frame(for: thirds[2].fraction, in: visible))),
            ])
    }

    @Test func `a new definition is added with no placements, and its members are placed when it is activated`() throws
    {
        let before = try desk()

        var (state, _) = relaunched(
            before,
            variants: [
                1: [
                    VariantDefinition(name: "side by side", zones: halves),
                    VariantDefinition(name: "stacked", zones: full),
                    VariantDefinition(name: "wide", zones: wide),
                ]
            ])

        expectInvariantsHold(state)
        let added = try #require(state.workspaces.first?.variants.last)
        #expect(added.name == "wide")
        #expect(added.arrangements[state.currentConfiguration]?.placements == [:])
        #expect(rects(added, state.currentConfiguration) == wide)

        _ = state.handle(.cycleVariant)
        _ = state.handle(.cycleVariant)

        expectInvariantsHold(state)
        let zones = try #require(state.workspaces[0].arrangements[state.currentConfiguration]?.zoneLayout).zones
        #expect(
            state.workspaces[0].arrangements[state.currentConfiguration]?.placements[member(1)]
                == .zone(id: zones[0].id, display: main))
    }

    @Test
    func
        `a variant missing from the entry is removed, and the active one's placements map into the first, spread over its zones`()
        throws
    {
        let before = try desk()

        let (state, effects) = relaunched(before, variants: [1: [VariantDefinition(name: "wide", zones: wide)]])

        expectInvariantsHold(state)
        let workspace = try #require(state.workspaces.first)
        #expect(workspace.variants.map(\.name) == ["wide"])
        let zones = try #require(workspace.arrangements[state.currentConfiguration]?.zoneLayout).zones
        // Both were in the one Full zone of "stacked": member 1 takes the wide zone, which overlaps it most, and member 2 the next empty zone.
        #expect(
            workspace.arrangements[state.currentConfiguration]?.placements[member(1)]
                == .zone(id: zones[0].id, display: main))
        #expect(
            workspace.arrangements[state.currentConfiguration]?.placements[member(2)]
                == .zone(id: zones[1].id, display: main))
        let visible = Fixtures.mainDisplay.visibleFrame.rect
        #expect(
            effects.contains(
                .restore(
                    window: key(2), binding: terminal12,
                    frame: Frame(ZoneGeometry.frame(for: wide[1].fraction, in: visible))
                )))
    }

    @Test
    func
        `after a display change while quit, a removed active variant still maps into the first, spread over its zones`()
        throws
    {
        let before = try desk()

        let (state, _) = relaunched(
            before, variants: [1: [VariantDefinition(name: "wide", zones: wide)]],
            displays: [Fixtures.mainDisplay, Fixtures.sideDisplay])

        expectInvariantsHold(state)
        #expect(state.currentConfiguration != before.currentConfiguration)
        let workspace = try #require(state.workspaces.first)
        #expect(workspace.variants.map(\.name) == ["wide"])
        let arrangement = try #require(workspace.arrangements[state.currentConfiguration])
        let zones = try #require(arrangement.zoneLayout).zones
        #expect(arrangement.placements[member(1)] == .zone(id: zones[0].id, display: main))
        #expect(arrangement.placements[member(2)] == .zone(id: zones[1].id, display: main))
    }

    @Test func `a variant added by hand with no seats spreads the windows over its zones when it is activated`() throws
    {
        let before = try desk()
        var (state, _) = relaunched(
            before,
            variants: [
                1: [
                    VariantDefinition(name: "side by side", zones: halves, seats: sideBySideSeats),
                    VariantDefinition(name: "stacked", zones: full, seats: stackedSeats),
                    VariantDefinition(name: "thirds", zones: thirds),
                ]
            ])

        _ = state.handle(.cycleVariant)
        let effects = state.handle(.cycleVariant)

        expectInvariantsHold(state)
        let workspace = try #require(state.workspaces.first)
        #expect(workspace.variants[workspace.activeVariant].name == "thirds")
        let arrangement = try #require(workspace.arrangements[state.currentConfiguration])
        let zones = try #require(arrangement.zoneLayout).zones
        #expect(arrangement.placements[member(1)] == .zone(id: zones[0].id, display: main))
        #expect(arrangement.placements[member(2)] == .zone(id: zones[1].id, display: main))
        let visible = Fixtures.mainDisplay.visibleFrame.rect
        #expect(
            effects == [
                .restore(
                    window: key(1), binding: terminal11,
                    frame: Frame(ZoneGeometry.frame(for: zones[0].rect.fraction, in: visible))),
                .restore(
                    window: key(2), binding: terminal12,
                    frame: Frame(ZoneGeometry.frame(for: zones[1].rect.fraction, in: visible))),
            ])
    }

    @Test func `blank, repeated, tenth and out-of-square definitions are dropped`() throws {
        let before = try desk()
        let many = (1...10).map { VariantDefinition(name: "v\($0)", zones: full) }

        let (state, _) = relaunched(
            before,
            variants: [
                1: [
                    VariantDefinition(name: "  ", zones: full),
                    VariantDefinition(name: " side by side ", zones: halves),
                    VariantDefinition(name: "SIDE by side", zones: full),
                    VariantDefinition(name: "wide", zones: [ZoneRect(0, 0, 1.2, 1)]),
                    VariantDefinition(name: "flat", zones: [ZoneRect(0, 0, 1, 0)]),
                    VariantDefinition(name: "left", zones: [ZoneRect(-0.1, 0, 0.5, 1)]),
                ] + many
            ])

        expectInvariantsHold(state)
        #expect(state.workspaces[0].variants.map(\.name) == ["side by side"] + (1...8).map { "v\($0)" })
    }

    @Test func `an entry left with no definition is ignored`() throws {
        let before = try desk()

        let (state, _) = relaunched(before, variants: [1: [VariantDefinition(name: " ", zones: full)]])

        #expect(state.workspaces[0].variants.map(\.name) == ["side by side", "stacked"])
    }

    @Test(arguments: [0, 2, 10])
    func `a key outside 1 to 9, or with no workspace of that number, is ignored`(number: Int) throws {
        let before = try desk()

        let (state, _) = relaunched(before, variants: [number: [VariantDefinition(name: "wide", zones: wide)]])

        expectInvariantsHold(state)
        #expect(state.workspaces[0].variants.map(\.name) == ["side by side", "stacked"])
        #expect(state.variantDefinitions.keys.sorted() == [1])
    }

    @Test func `a workspace with no entry keeps its variants`() throws {
        let before = try desk()

        let (state, _) = relaunched(before, variants: [:])

        #expect(state.workspaces[0].variants.map(\.name) == ["side by side", "stacked"])
        #expect(state.workspaces[0].activeVariant == 0)
    }

    @Test func `a workspace whose saved variants are empty adopts the entry instead of trapping`() throws {
        var before = Fixtures.launchedState()
        before.workspaces[0].variants = []
        var state = WorkspaceState()

        _ = state.handle(
            .launched(
                persisted: before, observation: Fixtures.observation(apps: []), bootSession: Fixtures.bootSession,
                variants: [1: [VariantDefinition(name: "wide", zones: wide)]]))

        expectInvariantsHold(state)
        let workspace = try #require(state.workspaces.first)
        #expect(workspace.variants.map(\.name) == ["wide"])
        #expect(workspace.activeVariant == 0)
        #expect(rects(workspace.variants[0], state.currentConfiguration) == wide)
    }

    // MARK: On a first launch

    @Test func `on a first launch workspace 1 takes the entry "1"`() throws {
        var state = WorkspaceState()
        _ = state.handle(
            .launched(
                persisted: nil, observation: Fixtures.observation(apps: apps), bootSession: Fixtures.bootSession,
                variants: [
                    1: [
                        VariantDefinition(name: "stacked", zones: full),
                        VariantDefinition(name: "Variant 1", zones: thirds),
                    ]
                ]))

        expectInvariantsHold(state)
        let workspace = try #require(state.workspaces.first)
        #expect(workspace.variants.map(\.name) == ["stacked", "Variant 1"])
        #expect(workspace.activeVariant == 0)
        #expect(rects(workspace.variants[0], state.currentConfiguration) == full)
        #expect(rects(workspace.variants[1], state.currentConfiguration) == thirds)
        #expect(
            workspace.arrangements[state.currentConfiguration]?.placements[member(1)]
                == .free(frame: terminalFrame, display: main))
    }
}
