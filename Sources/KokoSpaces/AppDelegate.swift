import AppKit
import KokoPlatform

/// Holds termination back until every parked window is on screen again
/// (story 80). Quit from the menu and a logout both come through here, so
/// both wait for the quit restores, at most `Engine.terminationTimeout`.
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Handed over by the composition root: SwiftUI creates this delegate
    /// itself, so the Engine cannot be passed to an initializer.
    static var engine: Engine?

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let engine = Self.engine else { return .terminateNow }
        engine.terminate { sender.reply(toApplicationShouldTerminate: true) }
        return .terminateLater
    }
}
