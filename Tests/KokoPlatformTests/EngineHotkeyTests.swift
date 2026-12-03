import Foundation
import KokoCore
import KokoPlatform
import Testing

@MainActor
struct EngineHotkeyTests {
    private let laptop = Display(
        id: DisplayID(uuid: "37D8832A-2D66-02CA-B9F7-8F30A301B230", index: 0),
        frame: Frame(x: 0, y: 0, width: 1512, height: 982),
        visibleFrame: Frame(x: 0, y: 33, width: 1512, height: 949),
        isMain: true)
    private let trustSource = FakeTrustSource(initial: false)
    private let registry = FakeHotkeyRegistry()
    private let hud = FakeHUD()
    private let hotkeys: HotkeyService

    private let hyper: Hotkey.Modifiers = [.control, .option, .command]
    /// `kVK_ANSI_1` to `kVK_ANSI_9`, from Carbon's Events.h.
    private let digitKeyCodes: [UInt32] = [0x12, 0x13, 0x14, 0x15, 0x17, 0x16, 0x1A, 0x1C, 0x19]
    /// `kVK_F1` to `kVK_F9`.
    private let functionKeyCodes: [UInt32] = [0x7A, 0x78, 0x63, 0x76, 0x60, 0x61, 0x62, 0x64, 0x65]
    /// `kVK_ANSI_N`.
    private let nKeyCode: UInt32 = 0x2D
    /// `kVK_ANSI_M`.
    private let mKeyCode: UInt32 = 0x2E
    /// `kVK_ANSI_0`.
    private let zeroKeyCode: UInt32 = 0x1D
    /// `kVK_ANSI_B`.
    private let bKeyCode: UInt32 = 0x0B
    /// `kVK_ANSI_C`.
    private let cKeyCode: UInt32 = 0x08
    /// `kVK_ANSI_L`.
    private let lKeyCode: UInt32 = 0x25
    /// `kVK_Return`.
    private let returnKeyCode: UInt32 = 0x24
    /// `kVK_RightArrow`.
    private let rightArrowKeyCode: UInt32 = 0x7C
    /// `kVK_LeftArrow`.
    private let leftArrowKeyCode: UInt32 = 0x7B

    init() {
        hotkeys = HotkeyService(registry: registry, buildModeBindings: HotkeyBinding.buildMode)
    }

    /// An Engine whose services are the hotkey service and the effect dispatcher.
    private func makeEngine(
        settings: UserSettings = UserSettings(), windowSystem: FakeWindowSystem = FakeWindowSystem(),
        displays: [Display]? = nil, runtimeStateFile: FakeRuntimeStateFile = FakeRuntimeStateFile(),
        barSnapshotFile: FakeBarSnapshotFile? = nil, scheduler: FakeScheduler = FakeScheduler(),
        eventLog: EventLog = EventLog(.events)
    ) -> Engine {
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: displays ?? [laptop]), windowSystem: windowSystem,
            runtimeStateFile: runtimeStateFile, bootSession: BootSessionID(rawValue: 1),
            trustSource: trustSource, nativeTilingDetector: FakeNativeTilingDetector(initial: false),
            services: [hotkeys], hud: hud, scheduler: scheduler, barSnapshotFile: barSnapshotFile,
            settings: settings, eventLog: eventLog)
        hotkeys.engine = engine
        engine.watchTrustAndTiling()
        return engine
    }

    /// Every hotkey of the bindings table, in Carbon's terms.
    private var everyHotkey: Set<Hotkey> {
        let switches = digitKeyCodes.map { Hotkey(keyCode: $0, modifiers: hyper) }
        let sends = digitKeyCodes.map { Hotkey(keyCode: $0, modifiers: hyper.union(.shift)) }
        let zones = functionKeyCodes.map { Hotkey(keyCode: $0, modifiers: hyper) }
        return Set(
            switches + sends + zones + [
                Hotkey(keyCode: nKeyCode, modifiers: hyper), Hotkey(keyCode: mKeyCode, modifiers: hyper),
                Hotkey(keyCode: zeroKeyCode, modifiers: hyper), Hotkey(keyCode: bKeyCode, modifiers: hyper),
                Hotkey(keyCode: cKeyCode, modifiers: hyper), Hotkey(keyCode: lKeyCode, modifiers: hyper),
                Hotkey(keyCode: rightArrowKeyCode, modifiers: hyper.union(.shift)),
                Hotkey(keyCode: leftArrowKeyCode, modifiers: hyper.union(.shift)),
                Hotkey(keyCode: rightArrowKeyCode, modifiers: hyper),
                Hotkey(keyCode: leftArrowKeyCode, modifiers: hyper),
            ])
    }

    @Test func `the hotkeys register on the grant edge and unregister on revocation`() {
        let engine = makeEngine()
        #expect(registry.calls == [])

        trustSource.report(true)
        #expect(registry.registered == everyHotkey)
        #expect(registry.calls.count == 37)

        trustSource.report(false)
        #expect(registry.registered == [])
        #expect(registry.calls.count == 74)

        trustSource.report(true)
        #expect(registry.registered == everyHotkey)
        #expect(engine.trust == .trusted)
    }

    @Test func `a pressed hotkey becomes its event in the stream`() async {
        let engine = makeEngine()
        trustSource.report(true)
        await engine.launching?.value

        registry.press(Hotkey(keyCode: digitKeyCodes[4], modifiers: hyper))
        registry.press(Hotkey(keyCode: nKeyCode, modifiers: hyper))
        engine.finish()
        await engine.run()

        #expect(hud.announcements == [Engine.grantTip, "No workspace 5"])
        #expect(engine.state.workspaces.map(\.name) == ["Workspace 1", "Workspace 2"])
        #expect(engine.state.desk.shown[laptop.id] == WorkspaceID(rawValue: 2))
    }

    @Test func `⌃⌥⌘L sends cycleVariant: the workspace goes back to its first variant`() async throws {
        let engine = makeEngine()
        trustSource.report(true)
        await engine.launching?.value
        engine.send(.setBuildMode(true))
        engine.send(.addVariant(named: "stacked", on: laptop.id))
        engine.send(.setBuildMode(false))

        registry.press(Hotkey(keyCode: lKeyCode, modifiers: hyper))
        engine.finish()
        await engine.run()

        let workspace = try #require(engine.state.workspaces.first)
        #expect(workspace.variants.map(\.name) == ["Variant 1", "stacked"])
        #expect(workspace.activeVariant == 0)
    }

    /// Terminal's window 11 at `terminalFrame`, the one window of the desk.
    private func terminalDesk() -> FakeWindowSystem {
        FakeWindowSystem(apps: [
            ObservedApp(
                bundleID: BundleID(rawValue: "com.apple.Terminal"), pid: 501, processStart: 5_010,
                activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(
                        role: "AXWindow", subrole: "AXStandardWindow", windowID: 11,
                        frame: Frame(x: 40, y: 60, width: 800, height: 500))
                ]))
        ])
    }

    @Test func `⌃⌥⌘F2 restores the front window to zone 2's frame through the window system`() async {
        let windowSystem = terminalDesk()
        let engine = makeEngine(windowSystem: windowSystem)
        trustSource.report(true)
        await engine.launching?.value
        let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
        let rightHalf = Frame(x: 756, y: 33, width: 756, height: 949)

        engine.send(.activated(pid: 501, focusedWindow: 11))
        registry.press(Hotkey(keyCode: functionKeyCodes[1], modifiers: hyper))
        engine.finish()
        await engine.run()

        #expect(windowSystem.frame(of: 11) == rightHalf)
        #expect(windowSystem.calls.suffix(2) == [.restore(terminal11, rightHalf), .focus(terminal11)])
    }

    @Test
    func `⌃⌥⌘F1 on a window whose app keeps a wider frame shows its name and size on the HUD after the next scan`()
        async
    {
        let windowSystem = terminalDesk()
        windowSystem.apps[0].name = "Terminal"
        windowSystem.minimumWidths = [11: 960]
        let scheduler = FakeScheduler()
        let engine = makeEngine(windowSystem: windowSystem, scheduler: scheduler)
        trustSource.report(true)
        await engine.launching?.value
        let loop = Task { await engine.run() }
        func settle() async {
            await engine.scanning?.value
            while engine.queuedEventCount > 0 { await Task.yield() }
            await engine.waitForEffects()
        }

        engine.send(.activated(pid: 501, focusedWindow: 11))
        registry.press(Hotkey(keyCode: functionKeyCodes[0], modifiers: hyper))
        await settle()
        #expect(windowSystem.frame(of: 11) == Frame(x: 0, y: 33, width: 960, height: 949))
        // A scan taken when the restore landed counts as one taken while it moved.
        scheduler.advance(by: .seconds(1))
        engine.requestScan()
        await settle()

        #expect(hud.announcements == [Engine.grantTip, "Terminal doesn't fit its zone: 960 × 949 pt in 756 × 949"])

        engine.requestScan()
        await settle()
        #expect(hud.announcements.count == 2)
        engine.finish()
        await loop.value
    }

    @Test func `on arrangement A with focus on the AW2724HF, ⌃⌥⌘F1 restores the AW's front window alone`() async {
        let macBookWindow = Frame(x: 40, y: 60, width: 800, height: 500)
        let windowSystem = FakeWindowSystem(apps: [
            ObservedApp(
                bundleID: BundleID(rawValue: "com.apple.Terminal"), pid: 501, processStart: 5_010,
                activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(
                        role: "AXWindow", subrole: "AXStandardWindow", windowID: 11, frame: macBookWindow)
                ])),
            ObservedApp(
                bundleID: BundleID(rawValue: "com.apple.TextEdit"), pid: 502, processStart: 5_020,
                activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(
                        role: "AXWindow", subrole: "AXStandardWindow", windowID: 21,
                        frame: Frame(x: -100, y: -900, width: 800, height: 500))
                ])),
        ])
        let engine = makeEngine(windowSystem: windowSystem, displays: OwnerDisplays.arrangementA)
        trustSource.report(true)
        await engine.launching?.value
        let textEdit21 = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)
        let externalLeftHalf = Frame(x: -242, y: -1050, width: 960, height: 1050)

        engine.send(.activated(pid: 502, focusedWindow: 21))
        registry.press(Hotkey(keyCode: functionKeyCodes[0], modifiers: hyper))
        engine.finish()
        await engine.run()

        #expect(windowSystem.frame(of: 21) == externalLeftHalf)
        #expect(windowSystem.frame(of: 11) == macBookWindow)
        #expect(windowSystem.calls.suffix(2) == [.restore(textEdit21, externalLeftHalf), .focus(textEdit21)])
    }

    @Test func `on arrangement A, ⌃⌥⌘⇧2 from the MacBook sends the window to the AW2724HF and the HUD says so`() async {
        let windowSystem = FakeWindowSystem(apps: [
            ObservedApp(
                bundleID: BundleID(rawValue: "com.apple.Terminal"), pid: 501, processStart: 5_010,
                activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(
                        role: "AXWindow", subrole: "AXStandardWindow", windowID: 11,
                        frame: Frame(x: 40, y: 60, width: 800, height: 500))
                ])),
            ObservedApp(
                bundleID: BundleID(rawValue: "com.apple.TextEdit"), pid: 502, processStart: 5_020,
                activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(
                        role: "AXWindow", subrole: "AXStandardWindow", windowID: 21,
                        frame: Frame(x: -100, y: -900, width: 800, height: 500))
                ])),
        ])
        let named = OwnerDisplays.arrangementA.map { display in
            var display = display
            display.name = display.isMain ? "Built-in Retina Display" : "AW2724HF"
            return display
        }
        let engine = makeEngine(windowSystem: windowSystem, displays: named)
        trustSource.report(true)
        await engine.launching?.value

        engine.send(.activated(pid: 501, focusedWindow: 11))
        registry.press(Hotkey(keyCode: digitKeyCodes[1], modifiers: hyper.union(.shift)))
        engine.finish()
        await engine.run()

        #expect(engine.state.windows.values.first { $0.binding.windowID == 11 }?.display == OwnerDisplays.externalID)
        #expect(hud.announcements == [Engine.grantTip, "com.apple.Terminal moved to AW2724HF"])
    }

    @Test
    func
        `on arrangement A, ⌃⌥⌘⇧→ writes the moved desk before the restores, moves the window to the other display with the keyboard, parks the hidden workspace's and announces what the MacBook shows`()
        async throws
    {
        let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
        let textEditFrame = Frame(x: -100, y: -900, width: 800, height: 500)
        let windowSystem = FakeWindowSystem(apps: [
            ObservedApp(
                bundleID: BundleID(rawValue: "com.apple.Terminal"), pid: 501, processStart: 5_010,
                activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 11, frame: terminalFrame)
                ])),
            ObservedApp(
                bundleID: BundleID(rawValue: "com.apple.TextEdit"), pid: 502, processStart: 5_020,
                activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 21, frame: textEditFrame)
                ])),
        ])
        let file = FakeRuntimeStateFile()
        let snapshotFile = FakeBarSnapshotFile()
        let (macBook, external) = (OwnerDisplays.arrangementA[0], OwnerDisplays.arrangementA[1])
        let engine = makeEngine(
            windowSystem: windowSystem, displays: OwnerDisplays.arrangementA, runtimeStateFile: file,
            barSnapshotFile: snapshotFile)
        trustSource.report(true)
        await engine.launching?.value
        // Armed after the launch, so the first restore it sees is the move's.
        var shownAtFirstRestore: [DisplayID: WorkspaceID]?
        windowSystem.willCall = { call in
            guard case .restore = call, shownAtFirstRestore == nil else { return }
            shownAtFirstRestore = try? file.writtenState()?.desk.shown
        }
        let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)

        engine.send(.activated(pid: 501, focusedWindow: 11))
        registry.press(Hotkey(keyCode: rightArrowKeyCode, modifiers: hyper.union(.shift)))
        engine.finish()
        await engine.run()
        await engine.writing?.value
        await engine.snapshotWriting?.value

        // The launch shows Workspace 1 on the main display and Workspace 2
        // on the AW; no empty workspace is hidden, so the MacBook gets a new 3.
        let moved = [macBook.id: WorkspaceID(rawValue: 3), external.id: WorkspaceID(rawValue: 1)]
        #expect(engine.state.desk.shown == moved)
        #expect(shownAtFirstRestore == moved)
        #expect(external.frame.rect.contains(try #require(windowSystem.frame(of: 11)).center))
        let textEdit21 = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)
        #expect(
            windowSystem.calls.contains { if case .park(let binding, _) = $0 { binding == textEdit21 } else { false } })
        // Each app's calls run in its own lane, so TextEdit's park may land
        // after Terminal's focus.
        #expect(windowSystem.calls.last { if case .focus = $0 { true } else { false } } == .focus(terminal11))
        #expect(hud.announcements.last == "\(macBook.id.key) now shows Workspace 3 (new)")
        let displays = try #require(snapshotFile.written.last?.displays)
        #expect(
            Dictionary(uniqueKeysWithValues: displays.map { ($0.id, $0.active) })
                == [macBook.id.key: 3, external.id.key: 1])
    }

    @Test func `⌃⌥⌘→ and ⌃⌥⌘← reorder the shown workspace and announce the new numbers`() async {
        let engine = makeEngine()
        trustSource.report(true)
        await engine.launching?.value
        engine.send(.createWorkspace(name: nil, display: nil))
        engine.send(.switchToNumber(1, display: nil))

        registry.press(Hotkey(keyCode: rightArrowKeyCode, modifiers: hyper))
        registry.press(Hotkey(keyCode: rightArrowKeyCode, modifiers: hyper))
        registry.press(Hotkey(keyCode: leftArrowKeyCode, modifiers: hyper))
        engine.finish()
        await engine.run()

        #expect(
            hud.announcements == [
                Engine.grantTip, "Workspace 1 is now 2 · Workspace 2 is now 1", "Workspace 2 is now 3",
                "Workspace 3 is now 2",
            ])
        #expect(engine.state.workspaces.map(\.number) == [1, 2])
        #expect(engine.state.workspaces.map(\.id.rawValue) == [2, 1])
        #expect(engine.state.desk.shown[laptop.id] == WorkspaceID(rawValue: 1))
    }

    @Test func `⌃⌥⌘F3 with Halves shows No zone 3`() async {
        let engine = makeEngine(windowSystem: terminalDesk())
        trustSource.report(true)
        await engine.launching?.value

        registry.press(Hotkey(keyCode: functionKeyCodes[2], modifiers: hyper))
        engine.finish()
        await engine.run()

        #expect(hud.announcements == [Engine.grantTip, "No zone 3"])
    }

    @Test func `a hotkey that fails to register is listed as unavailable until the service stops`() {
        registry.refusals[Hotkey(keyCode: digitKeyCodes[0], modifiers: hyper)] = -9878
        let engine = makeEngine()

        trustSource.report(true)
        #expect(hotkeys.unavailable == [KeyCombination("1", modifiers: [.control, .option, .command])])
        #expect(registry.registered.count == everyHotkey.count - 1)

        trustSource.report(false)
        #expect(hotkeys.unavailable == [])
        #expect(engine.trust == .revoked)
    }

    /// Lets the main actor run other tasks until `condition` holds. Stops
    /// when the test's time limit cancels it, which otherwise never ends.
    private func waitUntil(_ condition: () -> Bool) async {
        while !condition(), !Task.isCancelled { await Task.yield() }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Esc is registered while building, pressing it leaves build mode, and Return is never registered`() async {
        let engine = makeEngine()
        trustSource.report(true)
        await engine.launching?.value
        let loop = Task { await engine.run() }
        await waitUntil { !engine.state.workspaces.isEmpty }
        #expect(!registry.registered.contains(.escape))

        registry.press(Hotkey(keyCode: mKeyCode, modifiers: hyper))
        await waitUntil { registry.registered.contains(.escape) }
        #expect(engine.state.desk.view == .building)

        registry.press(.escape)
        await waitUntil { !registry.registered.contains(.escape) }
        #expect(engine.state.desk.view == .normal)

        engine.choose(.arrangeWorkspace)
        await waitUntil { registry.registered.contains(.escape) }
        engine.send(.setBuildMode(false))
        await waitUntil { !registry.registered.contains(.escape) }

        engine.finish()
        await loop.value
        #expect(registry.calls.filter { $0 == .register(.escape) }.count == 2)
        #expect(
            !registry.calls.contains {
                if case .register(let hotkey) = $0 { hotkey.keyCode == returnKeyCode } else { false }
            })
    }

    @Test(.timeLimit(.minutes(1)))
    func `a revocation while building unregisters Esc and the next grant registers it again`() async {
        let engine = makeEngine()
        trustSource.report(true)
        await engine.launching?.value
        let loop = Task { await engine.run() }
        engine.send(.setBuildMode(true))
        await waitUntil { registry.registered.contains(.escape) }

        trustSource.report(false)
        #expect(registry.registered == [])

        trustSource.report(true)
        await waitUntil { registry.registered.contains(.escape) }
        #expect(registry.registered == everyHotkey.union([.escape]))

        engine.finish()
        await loop.value
    }

    @Test(.timeLimit(.minutes(1)))
    func `Esc is not registered while the name prompt is open and is registered once the name is confirmed`() async {
        let engine = makeEngine()
        trustSource.report(true)
        await engine.launching?.value
        let loop = Task { await engine.run() }
        engine.send(.setBuildMode(true))
        await waitUntil { registry.registered.contains(.escape) }

        registry.press(Hotkey(keyCode: nKeyCode, modifiers: hyper))
        await waitUntil { !registry.registered.contains(.escape) }
        #expect(engine.state.desk.view == .building)
        let prompt = NamePromptModel(engine.state)
        #expect(prompt?.text == "Workspace 2")

        engine.send(.rename(WorkspaceID(rawValue: 2), to: "Code"))
        await waitUntil { registry.registered.contains(.escape) }
        #expect(NamePromptModel(engine.state) == nil)
        #expect(engine.state.desk.view == .building)

        engine.finish()
        await loop.value
    }

    @Test(.timeLimit(.minutes(1)))
    func `Esc is not registered while a rename prompt is open in build mode and is registered once it closes`() async {
        let engine = makeEngine()
        trustSource.report(true)
        await engine.launching?.value
        let loop = Task { await engine.run() }
        engine.send(.setBuildMode(true))
        await waitUntil { registry.registered.contains(.escape) }

        engine.openRename()
        await waitUntil { !registry.registered.contains(.escape) }
        #expect(NamePromptModel(engine.state, renaming: engine.renaming)?.text == "Workspace 1")

        engine.cancelRename()
        await waitUntil { registry.registered.contains(.escape) }
        #expect(engine.renaming == nil)

        engine.openRename()
        await waitUntil { !registry.registered.contains(.escape) }

        engine.confirmRename(to: "Code")
        await waitUntil { registry.registered.contains(.escape) && engine.state.workspaces.first?.name == "Code" }
        #expect(engine.renaming == nil)
        #expect(engine.state.desk.view == .building)

        engine.finish()
        await loop.value
    }

    @Test(.timeLimit(.minutes(1)))
    func `Esc is not registered while the template name prompt is open and is registered once it closes`() async {
        let engine = makeEngine()
        trustSource.report(true)
        await engine.launching?.value
        let loop = Task { await engine.run() }
        engine.send(.setBuildMode(true))
        await waitUntil { registry.registered.contains(.escape) }

        engine.openSaveTemplate()
        await waitUntil { !registry.registered.contains(.escape) }
        #expect(engine.isNamingTemplate)

        engine.cancelSaveTemplate()
        await waitUntil { registry.registered.contains(.escape) }
        #expect(engine.state.desk.view == .building)

        engine.finish()
        await loop.value
    }

    @Test(.timeLimit(.minutes(1)))
    func `Esc is not registered while a template of yours is being renamed and is registered once it closes`() async {
        let engine = makeEngine(
            settings: UserSettings(templates: [Template(name: "Mine", zones: [ZoneRect(0, 0, 1, 1)])]))
        trustSource.report(true)
        await engine.launching?.value
        let loop = Task { await engine.run() }
        engine.send(.setBuildMode(true))
        await waitUntil { registry.registered.contains(.escape) }

        engine.openRenameTemplate(named: "Mine")
        await waitUntil { !registry.registered.contains(.escape) }
        #expect(engine.renamingTemplate == "Mine")

        engine.cancelRenameTemplate()
        await waitUntil { registry.registered.contains(.escape) }
        #expect(engine.state.desk.view == .building)

        engine.finish()
        await loop.value
    }

    @Test(.timeLimit(.minutes(1)))
    func `Esc is registered in build mode again after the workspace being renamed is deleted`() async {
        let engine = makeEngine()
        trustSource.report(true)
        await engine.launching?.value
        let loop = Task { await engine.run() }
        engine.send(.newWorkspace)
        await waitUntil { engine.state.namePrompt != nil }
        let renamed = engine.state.namePrompt!
        engine.send(.rename(renamed, to: "Scratch"))
        await waitUntil { registry.registered.contains(.escape) }

        engine.openRename()
        await waitUntil { !registry.registered.contains(.escape) }
        engine.send(.delete(renamed, display: nil))
        engine.send(.setBuildMode(true))
        await waitUntil { registry.registered.contains(.escape) }
        #expect(!engine.state.workspaces.contains { $0.id == renamed })
        #expect(engine.state.desk.view == .building)

        engine.finish()
        await loop.value
    }

    /// An Engine building on the laptop, its loop running, whose workspace
    /// has "Variant 1" and "stacked", the active one, and Esc registered.
    private func buildingWithTwoVariants() async -> (Engine, Task<Void, Never>) {
        let engine = makeEngine()
        trustSource.report(true)
        await engine.launching?.value
        let loop = Task { await engine.run() }
        engine.send(.setBuildMode(true))
        engine.send(.addVariant(named: "stacked", on: laptop.id))
        await waitUntil { registry.registered.contains(.escape) && engine.state.workspaces.first?.variants.count == 2 }
        return (engine, loop)
    }

    @Test(.timeLimit(.minutes(1)))
    func `Esc is not registered while the new variant prompt is open; Cancel keeps the build and registers it`()
        async
    {
        let (engine, loop) = await buildingWithTwoVariants()
        let before = engine.state

        engine.openNewVariant()
        #expect(engine.isNamingVariant)
        await waitUntil { !registry.registered.contains(.escape) }
        #expect(registry.registered == everyHotkey)

        engine.cancelNewVariant()
        await waitUntil { registry.registered.contains(.escape) }
        #expect(!engine.isNamingVariant)
        #expect(engine.state.desk == before.desk)
        #expect(engine.state.workspaces == before.workspaces)

        registry.press(.escape)
        await waitUntil { !registry.registered.contains(.escape) }
        #expect(engine.state.desk.view == .normal)

        engine.finish()
        await loop.value
    }

    @Test(.timeLimit(.minutes(1)))
    func `Esc is not registered while a variant's rename prompt is open; Cancel keeps the build and registers it`()
        async
    {
        let (engine, loop) = await buildingWithTwoVariants()
        let before = engine.state

        engine.openRenameVariant(0)
        #expect(engine.renamingVariant == 0)
        await waitUntil { !registry.registered.contains(.escape) }
        #expect(registry.registered == everyHotkey)

        engine.cancelRenameVariant()
        await waitUntil { registry.registered.contains(.escape) }
        #expect(engine.renamingVariant == nil)
        #expect(engine.state.desk == before.desk)
        #expect(engine.state.workspaces == before.workspaces)
        #expect(engine.state.workspaces.first?.variants.map(\.name) == ["Variant 1", "stacked"])
        #expect(engine.state.workspaces.first?.activeVariant == 1)

        registry.press(.escape)
        await waitUntil { !registry.registered.contains(.escape) }
        #expect(engine.state.desk.view == .normal)

        engine.finish()
        await loop.value
    }

    @Test(.timeLimit(.minutes(1)))
    func `Esc is registered again when deleting a variant closes its rename prompt, and stays after an invalid rename`()
        async
    {
        let (engine, loop) = await buildingWithTwoVariants()

        engine.openRenameVariant(1)
        await waitUntil { !registry.registered.contains(.escape) }
        // The panel stays clickable while the prompt is open; "stacked" is now at index 0.
        engine.send(.deleteVariant(0, on: laptop.id))
        await waitUntil { registry.registered.contains(.escape) }
        #expect(engine.renamingVariant == nil)
        #expect(engine.state.workspaces.first?.variants.map(\.name) == ["stacked"])
        #expect(engine.state.desk.view == .building)

        engine.openRenameVariant(1)
        #expect(engine.renamingVariant == nil)
        registry.press(.escape)
        await waitUntil { engine.state.desk.view == .normal }

        engine.finish()
        await loop.value
    }

    /// ⌃⌥ switches, ⌥⌘T new workspace, the rest as today.
    private let custom = HotkeySettings(
        switchModifiers: [.control, .option], newWorkspace: KeyCombination("T", modifiers: [.option, .command]))

    /// The hotkeys `hotkeys`' bindings table registers.
    private func registering(_ hotkeys: HotkeySettings) -> Set<Hotkey> {
        Set(hotkeys.bindings.compactMap { Hotkey($0.keys) })
    }

    @Test(.timeLimit(.minutes(1)))
    func `new hotkeys re-register at once and the old ones are released, without a relaunch`() async {
        let engine = makeEngine()
        trustSource.report(true)
        #expect(registry.registered == everyHotkey)

        engine.setHotkeys(custom)
        await waitUntil { registry.registered == registering(custom) }

        #expect(registering(custom).count == everyHotkey.count)
        #expect(!registry.registered.contains(Hotkey(keyCode: digitKeyCodes[0], modifiers: hyper)))
        #expect(registry.registered.contains(Hotkey(keyCode: digitKeyCodes[0], modifiers: [.control, .option])))
        #expect(engine.trust == .trusted)
    }

    @Test(.timeLimit(.minutes(1)))
    func `a hotkey the system refuses is listed as unavailable until the default hotkeys are restored`() async {
        registry.refusals[Hotkey(keyCode: digitKeyCodes[0], modifiers: [.control, .option])] = -9878
        let engine = makeEngine()
        trustSource.report(true)
        #expect(hotkeys.unavailable == [])

        engine.setHotkeys(custom)
        await waitUntil { hotkeys.unavailable == [KeyCombination("1", modifiers: [.control, .option])] }

        engine.restoreDefaultHotkeys()
        await waitUntil { hotkeys.unavailable == [] && registry.registered == everyHotkey }
    }

    @Test(.timeLimit(.minutes(1)))
    func `a settings change other than hotkeys and a build-mode toggle register the table only once`() async {
        let engine = makeEngine()
        trustSource.report(true)
        await engine.launching?.value
        let loop = Task { await engine.run() }

        engine.setFocusBorderWidth(6)
        engine.send(.setBuildMode(true))
        await waitUntil { registry.registered.contains(.escape) }
        engine.send(.setBuildMode(false))
        await waitUntil { !registry.registered.contains(.escape) }

        engine.finish()
        await loop.value
        let mainTableCalls = registry.calls.filter { $0 != .register(.escape) && $0 != .unregister(.escape) }
        #expect(mainTableCalls.count == 37)
        #expect(registry.registered == everyHotkey)
    }

    @Test func `hotkeys changed while untrusted are the ones the next grant registers`() {
        let engine = makeEngine()
        engine.setHotkeys(custom)
        #expect(registry.calls == [])

        trustSource.report(true)

        #expect(registry.registered == registering(custom))
    }

    @Test(.timeLimit(.minutes(1)))
    func `restoring the default hotkeys registers today's table again`() async {
        let engine = makeEngine(settings: UserSettings(hotkeys: custom))
        trustSource.report(true)
        #expect(registry.registered == registering(custom))

        engine.restoreDefaultHotkeys()

        await waitUntil { registry.registered == everyHotkey }
    }

    @Test(.timeLimit(.minutes(1)))
    func `while a row records every hotkey is released, Esc too, and ending it registers them again`() async {
        registry.refusals[Hotkey(keyCode: digitKeyCodes[0], modifiers: hyper)] = -9878
        let unavailable = [KeyCombination("1", modifiers: [.control, .option, .command])]
        let engine = makeEngine()
        trustSource.report(true)
        await engine.launching?.value
        let loop = Task { await engine.run() }
        engine.send(.setBuildMode(true))
        await waitUntil { registry.registered.contains(.escape) }

        engine.beginHotkeyRecording()
        await waitUntil { registry.registered.isEmpty }
        #expect(engine.isRecordingHotkey)
        #expect(hotkeys.unavailable == unavailable)

        engine.endHotkeyRecording()
        await waitUntil {
            registry.registered
                == everyHotkey.subtracting([Hotkey(keyCode: digitKeyCodes[0], modifiers: hyper)]).union([.escape])
        }
        #expect(!engine.isRecordingHotkey)
        #expect(hotkeys.unavailable == unavailable)

        engine.finish()
        await loop.value
    }

    @Test func `a recording's start and end each write one hotkeys line, and a repeated start writes none`()
        async throws
    {
        let folder = FileManager.default.temporaryDirectory
            .appending(path: "koko-hotkey-recording-log-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = EventLogFile(folder: folder)
        let engine = makeEngine(eventLog: EventLog(.events, file: file))

        engine.beginHotkeyRecording()
        engine.beginHotkeyRecording()
        engine.endHotkeyRecording()
        engine.endHotkeyRecording()

        await file.finish()
        let records = EventLogRecord.records(in: try EventLogFile.read(folder: folder) ?? Data())
            .filter { $0.category == .hotkeys }
        #expect(records.map(\.text) == ["hotkeys off: recording", "hotkeys on: recording ended"])
        #expect(records.map(\.level) == [.notice, .notice])
    }
}
