import AppKit
import KokoPlatform
import OSLog
import SwiftUI

/// The menu-bar app and the composition root (SW-16): the one place that
/// builds the live dependencies and hands them to the Engine.
@main
struct KokoSpacesApp: App {
    /// SW-28: one subsystem for every log, one category per area.
    private let logger = Logger(subsystem: "dev.diegorv.koko-spaces", category: "app")
    private let engine: Engine
    private let probes: DebugProbes
    private let setupWindow: SetupWindowController

    init() {
        let scheduler = LiveScheduler()
        engine = Engine(
            displayProvider: LiveDisplayProvider(), windowSystem: LiveWindowSystem(),
            bootSession: BootSessionReader.current(), trustSource: LiveTrustSource(scheduler: scheduler),
            nativeTilingDetector: LiveNativeTilingDetector(defaults: WindowManagerDefaults()),
            // Later Issues register the observers, effect dispatch, hotkeys and the event tap here.
            services: [], hud: LiveHUD(scheduler: scheduler), scheduler: scheduler)
        probes = DebugProbes(
            engine: engine, hotkeys: CarbonHotkeyRegistry(), mouseTap: LiveMouseTap(),
            isShiftDown: LiveMouseTap.isShiftDown)
        setupWindow = SetupWindowController(
            engine: engine,
            resetter: TCCAccessibilityEntryResetter(bundleID: Bundle.main.bundleIdentifier ?? "dev.diegorv.koko-spaces")
        )
        engine.start()
        setupWindow.watchTrust()
        logger.info("launched")
    }

    var body: some Scene {
        MenuBarExtra {
            StatusMenu(engine: engine, probes: probes, openSetup: { [setupWindow] in setupWindow.show() }) {
                logger.info("quit from the menu")
                NSApplication.shared.terminate(nil)
            }
        } label: {
            StatusMenuLabel(engine: engine)
        }
        .menuBarExtraStyle(.menu)
    }
}
