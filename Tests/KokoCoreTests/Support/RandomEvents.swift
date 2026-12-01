import CoreGraphics
import KokoCore

/// Random events built from every case the core handles, drawn from a small
/// simulated desk that changes a little before each event: windows open,
/// close, move, swap native tabs, minimize and get retitled; apps launch,
/// quit, hide and stop answering; displays are plugged, unplugged and made
/// main; the session locks; koko quits, and relaunches from its runtime state
/// in the same boot session or after a reboot, each launch followed by the
/// settings' app rules, a relaunch now and then with a variant added by hand
/// to settings.json; the user activates apps
/// (⌘Tab, the Dock), switches workspaces,
/// creates new ones and confirms or cancels their name prompt, or creates
/// them without it (`koko new`), presses the
/// switch, send and show-all hotkeys and ⌃⌥⌘→ and ⌃⌥⌘← (reorder), sends a window or puts it in a zone
/// by its key (`koko send --window`, `koko zone --window`, with `--seat` now
/// and then and after half the drops that snap a window), focuses a window
/// by its key (`koko focus`), focuses a display (`koko focus-display`),
/// swaps two displays' workspaces from any view
/// (`koko move-workspace`), enters and leaves build mode, picks
/// templates, marks zones accordion, adds, chooses, deletes and cycles
/// variants, applies a template or a variant from any view (`koko template`,
/// `koko variant`), gathers after half the variant changes and with the panel's
/// Gather, adds, renames and deletes variants from any view
/// (`koko variant-add`, `variant-rename`, `variant-delete`), seats and
/// unseats apps in any variant with no window (`koko seat`, `koko unseat`),
/// renames and
/// deletes workspaces, and drags windows
/// (moving, resizing, toggling ⇧ and dropping, other events arriving mid-drag). The desk carries out the
/// effects it is handed, so parked windows sit at the park point until one
/// escapes back onto a display, and one app keeps a minimum width that a
/// restore narrower than it does not go below. A new event case gets a branch here,
/// so the random sequence covers it.
struct RandomEvents {
    /// One running app of the simulated desk with every window it has.
    private struct App {
        var bundleID: BundleID
        var pid: Int32
        var policy: ActivationPolicy
        var isKoko: Bool
        var isAnswering: Bool
        var windows: [WindowCandidate]
    }

    /// A window as the core knows it: its app and its CoreGraphics id.
    private struct Sighting: Hashable {
        var pid: Int32
        var windowID: UInt32
    }

    /// The drag in progress: the grabbed window, where it is and where the cursor is.
    private struct Drag {
        var pid: Int32
        var windowID: UInt32
        var frame: Frame
        var cursor: CGPoint
        var isShiftDown = false
    }

    private var generator: SplitMix64
    /// Draws the hotkey presses apart from `generator`, so that adding a kind
    /// of press barely changes which other events a seed draws.
    private var hotkeys: SplitMix64
    /// Draws which display an escaped window lands on, and which shown
    /// window crosses to which other display, apart from `generator`, for
    /// the same reason.
    private var escapes: SplitMix64
    /// Draws `koko focus-display` apart from the other generators, so that
    /// it takes no draw from them.
    private var displayFocuses: SplitMix64
    /// Draws a switch or `koko new` naming a display that is gone apart from
    /// the other generators: it changes nothing, so the events around it
    /// stay the ones the seed draws without it.
    private var goneDisplays: SplitMix64
    /// Draws ⌃⌥⌘→ and ⌃⌥⌘← apart from the other generators, so that it
    /// takes no draw from them.
    private var reorders: SplitMix64
    /// Draws whether a drop that snapped a window outside build mode is
    /// followed by `koko zone --seat` for it, apart from the other
    /// generators, so that it takes no draw from them.
    private var seatsAfterDrops: SplitMix64
    /// Draws whether a variant change is followed by a gather, apart from
    /// the other generators, so that it takes no draw from them.
    private var gathersAfterVariants: SplitMix64
    /// Draws whether a workspace-scoped CLI event names a hidden workspace,
    /// apart from the other generators, so that it takes no draw from them.
    private var hiddenTargets: SplitMix64
    /// Draws a switch of a display beside the build display while building
    /// apart from the other generators, so that it takes no draw from them.
    private var besideTheBuildDisplay: SplitMix64
    /// The number to send the front window to next, after focusing it.
    private var pendingSend: Int?
    /// The display to gather on next, after a variant change there
    /// (`gatherAfter`).
    private var pendingGather: DisplayID?
    /// The window just dropped, to seat in its zone next (`seatAfterDrop`).
    private var dropped: Sighting?
    /// CoreGraphics window ids and pids are handed out once, as macOS does.
    private var nextWindowID: UInt32 = 1
    private var nextPID: Int32 = 500
    private var time = Duration.zero
    private var apps: [App] = []
    /// Windows of an app that just quit, which CoreGraphics may list for one more observation.
    private var lingering: [WindowListEntry] = []
    private var setup = 0
    private var isSessionLocked = false
    /// The invariants hold from the first launch on, so a sequence starts with one.
    private var hasLaunched = false
    /// After a quit the next event is a relaunch.
    private var hasQuit = false
    /// After a launch the next event hands the core the settings' app rules,
    /// as the Engine does.
    private var hasRulesToSend = false
    /// The profiles with the preferred display `appRules` drew, sent right after the rules.
    private var pendingProfiles: Event?
    /// Nil when no drag is in progress or the button went down over no window.
    private var drag: Drag?
    /// The left button is down from a mouse-down until its mouse-up.
    private var isButtonDown = false
    private var bootSession: BootSessionID
    /// The CoreGraphics ids of the windows the last park moved and no restore has moved since.
    private var parked: Set<UInt32> = []

    private let subroles: [String?] = [
        "AXStandardWindow", "AXStandardWindow", "AXStandardWindow", "AXDialog", "AXFloatingWindow", "AXUnknown", nil,
    ]

    /// The app whose windows keep a minimum width, wider than half the
    /// laptop's visible frame and narrower than half the external's.
    private static let minimumWidthApp = BundleID(rawValue: "app.0")
    private static let minimumWidth: Double = 900

    /// The names the variant draws pick from: taken (in another case too),
    /// blank and new.
    private static let variantNames = ["stacked", "side by side", "Stacked", " ", "Variant 1"]

    /// The display setups the desk moves between: the laptop alone, with an
    /// external display (to the right, or main with the laptop to its left),
    /// the lid closed, two identical monitors that report the same UUID, and
    /// the laptop at another resolution, which changes its frame alone.
    private static let setups: [[Display]] = {
        typealias Model = (uuid: String, width: Double, height: Double)
        let laptop: Model = ("37D8832A-2D66-02CA-B9F7-8F30A301B230", 1512, 982)
        let laptopMoreSpace: Model = (laptop.uuid, 1728, 1117)
        let external: Model = ("5E3B2C1A-0F9D-4E8B-A7C6-1D2E3F4A5B6C", 2560, 1440)
        let twin: Model = ("8F2A6D4C-3B1E-4A9F-9C7D-2E5B6A1C3D4F", 1920, 1080)
        func setup(_ placed: [(model: Model, x: Double, isMain: Bool)]) -> [Display] {
            let reported = placed.map {
                (uuid: $0.model.uuid, frame: Frame(x: $0.x, y: 0, width: $0.model.width, height: $0.model.height))
            }
            return zip(DisplayID.identify(reported), zip(reported, placed)).map { id, entry in
                let frame = entry.0.frame
                let visible = Frame(x: frame.x, y: frame.y + 33, width: frame.width, height: frame.height - 33)
                return Display(id: id, frame: frame, visibleFrame: visible, isMain: entry.1.isMain)
            }
        }
        return [
            setup([(laptop, 0, true)]),
            setup([(laptop, 0, true), (external, 1512, false)]),
            setup([(external, 0, true)]),
            setup([(external, 0, true), (laptop, -1512, false)]),
            setup([(laptop, 0, true), (twin, 1512, false), (twin, 3432, false)]),
            setup([(laptopMoreSpace, 0, true)]),
        ]
    }()

    init(seed: UInt64) {
        generator = SplitMix64(seed: seed)
        hotkeys = SplitMix64(seed: ~seed)
        escapes = SplitMix64(seed: seed ^ 0xD1B5_4A32_D192_ED03)
        displayFocuses = SplitMix64(seed: seed ^ 0x8CB9_2BA7_2F3D_8DD7)
        goneDisplays = SplitMix64(seed: seed ^ 0x5851_F42D_4C95_7F2D)
        reorders = SplitMix64(seed: seed ^ 0x2545_F491_4F6C_DD1D)
        seatsAfterDrops = SplitMix64(seed: seed ^ 0x9E37_79B9_7F4A_7C15)
        gathersAfterVariants = SplitMix64(seed: seed ^ 0x94D0_49BB_1331_11EB)
        hiddenTargets = SplitMix64(seed: seed ^ 0xBF58_476D_1CE4_E5B9)
        besideTheBuildDisplay = SplitMix64(seed: seed ^ 0x6A09_E667_F3BC_C909)
        setup = Int.random(in: 0..<Self.setups.count, using: &generator)
        bootSession = BootSessionID(rawValue: Int64.random(in: 1...1_000, using: &generator))
    }

    /// The next event, after one random change to the desk; the first one is
    /// a launch. A relaunch hands the core `state` as read back from its
    /// runtime state, so the codec is part of every cycle.
    mutating func next(after state: WorkspaceState) throws -> Event {
        if hasRulesToSend {
            hasRulesToSend = false
            return appRules()
        }
        if let profiles = pendingProfiles {
            pendingProfiles = nil
            return profiles
        }
        if let number = pendingSend {
            pendingSend = nil
            return .sendFrontWindow(toNumber: number)
        }
        if let display = pendingGather {
            pendingGather = nil
            return .gather(on: display)
        }
        if let seat = seatAfterDrop(state) { return seat }
        if hasLaunched, !hasQuit, let press = hotkeyPress(state) { return press }
        changeTheDesk()
        let roll = Double.random(in: 0..<1, using: &generator)
        if !hasLaunched { return launched() }
        if roll < 0.03 || hasQuit { return try relaunched(from: state) }
        if roll < 0.04 {
            hasQuit = true
            return .quit(at: Fixtures.savedAt)
        }
        if isButtonDown, chance(0.93) { return continuedDrag() }
        if roll < 0.18 { return activated(state) }
        if roll < 0.32, let target = state.workspaces.randomElement(using: &generator) {
            // A menu row sends no display; `koko switch` names a connected one.
            let display = Bool.random(using: &escapes) ? state.displays.randomElement(using: &escapes)?.id : nil
            return .switchTo(target.id, display: display)
        }
        if roll < 0.335 { return .newWorkspace }
        if roll < 0.45, !isButtonDown { return mouseDown(state) }
        if roll < 0.6 {
            escape(seenBy: state)
            crossOneShownWindow(seenBy: state)
        } else if roll < 0.7 {
            bringBackOneLeftAloneWindow(seenBy: state)
        }
        openSeatedWindowElsewhere(seenBy: state)
        return .observed(observation())
    }

    /// Now and then a hotkey press: ⌃⌥⌘ and a digit, which may have no
    /// workspace behind it, or the switch URL with a connected display now
    /// and then (`switchDisplay`), or a switch or `koko new` naming a display
    /// that is gone (`goneDisplayEvent`), ⌃⌥⌘⇧ and a digit, mostly another workspace's,
    /// ⌃⌥⌘0, ⌃⌥⌘B, ⌃⌥⌘C, ⌃⌥⌘ and an F-key (`zoneNumber`), ⌃⌥⌘⇧→ or ⌃⌥⌘⇧←
    /// (`workspaceMove`), ⌃⌥⌘→ or ⌃⌥⌘← (`workspaceReorder`), `koko swap` (`displaySwap`), `koko move-workspace`'s
    /// move (`displayMove`), a
    /// workspace deleted from the menu or the
    /// build-mode panel, `koko new` (`createdWorkspace`), or a window sent,
    /// put in a zone or focused by its key (`windowSend`, `windowZonePut`,
    /// `windowFocus`), or a display focused (`displayFocus`).
    /// A send mostly comes right after the user focuses a shown member of the
    /// target display's workspace, so that there is a front window to send,
    /// and now and then goes to a workspace another display shows.
    private mutating func hotkeyPress(_ state: WorkspaceState) -> Event? {
        // First, so that the step it takes draws from no other generator.
        if let gone = goneDisplayEvent(state) { return gone }
        if let reorder = workspaceReorder() { return reorder }
        if let beside = switchBesideTheBuildDisplay(state) { return beside }
        if let focus = displayFocus(state) { return focus }
        if let prompt = promptAnswer(state) { return prompt }
        if let template = templateWhileBuilding(state) { return template }
        if let variant = variantEvent(state) { return gatherAfter(variant, in: state) }
        if let apply = cliApply(state) { return gatherAfter(apply, in: state) }
        if let edit = cliVariantEdit(state) { return gatherAfter(edit, in: state) }
        if let seat = seatEvent(state) { return seat }
        if let move = workspaceMove() { return move }
        if let swap = displaySwap(state) { return swap }
        if let move = displayMove(state) { return move }
        if let gather = gatherWhileBuilding(state) { return gather }
        if let accordion = accordionWhileBuilding(state) { return accordion }
        let roll = Double.random(in: 0..<1, using: &hotkeys)
        if roll < 0.02 {
            return .switchToNumber(digit(mostlyOneOf: state.workspaces), display: switchDisplay(state))
        }
        guard roll < 0.04 else {
            if roll < 0.07 { return buildModeEvent(state) }
            if roll < 0.08 { return .showAll }
            if roll < 0.085 { return deletion(state) }
            if roll < 0.09 { return .switchToPrevious }
            if roll < 0.095 { return .cycleZone }
            if roll < 0.1 { return .putFrontWindowInZone(zoneNumber(state)) }
            if roll < 0.105 { return createdWorkspace(state) }
            if roll < 0.109 { return windowSend(state) }
            if roll < 0.113 { return windowZonePut(state) }
            return roll < 0.117 ? windowFocus(state) : nil
        }
        let source = state.targetWorkspace
        var number = digit(mostlyOneOf: state.workspaces.filter { $0.id != source?.id })
        if let shownElsewhere = sendToAnotherDisplay(state) { number = shownElsewhere }
        let members = Set(source?.members.values.compactMap(\.window) ?? [])
        let shown = state.windows.values.filter { window in
            guard members.contains(window.key), !window.isLeftAlone, case .shown = window.visibility else {
                return false
            }
            return true
        }
        guard Double.random(in: 0..<1, using: &hotkeys) < 0.8,
            let front = shown.sorted(by: { $0.key.rawValue < $1.key.rawValue }).randomElement(using: &hotkeys)
        else { return .sendFrontWindow(toNumber: number) }
        pendingSend = number
        return .activated(pid: front.binding.pid, focusedWindow: front.binding.windowID)
    }

    /// `koko send --window`: a random tracked window, parked or shown, to a
    /// random workspace, now and then its own.
    private mutating func windowSend(_ state: WorkspaceState) -> Event? {
        guard let key = state.windows.keys.sorted(by: { $0.rawValue < $1.rawValue }).randomElement(using: &hotkeys),
            let workspace = state.workspaces.randomElement(using: &hotkeys)
        else { return nil }
        return .sendWindow(key, to: workspace.id)
    }

    /// `koko zone --window`: a random tracked window, and mostly the number
    /// of a zone its own workspace's layout has, else 9. An even window key
    /// adds `--seat`, chosen without a draw from `hotkeys`.
    private mutating func windowZonePut(_ state: WorkspaceState) -> Event? {
        guard let key = state.windows.keys.sorted(by: { $0.rawValue < $1.rawValue }).randomElement(using: &hotkeys)
        else { return nil }
        let owner = state.workspaces.first { $0.members.values.contains { $0.window == key } }
        let count = owner?.arrangements[state.currentConfiguration]?.zoneLayout?.zones.count ?? 0
        let seats = key.rawValue.isMultiple(of: 2)
        guard count > 0, Double.random(in: 0..<1, using: &hotkeys) < 0.8 else {
            return .putWindowInZone(key, zone: 9, seats: seats)
        }
        return .putWindowInZone(key, zone: Int.random(in: 1...count, using: &hotkeys), seats: seats)
    }

    /// `koko focus`: a random tracked window, shown, parked or left alone,
    /// and now and then a key no window has.
    private mutating func windowFocus(_ state: WorkspaceState) -> Event {
        let keys = state.windows.keys.sorted(by: { $0.rawValue < $1.rawValue })
        guard Double.random(in: 0..<1, using: &hotkeys) < 0.9, let key = keys.randomElement(using: &hotkeys) else {
            return .focusWindow(WindowKey(rawValue: 9_999))
        }
        return .focusWindow(key)
    }

    /// Seats come only when asked: half the time a drop that snapped a
    /// window into a zone outside build mode is followed by
    /// `koko zone <n> --window <key> --seat` for that zone, so the random
    /// desk still meets seated apps' new windows, gathers and seats on the
    /// other display. Drawn from `seatsAfterDrops`.
    private mutating func seatAfterDrop(_ state: WorkspaceState) -> Event? {
        guard let sighting = dropped else { return nil }
        dropped = nil
        guard state.desk.view == .normal,
            let window = state.windows.values.first(where: {
                $0.binding.pid == sighting.pid && $0.binding.windowID == sighting.windowID
            }),
            let owner = state.workspaces.first(where: { $0.members.values.contains { $0.window == window.key } }),
            let member = owner.members.values.first(where: { $0.window == window.key }),
            let arrangement = owner.arrangements[state.currentConfiguration],
            case .zone(let zone, _)? = arrangement.placements[member.id],
            let index = arrangement.zoneLayout?.zones.firstIndex(where: { $0.id == zone }),
            Bool.random(using: &seatsAfterDrops)
        else { return nil }
        return .putWindowInZone(window.key, zone: index + 1, seats: true)
    }

    /// Now and then `koko focus-display`, from any view: mostly a connected
    /// display, now and then one that is gone. Drawn from `displayFocuses`.
    private mutating func displayFocus(_ state: WorkspaceState) -> Event? {
        guard Double.random(in: 0..<1, using: &displayFocuses) < 0.006 else { return nil }
        guard Double.random(in: 0..<1, using: &displayFocuses) < 0.9,
            let display = state.displays.randomElement(using: &displayFocuses)?.id
        else { return .focusDisplay(DisplayID(uuid: "GONE", index: 0)) }
        return .focusDisplay(display)
    }

    /// Now and then a switch by id or number, or `koko new`, naming a
    /// display that is gone, as a stale bar pill or link does. Drawn from
    /// `goneDisplays`.
    private mutating func goneDisplayEvent(_ state: WorkspaceState) -> Event? {
        guard Double.random(in: 0..<1, using: &goneDisplays) < 0.004 else { return nil }
        let gone = DisplayID(uuid: "GONE", index: 0)
        switch Int.random(in: 0..<3, using: &goneDisplays) {
        case 0:
            guard let target = state.workspaces.randomElement(using: &goneDisplays) else { return nil }
            return .switchTo(target.id, display: gone)
        case 1: return .switchToNumber(Int.random(in: 1...9, using: &goneDisplays), display: gone)
        default: return .createWorkspace(name: "Mail", display: gone)
        }
    }

    /// While building with two displays or more, now and then a switch of
    /// a display that is not the build display, which leaves build mode and
    /// the name prompt alone. Drawn from `besideTheBuildDisplay`.
    private mutating func switchBesideTheBuildDisplay(_ state: WorkspaceState) -> Event? {
        guard let build = state.desk.buildDisplay,
            Double.random(in: 0..<1, using: &besideTheBuildDisplay) < 0.02,
            let display = state.displays.filter({ $0.id != build }).randomElement(using: &besideTheBuildDisplay),
            let target = state.workspaces.randomElement(using: &besideTheBuildDisplay)
        else { return nil }
        return .switchTo(target.id, display: display.id)
    }

    /// Now and then ⌃⌥⌘→ or ⌃⌥⌘←, from any view. Drawn from `reorders`.
    private mutating func workspaceReorder() -> Event? {
        guard Double.random(in: 0..<1, using: &reorders) < 0.003 else { return nil }
        return .reorderWorkspace(Bool.random(using: &reorders) ? .right : .left)
    }

    /// `koko new`, named, unnamed or with a blank name, on a display that
    /// is connected or nil (`switchDisplay`).
    private mutating func createdWorkspace(_ state: WorkspaceState) -> Event {
        let names: [String?] = ["Mail", nil, "   "]
        return .createWorkspace(
            name: names[Int.random(in: names.indices, using: &hotkeys)], display: switchDisplay(state))
    }

    /// While the name prompt is open, now and then Esc, which cancels the
    /// new workspace, or Return, which confirms the typed name.
    private mutating func promptAnswer(_ state: WorkspaceState) -> Event? {
        guard let prompt = state.namePrompt else { return nil }
        let roll = Double.random(in: 0..<1, using: &hotkeys)
        if roll < 0.25 { return .cancelNewWorkspace }
        guard roll < 0.4 else { return nil }
        let names = ["Code", "Workspace 2", "  "]
        return .rename(prompt, to: names[Int.random(in: names.indices, using: &hotkeys)])
    }

    /// While building with the panel up, now and then a template from its
    /// picker for the build display: templates only act there, and build
    /// mode is often entered on a new, empty workspace, so the draws of
    /// `buildModeEvent` alone rarely move a window. Drawn from `escapes`, so
    /// that it barely changes which other events a seed draws.
    private mutating func templateWhileBuilding(_ state: WorkspaceState) -> Event? {
        guard let build = state.desk.buildDisplay, state.namePrompt == nil,
            Double.random(in: 0..<1, using: &escapes) < 0.05
        else { return nil }
        return .chooseTemplate(
            BuiltInTemplates.all[Int.random(in: BuiltInTemplates.all.indices, using: &escapes)], on: build)
    }

    /// Now and then ⌃⌥⌘⇧→ or ⌃⌥⌘⇧←, from any view. Drawn from `escapes`,
    /// like `templateWhileBuilding`.
    private mutating func workspaceMove() -> Event? {
        guard Double.random(in: 0..<1, using: &escapes) < 0.012 else { return nil }
        return .moveShownWorkspace(Bool.random(using: &escapes) ? .next : .previous)
    }

    /// Now and then `koko move-workspace`'s move of a workspace another
    /// display shows, from any view, with the mix of `displaySwap`. Drawn
    /// from `escapes`, like `workspaceMove`.
    private mutating func displayMove(_ state: WorkspaceState) -> Event? {
        guard Double.random(in: 0..<1, using: &escapes) < 0.0105,
            let source = state.displays.randomElement(using: &escapes)?.id
        else { return nil }
        let roll = Double.random(in: 0..<1, using: &escapes)
        if roll < 0.1 { return .moveWorkspaceToDisplay(from: source, to: source) }
        if roll < 0.2 {
            let gone = DisplayID(uuid: "GONE", index: 0)
            return Bool.random(using: &escapes)
                ? .moveWorkspaceToDisplay(from: source, to: gone) : .moveWorkspaceToDisplay(from: gone, to: source)
        }
        let destination = state.displays.map(\.id).filter { $0 != source }.randomElement(using: &escapes)
        return .moveWorkspaceToDisplay(from: source, to: destination ?? source)
    }

    /// Now and then `koko swap`, from any view: mostly two different
    /// connected displays, now and then one that is gone, either way round,
    /// or the same display twice. Drawn from `escapes`, like `workspaceMove`.
    private mutating func displaySwap(_ state: WorkspaceState) -> Event? {
        guard Double.random(in: 0..<1, using: &escapes) < 0.0105,
            let source = state.displays.randomElement(using: &escapes)?.id
        else { return nil }
        let roll = Double.random(in: 0..<1, using: &escapes)
        if roll < 0.1 { return .swapShownWorkspaces(from: source, to: source) }
        if roll < 0.2 {
            let gone = DisplayID(uuid: "GONE", index: 0)
            return Bool.random(using: &escapes)
                ? .swapShownWorkspaces(from: source, to: gone) : .swapShownWorkspaces(from: gone, to: source)
        }
        let destination = state.displays.map(\.id).filter { $0 != source }.randomElement(using: &escapes)
        return .swapShownWorkspaces(from: source, to: destination ?? source)
    }

    /// A variant change does not gather, so after half of them the user
    /// asks for one (`koko variant --gather`, the panel's Gather), on the
    /// display it acted on; the other half leave seated apps' windows in
    /// hidden workspaces for the events that follow. Drawn from
    /// `gathersAfterVariants`.
    private mutating func gatherAfter(_ event: Event, in state: WorkspaceState) -> Event {
        guard Bool.random(using: &gathersAfterVariants) else { return event }
        switch event {
        case .cycleVariant: pendingGather = state.targetDisplay
        case .chooseVariant(_, let display), .deleteVariant(_, let display):
            pendingGather = display
        case .applyVariant(_, let workspace), .removeVariant(_, let workspace):
            pendingGather = state.desk.shown.first { $0.value == workspace }?.key
        default: break
        }
        return event
    }

    /// Now and then ⌃⌥⌘L, and while building with the panel up a variant
    /// from its row: a new one (sometimes with a blank or taken name),
    /// another one chosen (sometimes one that does not exist) or one
    /// deleted. Drawn from `escapes`, like `templateWhileBuilding`.
    private mutating func variantEvent(_ state: WorkspaceState) -> Event? {
        let roll = Double.random(in: 0..<1, using: &escapes)
        if roll < 0.04 { return .cycleVariant }
        guard roll < 0.07, let build = state.desk.buildDisplay, state.namePrompt == nil else { return nil }
        let count = state.shownWorkspace(on: build)?.variants.count ?? 1
        switch Int.random(in: 0..<3, using: &escapes) {
        case 0:
            let names = Self.variantNames
            return .addVariant(named: names[Int.random(in: names.indices, using: &escapes)], on: build)
        case 1:
            return .chooseVariant(Int.random(in: 0...count, using: &escapes), on: build)
        default:
            return .deleteVariant(Int.random(in: 0..<count, using: &escapes), on: build)
        }
    }

    /// The workspace a workspace-scoped CLI event names: the one `display`
    /// shows (an id no workspace has when it shows none), or now and then,
    /// drawn from `hiddenTargets` alone so the other draws stay as they
    /// are, a hidden one.
    private mutating func target(shownOn display: DisplayID, in state: WorkspaceState) -> WorkspaceID {
        let hidden = state.workspaces.filter { !state.desk.shown.values.contains($0.id) }
        guard Double.random(in: 0..<1, using: &hiddenTargets) < 0.3,
            let workspace = hidden.randomElement(using: &hiddenTargets)
        else { return state.shownID(on: display) }
        return workspace.id
    }

    /// Now and then `koko template` with a built-in, or `koko variant` with
    /// an index in `0...count`, so one index has no variant, for the
    /// workspace a connected display shows or a hidden one (`target`), from
    /// any view, so most draws come outside build mode. Drawn from
    /// `escapes`, like `templateWhileBuilding`.
    private mutating func cliApply(_ state: WorkspaceState) -> Event? {
        let roll = Double.random(in: 0..<1, using: &escapes)
        guard roll < 0.02, let display = state.displays.randomElement(using: &escapes)?.id else { return nil }
        let workspace = target(shownOn: display, in: state)
        guard roll < 0.01 else {
            let count = state.workspaces.first { $0.id == workspace }?.variants.count ?? 1
            return .applyVariant(Int.random(in: 0...count, using: &escapes), to: workspace)
        }
        return .applyTemplate(
            BuiltInTemplates.all[Int.random(in: BuiltInTemplates.all.indices, using: &escapes)], to: workspace)
    }

    /// Now and then `koko variant-add`, `variant-rename` or `variant-delete`
    /// for the workspace a random connected display shows, sometimes the
    /// build display, or a hidden one (`target`), from any view, so most
    /// draws come outside build mode: an add with a name from
    /// `variantNames` (taken, blank or new), or a rename or a delete at an
    /// index in `0...count`, so one index has no variant. Drawn from
    /// `escapes`, like `templateWhileBuilding`.
    private mutating func cliVariantEdit(_ state: WorkspaceState) -> Event? {
        guard Double.random(in: 0..<1, using: &escapes) < 0.025,
            let display = state.displays.randomElement(using: &escapes)?.id
        else { return nil }
        let workspace = target(shownOn: display, in: state)
        let count = state.workspaces.first { $0.id == workspace }?.variants.count ?? 1
        let names = Self.variantNames
        let name = names[Int.random(in: names.indices, using: &escapes)]
        switch Int.random(in: 0..<3, using: &escapes) {
        case 0: return .createVariant(named: name, in: workspace)
        case 1: return .nameVariant(Int.random(in: 0...count, using: &escapes), to: name, in: workspace)
        default: return .removeVariant(Int.random(in: 0...count, using: &escapes), in: workspace)
        }
    }

    /// Now and then `koko seat` or `koko unseat`, from any view, for the
    /// workspace a connected display shows, sometimes a gone display's (no
    /// workspace), or a hidden one (`target`), for a variant index in
    /// `0...count`, so one index has no variant. A seat names mostly an app
    /// of the workspace's members or of the simulated desk, sometimes
    /// `app.closed`, which no window has, and a zone in `1...k+1`, so one
    /// number runs past the layout; an unseat names mostly an app that
    /// variant seats. Drawn from `escapes`, like `templateWhileBuilding`.
    private mutating func seatEvent(_ state: WorkspaceState) -> Event? {
        guard Double.random(in: 0..<1, using: &escapes) < 0.02 else { return nil }
        let display =
            Double.random(in: 0..<1, using: &escapes) < 0.9
            ? state.displays.randomElement(using: &escapes)?.id ?? DisplayID(uuid: "GONE", index: 0)
            : DisplayID(uuid: "GONE", index: 0)
        let named = target(shownOn: display, in: state)
        let workspace = state.workspaces.first { $0.id == named }
        let count = workspace?.variants.count ?? 1
        let variant = Int.random(in: 0...count, using: &escapes)
        let arrangement =
            workspace.flatMap { $0.variants.indices.contains(variant) ? $0.variants[variant] : nil }?
            .arrangements[state.currentConfiguration]
        let closed = BundleID(rawValue: "app.closed")
        if Bool.random(using: &escapes) {
            // A variant that seats nothing gives way to the active one, so
            // that unseats keep up with the seats `--seat` adds.
            let seatsOf = { (arrangement: Arrangement?) in
                (arrangement?.seats.values.flatMap { $0 } ?? []).sorted { $0.rawValue < $1.rawValue }
            }
            var (seated, unseated) = (seatsOf(arrangement), variant)
            if seated.isEmpty, let workspace {
                seated = seatsOf(workspace.arrangements[state.currentConfiguration])
                unseated = workspace.activeVariant
            }
            let app =
                Double.random(in: 0..<1, using: &escapes) < 0.8
                ? seated.randomElement(using: &escapes) ?? closed : closed
            return .unseatApp(app, variant: unseated, in: named)
        }
        let members = (workspace?.members.values.map(\.app) ?? []).sorted { $0.rawValue < $1.rawValue }
        let roll = Double.random(in: 0..<1, using: &escapes)
        let app =
            roll < 0.5
            ? members.randomElement(using: &escapes) ?? closed
            : roll < 0.85 ? BundleID(rawValue: "app.\(Int.random(in: 0..<4, using: &escapes))") : closed
        let zones = arrangement?.zoneLayout?.zones.count ?? 0
        return .seatApp(app, zone: Int.random(in: 1...zones + 1, using: &escapes), variant: variant, in: named)
    }

    /// When the workspace on the build display (else the target display)
    /// seats an app it has no window of and a hidden workspace has a parked
    /// window of that app, now and then ⌃⌥⌘M and then the panel's Gather,
    /// which gathers that window: no variant change gathers, and the CLI's
    /// `--gather` alone seldom meets that desk. Drawn from `escapes`, like
    /// `templateWhileBuilding`, and only then, so that it barely changes
    /// which other events a seed draws.
    private mutating func gatherWhileBuilding(_ state: WorkspaceState) -> Event? {
        guard state.namePrompt == nil, let display = state.desk.buildDisplay ?? state.targetDisplay,
            let workspace = state.shownWorkspace(on: display),
            let seats = workspace.arrangements[state.currentConfiguration]?.seats
        else { return nil }
        let present = Set(workspace.members.values.map(\.app))
        let shown = Set(state.desk.shown.values)
        let gatherable = state.workspaces.filter { !shown.contains($0.id) }.flatMap(\.members.values).contains {
            member in
            guard seats.values.contains(where: { $0.contains(member.app) }), !present.contains(member.app),
                let window = member.window.flatMap({ state.windows[$0] }), !window.isLeftAlone,
                case .parked = window.visibility
            else { return false }
            return true
        }
        guard gatherable, Double.random(in: 0..<1, using: &escapes) < 0.5 else { return nil }
        guard let build = state.desk.buildDisplay else { return .setBuildMode(true) }
        return .gather(on: build)
    }

    /// While building with the panel up, now and then an Accordion row: a
    /// zone of the build display's layout marked horizontal or vertical, or
    /// unmarked. Drawn from `escapes`, like `templateWhileBuilding`, at the
    /// 5% of the other build-mode draws: below that some seeds never mark a
    /// zone that holds a shown stack, and the pass's re-layout goes untested.
    private mutating func accordionWhileBuilding(_ state: WorkspaceState) -> Event? {
        guard let build = state.desk.buildDisplay, state.namePrompt == nil,
            Double.random(in: 0..<1, using: &escapes) < 0.05,
            let zone = state.shownWorkspace(on: build)?.arrangements[state.currentConfiguration]?.zoneLayout?.zones
                .randomElement(using: &escapes)
        else { return nil }
        let directions: [AccordionDirection?] = [.horizontal, .vertical, .vertical, nil]
        return .setAccordion(directions[Int.random(in: directions.indices, using: &escapes)], zone: zone.id, on: build)
    }

    /// ⌃⌥⌘M, Done or Esc, a template from the panel, mostly for the build
    /// display, or a rename, sometimes blank or of a workspace that is gone.
    private mutating func buildModeEvent(_ state: WorkspaceState) -> Event {
        switch Int.random(in: 0..<4, using: &hotkeys) {
        case 0:
            return .toggleBuildMode
        case 1:
            return .setBuildMode(Bool.random(using: &hotkeys))
        case 2:
            let template = BuiltInTemplates.all[Int.random(in: BuiltInTemplates.all.indices, using: &hotkeys)]
            let display =
                Double.random(in: 0..<1, using: &hotkeys) < 0.8
                ? state.desk.buildDisplay : state.displays.randomElement(using: &hotkeys)?.id
            // The panel, and so its picker, shows only in build mode: outside
            // it, with no build display, mostly ⌃⌥⌘M instead, and now and then
            // a template anyway, which changes nothing.
            guard let display else { return .toggleBuildMode }
            return .chooseTemplate(template, on: display)
        default:
            let names = ["Code", "  Mail ", "Music\n", "", "   "]
            let name = names[Int.random(in: names.indices, using: &hotkeys)]
            let workspace =
                state.workspaces.randomElement(using: &hotkeys)?.id
                ?? WorkspaceID(rawValue: Int.random(in: 1...20, using: &hotkeys))
            return .rename(workspace, to: name)
        }
    }

    /// Now and then the number of a workspace shown on another display than
    /// the target one, for a send there. Drawn from `escapes`, so that it
    /// barely changes which other events a seed draws.
    private mutating func sendToAnotherDisplay(_ state: WorkspaceState) -> Int? {
        guard Double.random(in: 0..<1, using: &escapes) < 0.3, let target = state.targetDisplay else { return nil }
        return state.desk.shown.filter { $0.key != target }.values.sorted { $0.rawValue < $1.rawValue }
            .compactMap { id in state.workspaces.first { $0.id == id }?.number }.randomElement(using: &escapes)
    }

    /// A delete, mostly of the active workspace, as the menu and the panel
    /// send it, else of any workspace or of one that is gone.
    private mutating func deletion(_ state: WorkspaceState) -> Event {
        let roll = Double.random(in: 0..<1, using: &hotkeys)
        let display = deletionDisplay(state)
        if roll < 0.6, let active = Self.shownOnTheMainDisplay(state) { return .delete(active, display: display) }
        if roll < 0.9, let workspace = state.workspaces.randomElement(using: &hotkeys) {
            return .delete(workspace.id, display: display)
        }
        return .delete(WorkspaceID(rawValue: Int.random(in: 1...20, using: &hotkeys)), display: display)
    }

    /// The delete's recorded display: mostly none (the target display),
    /// now and then any connected display, as after a click on another
    /// display before the alert's Delete, or one that is gone. Drawn from
    /// `escapes`, so that it barely changes which other events a seed draws.
    private mutating func deletionDisplay(_ state: WorkspaceState) -> DisplayID? {
        let roll = Double.random(in: 0..<1, using: &escapes)
        if roll < 0.2 { return state.displays.randomElement(using: &escapes)?.id }
        if roll < 0.3 { return DisplayID(uuid: "gone", index: 0) }
        return nil
    }

    /// The workspace shown on `state`'s main display, whichever display that is.
    private static func shownOnTheMainDisplay(_ state: WorkspaceState) -> WorkspaceID? {
        state.mainDisplay.flatMap { state.desk.shown[$0.id] }
    }

    /// The display a switch names: mostly none, as the hotkeys send it,
    /// sometimes a connected display. Drawn from `escapes`, so that it
    /// barely changes which other events a seed draws.
    private mutating func switchDisplay(_ state: WorkspaceState) -> DisplayID? {
        let roll = Double.random(in: 0..<1, using: &escapes)
        return roll < 0.2 ? state.displays.randomElement(using: &escapes)?.id : nil
    }

    /// Mostly the number of a zone the target workspace's layout has, else 9.
    private mutating func zoneNumber(_ state: WorkspaceState) -> Int {
        let count = state.targetWorkspace?.arrangements[state.currentConfiguration]?.zoneLayout?.zones.count ?? 0
        guard count > 0, Double.random(in: 0..<1, using: &hotkeys) < 0.8 else { return 9 }
        return Int.random(in: 1...count, using: &hotkeys)
    }

    /// Mostly the number of one of `workspaces`, else any digit.
    private mutating func digit(mostlyOneOf workspaces: [Workspace]) -> Int {
        let numbers = workspaces.compactMap(\.number)
        guard Double.random(in: 0..<1, using: &hotkeys) < 0.7, let number = numbers.randomElement(using: &hotkeys)
        else { return Int.random(in: 1...9, using: &hotkeys) }
        return number
    }

    /// Carries out the core's effects on the desk, as the Engine would:
    /// a restore moves a window to its frame, a park moves its top-left corner.
    mutating func apply(_ effects: [Effect]) {
        for effect in effects {
            switch effect {
            case .restore(_, let binding, let frame):
                parked.remove(binding.windowID)
                let minimum =
                    apps.first { $0.pid == binding.pid }?.bundleID == Self.minimumWidthApp ? Self.minimumWidth : 0
                moveWindow(binding) {
                    $0 = Frame(x: frame.x, y: frame.y, width: max(frame.width, minimum), height: frame.height)
                }
            case .park(_, let binding, let position):
                parked.insert(binding.windowID)
                moveWindow(binding) {
                    $0.x = position.x
                    $0.y = position.y
                }
            case .focus, .activateKoko, .announce:
                break
            }
        }
    }

    private mutating func moveWindow(_ binding: LiveBinding, _ move: (inout Frame) -> Void) {
        guard let app = apps.firstIndex(where: { $0.pid == binding.pid }),
            let window = apps[app].windows.firstIndex(where: { $0.windowID == binding.windowID })
        else { return }
        move(&apps[app].windows[window].frame)
    }

    /// A launch, after a few random changes to the desk.
    mutating func nextLaunched() -> Event {
        for _ in 0..<Int.random(in: 1...10, using: &generator) {
            changeTheDesk()
        }
        return launched()
    }

    private mutating func launched() -> Event {
        hasLaunched = true
        hasRulesToSend = true
        endDrag()
        bootSession = BootSessionID(rawValue: Int64.random(in: 1...1_000, using: &generator))
        return .launched(persisted: nil, observation: observation(), bootSession: bootSession)
    }

    /// The settings' app rules, sent after each launch: a rule for one of
    /// the apps (`app.0` … `app.3`) to a number from 1 to 9, which no
    /// workspace may have, and as that number's preferred display one of the
    /// connected displays or none, in the profiles sent next
    /// (`Fixtures.preferring`). Drawn from `escapes`, like
    /// `templateWhileBuilding`. An even number's rule switches, so both
    /// kinds of rule run without another draw.
    private mutating func appRules() -> Event {
        let app = BundleID(rawValue: "app.\(Int.random(in: 0..<4, using: &escapes))")
        let number = Int.random(in: 1...9, using: &escapes)
        let display = Bool.random(using: &escapes) ? Self.setups[setup].randomElement(using: &escapes)?.id : nil
        pendingProfiles = Fixtures.preferring(display.map { [number: $0] } ?? [:])
        return .appRulesChanged(rules: [AppRule(app: app, workspace: number, switch: number.isMultiple(of: 2))])
    }

    /// A relaunch after koko stopped: mostly in the same boot session, often
    /// after a reboot, and now and then with no runtime state to read. The
    /// user who starts koko, or logs in after a reboot, is at an unlocked desk.
    /// Now and then settings.json holds a variant added by hand
    /// (`variantAddedByHand`). In the same boot one running app was now and
    /// then restarted while koko was stopped (`restartOneApp`).
    private mutating func relaunched(from state: WorkspaceState) throws -> Event {
        hasQuit = false
        isSessionLocked = false
        hasRulesToSend = true
        endDrag()
        let roll = Double.random(in: 0..<1, using: &generator)
        if roll < 0.15 { return launched() }
        if roll < 0.45 {
            bootSession = BootSessionID(rawValue: bootSession.rawValue + 1)
        } else if Double.random(in: 0..<1, using: &escapes) < 0.5 {
            restartOneApp()
        }
        let persisted = try RuntimeStateCodec.decode(RuntimeStateCodec.encode(state))
        return .launched(
            persisted: persisted, observation: observation(), bootSession: bootSession,
            variants: variantAddedByHand(state))
    }

    /// Nine times in ten, the variants copy of `state` with a Thirds variant
    /// with no seats added by hand to one numbered workspace with room for
    /// it, under one of three names (a name it already has keeps that
    /// variant's memory); otherwise none, which changes no variant. A
    /// variant with no placements is what a variant change spreads windows
    /// over; with seats set only when asked, few windows sit in zones, so
    /// this comes often enough for a variant change to spread one. Drawn
    /// from `escapes`, like `templateWhileBuilding`.
    private mutating func variantAddedByHand(_ state: WorkspaceState) -> [Int: [VariantDefinition]] {
        var definitions = state.variantDefinitions
        let numbers = definitions.filter { $0.value.count < Workspace.maximumVariants }.keys.sorted()
        guard Double.random(in: 0..<1, using: &escapes) < 0.9, let number = numbers.randomElement(using: &escapes)
        else { return [:] }
        let name = "by hand \(Int.random(in: 1...3, using: &escapes))"
        guard definitions[number]?.contains(where: { $0.name == name }) == false else { return definitions }
        let thirds = [ZoneRect(0, 0, 1.0 / 3, 1), ZoneRect(1.0 / 3, 0, 1.0 / 3, 1), ZoneRect(2.0 / 3, 0, 1.0 / 3, 1)]
        definitions[number]?.append(VariantDefinition(name: name, zones: thirds))
        return definitions
    }

    /// An app activated with its focused window: often a window the core
    /// has parked, some of them of an app with a window shown in the active
    /// workspace, else any window of a running app (shown, untracked or
    /// none), sometimes an app koko never saw.
    private mutating func activated(_ state: WorkspaceState) -> Event {
        let active = Set(
            state.mainDisplay.flatMap { state.shownWorkspace(on: $0.id) }?.members.values.compactMap(\.window) ?? [])
        let shownHere = Set(
            state.windows.values.filter { window in
                guard active.contains(window.key), !window.isLeftAlone, case .shown = window.visibility else {
                    return false
                }
                return true
            }.map(\.binding.pid))
        let parked = state.windows.values.filter { if case .parked = $0.visibility { true } else { false } }
            .sorted { $0.key.rawValue < $1.key.rawValue }
        let roll = Double.random(in: 0..<1, using: &generator)
        let candidates = roll < 0.3 ? parked.filter { shownHere.contains($0.binding.pid) } : roll < 0.5 ? parked : []
        if let window = candidates.randomElement(using: &generator) {
            return .activated(pid: window.binding.pid, focusedWindow: window.binding.windowID)
        }
        guard let app = apps.randomElement(using: &generator), !chance(0.1) else {
            return .activated(pid: 9_999, focusedWindow: chance(0.5) ? nil : nextWindowID)
        }
        let focused = chance(0.1) ? nil : app.windows.randomElement(using: &generator)?.windowID
        return .activated(pid: app.pid, focusedWindow: focused)
    }

    private mutating func chance(_ probability: Double) -> Bool {
        Double.random(in: 0..<1, using: &generator) < probability
    }

    private var displays: [Display] { Self.setups[setup] }

    // MARK: Dragging

    /// A mouse-down, mostly on the title bar of a window the core shows, else
    /// on any window or anywhere around the displays; the core is told the
    /// window under the cursor, as the Engine would. The windows the core
    /// shows are listed in front, as they would be once the others are out
    /// of the way.
    private mutating func mouseDown(_ state: WorkspaceState) -> Event {
        let shown = Set(
            state.windows.values.filter { if case .shown = $0.visibility { true } else { false } }.map(
                \.binding.windowID))
        let listed = apps.flatMap(entries)
        let windowList = listed.filter { shown.contains($0.windowID) } + listed.filter { !shown.contains($0.windowID) }
        let targets = chance(0.8) ? windowList.filter { shown.contains($0.windowID) } : windowList
        let point: CGPoint
        if chance(0.9), let entry = targets.filter({ $0.layer == 0 }).randomElement(using: &generator) {
            let bounds = entry.bounds
            point = CGPoint(
                x: bounds.x + Double.random(in: 0..<max(bounds.width, 1), using: &generator),
                y: bounds.y + min(10, bounds.height / 2))
        } else {
            point = randomPoint(on: .anywhere)
        }
        let window = windowUnderCursor(point, in: windowList)
        isButtonDown = true
        drag = window.map { Drag(pid: $0.pid, windowID: $0.windowID, frame: $0.bounds, cursor: point) }
        return .pointer(.down(location: point, window: window))
    }

    /// The next step of the drag: a move (sometimes a nudge under the move
    /// threshold), a resize, a ⇧ change, or the drop. The grabbed window
    /// follows on the simulated desk; once it closed, the drop comes next.
    private mutating func continuedDrag() -> Event {
        guard var drag, let (app, window) = grabbedWindow(drag) else {
            let cursor = drag?.cursor ?? randomPoint(on: .anywhere)
            let frame = drag?.frame ?? Frame(x: cursor.x, y: cursor.y, width: 100, height: 100)
            endDrag()
            return .pointer(.up(location: cursor, frame: frame))
        }
        let roll = Double.random(in: 0..<1, using: &generator)
        if roll < 0.15 {
            drag.isShiftDown.toggle()
            self.drag = drag
            return .pointer(.shiftChanged(isShiftDown: drag.isShiftDown))
        }
        if roll < 0.35 {
            endDrag()
            dropped = Sighting(pid: drag.pid, windowID: drag.windowID)
            return .pointer(.up(location: drag.cursor, frame: drag.frame))
        }
        if roll < 0.85 {
            let target =
                chance(0.2)
                ? CGPoint(
                    x: drag.cursor.x + Double.random(in: -3...3, using: &generator),
                    y: drag.cursor.y + Double.random(in: -3...3, using: &generator))
                : randomPoint(on: chance(0.6) ? .main : chance(0.75) ? .another : .anywhere)
            drag.frame.x += target.x - drag.cursor.x
            drag.frame.y += target.y - drag.cursor.y
            drag.cursor = target
        } else {
            let dw = Double(Int.random(in: -300...300, using: &generator))
            let dh = Double(Int.random(in: -300...300, using: &generator))
            drag.frame.width = max(drag.frame.width + dw, 20)
            drag.frame.height = max(drag.frame.height + dh, 20)
            drag.cursor = CGPoint(x: drag.frame.x + drag.frame.width, y: drag.frame.y + drag.frame.height)
        }
        apps[app].windows[window].frame = drag.frame
        self.drag = drag
        return .pointer(.dragged(location: drag.cursor, frame: drag.frame))
    }

    private func grabbedWindow(_ drag: Drag) -> (app: Int, window: Int)? {
        guard let app = apps.firstIndex(where: { $0.pid == drag.pid }),
            let window = apps[app].windows.firstIndex(where: { $0.windowID == drag.windowID })
        else { return nil }
        return (app, window)
    }

    private mutating func endDrag() {
        drag = nil
        isButtonDown = false
    }

    private enum Area {
        case main, another, anywhere
    }

    /// A point on the main display, on another one (the main one when there
    /// is no other), or anywhere within 200 points of the displays.
    private mutating func randomPoint(on area: Area) -> CGPoint {
        let everywhere = displays.map(\.frame.rect).reduce(CGRect.null) { $0.union($1) }.insetBy(dx: -200, dy: -200)
        let main = displays.first(where: \.isMain)?.frame.rect ?? everywhere
        let rect =
            switch area {
            case .main: main
            case .another: displays.filter { !$0.isMain }.randomElement(using: &generator)?.frame.rect ?? main
            case .anywhere: everywhere
            }
        return CGPoint(
            x: Double.random(in: rect.minX..<rect.maxX, using: &generator),
            y: Double.random(in: rect.minY..<rect.maxY, using: &generator))
    }

    // MARK: The desk

    /// One random change to the desk, or none. Now and then at least 10
    /// minutes pass first, so waiting places expire between the relaunches
    /// that renew them; drawn from `escapes`, so the main stream does not move.
    private mutating func changeTheDesk() {
        time += .milliseconds(Int.random(in: 1...3_000, using: &generator))
        if Double.random(in: 0..<1, using: &escapes) < 0.01 {
            time += .seconds(Int.random(in: 600...3_600, using: &escapes))
        }
        switch Double.random(in: 0..<1, using: &generator) {
        case ..<0.25: openWindow()
        case ..<0.37: closeWindow()
        case ..<0.43: swapTab()
        case ..<0.58:
            let frame = randomFrame()
            changeOneWindow { $0.frame = frame }
        case ..<0.66: changeOneWindow { $0.isMinimized.toggle() }
        case ..<0.69: changeOneWindow { $0.isFullscreen.toggle() }
        case ..<0.74:
            let title = randomTitle()
            changeOneWindow { $0.title = title }
        case ..<0.78:
            changeOneApp { app in
                for index in app.windows.indices { app.windows[index].isAppHidden.toggle() }
            }
        case ..<0.84: changeOneApp { $0.isAnswering.toggle() }
        case ..<0.89: launchApp()
        case ..<0.93: quitApp()
        case ..<0.97: setup = Int.random(in: 0..<Self.setups.count, using: &generator)
        default: isSessionLocked.toggle()
        }
    }

    private mutating func launchApp() {
        apps.append(
            App(
                bundleID: BundleID(rawValue: "app.\(nextPID % 4)"), pid: nextPID,
                policy: chance(0.85) ? .regular : chance(0.5) ? .accessory : .prohibited, isKoko: chance(0.03),
                isAnswering: true, windows: []))
        nextPID += 1
    }

    /// One running app restarted: a new pid, so a new process start, and
    /// new window ids for its windows. Drawn from `escapes`, so the main
    /// stream does not move.
    private mutating func restartOneApp() {
        guard let index = apps.indices.randomElement(using: &escapes) else { return }
        apps[index].pid = nextPID
        nextPID += 1
        for window in apps[index].windows.indices where apps[index].windows[window].windowID != 0 {
            parked.remove(apps[index].windows[window].windowID)
            apps[index].windows[window].windowID = newWindowID()
        }
    }

    private mutating func quitApp() {
        guard let index = apps.indices.randomElement(using: &generator) else { return }
        let app = apps.remove(at: index)
        if chance(0.5) { lingering = entries(of: app) }
    }

    private mutating func openWindow() {
        if apps.isEmpty || chance(0.1) { launchApp() }
        guard let index = apps.indices.randomElement(using: &generator) else { return }
        let window = newWindow()
        apps[index].windows.append(window)
    }

    private mutating func closeWindow() {
        guard let (app, window) = randomWindow() else { return }
        apps[app].windows.remove(at: window)
    }

    /// A parked window that moves back onto a display by itself, any
    /// connected one. Only while the displays are the ones `state` knows:
    /// after a configuration change the core leaves parked windows to the
    /// desk re-assert.
    private mutating func escape(seenBy state: WorkspaceState) {
        guard state.displays.allSatisfy(displays.contains), displays.allSatisfy(state.displays.contains) else { return }
        let escapable = apps.indices.flatMap { app in
            apps[app].windows.indices.filter { parked.contains(apps[app].windows[$0].windowID) }.map { (app, $0) }
        }
        guard let (app, window) = escapable.randomElement(using: &generator),
            let display = displays.randomElement(using: &escapes)?.frame.rect
        else { return }
        let centre = CGPoint(
            x: Double.random(in: display.minX..<display.maxX, using: &generator),
            y: Double.random(in: display.minY..<display.maxY, using: &generator))
        apps[app].windows[window].frame.x = centre.x - apps[app].windows[window].frame.width / 2
        apps[app].windows[window].frame.y = centre.y - apps[app].windows[window].frame.height / 2
        parked.remove(apps[app].windows[window].windowID)
    }

    /// Now and then a window the core shows is moved, by Accessibility or
    /// by a drag koko did not follow, until it is centred on a display
    /// other than its own, so that it is put back. Only while the displays
    /// are the ones `state` knows, as for an escape.
    private mutating func crossOneShownWindow(seenBy state: WorkspaceState) {
        guard Double.random(in: 0..<1, using: &escapes) < 0.3,
            state.displays.allSatisfy(displays.contains), displays.allSatisfy(state.displays.contains)
        else { return }
        let shown = state.windows.values.filter { if case .shown = $0.visibility { true } else { false } }
            .sorted { $0.key.rawValue < $1.key.rawValue }
        guard let window = shown.randomElement(using: &escapes),
            let display = displays.filter({ $0.id != window.display }).randomElement(using: &escapes)?.frame.rect,
            let app = apps.firstIndex(where: { $0.pid == window.binding.pid }),
            let index = apps[app].windows.firstIndex(where: { $0.windowID == window.binding.windowID })
        else { return }
        let centre = CGPoint(
            x: Double.random(in: display.minX..<display.maxX, using: &escapes),
            y: Double.random(in: display.minY..<display.maxY, using: &escapes))
        apps[app].windows[index].frame.x = centre.x - apps[app].windows[index].frame.width / 2
        apps[app].windows[index].frame.y = centre.y - apps[app].windows[index].frame.height / 2
    }

    /// When a display shows a workspace that seats an app with no app rule
    /// and holds no window of it, now and then a new standard window of that
    /// app, running and not hidden, opens centred on another display whose
    /// workspace does not seat it, so that it goes to its seat on the first
    /// display: the other draws seldom meet that desk. Only in the normal
    /// view with no name prompt, the button up and the displays the ones
    /// `state` knows. Drawn from `escapes`, like `crossOneShownWindow`, and
    /// only then, so that it barely changes which other events a seed draws.
    private mutating func openSeatedWindowElsewhere(seenBy state: WorkspaceState) {
        guard state.desk.view == .normal, state.namePrompt == nil, !isButtonDown, !isSessionLocked,
            state.displays.allSatisfy(displays.contains), displays.allSatisfy(state.displays.contains)
        else { return }
        func seats(_ workspace: Workspace?) -> Set<BundleID> {
            guard let arrangement = workspace?.arrangements[state.currentConfiguration],
                let layout = arrangement.zoneLayout
            else { return [] }
            return Set(layout.zones.flatMap { arrangement.seats[$0.id] ?? [] })
        }
        let ruled = Set(state.appRules.map(\.app))
        let openings = displays.flatMap { seatDisplay in
            let workspace = state.shownWorkspace(on: seatDisplay.id)
            let present = Set(workspace?.members.values.map(\.app) ?? [])
            return seats(workspace).subtracting(present).subtracting(ruled).sorted { $0.rawValue < $1.rawValue }
                .flatMap { app in
                    displays.filter { $0.id != seatDisplay.id && !seats(state.shownWorkspace(on: $0.id)).contains(app) }
                        .flatMap { display in
                            apps.indices.filter {
                                apps[$0].bundleID == app && !apps[$0].isKoko && apps[$0].isAnswering
                                    && apps[$0].policy == .regular && !apps[$0].windows.contains(where: \.isAppHidden)
                            }
                            .map { (app: $0, display: display) }
                        }
                }
        }
        guard !openings.isEmpty, Double.random(in: 0..<1, using: &escapes) < 0.3,
            let (app, display) = openings.randomElement(using: &escapes)
        else { return }
        let visible = display.visibleFrame
        apps[app].windows.append(
            WindowCandidate(
                role: "AXWindow", subrole: "AXStandardWindow", windowID: newWindowID(),
                frame: Frame(
                    x: visible.x + visible.width / 4, y: visible.y + visible.height / 4, width: visible.width / 2,
                    height: visible.height / 2), title: "Window 1"))
    }

    /// A window left alone comes back: restored from the Dock, out of native
    /// fullscreen, or its app unhidden, which unhides every window of the
    /// app. Mostly one that `state` tracks, since many left-alone windows
    /// are ones koko never manages.
    private mutating func bringBackOneLeftAloneWindow(seenBy state: WorkspaceState) {
        let tracked = Set(state.windows.values.map { Sighting(pid: $0.binding.pid, windowID: $0.binding.windowID) })
        let onlyTracked = chance(0.8)
        let leftAlone = apps.indices.flatMap { app in
            apps[app].windows.indices.filter {
                let window = apps[app].windows[$0]
                guard !onlyTracked || tracked.contains(Sighting(pid: apps[app].pid, windowID: window.windowID)) else {
                    return false
                }
                return window.isMinimized || window.isAppHidden || window.isFullscreen
            }.map { (app, $0) }
        }
        guard let (app, window) = leftAlone.randomElement(using: &generator) else { return }
        apps[app].windows[window].isMinimized = false
        apps[app].windows[window].isFullscreen = false
        for index in apps[app].windows.indices { apps[app].windows[index].isAppHidden = false }
    }

    /// A native-tab switch: one window keeps everything but its CoreGraphics id.
    private mutating func swapTab() {
        let windowID = newWindowID()
        changeOneWindow { $0.windowID = windowID }
    }

    private mutating func randomWindow() -> (app: Int, window: Int)? {
        let withWindows = apps.indices.filter { !apps[$0].windows.isEmpty }
        guard let app = withWindows.randomElement(using: &generator),
            let window = apps[app].windows.indices.randomElement(using: &generator)
        else { return nil }
        return (app, window)
    }

    private mutating func changeOneWindow(_ change: (inout WindowCandidate) -> Void) {
        guard let (app, window) = randomWindow() else { return }
        change(&apps[app].windows[window])
    }

    private mutating func changeOneApp(_ change: (inout App) -> Void) {
        guard let index = apps.indices.randomElement(using: &generator) else { return }
        change(&apps[index])
    }

    private mutating func newWindowID() -> UInt32 {
        defer { nextWindowID += 1 }
        return nextWindowID
    }

    /// A window of any kind; most are standard and open on the main display.
    private mutating func newWindow() -> WindowCandidate {
        let windowID = chance(0.03) ? 0 : newWindowID()
        return WindowCandidate(
            role: chance(0.95) ? "AXWindow" : "AXSheet",
            subrole: subroles[Int.random(in: 0..<subroles.count, using: &generator)], windowID: windowID,
            layer: chance(0.85) ? 0 : [3, 8, 25, -1][Int.random(in: 0..<4, using: &generator)],
            frame: randomFrame(), isPositionSettable: chance(0.95), isMinimized: chance(0.05),
            isFullscreen: chance(0.03), title: randomTitle())
    }

    /// A frame centred on the main display, on another display, or anywhere
    /// within 500 points of the displays, so some sit on no display at all.
    private mutating func randomFrame() -> Frame {
        let width = Double(Int.random(in: 20...2_000, using: &generator))
        let height = Double(Int.random(in: 20...1_400, using: &generator))
        let area: CGRect
        if chance(0.6), let main = displays.first(where: \.isMain) {
            area = main.frame.rect
        } else if chance(0.5), let other = displays.filter({ !$0.isMain }).randomElement(using: &generator) {
            area = other.frame.rect
        } else {
            area = displays.map(\.frame.rect).reduce(CGRect.null) { $0.union($1) }.insetBy(dx: -500, dy: -500)
        }
        let centreX = Double.random(in: area.minX..<area.maxX, using: &generator)
        let centreY = Double.random(in: area.minY..<area.maxY, using: &generator)
        return Frame(x: centreX - width / 2, y: centreY - height / 2, width: width, height: height)
    }

    private mutating func randomTitle() -> String? {
        chance(0.2) ? nil : chance(0.2) ? "" : "Window \(Int.random(in: 1...50, using: &generator))"
    }

    // MARK: Observing the desk

    /// CoreGraphics lists every window with an id, whether its app answers or not.
    private func entries(of app: App) -> [WindowListEntry] {
        app.windows.filter { $0.windowID != 0 }.map {
            WindowListEntry(windowID: $0.windowID, pid: app.pid, layer: $0.layer, bounds: $0.frame)
        }
    }

    /// The desk as macOS would report it now; now and then a wake glitch reports no display.
    private mutating func observation() -> Observation {
        let observed = apps.map { app in
            ObservedApp(
                bundleID: app.bundleID, pid: app.pid, processStart: Double(app.pid), activationPolicy: app.policy,
                isKoko: app.isKoko, answer: app.isAnswering ? .answered(app.windows) : .notAnswering)
        }
        let windowList = apps.flatMap(entries) + lingering
        lingering = []
        return Observation(
            displays: chance(0.03) ? [] : displays, windowList: windowList, apps: observed,
            runningPIDs: Set(apps.map(\.pid)), frontmostWindow: windowList.randomElement(using: &generator)?.windowID,
            isSessionLocked: isSessionLocked, isLeftMouseDown: isButtonDown || chance(0.1), time: time)
    }
}
