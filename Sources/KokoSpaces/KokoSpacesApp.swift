import AppKit
import OSLog
import SwiftUI

/// The menu-bar app: a template glyph in the menu bar and a menu with the app's name and Quit.
@main
struct KokoSpacesApp: App {
    /// SW-28: one subsystem for every log, one category per area.
    private let logger = Logger(subsystem: "dev.diegorv.koko-spaces", category: "app")

    init() {
        logger.info("launched")
    }

    var body: some Scene {
        // SF Symbols render as template images, so the glyph follows the menu bar's appearance.
        MenuBarExtra("koko.spaces", systemImage: "square.split.2x1") {
            Text("koko.spaces")
            Button("Quit") {
                logger.info("quit from the menu")
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
        }
        .menuBarExtraStyle(.menu)
    }
}
