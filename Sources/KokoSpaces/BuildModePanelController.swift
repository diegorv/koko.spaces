import AppKit
import KokoCore
import KokoPlatform
import SwiftUI

/// Owns the build-mode panel (SW-17): a floating, non-activating panel
/// hosting `BuildModePanelView`, shown while the build-mode panel model
/// exists. It never takes focus from the app the user works in, except when
/// the user clicks its name field, so Return and Spotlight keep working.
final class BuildModePanelController {
    private let engine: Engine
    private var panel: NSPanel?
    private var buildModeWatch: Task<Void, Never>?

    init(engine: Engine) {
        self.engine = engine
    }

    isolated deinit {
        buildModeWatch?.cancel()
    }

    /// Shows the panel on the way into build mode and hides it on the way out.
    func watchBuildMode() {
        buildModeWatch = Task { [weak self, engine] in
            for await isBuilding in Observations({
                BuildModePanelModel(engine.state, userTemplates: engine.settings.templates) != nil
            }) {
                guard let self else { return }
                if isBuilding {
                    show()
                } else {
                    panel?.orderOut(nil)
                }
            }
        }
    }

    private func show() {
        let panel = self.panel ?? makePanel()
        self.panel = panel
        guard !panel.isVisible else { return }
        panel.setContentSize(panel.contentViewController?.view.fittingSize ?? .zero)
        // The first screen carries the menu bar: the panel sits at its top centre.
        if let screen = NSScreen.screens.first {
            let visible = screen.visibleFrame
            panel.setFrameTopLeftPoint(NSPoint(x: visible.midX - panel.frame.width / 2, y: visible.maxY - 12))
        }
        panel.orderFrontRegardless()
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: .zero, styleMask: [.titled, .nonactivatingPanel, .utilityWindow], backing: .buffered,
            defer: true)
        panel.title = "Build mode"
        panel.isFloatingPanel = true
        // Above the zone overlay, which is drawn at the screen-saver level.
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 1)
        // Key only for a control that needs typing: the name field.
        panel.becomesKeyOnlyIfNeeded = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentViewController = NSHostingController(rootView: BuildModePanelView(engine: engine))
        return panel
    }
}
