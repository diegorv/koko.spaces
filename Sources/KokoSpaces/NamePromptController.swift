import AppKit
import KokoCore
import KokoPlatform
import SwiftUI

/// Owns the name prompt (SW-17): a floating, non-activating panel hosting
/// `NamePromptView`, shown while the name prompt model exists. It makes
/// itself key, Spotlight-style, so typing reaches its field while the app
/// the user works in stays active: `NSApp.activate()` can be refused.
final class NamePromptController {
    private let engine: Engine
    private var panel: NSPanel?
    private var promptWatch: Task<Void, Never>?

    init(engine: Engine) {
        self.engine = engine
    }

    isolated deinit {
        promptWatch?.cancel()
    }

    /// Shows the panel when a new workspace asks for its name and hides it
    /// once the name is confirmed or the workspace is cancelled.
    func watchPrompt() {
        promptWatch = Task { [weak self, engine] in
            for await isOpen in Observations({ NamePromptModel(engine.state) != nil }) {
                guard let self else { return }
                if isOpen {
                    show()
                } else {
                    panel?.orderOut(nil)
                }
            }
        }
    }

    /// `Observations` emits on every state change, not only when the prompt
    /// opens, so the panel takes key focus only when it was not visible, and
    /// an app the user switches to keeps the keyboard.
    private func show() {
        let panel = self.panel ?? makePanel()
        self.panel = panel
        guard !panel.isVisible else { return }
        panel.setContentSize(panel.contentViewController?.view.fittingSize ?? .zero)
        // The first screen carries the menu bar: the prompt sits near its top, like Spotlight.
        if let screen = NSScreen.screens.first {
            let visible = screen.visibleFrame
            panel.setFrameTopLeftPoint(
                NSPoint(x: visible.midX - panel.frame.width / 2, y: visible.maxY - visible.height / 4))
        }
        panel.makeKeyAndOrderFront(nil)
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: .zero, styleMask: [.titled, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.title = "New workspace"
        panel.isFloatingPanel = true
        // Above the zone overlay, which is drawn at the screen-saver level.
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 1)
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentViewController = NSHostingController(rootView: NamePromptView(engine: engine))
        return panel
    }
}
