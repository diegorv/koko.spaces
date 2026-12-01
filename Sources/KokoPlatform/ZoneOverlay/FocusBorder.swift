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
    /// Puts the panel back directly below its window after something raised
    /// the window, and hides it while the window is not on screen; stored
    /// and cancelled on `stop()`.
    private var checking: Task<Void, Never>?

    /// The radius of the stroke's inner edge, which follows the window's corner.
    private static let innerCornerRadius: CGFloat = 12

    package init() {
        // Never activates: a panel that took focus would take it from the window it outlines.
        panel = FocusBorderPanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        // In the window stack (CG layer 0), directly below the window it
        // outlines, so any window in front of that window, and the window's
        // own child windows and popups, are in front of the border too
        // (focus-border-crossing Issue 00, E1 and E7). The pointer service
        // skips its window number.
        panel.level = .normal
        panel.ignoresMouseEvents = true
        panel.hasShadow = false
        panel.isReleasedWhenClosed = false
        // Not on all Spaces: on a Space without its window the panel would
        // float in front of everything there (Issue 00, E4).
        panel.collectionBehavior = [.transient, .ignoresCycle]
        content = NSView(frame: .zero)
        content.wantsLayer = true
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
        checking = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                self?.place()
            }
        }
    }

    /// The panel's CoreGraphics window id, nil before it was first shown.
    package var windowNumber: UInt32? {
        panel.windowNumber > 0 ? UInt32(panel.windowNumber) : nil
    }

    /// Orders the drawn border directly below its window, or hides it while
    /// that window is not on screen: ordered relative to a closed, minimized,
    /// hidden or other-Space window, the panel lands in front of every window
    /// (Issue 00, E5). A click, ⌘Tab or koko's own focus raises the window
    /// and leaves the border behind the windows it jumped over, so this also
    /// runs on a timer.
    private func place() {
        guard let target = drawn?.model.windowID, drawn?.model.frame != nil, drawn?.style != nil,
            let order = NSWindow.windowNumbers(options: [.allApplications])?.map(\.intValue)
        else { return }
        guard let targetIndex = order.firstIndex(of: Int(target)) else {
            if panel.isVisible { panel.orderOut(nil) }
            return
        }
        if let own = windowNumber, order.firstIndex(of: Int(own)) == targetIndex + 1 { return }
        panel.order(.below, relativeTo: Int(target))
    }

    package func stop() {
        watching?.cancel()
        watching = nil
        checking?.cancel()
        checking = nil
        drawn = nil
        panel.orderOut(nil)
    }

    private func draw(_ drawing: Drawing) {
        guard drawing != drawn else { return }
        drawn = drawing
        // The first screen holds the origin of both coordinate spaces (SW-41).
        guard let frame = drawing.model.frame, drawing.model.windowID != nil, let style = drawing.style,
            let mainDisplayHeight = NSScreen.screens.first?.frame.height
        else {
            panel.orderOut(nil)
            return
        }
        let width = CGFloat(style.width)
        content.layer?.borderWidth = width
        content.layer?.cornerRadius = Self.innerCornerRadius + width
        content.layer?.borderColor = CGColor(
            srgbRed: style.color.red, green: style.color.green, blue: style.color.blue, alpha: style.color.alpha)
        panel.setFrame(
            Self.panelFrame(around: frame.rect, width: width, mainDisplayHeight: mainDisplayHeight), display: true)
        place()
    }

    /// The panel's frame in AppKit's global space (SW-41) for a border of
    /// `width` around `windowFrame`, given in the core's space: the stroke
    /// lies fully outside the window's edge, since the panel sits below it.
    package nonisolated static func panelFrame(around windowFrame: CGRect, width: CGFloat, mainDisplayHeight: CGFloat)
        -> CGRect
    {
        CoordinateFlip.flip(windowFrame, mainDisplayHeight: mainDisplayHeight)
            .insetBy(dx: -width, dy: -width)
    }
}
