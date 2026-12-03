import AppKit
import KokoCore
import KokoPlatform
import SwiftUI

/// The menu-bar app and the composition root (SW-16): the one place that
/// builds the live dependencies and hands them to the Engine. It starts
/// from `KokoSpacesMain`, after the single-instance check.
struct KokoSpacesApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    /// The `app` lines, on the day files.
    private let appLog: EventLog
    private let engine: Engine
    private let probes: DebugProbes
    private let optionKey = OptionKeyAtMenuOpen()
    private let hotkeys: HotkeyService
    private let statusMenu: StatusMenuStore
    private let setupWindow: SetupWindowController
    private let buildModePanel: BuildModePanelController
    private let namePrompt: NamePromptController
    private let settingsWindow: SettingsWindowController
    private let systemCenter = LiveSystemNotificationCenter()
    /// Kept for the app's lifetime: a second copy's request to show koko.
    private let showRequests: AnyObject
    /// Answers `koko` commands; stopped when termination begins.
    private let commandSocket: LiveCommandSocketServer

    init() {
        let bundleID = KokoSpacesMain.bundleID
        let scheduler = LiveScheduler()
        // One file for every category, so `koko log` reads them in order.
        let eventLogFile = EventLogFile(bundleID: bundleID)
        let eventLog = EventLog(.events, file: eventLogFile)
        let appLog = eventLog.with(.app)
        self.appLog = appLog
        // The launch line comes first in each run, so it names the build of every line after it.
        let version = AppVersion(infoDictionary: Bundle.main.infoDictionary)
        let bootSession = BootSessionReader.current()
        let macOS = ProcessInfo.processInfo.operatingSystemVersion
        appLog.log(
            EventLogLine.launch(
                pid: ProcessInfo.processInfo.processIdentifier, version: version,
                macOS: "\(macOS.majorVersion).\(macOS.minorVersion).\(macOS.patchVersion)", boot: bootSession))
        let windowSystem = LiveWindowSystem(eventLog: eventLog.with(.observing))
        let triggers = LiveObservationTriggers(windowSystem: windowSystem)
        // Read once, so a change made outside koko needs a relaunch; the
        // Settings window changes them through the Engine. The
        // defaults keys are read only on the first launch without
        // settings.json (ADR-0009).
        let settingsFile = LiveSettingsFile(bundleID: bundleID, eventLog: eventLog.with(.settings))
        let settings = settingsFile.load { key in
            CFPreferencesCopyAppValue(key as CFString, bundleID as CFString)
        }
        // One registry for the service and the probes: each registry numbers its
        // ids from 1 and dispatches a press by id alone, so two would collide.
        let hotkeyRegistry = CarbonHotkeyRegistry(eventLog: eventLog.with(.hotkeys))
        hotkeys = HotkeyService(registry: hotkeyRegistry, buildModeBindings: HotkeyBinding.buildMode)
        let pointer = PointerService(
            mouseTap: LiveMouseTap(eventLog: eventLog.with(.mouseTap)), windowSystem: windowSystem,
            scheduler: scheduler, isShiftDown: LiveMouseTap.isShiftDown, eventLog: eventLog.with(.pointer))
        let zoneOverlay = ZoneOverlay()
        // Always a service: it follows the settings' colour, so no colour, no border.
        let focusBorder = FocusBorder()
        let services: [any Service] = [triggers, hotkeys, pointer, zoneOverlay, focusBorder]
        engine = Engine(
            displayProvider: LiveDisplayProvider(topInset: settings.barTopInset), windowSystem: windowSystem,
            runtimeStateFile: LiveRuntimeStateFile(bundleID: bundleID), bootSession: bootSession,
            trustSource: LiveTrustSource(scheduler: scheduler),
            nativeTilingDetector: LiveNativeTilingDetector(defaults: WindowManagerDefaults()),
            services: services, hud: LiveHUD(scheduler: scheduler, eventLog: eventLog),
            scheduler: scheduler, barSnapshotFile: LiveBarSnapshotFile(bundleID: bundleID),
            deskChangeNotifier: LiveDeskChangeNotifier(), pid: ProcessInfo.processInfo.processIdentifier,
            appName: AppDisplayName.of, displayNames: LiveDisplayProvider.names, settings: settings,
            variantRecoveryFiles: settingsFile, saveSettings: { try await settingsFile.save($0, fields: $1) },
            eventLog: eventLog, flushEventLog: { await eventLogFile.finish() })
        triggers.engine = engine
        hotkeys.engine = engine
        pointer.connect(to: engine)
        pointer.skippedWindows = { [weak focusBorder] in focusBorder?.windowNumber.map { [$0] } ?? [] }
        zoneOverlay.engine = engine
        focusBorder.engine = engine
        AppDelegate.engine = engine
        statusMenu = StatusMenuStore { [engine, hotkeys, optionKey] in
            StatusMenuModel(
                state: engine.state, trust: engine.trust, isNativeTilingOn: engine.isNativeTilingOn,
                hotkeys: engine.settings.hotkeys, unavailableHotkeys: hotkeys.unavailable,
                showsDebug: optionKey.wasHeld)
        }
        probes = DebugProbes(
            engine: engine, hotkeys: hotkeyRegistry, mouseTap: LiveMouseTap(eventLog: eventLog.with(.mouseTap)),
            isShiftDown: LiveMouseTap.isShiftDown)
        setupWindow = SetupWindowController(
            engine: engine,
            resetter: TCCAccessibilityEntryResetter(bundleID: bundleID))
        buildModePanel = BuildModePanelController(engine: engine)
        namePrompt = NamePromptController(engine: engine)
        settingsWindow = SettingsWindowController(
            engine: engine, hotkeys: hotkeys, launchAtLogin: LaunchAtLogin(service: LiveLoginItemService()),
            version: version)
        // Story 89: a second copy hands over to this one; it shows the setup window while untrusted.
        showRequests = systemCenter.addObserver(forName: LiveInstanceDetector.showRequest) {
            [engine, setupWindow, appLog] in
            appLog.log("another copy asked koko to show itself")
            if engine.trust != .trusted { setupWindow.show() }
        }
        engine.start()
        // Not a Service: ping and state answer while koko is untrusted and before launch.
        // A second copy never gets here (SingleInstance), so it never takes the socket.
        let app = version.wireText ?? "unknown"
        commandSocket = LiveCommandSocketServer(
            path: CommandSocketPath(bundleID: bundleID), app: app,
            handler: { [engine] request in await engine.reply(to: request, app: app) },
            requestLog: eventLog.with(.socket))
        commandSocket.start()
        AppDelegate.commandSocket = commandSocket
        setupWindow.watchTrust()
        buildModePanel.watchBuildMode()
        namePrompt.watchPrompt()
        appLog.log("launched")
    }

    var body: some Scene {
        MenuBarExtra {
            StatusMenu(
                engine: engine, menu: statusMenu, probes: probes,
                openSetup: { [setupWindow] in setupWindow.show() },
                openSettings: { [settingsWindow] page in settingsWindow.show(page: page) },
                rename: { [engine] in engine.openRename() }
            ) { [appLog] in
                appLog.log("quit from the menu")
                // AppDelegate holds termination back until every window is unparked.
                NSApplication.shared.terminate(nil)
            }
        } label: {
            StatusMenuLabel(engine: engine)
        }
        .menuBarExtraStyle(.menu)
        // koko is the active app while a workspace shows no window: a reflex
        // ⌘Q there must not quit it. Quit stays in the status menu.
        .commands { CommandGroup(replacing: .appTermination) {} }
    }
}
