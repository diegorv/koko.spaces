import AppKit
import KokoCore
import KokoPlatform
import SwiftUI

/// Owns the setup window (SW-17): an AppKit window hosting `SetupWindowView`.
/// It shows itself at launch while koko is untrusted and closes itself on the
/// grant. Closing it by hand leaves koko in the menu bar.
final class SetupWindowController {
    private let engine: Engine
    private let resetter: any AccessibilityEntryResetter
    private var window: NSWindow?
    private var trustWatch: Task<Void, Never>?

    init(engine: Engine, resetter: any AccessibilityEntryResetter) {
        self.engine = engine
        self.resetter = resetter
    }

    isolated deinit {
        trustWatch?.cancel()
    }

    /// Follows the Engine's trust: the first value shows the window unless
    /// trusted; every later grant closes it. A revocation does not reopen it,
    /// the menu says so instead.
    func watchTrust() {
        trustWatch = Task { [weak self, engine] in
            var isFirst = true
            for await trust in Observations({ engine.trust }) {
                guard let self else { return }
                if trust == .trusted {
                    window?.close()
                } else if isFirst {
                    show()
                }
                isFirst = false
            }
        }
    }

    func show() {
        let window = self.window ?? makeWindow()
        self.window = window
        window.center()
        // SW-17: activation can be refused, so the window is also ordered front regardless.
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(
            contentViewController: NSHostingController(rootView: SetupWindowView(engine: engine, resetter: resetter)))
        window.title = "koko.spaces setup"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        return window
    }
}
