// Panel setup copied from ZoneOverlay.swift, itself copied from Plonk (MIT, Copyright (c) 2026 ostapondo),
// App/Sources/plonk/ZoneOverlay.swift; one outline instead of zones, no fades.
import AppKit
import KokoCore

/// The focus border (SW-17): one borderless, click-through, non-activating
/// panel that outlines `FocusBorderModel` of the Engine's state in the
/// style of the Engine's settings, restyled as soon as the settings change.
/// Without a colour nothing is drawn. A service, so it draws only while
/// koko is trusted.
@MainActor
package final class FocusBorder: Service {
    /// What one draw shows: the outlined frame and the border's style.
    private struct Drawing: Equatable {
        var model: FocusBorderModel
        var style: FocusBorderSettings.Style?
    }

    /// Set by the composition root once the Engine exists; the Engine owns this service.
    package weak var engine: Engine?
    private let panel: FocusBorderPanel
    private let content: NSView
    /// The drawing last shown: every state change yields one, and most leave it as it was.
    private var drawn: Drawing?
    /// Draws every new drawing; stored and cancelled on `stop()` (SW-11).
    private var watching: Task<Void, Never>?

    private static let cornerRadius: CGFloat = 12

    package init() {
        // Never activates: a panel that took focus would take it from the window it outlines.
        panel = FocusBorderPanel(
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
        content = NSView(frame: .zero)
        content.wantsLayer = true
        content.layer?.cornerRadius = Self.cornerRadius
        panel.contentView = content
    }

    package func start() {
        guard watching == nil, let engine else { return }
        let drawings = Observations { @MainActor [weak engine] in
            Drawing(
                model: engine.map { FocusBorderModel($0.state) } ?? FocusBorderModel(frame: nil),
                style: engine?.settings.focusBorder)
        }
        watching = Task { [weak self] in
            for await drawing in drawings {
                self?.draw(drawing)
            }
        }
    }

    package func stop() {
        watching?.cancel()
        watching = nil
        drawn = nil
        panel.orderOut(nil)
    }

    private func draw(_ drawing: Drawing) {
        guard drawing != drawn else { return }
        drawn = drawing
        // The first screen holds the origin of both coordinate spaces (SW-41).
        guard let frame = drawing.model.frame, let style = drawing.style,
            let mainDisplayHeight = NSScreen.screens.first?.frame.height
        else {
            panel.orderOut(nil)
            return
        }
        let width = CGFloat(style.width)
        content.layer?.borderWidth = width
        content.layer?.borderColor = CGColor(
            srgbRed: style.color.red, green: style.color.green, blue: style.color.blue, alpha: style.color.alpha)
        panel.setFrame(
            Self.panelFrame(around: frame.rect, width: width, mainDisplayHeight: mainDisplayHeight), display: true)
        panel.orderFrontRegardless()
    }

    /// The panel's frame in AppKit's global space (SW-41) for a border of
    /// `width` around `windowFrame`, given in the core's space: centred on
    /// the window's edge, so it reaches `width / 2` outside the window.
    package nonisolated static func panelFrame(around windowFrame: CGRect, width: CGFloat, mainDisplayHeight: CGFloat)
        -> CGRect
    {
        CoordinateFlip.flip(windowFrame, mainDisplayHeight: mainDisplayHeight)
            .insetBy(dx: -width / 2, dy: -width / 2)
    }
}
