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

    init() {
        engine = Engine(displayProvider: LiveDisplayProvider(), bootSession: BootSessionReader.current())
        engine.start()
        logger.info("launched")
    }

    var body: some Scene {
        MenuBarExtra {
            StatusMenu(engine: engine) {
                logger.info("quit from the menu")
                NSApplication.shared.terminate(nil)
            }
        } label: {
            StatusMenuLabel(engine: engine)
        }
        .menuBarExtraStyle(.menu)
    }
}
