// Panel setup copied from ZoneOverlay.swift, itself copied from Plonk (MIT, Copyright (c) 2026 ostapondo),
// App/Sources/plonk/ZoneOverlay.swift; one outline instead of zones, no fades.
import AppKit
import KokoCore

/// The focus border (SW-17): one borderless, click-through, non-activating
/// panel that outlines `FocusBorderModel` of the Engine's state in one
/// colour. A service, so it draws only while koko is trusted.
@MainActor
package final class FocusBorder: Service {
    /// Set by the composition root once the Engine exists; the Engine owns this service.
    package weak var engine: Engine?
    private let panel: NSPanel
    private let width: CGFloat
    /// The model last drawn: every state change yields a model, and most leave it as it was.
    private var drawn: FocusBorderModel?
    /// Draws every new model; stored and cancelled on `stop()` (SW-11).
    private var watching: Task<Void, Never>?

    private static let cornerRadius: CGFloat = 12

    package init(color: FocusBorderSettings.Color, width: Double) {
        self.width = width
        // Never activates: a panel that took focus would take it from the window it outlines.
        panel = NSPanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        // Above normal windows, below menus and Spotlight; CG layer 3, so
        // windowUnderCursor (layer 0 only) never grabs it.
        panel.level = .floating
        panel.ignoresMouseEvents = true
        panel.hasShadow = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .transient]
        let content = NSView(frame: .zero)
        content.wantsLayer = true
        content.layer?.borderWidth = width
        content.layer?.cornerRadius = Self.cornerRadius
        content.layer?.borderColor = CGColor(
            srgbRed: color.red, green: color.green, blue: color.blue, alpha: color.alpha)
        panel.contentView = content
    }

    package func start() {
        guard watching == nil, let engine else { return }
        let models = Observations { @MainActor [weak engine] in
            engine.map { FocusBorderModel($0.state) } ?? FocusBorderModel(frame: nil)
        }
        watching = Task { [weak self] in
            for await model in models {
                self?.draw(model)
            }
        }
    }

    package func stop() {
        watching?.cancel()
        watching = nil
        drawn = nil
        panel.orderOut(nil)
    }

    private func draw(_ model: FocusBorderModel) {
        guard model != drawn else { return }
        drawn = model
        // The first screen holds the origin of both coordinate spaces (SW-41).
        guard let frame = model.frame, let mainDisplayHeight = NSScreen.screens.first?.frame.height else {
            panel.orderOut(nil)
            return
        }
        // The border is centred on the window's edge.
        let rect = CoordinateFlip.flip(frame.rect, mainDisplayHeight: mainDisplayHeight)
            .insetBy(dx: -width / 2, dy: -width / 2)
        panel.setFrame(rect, display: true)
        panel.orderFrontRegardless()
    }
}
