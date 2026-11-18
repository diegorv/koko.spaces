import AppKit
import KokoCore
import KokoPlatform
import SwiftUI

/// Owns the name prompt (SW-17): a floating, non-activating panel hosting
/// `NamePromptView`, shown while the name prompt model exists: for a new
/// workspace, or for the workspace Rename… asks a new name for. It makes
/// itself key, Spotlight-style, so typing reaches its field while the app
/// the user works in stays active: `NSApp.activate()` can be refused.
final class NamePromptController {
    private let engine: Engine
    private let renameRequest = RenameRequest()
    private var panel: NSPanel?
    private var promptWatch: Task<Void, Never>?

    init(engine: Engine) {
        self.engine = engine
    }

    isolated deinit {
        promptWatch?.cancel()
    }

    /// Rename…: asks a new name for `workspace`, pre-filled with its name.
    func rename(_ workspace: WorkspaceID) {
        renameRequest.workspace = workspace
    }

    /// Shows the panel when a new workspace asks for its name or Rename…
    /// asks for a new one, and hides it once the name is confirmed or the
    /// prompt is cancelled. A new workspace's prompt replaces a pending
    /// rename, which then does not come back.
    func watchPrompt() {
        promptWatch = Task { [weak self, engine, renameRequest] in
            for await model in Observations({ NamePromptModel(engine.state, renaming: renameRequest.workspace) }) {
                guard let self else { return }
                if let model {
                    if model.isNewWorkspace { renameRequest.workspace = nil }
                    show(model)
                } else {
                    panel?.orderOut(nil)
                }
            }
        }
    }

    /// `Observations` emits on every state change, not only when the prompt
    /// opens, so the panel takes key focus only when it was not visible, and
    /// an app the user switches to keeps the keyboard.
    private func show(_ model: NamePromptModel) {
        let panel = self.panel ?? makePanel()
        self.panel = panel
        panel.title = model.isNewWorkspace ? "New workspace" : "Rename workspace"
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
        panel.isFloatingPanel = true
        // Above the zone overlay, which is drawn at the screen-saver level.
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 1)
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentViewController = NSHostingController(
            rootView: NamePromptView(engine: engine, renameRequest: renameRequest))
        return panel
    }
}
