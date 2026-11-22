import AppKit
import KokoCore
import KokoPlatform
import SwiftUI

/// Owns the name prompt (SW-17): a floating, non-activating panel hosting
/// `NamePromptView`, shown while the name prompt model exists: for a new
/// workspace, for the workspace Rename… asks a new name for, for the
/// template Save as template… asks a name for, for the template of yours
/// Rename… asks a new name for, or for the variant "New variant…" or a
/// variant's Rename… asks a name for. It makes
/// itself key, Spotlight-style, so typing reaches its field while the app
/// the user works in stays active: `NSApp.activate()` can be refused.
final class NamePromptController {
    private let engine: Engine
    private var panel: NSPanel?
    /// The prompt the panel was last placed for, by kind and workspace.
    private var placedFor: (kind: NamePromptModel.Kind, workspace: WorkspaceID)?
    private var promptWatch: Task<Void, Never>?

    init(engine: Engine) {
        self.engine = engine
    }

    isolated deinit {
        promptWatch?.cancel()
    }

    /// Shows the panel when a new workspace asks for its name, Rename…
    /// asks for a new one, Save as template… for a template's or a
    /// template's Rename… for its new one, and hides it once the name is
    /// confirmed or the prompt is cancelled. A new workspace's prompt
    /// replaces a pending rename, template or variant prompt,
    /// which then does not come back.
    func watchPrompt() {
        promptWatch = Task { [weak self, engine] in
            for await model in Observations({
                NamePromptModel(
                    engine.state, renaming: engine.renaming, isNamingTemplate: engine.isNamingTemplate,
                    renamingTemplate: engine.renamingTemplate, isNamingVariant: engine.isNamingVariant,
                    renamingVariant: engine.renamingVariant)
            }) {
                guard let self else { return }
                if let model {
                    if model.isNewWorkspace {
                        engine.cancelRename()
                        engine.cancelSaveTemplate()
                        engine.cancelRenameTemplate()
                        engine.cancelNewVariant()
                        engine.cancelRenameVariant()
                    }
                    show(model)
                } else {
                    panel?.orderOut(nil)
                }
            }
        }
    }

    /// `Observations` emits on every state change, not only when the prompt
    /// opens, so the panel takes key focus only when it was not visible, and
    /// an app the user switches to keeps the keyboard. It opens on the
    /// display the model names, and opens again there only when another
    /// prompt replaces the visible one: a Rename… prompt's display follows
    /// the focused display, and moving it there would take the keyboard
    /// from the window just clicked.
    private func show(_ model: NamePromptModel) {
        let panel = self.panel ?? makePanel(for: model)
        self.panel = panel
        panel.title =
            switch model.kind {
            case .newWorkspace: "New workspace"
            case .rename: "Rename workspace"
            case .saveTemplate: "Save as template"
            case .renameTemplate: "Rename template"
            case .newVariant: "New variant"
            case .renameVariant: "Rename variant"
            }
        guard !panel.isVisible || placedFor?.kind != model.kind || placedFor?.workspace != model.workspace
        else { return }
        panel.setContentSize(panel.contentViewController?.view.fittingSize ?? .zero)
        if let topLeft = PanelPlacement.topLeft(of: .namePrompt, size: panel.frame.size, on: model.display) {
            panel.setFrameTopLeftPoint(topLeft)
        }
        placedFor = (model.kind, model.workspace)
        panel.makeKeyAndOrderFront(nil)
    }

    private func makePanel(for model: NamePromptModel) -> NSPanel {
        let panel = NSPanel(
            contentRect: .zero, styleMask: [.titled, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.isFloatingPanel = true
        // Above the zone overlay, which is drawn at the screen-saver level.
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 1)
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentViewController = NSHostingController(
            rootView: NamePromptView(engine: engine, name: model.text))
        return panel
    }
}
