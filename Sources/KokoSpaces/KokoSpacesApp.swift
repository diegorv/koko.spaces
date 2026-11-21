import AppKit
import KokoCore
import KokoPlatform
import OSLog
import SwiftUI

/// The menu-bar app and the composition root (SW-16): the one place that
/// builds the live dependencies and hands them to the Engine. It starts
/// from `KokoSpacesMain`, after the single-instance check.
struct KokoSpacesApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    /// SW-28: one subsystem for every log, one category per area.
    private let logger = Logger(subsystem: "dev.diegorv.koko-spaces", category: "app")
    private let engine: Engine
    private let probes: DebugProbes
    private let hotkeys: HotkeyService
    private let setupWindow: SetupWindowController
    private let buildModePanel: BuildModePanelController
    private let namePrompt: NamePromptController
    private let settingsWindow: SettingsWindowController
    private let systemCenter = LiveSystemNotificationCenter()
    /// Kept for the app's lifetime: a second copy's request to show koko.
    private let showRequests: AnyObject

    init() {
        let bundleID = KokoSpacesMain.bundleID
        let scheduler = LiveScheduler()
        let windowSystem = LiveWindowSystem()
        let triggers = LiveObservationTriggers(windowSystem: windowSystem)
        // Read once, so a change made outside koko needs a relaunch. The
        // defaults keys are read only on the first launch without
        // settings.json (ADR-0009).
        let settingsFile = LiveSettingsFile(bundleID: bundleID)
        let settings = settingsFile.load { key in
            CFPreferencesCopyAppValue(key as CFString, bundleID as CFString)
        }
        // One registry for the service and the probes: each registry numbers its
        // ids from 1 and dispatches a press by id alone, so two would collide.
        let hotkeyRegistry = CarbonHotkeyRegistry()
        hotkeys = HotkeyService(
            registry: hotkeyRegistry, bindings: settings.hotkeys.bindings, buildModeBindings: HotkeyBinding.buildMode)
        let pointer = PointerService(
            mouseTap: LiveMouseTap(), windowSystem: windowSystem, scheduler: scheduler,
            isShiftDown: LiveMouseTap.isShiftDown)
        let zoneOverlay = ZoneOverlay()
        // No colour, no border.
        let focusBorder = settings.focusBorderColor.map { color in
            FocusBorder(color: color, width: settings.focusBorderWidth)
        }
        var services: [any Service] = [triggers, hotkeys, pointer, zoneOverlay]
        if let focusBorder { services.append(focusBorder) }
        engine = Engine(
            displayProvider: LiveDisplayProvider(topInset: settings.barTopInset), windowSystem: windowSystem,
            runtimeStateFile: LiveRuntimeStateFile(bundleID: bundleID), bootSession: BootSessionReader.current(),
            trustSource: LiveTrustSource(scheduler: scheduler),
            nativeTilingDetector: LiveNativeTilingDetector(defaults: WindowManagerDefaults()),
            services: services, hud: LiveHUD(scheduler: scheduler),
            scheduler: scheduler, barSnapshotFile: LiveBarSnapshotFile(bundleID: bundleID),
            deskChangeNotifier: LiveDeskChangeNotifier(), pid: ProcessInfo.processInfo.processIdentifier,
            appName: Self.appName(of:), settings: settings, saveSettings: { await settingsFile.save($0) })
        triggers.engine = engine
        hotkeys.engine = engine
        pointer.connect(to: engine)
        zoneOverlay.engine = engine
        focusBorder?.engine = engine
        AppDelegate.engine = engine
        probes = DebugProbes(
            engine: engine, hotkeys: hotkeyRegistry, mouseTap: LiveMouseTap(),
            isShiftDown: LiveMouseTap.isShiftDown)
        setupWindow = SetupWindowController(
            engine: engine,
            resetter: TCCAccessibilityEntryResetter(bundleID: bundleID))
        buildModePanel = BuildModePanelController(engine: engine)
        namePrompt = NamePromptController(engine: engine)
        settingsWindow = SettingsWindowController(
            launchAtLogin: LaunchAtLogin(service: LiveLoginItemService()),
            version: AppVersion(infoDictionary: Bundle.main.infoDictionary))
        // Story 89: a second copy hands over to this one; it shows the setup window while untrusted.
        showRequests = systemCenter.addObserver(forName: LiveInstanceDetector.showRequest) {
            [engine, setupWindow, logger] in
            logger.info("another copy asked koko to show itself")
            if engine.trust != .trusted { setupWindow.show() }
        }
        engine.start()
        setupWindow.watchTrust()
        buildModePanel.watchBuildMode()
        namePrompt.watchPrompt()
        logger.info("launched")
    }

    /// The name macOS shows for an app, which the bar keys its icons by: the
    /// running app's (what `lsappinfo` reports as `LSDisplayName`), else the
    /// app bundle's display name.
    private static func appName(of bundleID: BundleID) -> String? {
        if let name = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID.rawValue).first?
            .localizedName
        {
            return name
        }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID.rawValue),
            let bundle = Bundle(url: url)
        else { return nil }
        // `object(forInfoDictionaryKey:)` prefers the localized value.
        return bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
    }

    var body: some Scene {
        MenuBarExtra {
            StatusMenu(
                engine: engine, hotkeys: hotkeys, probes: probes,
                openSetup: { [setupWindow] in setupWindow.show() },
                openSettings: { [settingsWindow] in settingsWindow.show() },
                rename: { [engine] in engine.openRename() }
            ) { [logger] in
                logger.info("quit from the menu")
                // AppDelegate holds termination back until every window is unparked.
                NSApplication.shared.terminate(nil)
            }
        } label: {
            StatusMenuLabel(engine: engine)
        }
        .menuBarExtraStyle(.menu)
    }
}
