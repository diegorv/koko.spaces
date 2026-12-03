import KokoCore
import Testing

struct InvariantTests {
    private let key = WindowKey(rawValue: 1)
    private let member = MemberID(rawValue: 1)
    private let frame = Frame(x: 100, y: 100, width: 800, height: 600)

    /// Workspace 1 holding one shown Terminal window with a free placement, on
    /// the main display alone: every invariant holds.
    private var stateWithOneWindow: WorkspaceState {
        var state = Fixtures.launchedState()
        state.windows[key] = TrackedWindow(
            key: key, binding: LiveBinding(pid: 501, processStart: 1_000, windowID: 42),
            fingerprint: Fingerprint(app: terminal, title: "zsh"), display: Fixtures.mainDisplay.id,
            visibility: .shown(frame: frame), isLeftAlone: false)
        state.workspaces[0].members[member] = Member(id: member, app: terminal, window: key)
        state.workspaces[0].arrangements[state.currentConfiguration]?.placements[member] =
            .free(frame: frame, display: Fixtures.mainDisplay.id)
        return state
    }

    private let terminal = BundleID(rawValue: "com.apple.Terminal")

    private func secondWorkspace(in state: WorkspaceState, number: Int?) -> Workspace {
        Workspace(
            id: WorkspaceID(rawValue: 2), number: number, name: "Workspace 2",
            arrangements: [state.currentConfiguration: Arrangement(zoneLayout: nil, placements: [:])])
    }

    @Test func `a workspace holding one shown window breaks no invariant`() {
        #expect(stateWithOneWindow.invariantViolations() == [])
    }

    @Test func `a left-alone window breaks no invariant whether it is shown or parked`() {
        var state = stateWithOneWindow
        state.windows[key]?.isLeftAlone = true
        #expect(state.invariantViolations() == [])
        state.windows[key]?.visibility = .parked(lastShown: frame)
        #expect(state.invariantViolations() == [])
    }

    @Test func `the checker reports a shown, previous or returning workspace that does not exist`() {
        let main = Fixtures.mainDisplay.id
        let missing = WorkspaceID(rawValue: 99)
        var state = stateWithOneWindow
        state.desk.shown[main] = missing
        #expect(state.invariantViolations().map(\.invariant).contains(.deskRefersToExistingWorkspaces))

        state = stateWithOneWindow
        state.desk.previous[main] = missing
        #expect(state.invariantViolations().map(\.invariant) == [.deskRefersToExistingWorkspaces])

        state = stateWithOneWindow
        state.desk.returning[Fixtures.sideDisplay.id] = missing
        #expect(state.invariantViolations().map(\.invariant) == [.deskRefersToExistingWorkspaces])
    }

    @Test func `the checker reports a desk whose main display shows nothing`() {
        var state = Fixtures.launchedState(displays: [Fixtures.mainDisplay, Fixtures.sideDisplay])
        state.desk.shown = [Fixtures.sideDisplay.id: state.workspaces[0].id]

        #expect(state.invariantViolations().map(\.invariant) == [.deskRefersToExistingWorkspaces])
    }

    @Test func `the checker reports two displays showing the same workspace`() {
        var state = Fixtures.launchedState(displays: [Fixtures.mainDisplay, Fixtures.sideDisplay])
        state.desk.shown[Fixtures.sideDisplay.id] = state.workspaces[0].id

        #expect(state.invariantViolations().map(\.invariant) == [.noWorkspaceShownTwice])
    }

    @Test func `the checker reports a connected display without a shown workspace`() {
        var state = Fixtures.launchedState(displays: [Fixtures.mainDisplay, Fixtures.sideDisplay])
        state.desk.shown[Fixtures.sideDisplay.id] = nil

        #expect(state.invariantViolations().map(\.invariant) == [.deskRefersToExistingWorkspaces])
    }

    @Test func `the checker reports a returning workspace keyed by a connected display`() {
        var state = Fixtures.launchedState(displays: [Fixtures.mainDisplay, Fixtures.sideDisplay])
        state.desk.returning[Fixtures.sideDisplay.id] = state.workspaces[0].id

        #expect(state.invariantViolations().map(\.invariant) == [.deskRefersToExistingWorkspaces])
    }

    /// The side display is gone with Workspace 2 as its returning one,
    /// and the main display shows it.
    private func mainShowingTheSideDisplaysWorkspace() -> WorkspaceState {
        var state = stateWithOneWindow
        state.workspaces.append(secondWorkspace(in: state, number: 2))
        state.desk.previous[Fixtures.mainDisplay.id] = state.workspaces[0].id
        state.desk.shown[Fixtures.mainDisplay.id] = WorkspaceID(rawValue: 2)
        state.windows[key]?.visibility = .parked(lastShown: frame)
        state.desk.returning[Fixtures.sideDisplay.id] = WorkspaceID(rawValue: 2)
        return state
    }

    @Test func `a display holding the gone display's returning workspace it shows breaks no invariant`() {
        var state = mainShowingTheSideDisplaysWorkspace()
        state.desk.held[Fixtures.mainDisplay.id] = WorkspaceID(rawValue: 2)

        #expect(state.invariantViolations() == [])
    }

    @Test(arguments: ["gone display", "not shown there", "not returning"])
    func
        `the checker reports a held workspace that a connected display does not show as a gone display's returning one`(
            case: String
        )
    {
        var state = mainShowingTheSideDisplaysWorkspace()
        switch `case` {
        case "gone display": state.desk.held[Fixtures.sideDisplay.id] = WorkspaceID(rawValue: 2)
        case "not shown there": state.desk.held[Fixtures.mainDisplay.id] = state.workspaces[0].id
        default:
            state.desk.returning = [:]
            state.desk.held[Fixtures.mainDisplay.id] = WorkspaceID(rawValue: 2)
        }

        #expect(state.invariantViolations().map(\.invariant) == [.deskRefersToExistingWorkspaces])
    }

    @Test func `a build display on a connected display while building breaks no invariant`() {
        var state = Fixtures.launchedState(displays: [Fixtures.mainDisplay, Fixtures.sideDisplay])
        state.desk.view = .building
        state.desk.buildDisplay = Fixtures.sideDisplay.id

        #expect(state.invariantViolations() == [])
    }

    @Test(arguments: [DeskView.normal, .showingAll])
    func `the checker reports a build display set outside build mode`(view: DeskView) {
        var state = stateWithOneWindow
        state.desk.view = view
        state.desk.buildDisplay = Fixtures.mainDisplay.id

        #expect(state.invariantViolations().map(\.invariant) == [.buildDisplayWhileBuilding])
    }

    @Test func `the checker reports build mode without a build display`() {
        var state = stateWithOneWindow
        state.desk.view = .building

        #expect(state.invariantViolations().map(\.invariant) == [.buildDisplayWhileBuilding])
    }

    @Test func `the checker reports a build display that is not connected`() {
        var state = stateWithOneWindow
        state.desk.view = .building
        state.desk.buildDisplay = Fixtures.sideDisplay.id

        #expect(state.invariantViolations().map(\.invariant) == [.buildDisplayWhileBuilding])
    }

    /// Workspace 2, shown on the side display, holding one shown window
    /// there with a free placement: every invariant holds.
    private var stateWithOneSideWindow: WorkspaceState {
        var state = Fixtures.launchedState(displays: [Fixtures.mainDisplay, Fixtures.sideDisplay])
        let sideFrame = Frame(x: 2_000, y: 100, width: 800, height: 600)
        state.windows[key] = TrackedWindow(
            key: key, binding: LiveBinding(pid: 501, processStart: 1_000, windowID: 42),
            fingerprint: Fingerprint(app: terminal, title: "zsh"), display: Fixtures.sideDisplay.id,
            visibility: .shown(frame: sideFrame), isLeftAlone: false)
        state.workspaces[1].members[member] = Member(id: member, app: terminal, window: key)
        state.workspaces[1].arrangements[state.currentConfiguration]?.placements[member] =
            .free(frame: sideFrame, display: Fixtures.sideDisplay.id)
        return state
    }

    @Test func `a shown member of the workspace shown on the side display breaks no invariant`() {
        #expect(stateWithOneSideWindow.invariantViolations() == [])
    }

    @Test func `the checker reports a parked member of the workspace shown on the side display`() {
        var state = stateWithOneSideWindow
        state.windows[key]?.visibility = .parked(lastShown: Frame(x: 2_000, y: 100, width: 800, height: 600))

        #expect(state.invariantViolations().map(\.invariant) == [.deskShowsTheActiveWorkspace])
    }

    @Test func `the checker reports a shown window whose display is not the one showing its workspace`() {
        var state = stateWithOneSideWindow
        state.windows[key]?.display = Fixtures.mainDisplay.id

        #expect(state.invariantViolations().map(\.invariant) == [.deskShowsTheActiveWorkspace])
    }

    @Test func `while a desk re-assert is pending the checker leaves a window out of place alone`() {
        var state = stateWithOneSideWindow
        state.windows[key]?.visibility = .parked(lastShown: Frame(x: 2_000, y: 100, width: 800, height: 600))
        state.isDeskReassertPending = true

        #expect(state.invariantViolations() == [])
    }

    @Test func `the checker reports a window that is a member of two workspaces`() {
        var state = stateWithOneWindow
        var other = secondWorkspace(in: state, number: 2)
        let otherMember = MemberID(rawValue: 2)
        other.members[otherMember] = Member(id: otherMember, app: terminal, window: key)
        other.arrangements[state.currentConfiguration]?.placements[otherMember] =
            .free(frame: frame, display: Fixtures.mainDisplay.id)
        state.workspaces.append(other)

        #expect(state.invariantViolations().map(\.invariant) == [.everyWindowInExactlyOneWorkspace])
    }

    @Test func `the checker reports a member whose window is not tracked`() {
        var state = stateWithOneWindow
        let stray = MemberID(rawValue: 2)
        state.workspaces[0].members[stray] = Member(
            id: stray, app: terminal, window: WindowKey(rawValue: 7))
        state.workspaces[0].arrangements[state.currentConfiguration]?.placements[stray] =
            .free(frame: frame, display: Fixtures.mainDisplay.id)

        #expect(state.invariantViolations().map(\.invariant) == [.everyWindowInExactlyOneWorkspace])
    }

    @Test func `the checker reports a member without a placement for the current display configuration`() {
        var state = stateWithOneWindow
        state.workspaces[0].arrangements[state.currentConfiguration]?.placements = [:]

        #expect(state.invariantViolations().map(\.invariant) == [.everyMemberPlaced])
    }

    @Test func `the checker reports a parked member of the active workspace`() {
        var state = stateWithOneWindow
        state.windows[key]?.visibility = .parked(lastShown: frame)

        #expect(state.invariantViolations().map(\.invariant) == [.deskShowsTheActiveWorkspace])
    }

    @Test func `the checker reports a shown window of another workspace`() {
        var state = stateWithOneWindow
        var other = secondWorkspace(in: state, number: 2)
        other.members[member] = state.workspaces[0].members[member]
        other.arrangements[state.currentConfiguration]?.placements[member] =
            .free(frame: frame, display: Fixtures.mainDisplay.id)
        state.workspaces[0].members = [:]
        state.workspaces[0].forgetPlacements(of: member)
        state.workspaces.append(other)

        #expect(state.invariantViolations().map(\.invariant) == [.deskShowsTheActiveWorkspace])
    }

    @Test func `after a quit a shown window of another workspace breaks no invariant`() {
        var state = stateWithOneWindow
        var other = secondWorkspace(in: state, number: 2)
        other.members[member] = state.workspaces[0].members[member]
        other.arrangements[state.currentConfiguration]?.placements[member] =
            .free(frame: frame, display: Fixtures.mainDisplay.id)
        state.workspaces[0].members = [:]
        state.workspaces[0].forgetPlacements(of: member)
        state.workspaces.append(other)
        state.cleanShutdown = true

        #expect(state.invariantViolations() == [])
    }

    @Test func `the checker reports a parked window during show all`() {
        var state = stateWithOneWindow
        state.desk.view = .showingAll
        state.windows[key]?.visibility = .parked(lastShown: frame)

        #expect(state.invariantViolations().map(\.invariant) == [.showAllParksNothing])
    }

    @Test func `the checker reports a free placement on no display`() {
        var state = stateWithOneWindow
        state.workspaces[0].arrangements[state.currentConfiguration]?.placements[member] =
            .free(frame: Frame(x: 9_000, y: 9_000, width: 800, height: 600), display: Fixtures.mainDisplay.id)

        #expect(state.invariantViolations().map(\.invariant) == [.framesOnAKnownDisplay])
    }

    @Test func `the checker reports a last shown frame on no display`() {
        var state = stateWithOneWindow
        state.windows[key]?.isLeftAlone = true
        state.windows[key]?.visibility = .parked(lastShown: Frame(x: -5_000, y: 0, width: 800, height: 600))

        #expect(state.invariantViolations().map(\.invariant) == [.framesOnAKnownDisplay])
    }

    @Test(arguments: [(1, 1), (2, 10), (2, 0)])
    func `the checker reports a repeated or out-of-range workspace number`(first: Int, second: Int) {
        var state = stateWithOneWindow
        state.workspaces[0].number = first
        state.workspaces.append(secondWorkspace(in: state, number: second))

        #expect(state.invariantViolations().map(\.invariant) == [.numbersUniqueAndInRange])
    }

    @Test(arguments: [0, 10])
    func `the checker reports a workspace with no variant or more than nine`(count: Int) {
        var state = stateWithOneWindow
        let variant = state.workspaces[0].variants[0]
        state.workspaces[0].variants = (0..<count).map {
            Variant(name: "Variant \($0 + 1)", arrangements: variant.arrangements)
        }

        #expect(Set(state.invariantViolations().map(\.invariant)) == [.variantsWellFormed])
    }

    @Test(arguments: [-1, 2])
    func `the checker reports an active variant out of range`(index: Int) {
        var state = stateWithOneWindow
        state.workspaces[0].variants.append(Variant(name: "stacked", arrangements: state.workspaces[0].arrangements))
        state.workspaces[0].activeVariant = 1
        #expect(state.invariantViolations() == [])
        state.workspaces[0].activeVariant = index

        #expect(state.invariantViolations().map(\.invariant) == [.variantsWellFormed])
    }

    @Test(arguments: ["", "  ", " stacked", "Stacked", "VARIANT 1"])
    func `the checker reports a blank, untrimmed or repeated variant name, ignoring case`(name: String) {
        var state = stateWithOneWindow
        state.workspaces[0].variants.append(Variant(name: "stacked", arrangements: state.workspaces[0].arrangements))
        state.workspaces[0].variants.append(Variant(name: name, arrangements: state.workspaces[0].arrangements))

        #expect(state.invariantViolations().map(\.invariant) == [.variantsWellFormed])
    }

    @Test func `the checker reports a variant that places a member the workspace does not have`() {
        var state = stateWithOneWindow
        var stacked = Variant(name: "stacked", arrangements: state.workspaces[0].arrangements)
        stacked.arrangements[DisplayConfigurationID(rawValue: "elsewhere")] = Arrangement(
            zoneLayout: nil, placements: [MemberID(rawValue: 7): .free(frame: frame, display: Fixtures.mainDisplay.id)])
        state.workspaces[0].variants.append(stacked)

        #expect(state.invariantViolations().map(\.invariant) == [.variantsWellFormed])
    }

    /// Kept apart from the placements, a member that left by a crossing is
    /// no placement: invariant 11 stays strict for current members.
    @Test func `a variant that remembers a member the workspace no longer has breaks no invariant`() {
        var state = stateWithOneWindow
        let crossed = MemberID(rawValue: 7)
        let crossedKey = WindowKey(rawValue: 2)
        let crossedFrame = Frame(x: 200, y: 200, width: 600, height: 400)
        state.windows[crossedKey] = TrackedWindow(
            key: crossedKey, binding: LiveBinding(pid: 501, processStart: 1_000, windowID: 43),
            fingerprint: Fingerprint(app: terminal, title: "vim"), display: Fixtures.mainDisplay.id,
            visibility: .parked(lastShown: crossedFrame), isLeftAlone: false)
        var other = secondWorkspace(in: state, number: 2)
        other.members[crossed] = Member(id: crossed, app: terminal, window: crossedKey)
        other.arrangements[state.currentConfiguration]?.placements[crossed] =
            .free(frame: crossedFrame, display: Fixtures.mainDisplay.id)
        state.workspaces.append(other)
        var stacked = Variant(name: "stacked", arrangements: state.workspaces[0].arrangements)
        stacked.arrangements[state.currentConfiguration]?.remembered[crossed] =
            .free(frame: frame, display: Fixtures.mainDisplay.id)
        state.workspaces[0].variants.append(stacked)

        #expect(state.invariantViolations() == [])
    }

    // MARK: Invariant 13

    /// `stateWithOneWindow` with a waiting place for member 9 of workspace
    /// 1, whose placement workspace 1 remembers.
    private var stateWithAPlace: WorkspaceState {
        var state = stateWithOneWindow
        let place = MemberID(rawValue: 9)
        state.waitingPlaces = [
            WaitingPlace(
                member: place, bundleID: terminal, workspace: state.workspaces[0].id, pid: 501, processStart: 1_000,
                frame: frame, display: Fixtures.mainDisplay.id, title: "zsh", isProvisional: false)
        ]
        state.workspaces[0].arrangements[state.currentConfiguration]?.remembered[place] =
            .free(frame: frame, display: Fixtures.mainDisplay.id)
        return state
    }

    @Test func `a waiting place whose placement its workspace remembers breaks no invariant`() {
        #expect(stateWithAPlace.invariantViolations() == [])
    }

    enum BadPlace: CaseIterable {
        case missingWorkspace, alsoAMember, twoPlacesForOneID, rememberedByNobody
    }

    @Test(arguments: BadPlace.allCases)
    func
        `the checker reports a place naming a missing workspace, a place id that is a member or another place, and a remembered id that is neither`(
            bad: BadPlace
        ) throws
    {
        var state = stateWithAPlace
        let place = try #require(state.waitingPlaces.first)
        switch bad {
        case .missingWorkspace:
            state.waitingPlaces[0].workspace = WorkspaceID(rawValue: 42)
        case .alsoAMember:
            state.waitingPlaces[0].member = member
        case .twoPlacesForOneID:
            state.waitingPlaces.append(place)
        case .rememberedByNobody:
            state.waitingPlaces = []
        }

        #expect(state.invariantViolations().map(\.invariant).contains(.waitingPlacesWellFormed))
        #expect(Set(state.invariantViolations().map(\.invariant)) == [.waitingPlacesWellFormed])
    }

    @Test
    func `the checker reports a remembered id in another variant and configuration that is neither member nor place`() {
        var state = stateWithOneWindow
        var stacked = Variant(name: "stacked", arrangements: state.workspaces[0].arrangements)
        stacked.arrangements[DisplayConfigurationID(rawValue: "elsewhere")] = Arrangement(
            zoneLayout: nil, placements: [:],
            remembered: [MemberID(rawValue: 7): .free(frame: frame, display: Fixtures.mainDisplay.id)])
        state.workspaces[0].variants.append(stacked)

        #expect(state.invariantViolations().map(\.invariant) == [.waitingPlacesWellFormed])
    }

    @Test func `a saved arrangement naming a gone id is not reported`() {
        var state = stateWithOneWindow
        state.savedArrangements = [
            "trabalho": [
                state.combination: SavedArrangement(
                    shown: [:], displays: [:],
                    workspaces: [
                        SavedWorkspace(
                            id: state.workspaces[0].id, name: "Workspace 1", variant: 0, variantName: "Variant 1",
                            arrangement: Arrangement(
                                zoneLayout: nil,
                                placements: [
                                    MemberID(rawValue: 7): .free(frame: frame, display: Fixtures.mainDisplay.id)
                                ],
                                remembered: [
                                    MemberID(rawValue: 8): .free(frame: frame, display: Fixtures.mainDisplay.id)
                                ]))
                    ])
            ]
        ]

        #expect(state.invariantViolations() == [])
    }

    /// The three ways a seat breaks invariant 12, in a second variant's
    /// arrangement for another configuration, so every arrangement is checked.
    enum BadSeats: CaseIterable {
        case unknownZone, emptyList, appInTwoZones
    }

    @Test(arguments: BadSeats.allCases)
    func `the checker reports a seat on a zone the layout does not have, an empty list, and an app seated in two zones`(
        bad: BadSeats
    ) throws {
        var state = stateWithOneWindow
        let configuration = state.currentConfiguration
        let zones = try #require(state.workspaces[0].arrangements[configuration]?.zoneLayout?.zones)
        state.workspaces[0].arrangements[configuration]?.seats = [zones[0].id: [terminal]]
        var stacked = Variant(name: "stacked", arrangements: state.workspaces[0].arrangements)
        var elsewhere = Arrangement(zoneLayout: ZoneLayout(zones: zones), placements: [:])
        elsewhere.seats = [zones[1].id: [terminal]]
        stacked.arrangements[DisplayConfigurationID(rawValue: "elsewhere")] = elsewhere
        state.workspaces[0].variants.append(stacked)
        #expect(state.invariantViolations() == [])

        switch bad {
        case .unknownZone: elsewhere.seats = [ZoneID(rawValue: 99): [terminal]]
        case .emptyList: elsewhere.seats = [zones[1].id: []]
        case .appInTwoZones: elsewhere.seats = [zones[0].id: [terminal], zones[1].id: [terminal]]
        }
        state.workspaces[0].variants[1].arrangements[DisplayConfigurationID(rawValue: "elsewhere")] = elsewhere

        #expect(state.invariantViolations().map(\.invariant) == [.seatsInTheLayout])
    }

    /// The Engine writes the details public (SW-28), so a variant is named by
    /// its index and an app not at all.
    @Test func `the details name a variant by its index and hold no variant name or bundle id`() throws {
        var state = stateWithOneWindow
        let secretApp = BundleID(rawValue: "com.example.SecretApp")
        let zones = try #require(state.workspaces[0].arrangements[state.currentConfiguration]?.zoneLayout?.zones)
        var elsewhere = Arrangement(
            zoneLayout: ZoneLayout(zones: zones),
            placements: [MemberID(rawValue: 7): .free(frame: frame, display: Fixtures.mainDisplay.id)],
            remembered: [MemberID(rawValue: 8): .free(frame: frame, display: Fixtures.mainDisplay.id)])
        elsewhere.seats = [zones[0].id: [secretApp], zones[1].id: [secretApp]]
        var secret = Variant(name: " Secret Plan", arrangements: state.workspaces[0].arrangements)
        secret.arrangements[DisplayConfigurationID(rawValue: "elsewhere")] = elsewhere
        state.workspaces[0].variants.append(secret)

        let violations = state.invariantViolations()

        #expect(
            Set(violations.map(\.invariant)) == [.variantsWellFormed, .seatsInTheLayout, .waitingPlacesWellFormed])
        #expect(violations.allSatisfy { $0.detail.contains("variant 1") })
        #expect(!violations.contains { $0.detail.contains("Secret") })
    }

    @Test(arguments: [("", "is blank"), (" stacked", "is not trimmed"), ("STACKED", "repeats")])
    func `a bad variant name says why without the name`(name: String, why: String) {
        var state = stateWithOneWindow
        state.workspaces[0].variants.append(Variant(name: "stacked", arrangements: state.workspaces[0].arrangements))
        state.workspaces[0].variants.append(Variant(name: name, arrangements: state.workspaces[0].arrangements))

        #expect(state.invariantViolations().map(\.detail) == ["1 variant 2 name \(why)"])
    }

    @Test func `the details print an id as its number`() {
        var state = stateWithOneWindow
        state.workspaces[0].members[member] = nil
        state.desk.previous[Fixtures.mainDisplay.id] = WorkspaceID(rawValue: 99)

        #expect(
            Set(state.invariantViolations().map(\.detail)) == [
                "previous 99 on \(Fixtures.mainDisplay.id.key) is missing", "1 is in 0 workspaces",
                "1 variant 0 places 1", "1 is shown",
            ])
    }

    @Test func `the checker reports a tracked window on a display that is not connected`() {
        var state = stateWithOneWindow
        state.windows[key]?.display = Fixtures.sideDisplay.id

        #expect(
            state.invariantViolations().map(\.invariant) == [.deskShowsTheActiveWorkspace, .windowsOnAConnectedDisplay])
    }
}
