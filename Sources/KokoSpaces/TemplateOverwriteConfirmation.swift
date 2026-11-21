import AppKit
import KokoPlatform

/// Asks before overwriting a template of yours with the zones being built,
/// since the old zones cannot be got back, and overwrites it on Overwrite.
enum TemplateOverwriteConfirmation {
    static func ask(engine: Engine, template name: String) {
        let alert = NSAlert()
        alert.messageText = "Overwrite “\(name)” with these zones?"
        alert.informativeText =
            "The template keeps its name and takes the zones on the screen now. This cannot be undone."
        alert.addButton(withTitle: "Overwrite")
        alert.addButton(withTitle: "Cancel")
        // Above the zone overlay and the build-mode panel, so it is not hidden in build mode.
        alert.window.level = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 2)
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        // The Engine refuses it if build mode ended while the alert was up.
        engine.overwriteTemplate(named: name)
    }
}
