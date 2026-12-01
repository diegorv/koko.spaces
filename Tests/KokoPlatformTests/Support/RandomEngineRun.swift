import CoreGraphics
import KokoCore
import KokoPlatform

/// One seeded random run of the Engine over the fakes (SW-22, SW-47), the
/// shell's counterpart of the core's `RandomEvents`. Each step is one input
/// from the user, an app, macOS or the clock, delivered through the fakes and
/// the Engine's entry points, never its private helpers. After each step the
/// run drains the Engine (pointer, launch, scan, window-id check, the event
/// loop, writes, and effects unless calls are held) and checks it; the
/// first failed check ends the run, and every message names the seed.
@MainActor
final class RandomEngineRun {
    /// What one step did, as the guard test counts it.
    indirect enum Input: Hashable {
        case grant, revocation, sameReading
        case windowOpened(isSignalled: Bool)
        case windowClosed, windowMoved, titleChanged
        case appLaunched, appQuit, displaysChanged
        case appActivated, focusChanged
        case menuSwitch, menuNewWorkspace
        /// ⌃⌥⌘→ or ⌃⌥⌘←, sent as the hotkey service sends it.
        case reorderHotkey
        /// A `koko` command sent through `perform`, as the command socket sends it.
        case cliRequest(CLICommand)
        case pointerDown, pointerDrag, pointerUp
        case callsHeld, callsReleased, nextCallFails, appStopsAnswering, appAnswersAgain
        case clockAdvanced(isPastTitleWriteDelay: Bool)
        /// A scan held in flight while another input arrives.
        case scanHeld(during: Input)
        /// Two inputs with no drain between them, as when both land before
        /// the main actor runs the tasks the first one started.
        case together(Input, Input)
        case quit
        /// The input found nothing to act on (no window to close, a menu that is disabled).
        case nothing
    }

    /// The `koko` commands the CLI input sends.
    enum CLICommand: Hashable {
        case `switch`, new, template, variant, save, sendWindow, zoneWindow, focus, ruleSet, ruleRemove, prefer
        case variantAdd, variantRename, variantDelete, seat, unseat, moveWorkspace, swap, focusDisplay
    }

    private enum Kind: CaseIterable {
        case trust, openWindow, closeWindow, moveWindow, retitle, launchApp, quitApp, changeDisplays, activate
        case menu, pointer, clock, holdCalls, releaseCalls, fail, holdScan, pair, cli
    }

    /// The window-system reads and writes the checks count while koko is not trusted.
    private struct Counts: Equatable {
        var observations: Int
        var windowIDReads: Int
        var calls: Int
        var positionWrites: Int
    }

    private static let laptop = Display(
        id: DisplayID(uuid: "37D8832A-2D66-02CA-B9F7-8F30A301B230", index: 0),
        frame: Frame(x: 0, y: 0, width: 1512, height: 982),
        visibleFrame: Frame(x: 0, y: 33, width: 1512, height: 949),
        isMain: true)
    private static let side = Display(
        id: DisplayID(uuid: "9A1C55E0-4B1F-4C3D-8E2A-7D6B5C4A3B21", index: 0),
        frame: Frame(x: 1512, y: 0, width: 2560, height: 1440),
        visibleFrame: Frame(x: 1512, y: 0, width: 2560, height: 1415),
        isMain: false)
    private static let monitor = Display(
        id: DisplayID(uuid: "5E3B2C1A-0F9D-4E8B-A7C6-1D2E3F4A5B6C", index: 0),
        frame: Frame(x: 0, y: 0, width: 2560, height: 1440),
        visibleFrame: Frame(x: 0, y: 25, width: 2560, height: 1415),
        isMain: true)
    private static let displaySetups = [[laptop], [laptop, side], [monitor]]
    private static let bundleIDs = [
        "com.apple.Terminal", "com.apple.Notes", "com.google.Chrome", "com.apple.Safari", "com.example.Editor",
    ]

    let seed: UInt64
    let engine: Engine
    let windowSystem: FakeWindowSystem
    let file = FakeRuntimeStateFile()
    /// Every input in order.
    private(set) var inputs: [Input] = []
    /// The step each restore, park or focus arrived in, in the order of the window system's calls.
    private(set) var callSteps: [Int] = []
    /// The failed checks, each naming the seed, the step and its input.
    private(set) var failures: [String] = []
    /// The restores, parks and focuses that were held or made to fail.
    private(set) var heldOrFailedCallCount = 0
    /// The windows that joined a workspace on a display other than the main one.
    private(set) var joinsOnAnotherDisplay = 0
    /// The parked windows an observation saw centred on a display other than
    /// the main one (`moveWindow` moves parked windows too) that kept their
    /// workspace.
    private(set) var parkedSeenOnAnotherDisplay = 0
    /// The `koko` commands that changed the desk, dry runs aside.
    private(set) var commandChanges = 0
    /// The reorders that gave a workspace another number.
    private(set) var reorders = 0

    private var rng: SplitMix64
    /// Draws which display a new frame or the pointer lands on apart from
    /// `rng`, so that adding that draw barely changes which other inputs a
    /// seed draws.
    private var displayDraws: SplitMix64
    /// Draws `koko focus-display` apart from `rng`, so that it takes no
    /// draw from it.
    private var focusDisplayDraws: SplitMix64
    /// Draws ⌃⌥⌘→ and ⌃⌥⌘← apart from `rng`, so that it takes no draw from it.
    private var reorderDraws: SplitMix64
    /// Draws a hidden workspace for a workspace-scoped command apart from
    /// `rng`, so that it takes no draw from it.
    private var workspaceDraws: SplitMix64
    private let scheduler = FakeScheduler()
    private let trustSource: FakeTrustSource
    private let displayProvider = FakeDisplayProvider(displays: [laptop])
    private let mouseTap = FakeMouseTap()
    private let shiftKey = FakeShiftKey()
    private let pointer: PointerService
    /// Stands in for the observation triggers, a service: a trigger reaches
    /// the Engine only while it is started, as the live one only listens then.
    private let triggers = FakeService()

    private var step = 0
    private var nextPID: Int32 = 600
    private var nextWindowID: UInt32 = 100
    private var nextTitle = 0
    /// The windows of apps that stopped answering, to give back when they answer again.
    private var silenced: [Int32: [WindowCandidate]] = [:]
    private var cursor = CGPoint(x: 100, y: 100)
    /// The window the user drags with the button down, if any.
    private var dragged: LiveBinding?
    private var failsNextCall = false

    /// False until `launched` is handled: the state before it has no
    /// workspace, which the invariants do not allow.
    private var hasLaunched = false
    /// The persisted part of the state after each event handled.
    private var handled: [WorkspaceState] = []
    /// For each restore, park or focus, the events (indices into `handled`)
    /// whose effects hold it and whose call has not arrived yet, oldest
    /// first; quit's are kept apart.
    private var eventsAwaitingCall: [String: [Int]] = [:]
    private var quitCalls: Set<String> = []
    /// The runtime state last written, as read at write count `writtenCount`.
    private var written: WorkspaceState?
    private var writtenCount = 0
    /// The latest index into `handled` whose state is on disk, titles aside.
    private var writtenIndex = 0
    /// The counts when koko last stopped being trusted; nil while trusted.
    private var untrustedCounts: Counts?
    /// When the written state was first seen lagging behind only in titles
    /// since the write at count `lagWriteCount`.
    private var titlesLagSince: Duration?
    private var lagWriteCount = 0

    init(seed: UInt64) {
        self.seed = seed
        rng = SplitMix64(seed: seed)
        displayDraws = SplitMix64(seed: ~seed)
        focusDisplayDraws = SplitMix64(seed: seed ^ 0x8CB9_2BA7_2F3D_8DD7)
        reorderDraws = SplitMix64(seed: seed ^ 0x2545_F491_4F6C_DD1D)
        workspaceDraws = SplitMix64(seed: seed ^ 0x9E37_79B9_7F4A_7C15)
        // Even seeds launch already trusted, odd ones wait for a grant.
        trustSource = FakeTrustSource(initial: seed % 2 == 0)
        windowSystem = FakeWindowSystem(apps: [
            Self.app(
                pid: 501, "com.apple.Terminal",
                windows: [
                    Self.window(11, Frame(x: 40, y: 60, width: 800, height: 500), title: "~"),
                    Self.window(12, Frame(x: 600, y: 200, width: 800, height: 500)),
                ]),
            Self.app(
                pid: 502, "com.apple.Notes", windows: [Self.window(21, Frame(x: 400, y: 300, width: 600, height: 400))]),
        ])
        pointer = PointerService(
            mouseTap: mouseTap, windowSystem: windowSystem, scheduler: scheduler,
            isShiftDown: { [shiftKey] in shiftKey.read() })
        engine = Engine(
            displayProvider: displayProvider, windowSystem: windowSystem, runtimeStateFile: file,
            bootSession: BootSessionID(rawValue: 1), trustSource: trustSource,
            nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [pointer, triggers],
            hud: FakeHUD(), scheduler: scheduler)
        pointer.connect(to: engine)
        engine.didHandle = { [weak self] in self?.handled($0, $1) }
        windowSystem.willCall = { [weak self] in self?.willCall($0) }
    }

    private static func app(pid: Int32, _ bundleID: String, windows: [WindowCandidate]) -> ObservedApp {
        ObservedApp(
            bundleID: BundleID(rawValue: bundleID), pid: pid, processStart: Double(pid) * 10,
            activationPolicy: .regular, isKoko: false, answer: .answered(windows))
    }

    private static func window(_ windowID: UInt32, _ frame: Frame, title: String? = nil) -> WindowCandidate {
        WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: windowID, frame: frame, title: title)
    }

    /// Runs `steps` random steps, then quit, checking after each one.
    func run(steps: Int) async {
        engine.start()
        noteTrust()
        for number in 1...steps + 1 {
            step = number
            let input = number > steps ? await quit() : await randomInput()
            inputs.append(input)
            if !(await drain()) { fail(input, "a task was still running after the drain") }
            check(input)
            guard failures.isEmpty else { break }
        }
        // A run cut short lets its held calls finish, so its call log is complete when it returns.
        if inputs.last != .quit {
            await releaseHeldCalls()
            _ = await drain()
            engine.finish()
        }
    }

    // MARK: Inputs

    private func randomInput(allowsCompound: Bool = true) async -> Input {
        let isTrusted = engine.trust == .trusted
        if let reorder = reorderHotkey(isTrusted: isTrusted) { return reorder }
        let weights: [Kind: UInt64] = [
            .trust: isTrusted ? 2 : 12, .openWindow: 10, .closeWindow: 5, .moveWindow: 5, .retitle: 6,
            .launchApp: 3, .quitApp: 2, .changeDisplays: 2, .activate: 10, .menu: 6, .pointer: 15, .clock: 12,
            .holdCalls: 2, .releaseCalls: 3, .fail: 3, .holdScan: allowsCompound ? 5 : 0,
            .pair: allowsCompound ? 5 : 0, .cli: 12,
        ]
        var roll = rng.next() % Kind.allCases.reduce(0) { $0 + weights[$1, default: 0] }
        var kind = Kind.trust
        for candidate in Kind.allCases {
            let weight = weights[candidate, default: 0]
            if roll < weight {
                kind = candidate
                break
            }
            roll -= weight
        }
        switch kind {
        case .trust: return readTrust()
        case .openWindow: return openWindow()
        case .closeWindow: return closeWindow()
        case .moveWindow: return moveWindow()
        case .retitle: return retitle()
        case .launchApp: return launchApp()
        case .quitApp: return quitApp()
        case .changeDisplays: return changeDisplays()
        case .activate: return activate()
        case .menu: return chooseFromMenu()
        case .cli: return await sendCommand()
        case .pointer: return usePointer()
        case .clock: return advanceClock()
        case .holdCalls:
            windowSystem.holdsCalls = true
            return .callsHeld
        case .releaseCalls:
            guard windowSystem.holdsCalls else { return .nothing }
            await releaseHeldCalls()
            return .callsReleased
        case .fail: return failSomething()
        case .holdScan: return await holdScan()
        case .pair:
            // Half the time a trust reading lands right behind the first input.
            let first = await randomInput(allowsCompound: false)
            return .together(first, chance(50) ? readTrust() : await randomInput(allowsCompound: false))
        }
    }

    /// Now and then, while trusted (the hotkeys are registered then),
    /// ⌃⌥⌘→ or ⌃⌥⌘←. Drawn from `reorderDraws` alone.
    private func reorderHotkey(isTrusted: Bool) -> Input? {
        guard reorderDraws.next() % 100 < 2, isTrusted else { return nil }
        engine.send(.reorderWorkspace(reorderDraws.next() % 2 == 0 ? .right : .left))
        return .reorderHotkey
    }

    private func chance(_ percent: UInt64) -> Bool {
        rng.next() % 100 < percent
    }

    private func number(in range: ClosedRange<Int>) -> Int {
        Int.random(in: range, using: &rng)
    }

    /// Runs `action` only while the observation triggers listen; false when it did not run.
    @discardableResult
    private func trigger(_ action: () -> Void) -> Bool {
        guard triggers.calls.last == .start else { return false }
        action()
        return true
    }

    private func readTrust() -> Input {
        let wasTrusted = engine.trust == .trusted
        let reading = wasTrusted ? chance(50) : chance(80)
        trustSource.report(reading)
        noteTrust()
        return reading == wasTrusted ? .sameReading : reading ? .grant : .revocation
    }

    private func noteTrust() {
        if engine.trust == .trusted {
            untrustedCounts = nil
        } else if untrustedCounts == nil {
            untrustedCounts = counts
        }
    }

    private var counts: Counts {
        Counts(
            observations: windowSystem.observationCount, windowIDReads: windowSystem.windowIDReadCount,
            calls: windowSystem.calls.count, positionWrites: windowSystem.positionWrites.count)
    }

    /// The answering apps' indices in the window table.
    private var answeringApps: [Int] {
        windowSystem.apps.indices.filter {
            if case .answered = windowSystem.apps[$0].answer { true } else { false }
        }
    }

    /// Every window of an answering app, front to back as the fake lists them.
    private var windows: [(binding: LiveBinding, window: WindowCandidate)] {
        windowSystem.apps.flatMap { app -> [(binding: LiveBinding, window: WindowCandidate)] in
            guard case .answered(let windows) = app.answer else { return [] }
            return windows.map {
                (LiveBinding(pid: app.pid, processStart: app.processStart, windowID: $0.windowID), $0)
            }
        }
    }

    private func editWindows(ofAppAt index: Int, _ change: (inout [WindowCandidate]) -> Void) {
        guard case .answered(var windows) = windowSystem.apps[index].answer else { return }
        change(&windows)
        windowSystem.apps[index].answer = .answered(windows)
    }

    /// The visible frame of a display of the current setup: mostly the main
    /// one, else another one when there is one.
    private func randomArea() -> Frame {
        let main = displayProvider.displays.first(where: \.isMain) ?? Self.laptop
        let others = displayProvider.displays.filter { !$0.isMain }
        guard displayDraws.next() % 100 >= 60, let other = others.randomElement(using: &displayDraws) else {
            return main.visibleFrame
        }
        return other.visibleFrame
    }

    private func randomFrame() -> Frame {
        let area = randomArea()
        let width = Double(number(in: 300...800))
        let height = Double(number(in: 200...600))
        return Frame(
            x: area.x + Double(number(in: 0...max(0, Int(area.width - width)))),
            y: area.y + Double(number(in: 0...max(0, Int(area.height - height)))), width: width, height: height)
    }

    private func newWindow() -> WindowCandidate {
        defer { nextWindowID += 1 }
        return Self.window(nextWindowID, randomFrame(), title: chance(50) ? "document \(nextWindowID)" : nil)
    }

    private func openWindow() -> Input {
        guard let index = answeringApps.randomElement(using: &rng) else { return launchApp() }
        let window = newWindow()
        editWindows(ofAppAt: index) { $0.append(window) }
        // A window whose Accessibility notification never came is found by the window-id check.
        let isSignalled = chance(80)
        if isSignalled, !trigger({ engine.requestScan() }) { return .nothing }
        return .windowOpened(isSignalled: isSignalled)
    }

    private func closeWindow() -> Input {
        guard let closed = windows.randomElement(using: &rng),
            let index = windowSystem.apps.firstIndex(where: { $0.pid == closed.binding.pid })
        else { return .nothing }
        editWindows(ofAppAt: index) { $0.removeAll { $0.windowID == closed.binding.windowID } }
        return trigger { engine.requestScan() } ? .windowClosed : .nothing
    }

    private func moveWindow() -> Input {
        guard let moved = windows.randomElement(using: &rng) else { return .nothing }
        let frame = randomFrame()
        windowSystem.move(moved.binding) {
            $0.x = frame.x
            $0.y = frame.y
        }
        return trigger { engine.requestScan() } ? .windowMoved : .nothing
    }

    private func retitle() -> Input {
        guard let window = windows.randomElement(using: &rng),
            let index = windowSystem.apps.firstIndex(where: { $0.pid == window.binding.pid })
        else { return .nothing }
        nextTitle += 1
        let title = "title \(nextTitle)"
        editWindows(ofAppAt: index) { windows in
            for i in windows.indices where windows[i].windowID == window.binding.windowID { windows[i].title = title }
        }
        return trigger { engine.requestScan() } ? .titleChanged : .nothing
    }

    private func launchApp() -> Input {
        let bundleID = Self.bundleIDs.randomElement(using: &rng) ?? "com.example.Editor"
        let windows = (0..<number(in: 1...2)).map { _ in newWindow() }
        windowSystem.apps.append(Self.app(pid: nextPID, bundleID, windows: windows))
        nextPID += 1
        return trigger { engine.requestScan() } ? .appLaunched : .nothing
    }

    private func quitApp() -> Input {
        guard let index = windowSystem.apps.indices.randomElement(using: &rng) else { return .nothing }
        silenced[windowSystem.apps[index].pid] = nil
        windowSystem.apps.remove(at: index)
        return trigger { engine.requestScan() } ? .appQuit : .nothing
    }

    private func changeDisplays() -> Input {
        let others = Self.displaySetups.filter { $0 != displayProvider.displays }
        guard let setup = others.randomElement(using: &rng) else { return .nothing }
        displayProvider.displays = setup
        return trigger { engine.requestScan() } ? .displaysChanged : .nothing
    }

    /// ⌘Tab, the Dock or a click: NSWorkspace names the app, Accessibility its focused window.
    private func activate() -> Input {
        guard let app = windowSystem.apps.randomElement(using: &rng) else { return .nothing }
        let focused = windows.filter { $0.binding.pid == app.pid }.randomElement(using: &rng)?.binding.windowID
        windowSystem.frontmostWindow = focused
        if chance(50) {
            return trigger { engine.requestScan(thenActivate: app.pid) } ? .appActivated : .nothing
        }
        let isDelivered = trigger {
            engine.send(.activated(pid: app.pid, focusedWindow: focused))
            engine.requestScan(thenActivate: app.pid)
        }
        return isDelivered ? .focusChanged : .nothing
    }

    private func chooseFromMenu() -> Input {
        let menu = StatusMenuModel(
            state: engine.state, trust: engine.trust, isNativeTilingOn: false)
        guard menu.canSwitch else { return .nothing }
        let rows = menu.items.filter { if case .workspace = $0 { true } else { false } }
        if chance(75), let row = rows.randomElement(using: &rng) {
            engine.choose(row)
            return .menuSwitch
        }
        engine.choose(.newWorkspace)
        return .menuNewWorkspace
    }

    /// Mostly `koko switch` with a random workspace and display selector,
    /// each mostly one that exists, now and then `koko new` with a name or
    /// none on a random display selector, or `koko template`, `koko variant`
    /// or `koko save` (`applyOrSave`), or `koko variant-add`,
    /// `variant-rename` or `variant-delete` (`editVariant`), or `koko seat`
    /// or `koko unseat` (`seatOrUnseat`), or `koko send --window`,
    /// `koko zone --window` or `koko focus` (`byWindowKey`), or `koko rule-set`,
    /// `rule-remove` or `prefer` (`changeRules`), or `koko move-workspace`
    /// or `koko swap` with a random workspace and a display selector that is
    /// never nil, or `koko focus-display` (`focusDisplay`);
    /// each now and then a dry run, with an if-revision that is missing,
    /// current or stale.
    private func sendCommand() async -> Input {
        let state = engine.state
        if let input = await focusDisplay(state) { return input }
        if chance(30) { return await applyOrSave(state) }
        if chance(15) { return await editVariant(state) }
        if chance(25) { return await byWindowKey(state) }
        if chance(20) {
            let names: [String?] = ["Mail", nil, " Code "]
            let request = CommandRequest.new(
                name: names.randomElement(using: &rng) ?? nil, display: randomDisplaySelector(state),
                isDryRun: chance(25), ifRevision: randomIfRevision())
            await send(request)
            return .cliRequest(.new)
        }
        if chance(30) { return await changeRules(state) }
        if chance(25) { return await seatOrUnseat(state) }
        let workspaces = state.workspaces.flatMap { workspace in
            [workspace.number.map(String.init), "id:\(workspace.id.rawValue)", workspace.name].compactMap { $0 }
        }
        let workspace = chance(85) ? workspaces.randomElement(using: &rng) ?? "1" : "\(number(in: 1...9))"
        if chance(20) {
            let display = displaySelectors(state).randomElement(using: &rng) ?? "main"
            let (isDryRun, ifRevision) = (chance(25), randomIfRevision())
            if chance(50) {
                await send(.swap(workspace: workspace, display: display, isDryRun: isDryRun, ifRevision: ifRevision))
                return .cliRequest(.swap)
            }
            await send(
                .moveWorkspace(workspace: workspace, display: display, isDryRun: isDryRun, ifRevision: ifRevision))
            return .cliRequest(.moveWorkspace)
        }
        let request = CommandRequest.switch(
            workspace: workspace, display: randomDisplaySelector(state), isDryRun: chance(25),
            ifRevision: randomIfRevision())
        await send(request)
        return .cliRequest(.switch)
    }

    /// Now and then `koko focus-display` with any display selector, some
    /// naming no connected display, now and then a dry run, with an
    /// if-revision that is missing, current or stale. Drawn from
    /// `focusDisplayDraws` alone.
    private func focusDisplay(_ state: WorkspaceState) async -> Input? {
        guard focusDisplayDraws.next() % 100 < 6 else { return nil }
        let display = displaySelectors(state).randomElement(using: &focusDisplayDraws) ?? "main"
        let isDryRun = focusDisplayDraws.next() % 100 < 25
        let ifRevision: String? =
            switch focusDisplayDraws.next() % 4 {
            case 0: engine.revision
            case 1: "0:0"
            default: nil
            }
        await send(.focusDisplay(display: display, isDryRun: isDryRun, ifRevision: ifRevision))
        return .cliRequest(.focusDisplay)
    }

    /// A workspace selector for a workspace-scoped command: the workspace
    /// a display shows, that display drawn as `randomDisplaySelector` draws
    /// one, so `rng` gives the same draws as for a display; a selector that
    /// names no connected display names no workspace either. Now and then,
    /// drawn from `workspaceDraws` alone, a hidden workspace instead.
    private func randomWorkspaceSelector(_ state: WorkspaceState) -> String {
        let display = randomDisplaySelector(state)
        let hidden = state.workspaces.filter { !state.desk.shown.values.contains($0.id) }
        if workspaceDraws.next() % 100 < 30, let workspace = hidden.randomElement(using: &workspaceDraws) {
            return "id:\(workspace.id.rawValue)"
        }
        guard case .success(let shownOn) = CommandResolver.display(display, in: state),
            let workspace = state.desk.shown[shownOn]
        else { return "Nope" }
        return "id:\(workspace.rawValue)"
    }

    /// `koko template` with a built-in name in any case or one that does
    /// not exist, `koko variant` with a number or a name that may name no
    /// variant, or `koko save` with a new, taken or built-in name, with or
    /// without `--overwrite`, each on a random workspace selector.
    private func applyOrSave(_ state: WorkspaceState) async -> Input {
        let workspace = randomWorkspaceSelector(state)
        let (isDryRun, ifRevision) = (chance(25), randomIfRevision())
        switch number(in: 0...2) {
        case 0:
            let names = BuiltInTemplates.all.map(\.name) + ["thirds", "Nope"]
            await send(
                .template(
                    name: names.randomElement(using: &rng) ?? "Halves", workspace: workspace, isDryRun: isDryRun,
                    ifRevision: ifRevision))
            return .cliRequest(.template)
        case 1:
            let selectors = ["1", "2", "3", "Variant 1", "stacked"]
            await send(
                .variant(
                    variant: selectors.randomElement(using: &rng) ?? "1", workspace: workspace, isDryRun: isDryRun,
                    ifRevision: ifRevision))
            return .cliRequest(.variant)
        default:
            let names = ["Wide", "wide", "Halves", "Code"]
            await send(
                .save(
                    name: names.randomElement(using: &rng) ?? "Wide", overwrite: chance(50), workspace: workspace,
                    isDryRun: isDryRun, ifRevision: ifRevision))
            return .cliRequest(.save)
        }
    }

    /// `koko variant-add` with a new, taken or blank name, or
    /// `koko variant-rename` or `variant-delete` with a number or a name
    /// that may name no variant, each on a random workspace selector.
    private func editVariant(_ state: WorkspaceState) async -> Input {
        let workspace = randomWorkspaceSelector(state)
        let (isDryRun, ifRevision) = (chance(25), randomIfRevision())
        let selectors = ["1", "2", "3", "Variant 1", "stacked"]
        let selector = selectors.randomElement(using: &rng) ?? "1"
        let names = ["stacked", "Stacked", "wide", " Variant 1 ", " "]
        let name = names.randomElement(using: &rng) ?? "wide"
        switch number(in: 0...2) {
        case 0:
            await send(.variantAdd(name: name, workspace: workspace, isDryRun: isDryRun, ifRevision: ifRevision))
            return .cliRequest(.variantAdd)
        case 1:
            await send(
                .variantRename(
                    variant: selector, name: name, workspace: workspace, isDryRun: isDryRun, ifRevision: ifRevision))
            return .cliRequest(.variantRename)
        default:
            await send(
                .variantDelete(variant: selector, workspace: workspace, isDryRun: isDryRun, ifRevision: ifRevision))
            return .cliRequest(.variantDelete)
        }
    }

    /// `koko seat` with a bundle id of a tracked app or one no window has
    /// and a zone number that may run past the layout, or `koko unseat`,
    /// each with a variant selector that may be absent or name no variant,
    /// on a random workspace selector.
    private func seatOrUnseat(_ state: WorkspaceState) async -> Input {
        let workspace = randomWorkspaceSelector(state)
        let (isDryRun, ifRevision) = (chance(25), randomIfRevision())
        let variants: [String?] = [nil, "1", "2", "3", "Variant 1", "stacked"]
        let variant = variants.randomElement(using: &rng) ?? nil
        let apps = Set(state.windows.values.map(\.fingerprint.app.rawValue)).sorted() + ["com.tinyspeck.slackmacgap"]
        let app = apps.randomElement(using: &rng) ?? "com.tinyspeck.slackmacgap"
        if chance(50) {
            await send(
                .seat(
                    app: app, zone: number(in: 1...4), variant: variant, workspace: workspace, isDryRun: isDryRun,
                    ifRevision: ifRevision))
            return .cliRequest(.seat)
        }
        await send(
            .unseat(app: app, variant: variant, workspace: workspace, isDryRun: isDryRun, ifRevision: ifRevision))
        return .cliRequest(.unseat)
    }

    /// `koko send --window` to a workspace selector that mostly exists,
    /// `koko zone --window` with a zone number that may run past the
    /// layout, or `koko focus`, each with a key that is mostly a tracked
    /// window's.
    private func byWindowKey(_ state: WorkspaceState) async -> Input {
        let keys = state.windows.keys.map(\.rawValue).sorted()
        let key = chance(90) ? keys.randomElement(using: &rng) ?? 1 : 9_999
        let (isDryRun, ifRevision) = (chance(25), randomIfRevision())
        if chance(30) {
            await send(.focus(window: key, isDryRun: isDryRun, ifRevision: ifRevision))
            return .cliRequest(.focus)
        }
        if chance(50) {
            await send(.zone(number: number(in: 1...4), window: key, isDryRun: isDryRun, ifRevision: ifRevision))
            return .cliRequest(.zoneWindow)
        }
        let workspaces = state.workspaces.flatMap { workspace in
            [workspace.number.map(String.init), "id:\(workspace.id.rawValue)", workspace.name].compactMap { $0 }
        }
        let workspace = chance(85) ? workspaces.randomElement(using: &rng) ?? "1" : "Nope"
        await send(.send(workspace: workspace, window: key, isDryRun: isDryRun, ifRevision: ifRevision))
        return .cliRequest(.sendWindow)
    }

    /// `koko rule-set` for a bundle id one of the run's apps may have, or
    /// none has, to a number a workspace has, one none has or an `id:`;
    /// `koko rule-remove`; or `koko prefer` for a number with a slot or
    /// `--clear`, refused while no profile is active. A rule command
    /// changes no desk, so `commandChanges` does not count it.
    private func changeRules(_ state: WorkspaceState) async -> Input {
        let app = (Self.bundleIDs + ["com.example.None"]).randomElement(using: &rng) ?? "com.apple.Notes"
        let (isDryRun, ifRevision) = (chance(25), randomIfRevision())
        let request: CommandRequest
        let input: CLICommand
        switch number(in: 0...3) {
        case 0, 1:
            let selectors = ["\(number(in: 1...9))"] + state.workspaces.map { "id:\($0.id.rawValue)" }
            request = .ruleSet(
                app: app, workspace: selectors.randomElement(using: &rng) ?? "1", isDryRun: isDryRun,
                ifRevision: ifRevision)
            input = .ruleSet
        case 2:
            request = .ruleRemove(app: app, isDryRun: isDryRun, ifRevision: ifRevision)
            input = .ruleRemove
        default:
            request = .prefer(
                workspace: "\(number(in: 1...9))",
                slot: ["built-in", "externo 01", nil].randomElement(using: &rng) ?? nil,
                isDryRun: isDryRun, ifRevision: ifRevision)
            input = .prefer
        }
        _ = await engine.reply(to: request, app: "random")
        return .cliRequest(input)
    }

    /// Nil (the focused display) now and then, else a selector that may
    /// name no connected display.
    private func randomDisplaySelector(_ state: WorkspaceState) -> String? {
        chance(40) ? nil : displaySelectors(state).randomElement(using: &rng)
    }

    /// Every display selector kind, some naming no connected display.
    private func displaySelectors(_ state: WorkspaceState) -> [String] {
        ["focused", "main", "1", "2", "3", "GONE#0"] + state.displays.map(\.id.key)
    }

    private func randomIfRevision() -> String? {
        switch number(in: 0...3) {
        case 0: engine.revision
        case 1: "0:0"
        default: nil
        }
    }

    private func send(_ request: CommandRequest) async {
        let reply = await engine.reply(to: request, app: "random")
        if case .mutation(let mutation) = reply.outcome, mutation.changed, !mutation.isDryRun { commandChanges += 1 }
    }

    private func usePointer() -> Input {
        if chance(10) { shiftKey.isDown.toggle() }
        switch number(in: 0...9) {
        case 0...2:
            let target = windows.randomElement(using: &rng)
            let area = randomArea()
            cursor =
                chance(70) && target != nil
                ? target?.window.frame.center ?? cursor
                : CGPoint(
                    x: area.x + Double(number(in: 0...Int(area.width))),
                    y: area.y + Double(number(in: 0...Int(area.height))))
            dragged = windows.first { $0.window.layer == 0 && $0.window.frame.rect.contains(cursor) }?.binding
            mouseTap.send(.down(at: cursor))
            return .pointerDown
        case 3...6:
            let dx = Double(number(in: -200...200))
            let dy = Double(number(in: -200...200))
            cursor = CGPoint(x: cursor.x + dx, y: cursor.y + dy)
            if let dragged {
                windowSystem.move(dragged) {
                    $0.x += dx
                    $0.y += dy
                }
            }
            mouseTap.send(.dragged(to: cursor))
            return .pointerDrag
        default:
            mouseTap.send(.up(at: cursor))
            dragged = nil
            return .pointerUp
        }
    }

    private func advanceClock() -> Input {
        let milliseconds = chance(20) ? number(in: 3_000...6_000) : number(in: 1...2_500)
        let duration = Duration.milliseconds(milliseconds)
        scheduler.advance(by: duration)
        return .clockAdvanced(isPastTitleWriteDelay: duration >= Engine.titleWriteDelay)
    }

    private func failSomething() -> Input {
        switch number(in: 0...2) {
        case 0:
            failsNextCall = true
            return .nextCallFails
        case 1:
            guard let index = answeringApps.randomElement(using: &rng),
                case .answered(let windows) = windowSystem.apps[index].answer
            else { return .nothing }
            silenced[windowSystem.apps[index].pid] = windows
            windowSystem.apps[index].answer = .notAnswering
            if chance(50) { trigger { engine.requestScan() } }
            return .appStopsAnswering
        default:
            guard let pid = silenced.keys.sorted().randomElement(using: &rng),
                let index = windowSystem.apps.firstIndex(where: { $0.pid == pid })
            else { return .nothing }
            windowSystem.apps[index].answer = .answered(silenced[pid] ?? [])
            silenced[pid] = nil
            if chance(50) { trigger { engine.requestScan() } }
            return .appAnswersAgain
        }
    }

    /// Holds a scan in flight, delivers one other input while it waits, lets
    /// that input's events through, then lets every held observation finish.
    /// Only the other input when no scan was requested.
    private func holdScan() async -> Input {
        windowSystem.holdsObservations = true
        let heldBefore = windowSystem.heldCount
        let isRequested = trigger { engine.requestScan() }
        if isRequested {
            for _ in 0..<1_000 where windowSystem.heldCount == heldBefore { await Task.yield() }
        }
        let inner = await randomInput(allowsCompound: false)
        await pointer.handling?.value
        for _ in 0..<1_000 where engine.queuedEventCount > 0 { await Task.yield() }
        await engine.writing?.value
        windowSystem.holdsObservations = false
        for index in 0..<windowSystem.heldCount { windowSystem.releaseObservation(index) }
        return isRequested ? .scanHeld(during: inner) : inner
    }

    /// Lets the held calls finish one at a time, oldest first: released
    /// together, their lanes resume in an order that varies from run to run.
    private func releaseHeldCalls() async {
        windowSystem.holdsCalls = false
        while windowSystem.heldCallCount > 0 {
            windowSystem.releaseOldestCall()
            for _ in 0..<5 { await Task.yield() }
        }
    }

    private func quit() async -> Input {
        await releaseHeldCalls()
        await engine.quit()
        return .quit
    }

    // MARK: Draining

    /// The activity a drain round watches for.
    private var activity: [Int] {
        [
            windowSystem.observationCount, windowSystem.windowIDReadCount, windowSystem.calls.count,
            windowSystem.heldCallCount, windowSystem.heldCount, file.writeCount, handled.count, engine.queuedEventCount,
        ]
    }

    /// Waits for every task the step started, round after round, until a
    /// round changes nothing; false when that takes more than a few rounds.
    private func drain() async -> Bool {
        for _ in 0..<20 {
            let before = activity
            await pointer.handling?.value
            await engine.launching?.value
            await engine.scanning?.value
            await engine.windowListCheck?.value
            await engine.terminating?.value
            while engine.queuedEventCount > 0 { await Task.yield() }
            await engine.writing?.value
            if !windowSystem.holdsCalls { await engine.waitForEffects() }
            for _ in 0..<5 { await Task.yield() }
            if activity == before, engine.queuedEventCount == 0 { return true }
        }
        return false
    }

    // MARK: Checks

    /// Records a failed check; `input` is nil for one made as a call arrives, mid-step.
    private func fail(_ input: Input?, _ message: String) {
        failures.append("seed \(seed), step \(step), \(input.map { "\($0)" } ?? "mid-step"): \(message)")
    }

    /// The part of a state the runtime-state file holds.
    private static func persisted(_ state: WorkspaceState) -> WorkspaceState {
        var state = state
        state.drag = .idle
        state.eligibility = Eligibility()
        state.focusHistory = []
        state.namePrompt = nil
        state.isDeskReassertPending = false
        state.appRules = []
        state.displayProfiles = []
        state.activeProfile = nil
        state.placeClock = PlaceClock()
        return state
    }

    private static func call(for effect: Effect) -> FakeWindowSystem.Call? {
        switch effect {
        case .restore(_, let binding, let frame): .restore(binding, frame)
        case .park(_, let binding, let position): .park(binding, position)
        case .focus(_, let binding): .focus(binding)
        case .activateKoko: .activateKoko
        // A warp runs on no lane; the fake records it apart from the calls.
        case .movePointer, .announce: nil
        }
    }

    private func handled(_ event: Event, _ effects: [Effect]) {
        if case .launched = event { hasLaunched = true }
        let state = engine.state
        if case .reorderWorkspace = event, let before = handled.last,
            state.workspaces.map(\.number) != before.workspaces.map(\.number)
                || state.workspaces.map(\.id) != before.workspaces.map(\.id)
        {
            reorders += 1
        }
        joinsOnAnotherDisplay += state.windows.values.count {
            handled.last?.windows[$0.key] == nil && $0.display != state.mainDisplay?.id
        }
        if case .observed(let observation) = event, let before = handled.last {
            parkedSeenOnAnotherDisplay += Self.parkedWindowsKept(
                onAnotherDisplayIn: observation, before: before, after: state)
        }
        let index = handled.count
        handled.append(Self.persisted(engine.state))
        for call in effects.compactMap(Self.call) {
            let key = String(describing: call)
            if case .quit = event {
                quitCalls.insert(key)
            } else {
                eventsAwaitingCall[key, default: []].append(index)
            }
        }
    }

    /// The windows parked in `before` that `observation` sees centred on a
    /// display other than the main one and that `after` still holds in the
    /// same workspace.
    private static func parkedWindowsKept(
        onAnotherDisplayIn observation: Observation, before: WorkspaceState, after: WorkspaceState
    ) -> Int {
        func owner(of key: WindowKey, in state: WorkspaceState) -> WorkspaceID? {
            state.workspaces.first { $0.members.values.contains { $0.window == key } }?.id
        }
        var count = 0
        for app in observation.apps {
            guard case .answered(let candidates) = app.answer else { continue }
            for candidate in candidates {
                guard
                    let window = before.windows.values.first(where: {
                        $0.binding.pid == app.pid && $0.binding.windowID == candidate.windowID
                    }),
                    case .parked = window.visibility,
                    observation.displays.contains(where: {
                        !$0.isMain && $0.frame.rect.contains(candidate.frame.center)
                    }),
                    after.windows[window.key] != nil,
                    owner(of: window.key, in: after) == owner(of: window.key, in: before)
                else { continue }
                count += 1
            }
        }
        return count
    }

    /// Runs as each restore, park or focus reaches the window system.
    private func willCall(_ call: FakeWindowSystem.Call) {
        callSteps.append(step)
        if windowSystem.holdsCalls || failsNextCall { heldOrFailedCallCount += 1 }
        if engine.trust != .trusted { fail(nil, "\(call) reached the window system while \(engine.trust)") }
        windowSystem.failingCalls = failsNextCall ? [call] : []
        failsNextCall = false

        // ADR-0005: the call's event, or a later one, is on disk already;
        // titles excepted, which are written debounced. Each call answers the
        // oldest event still waiting for it. When the Engine's states repeat
        // (A, B, A), the written state is taken as the newest that matches,
        // which may be later than the write that landed.
        if file.writeCount != writtenCount {
            writtenCount = file.writeCount
            written = try? file.writtenState().map(Self.persisted)
        }
        guard let written,
            let index = handled.indices.reversed().first(where: {
                $0 >= writtenIndex && handled[$0].runtimeStateChange(to: written) != .other
            })
        else {
            fail(nil, "\(call) reached the window system before any state the Engine reached since the last write")
            return
        }
        writtenIndex = index
        let key = String(describing: call)
        if let oldest = eventsAwaitingCall[key]?.first, oldest <= writtenIndex {
            eventsAwaitingCall[key]?.removeFirst()
            return
        }
        if quitCalls.contains(key) { return }
        fail(nil, "\(call) reached the window system before the runtime state of its event was written")
    }

    private func check(_ input: Input) {
        let violations = hasLaunched ? engine.state.invariantViolations() : []
        if !violations.isEmpty { fail(input, "invariants broken: \(violations)") }

        // A rule request changes both copies in one loop turn, and a launch resends the settings' lists.
        if engine.state.appRules != engine.settings.appRules {
            fail(
                input, "the core's app rules \(engine.state.appRules) are not the settings' \(engine.settings.appRules)"
            )
        }
        if engine.state.displayProfiles != engine.settings.profiles {
            fail(
                input,
                "the core's profiles \(engine.state.displayProfiles) are not the settings' \(engine.settings.profiles)"
            )
        }

        if let untrustedCounts, counts != untrustedCounts {
            fail(input, "the window system was used while not trusted: \(untrustedCounts) → \(counts)")
        }

        if file.writeCount != lagWriteCount {
            lagWriteCount = file.writeCount
            titlesLagSince = nil
        }
        let written = (try? file.writtenState()) ?? nil
        switch (written.map(Self.persisted) ?? Self.persisted(WorkspaceState())).runtimeStateChange(
            to: Self.persisted(engine.state))
        {
        case .none:
            titlesLagSince = nil
        case .titlesOnly:
            let since = titlesLagSince ?? scheduler.now
            titlesLagSince = since
            if scheduler.now - since >= Engine.titleWriteDelay {
                fail(input, "the written titles lag behind the state past the title-write delay")
            }
        case .other:
            fail(input, "the last runtime state written is not the Engine's state")
        }
    }
}
