import AppKit
import KokoCore
import KokoPlatform
import OSLog

/// Holds termination back until every parked window is on screen again
/// (story 80). Quit from the menu and a logout both come through here, so
/// both wait for the quit restores, at most `Engine.terminationTimeout`.
/// It also receives the `koko://switch` URL the bar opens (ADR-0009).
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Handed over by the composition root: SwiftUI creates this delegate
    /// itself, so the Engine cannot be passed to an initializer.
    static var engine: Engine?
    /// Handed over by the composition root, as the Engine is.
    static var commandSocket: LiveCommandSocketServer?
    private let logger = Logger(subsystem: "dev.diegorv.koko-spaces", category: "url")

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        // No command is answered while windows come back, and the socket file goes.
        Self.commandSocket?.stop()
        guard let engine = Self.engine else { return .terminateNow }
        engine.terminate { sender.reply(toApplicationShouldTerminate: true) }
        return .terminateLater
    }

    /// Sends a switch URL's number, and the display it names if any, as the
    /// ⌃⌥⌘N hotkey does, only while trusted. Any local process can open the
    /// URL; it does no more than the hotkey. A dropped URL is logged private:
    /// it comes from outside koko. A sent one logs only its number and
    /// display key, public, in the `events` category.
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            guard let number = SwitchURL.number(in: url) else {
                logger.notice("dropped a URL that is not a switch URL: \(url)")
                continue
            }
            guard let engine = Self.engine, engine.trust == .trusted else {
                logger.notice("dropped a switch URL while untrusted: \(url)")
                continue
            }
            let event = Event.switchToNumber(number, display: SwitchURL.display(in: url))
            let line = EventLogLine.url(event)
            EventLogLine.logger.notice("\(line, privacy: .public)")
            engine.send(event)
        }
    }
}
