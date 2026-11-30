import AppKit
import KokoCore
import KokoPlatform

/// Asks before deleting a workspace (story 74): the target display's from
/// the menu section's Delete…, any one from the Settings window's Workspaces
/// page, or the one being built from the build-mode panel, naming the workspace its windows move
/// to, and on Delete runs `onDelete`, else sends the `delete` event. With one
/// workspace left nothing is asked (OQ-5).
enum DeleteConfirmation {
    static func ask(
        engine: Engine, workspace: WorkspaceID, onDelete: ((DeleteConfirmationModel) -> Void)? = nil
    ) {
        guard let model = DeleteConfirmationModel(engine.state, deleting: workspace) else { return }
        let alert = NSAlert()
        alert.messageText = model.message
        alert.informativeText = model.detail
        alert.addButton(withTitle: "Delete")
        alert.addButton(withTitle: "Cancel")
        // Above the zone overlay and the build-mode panel, so it is not hidden in build mode.
        alert.window.level = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 2)
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn, model.isCurrent(in: engine.state) else { return }
        if let onDelete {
            onDelete(model)
        } else {
            engine.send(.delete(model.workspace, display: model.display, into: model.destination))
        }
    }
}
