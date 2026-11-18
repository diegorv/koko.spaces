// Copied from Plonk (MIT, Copyright (c) 2026 ostapondo), App/Sources/plonk/ZoneOverlay.swift; trimmed to one
// panel drawn from the zone overlay model: no config, no interactive picker, no zone names, fades added.
import AppKit
import KokoCore

/// The zone overlay (SW-17): one borderless, click-through, non-activating
/// panel above normal windows that draws `ZoneOverlayModel` of the Engine's
/// state. Each zone is numbered and has its own colour; the highlighted one
/// is emphasised. A service, so it draws only while koko is trusted.
@MainActor
package final class ZoneOverlay: Service {
    /// Set by the composition root once the Engine exists; the Engine owns this service.
    package weak var engine: Engine?
    private let panel: NSPanel
    private var zoneViews: [NSView] = []
    private var numbers: [NSTextField] = []
    /// The zones the views were built for, so a move that changes only the
    /// highlight does not rebuild them (rebuilding on every move drops frames).
    private var builtZones: [Frame] = []
    /// True from fading in until fading out starts.
    private var isShowing = false
    /// Draws every new model; stored and cancelled on `stop()` (SW-11).
    private var watching: Task<Void, Never>?

    package init() {
        // Never activates: a panel that took focus would take it from the
        // window being dragged.
        panel = NSPanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.level = .screenSaver
        panel.ignoresMouseEvents = true
        panel.hasShadow = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .transient]
        let content = NSView(frame: .zero)
        content.wantsLayer = true
        panel.contentView = content
    }

    package func start() {
        guard watching == nil, let engine else { return }
        let models = Observations { @MainActor [weak engine] in
            engine.map { ZoneOverlayModel($0.state) } ?? ZoneOverlayModel(zones: [], highlighted: nil)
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
        isShowing = false
        panel.orderOut(nil)
    }

    private func draw(_ model: ZoneOverlayModel) {
        let appearance = ZoneOverlayAppearance(
            isReduceMotionOn: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        // The first screen holds the origin of both coordinate spaces (SW-41).
        guard !model.zones.isEmpty, let mainDisplayHeight = NSScreen.screens.first?.frame.height else {
            hide(appearance)
            return
        }
        if model.zones != builtZones {
            builtZones = model.zones
            rebuild(
                model.zones.map { CoordinateFlip.flip($0.rect, mainDisplayHeight: mainDisplayHeight) },
                labels: model.numbers)
        }
        for (index, view) in zoneViews.enumerated() {
            let isHighlighted = index == model.highlighted
            let tint = ZoneOverlayAppearance.color(forZone: index)
            view.layer?.backgroundColor = tint.withAlphaComponent(isHighlighted ? 0.28 : 0.10).cgColor
            view.layer?.borderColor = tint.withAlphaComponent(isHighlighted ? 0.9 : 0.35).cgColor
            view.layer?.borderWidth = isHighlighted ? 2 : 1.5
            numbers[index].textColor = tint.withAlphaComponent(isHighlighted ? 0.95 : 0.4)
        }
        show(appearance)
    }

    private func show(_ appearance: ZoneOverlayAppearance) {
        guard !isShowing else { return }
        isShowing = true
        // A panel still fading out fades back in from where it is.
        if !panel.isVisible { panel.alphaValue = 0 }
        panel.orderFrontRegardless()
        guard appearance.fadeInDuration > 0 else {
            panel.alphaValue = 1
            return
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = appearance.fadeInDuration
            panel.animator().alphaValue = 1
        }
    }

    private func hide(_ appearance: ZoneOverlayAppearance) {
        guard isShowing else { return }
        isShowing = false
        guard appearance.fadeOutDuration > 0 else {
            panel.orderOut(nil)
            return
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = appearance.fadeOutDuration
            panel.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                // A drag that showed the zones again during the fade keeps them.
                guard let self, !self.isShowing else { return }
                self.panel.orderOut(nil)
            }
        }
    }

    /// Covers the zones' union with the panel and builds one view per zone,
    /// labelled with its number. `rects` are in AppKit's global space.
    private func rebuild(_ rects: [CGRect], labels: [Int]) {
        for view in zoneViews { view.removeFromSuperview() }
        zoneViews = []
        numbers = []
        let union = rects.dropFirst().reduce(rects.first ?? .zero) { $0.union($1) }
        panel.setFrame(union, display: false)
        for (rect, number) in zip(rects, labels) {
            let frame = rect.offsetBy(dx: -union.minX, dy: -union.minY)
            let view = NSView(frame: frame)
            view.wantsLayer = true
            view.layer?.cornerRadius = 10
            panel.contentView?.addSubview(view)
            zoneViews.append(view)

            let label = NSTextField(labelWithString: "\(number)")
            label.font = .systemFont(ofSize: Self.numberSize(in: frame), weight: .bold)
            label.alignment = .center
            label.sizeToFit()
            label.autoresizingMask = [.width]
            label.frame = NSRect(
                x: 0, y: (frame.height - label.frame.height) / 2, width: frame.width, height: label.frame.height)
            view.addSubview(label)
            numbers.append(label)
        }
    }

    /// Scaled to the zone, so a narrow column does not get a number wider than it is.
    private static func numberSize(in rect: CGRect) -> CGFloat {
        min(96, max(22, min(rect.width, rect.height) * 0.34))
    }
}
