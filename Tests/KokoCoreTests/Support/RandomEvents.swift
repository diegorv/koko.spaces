import CoreGraphics
import KokoCore

/// Random events built from every case the core handles, drawn from a small
/// simulated desk that changes a little before each event: windows open,
/// close, move, swap native tabs, minimize and get retitled; apps launch,
/// quit, hide and stop answering; displays are plugged, unplugged and made
/// main; the session locks; koko quits, and relaunches from its runtime state
/// in the same boot session or after a reboot; the user switches workspaces
/// and creates new ones. A new event case gets a branch here, so the random
/// sequence covers it.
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

    private var generator: SplitMix64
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
    private var bootSession: BootSessionID

    private let subroles: [String?] = [
        "AXStandardWindow", "AXStandardWindow", "AXStandardWindow", "AXDialog", "AXFloatingWindow", "AXUnknown", nil,
    ]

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
        setup = Int.random(in: 0..<Self.setups.count, using: &generator)
        bootSession = BootSessionID(rawValue: Int64.random(in: 1...1_000, using: &generator))
    }

    /// The next event, after one random change to the desk; the first one is
    /// a launch. A relaunch hands the core `state` as read back from its
    /// runtime state, so the codec is part of every cycle.
    mutating func next(after state: WorkspaceState) throws -> Event {
        changeTheDesk()
        let roll = Double.random(in: 0..<1, using: &generator)
        if !hasLaunched { return launched() }
        if roll < 0.03 || hasQuit { return try relaunched(from: state) }
        if roll < 0.04 {
            hasQuit = true
            return .quit
        }
        if roll < 0.18 { return activated() }
        if roll < 0.32,
            let target = state.workspaces.filter({ keepsLeftAloneWindowsInPlace(state, showing: $0) })
                .randomElement(using: &generator)
        {
            return .switchTo(target.id)
        }
        if roll < 0.335, keepsLeftAloneWindowsInPlace(state, showing: nil) { return .newWorkspace }
        return .observed(observation())
    }

    /// Whether every window left alone is in place once `workspace` (nil: a
    /// new, empty one) is shown: shown when it is a member, parked otherwise.
    /// A switch never moves such a window, and the core does not yet act when
    /// one comes back out of place, which would break invariant 4: a member of
    /// another workspace left shown, or a member of the active one left parked.
    /// Issue 18 handles both and removes this filter; until then such switches
    /// are not generated.
    private func keepsLeftAloneWindowsInPlace(_ state: WorkspaceState, showing workspace: Workspace?) -> Bool {
        let members = Set(workspace?.members.values.compactMap(\.window) ?? [])
        return state.windows.values.allSatisfy { window in
            guard window.isLeftAlone else { return true }
            let isParked = if case .parked = window.visibility { true } else { false }
            return members.contains(window.key) != isParked
        }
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
        bootSession = BootSessionID(rawValue: Int64.random(in: 1...1_000, using: &generator))
        return .launched(persisted: nil, observation: observation(), bootSession: bootSession)
    }

    /// A relaunch after koko stopped: mostly in the same boot session, often
    /// after a reboot, and now and then with no runtime state to read. The
    /// user who starts koko, or logs in after a reboot, is at an unlocked desk.
    private mutating func relaunched(from state: WorkspaceState) throws -> Event {
        hasQuit = false
        isSessionLocked = false
        let roll = Double.random(in: 0..<1, using: &generator)
        if roll < 0.15 { return launched() }
        if roll < 0.45 { bootSession = BootSessionID(rawValue: bootSession.rawValue + 1) }
        let persisted = try RuntimeStateCodec.decode(RuntimeStateCodec.encode(state))
        return .launched(persisted: persisted, observation: observation(), bootSession: bootSession)
    }

    /// An app activated with its focused window, sometimes none, sometimes an app koko never saw.
    private mutating func activated() -> Event {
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

    // MARK: The desk

    /// One random change to the desk, or none.
    private mutating func changeTheDesk() {
        time += .milliseconds(Int.random(in: 1...3_000, using: &generator))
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
            isSessionLocked: isSessionLocked, isLeftMouseDown: chance(0.1), time: time)
    }
}
