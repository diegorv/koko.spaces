import AppKit
import KokoPlatform
import OSLog
import SwiftUI

/// The menu-bar app and the composition root (SW-16): the one place that
/// builds the live dependencies and hands them to the Engine. It starts
/// from `KokoSpacesMain`, after the single-instance check.
struct KokoSpacesApp: App {
    /// SW-28: one subsystem for every log, one category per area.
    private let logger = Logger(subsystem: "dev.diegorv.koko-spaces", category: "app")
    private let engine: Engine
    private let probes: DebugProbes
    private let setupWindow: SetupWindowController
    private let launchAtLogin = LaunchAtLogin(service: LiveLoginItemService())
    private let systemCenter = LiveSystemNotificationCenter()
    /// Kept for the app's lifetime: a second copy's request to show koko.
    private let showRequests: AnyObject

    init() {
        let bundleID = KokoSpacesMain.bundleID
        let scheduler = LiveScheduler()
        let windowSystem = LiveWindowSystem()
        let triggers = LiveObservationTriggers(windowSystem: windowSystem)
        engine = Engine(
            displayProvider: LiveDisplayProvider(), windowSystem: windowSystem,
            runtimeStateFile: LiveRuntimeStateFile(bundleID: bundleID), bootSession: BootSessionReader.current(),
            trustSource: LiveTrustSource(scheduler: scheduler),
            nativeTilingDetector: LiveNativeTilingDetector(defaults: WindowManagerDefaults()),
            // Later Issues register effect dispatch, hotkeys and the event tap here.
            services: [triggers], hud: LiveHUD(scheduler: scheduler), scheduler: scheduler)
        triggers.engine = engine
        probes = DebugProbes(
            engine: engine, hotkeys: CarbonHotkeyRegistry(), mouseTap: LiveMouseTap(),
            isShiftDown: LiveMouseTap.isShiftDown)
        setupWindow = SetupWindowController(
            engine: engine,
            resetter: TCCAccessibilityEntryResetter(bundleID: bundleID))
        // Story 89: a second copy hands over to this one; it shows the setup window while untrusted.
        showRequests = systemCenter.addObserver(forName: LiveInstanceDetector.showRequest) {
            [engine, setupWindow, logger] in
            logger.info("another copy asked koko to show itself")
            if engine.trust != .trusted { setupWindow.show() }
        }
        engine.start()
        setupWindow.watchTrust()
        logger.info("launched")
    }

    var body: some Scene {
        MenuBarExtra {
            StatusMenu(
                engine: engine, probes: probes, launchAtLogin: launchAtLogin,
                openSetup: { [setupWindow] in setupWindow.show() }
            ) { [engine, logger] in
                logger.info("quit from the menu")
                // The runtime state is written, clean-shutdown flag set, before koko terminates.
                Task {
                    await engine.quit()
                    NSApplication.shared.terminate(nil)
                }
            }
        } label: {
            StatusMenuLabel(engine: engine, launchAtLogin: launchAtLogin)
        }
        .menuBarExtraStyle(.menu)
    }
}
