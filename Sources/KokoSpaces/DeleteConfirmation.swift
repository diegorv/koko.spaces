import AppKit
import KokoCore
import KokoPlatform

/// Asks before deleting the active workspace (story 74), from the menu or
/// the build-mode panel, naming the workspace its windows move to, and
/// sends `delete` on Delete. With one workspace left nothing is asked (OQ-5).
enum DeleteConfirmation {
    static func ask(engine: Engine) {
        let state = engine.state
        guard let workspace = state.activeWorkspace, let destination = state.deleteDestination(of: workspace.id),
            let target = state.workspaces.first(where: { $0.id == destination })
        else { return }
        let alert = NSAlert()
        alert.messageText = "Delete “\(workspace.name)”?"
        alert.informativeText = "Its windows stay on screen and move to “\(target.name)”."
        alert.addButton(withTitle: "Delete")
        alert.addButton(withTitle: "Cancel")
        // Above the zone overlay and the build-mode panel, so it is not hidden in build mode.
        alert.window.level = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 2)
        NSApp.activate()
        // Hotkeys still fire while the alert is open: after a switch the
        // windows would go somewhere the alert did not name.
        guard alert.runModal() == .alertFirstButtonReturn, engine.state.desk.active == workspace.id else { return }
        engine.send(.delete(workspace.id))
    }
}
