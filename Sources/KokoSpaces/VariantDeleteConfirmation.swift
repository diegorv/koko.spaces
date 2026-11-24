import AppKit
import KokoCore
import KokoPlatform

/// Asks before deleting a variant of the workspace being built, since its
/// zones and where its windows were cannot be got back, and deletes it on
/// Delete.
enum VariantDeleteConfirmation {
    static func ask(engine: Engine, variant index: Int, named name: String, on display: DisplayID) {
        let alert = NSAlert()
        alert.messageText = "Delete variant “\(name)”?"
        alert.informativeText = "Its zones and where its windows were are forgotten. This cannot be undone."
        alert.addButton(withTitle: "Delete")
        alert.addButton(withTitle: "Cancel")
        // Above the zone overlay and the build-mode panel, so it is not hidden in build mode.
        alert.window.level = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 2)
        let workspace = engine.state.shownWorkspace(on: display)?.id
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn, let workspace,
            engine.state.isVariant(index, named: name, ofWorkspace: workspace, shownOn: display)
        else { return }
        // Events still land while the alert is modal: a `koko` command can
        // move or rename the variant, so the check above keeps the index
        // naming the variant the owner was asked about. The core refuses
        // the delete if build mode ended meanwhile: the display is then no
        // build display.
        engine.send(.deleteVariant(index, on: display))
    }
}
