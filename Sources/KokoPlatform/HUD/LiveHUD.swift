// Copied from Plonk (MIT, Copyright (c) 2026 ostapondo), App/Sources/plonk/HUD.swift;
// trimmed to text only (no image, no compact readout, no shared instance), fading on the injected scheduler.
import AppKit
import SwiftUI
import os

/// A transient panel in the top-right corner of the screen under the cursor,
/// where macOS puts its own notifications. It needs no permission and leaves
/// nothing behind in Notification Center.
@MainActor
package final class LiveHUD: HUD {
    private static let duration: Duration = .milliseconds(2200)
    private static let fadeDuration: TimeInterval = 0.35
    private static let margin: CGFloat = 14

    private let scheduler: any Scheduler
    private let eventLog: EventLog
    private var panel: NSPanel?
    /// The pending fade of the message on screen; a newer message cancels it.
    private var fade: (any ScheduledCall)?
    /// Bumped by every message, so a fade that finishes after a newer message
    /// arrived does not hide that one.
    private var generation = 0

    /// The announce lines go to `eventLog`, in category `events`.
    package init(scheduler: any Scheduler, eventLog: EventLog = EventLog(.events)) {
        self.scheduler = scheduler
        self.eventLog = eventLog
    }

    package func announce(_ text: String) {
        generation += 1
        let current = generation
        let panel = self.panel ?? Self.makePanel()
        self.panel = panel
        // The panel takes the text's size once, here, and the hosting view sits
        // inside a plain view instead of being the content view. As the content
        // view it keeps resetting the window's content size limits, and on a
        // Retina screen some text widths never settle: AppKit then throws
        // "more Update Constraints in Window passes than there are views in
        // the window", which ends koko. Its sizing options don't stop that.
        let host = NSHostingView(rootView: HUDView(text: text))
        let size = host.fittingSize
        host.sizingOptions = []
        host.frame = NSRect(origin: .zero, size: size)
        host.autoresizingMask = [.width, .height]
        let content = NSView(frame: host.frame)
        content.addSubview(host)
        panel.contentView = content
        panel.setContentSize(size)
        let screen = Self.placeInCorner(panel)
        eventLog.log(
            EventLogLine.announced(on: screen?.localizedName), private: EventLogLine.oneLine(text), separator: ": ")
        panel.alphaValue = 1
        panel.orderFrontRegardless()

        fade?.cancel()
        fade = scheduler.schedule(after: Self.duration) { [weak self] in
            NSAnimationContext.runAnimationGroup { context in
                context.duration = Self.fadeDuration
                panel.animator().alphaValue = 0
            } completionHandler: { [weak self] in
                MainActor.assumeIsolated {
                    guard let self, self.generation == current else { return }
                    panel.orderOut(nil)
                }
            }
            self?.fade = nil
        }
    }

    private static func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.level = .screenSaver
        panel.ignoresMouseEvents = true
        panel.hasShadow = true
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
        return panel
    }

    /// Top-right of whichever screen the cursor is on. `visibleFrame` already
    /// excludes the menu bar, so the margin is only breathing room. Returns
    /// that screen; nil when there is none and the panel stays where it was.
    private static func placeInCorner(_ panel: NSPanel) -> NSScreen? {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        guard let frame = screen?.visibleFrame else { return nil }
        let size = panel.frame.size
        panel.setFrameOrigin(NSPoint(x: frame.maxX - size.width - margin, y: frame.maxY - size.height - margin))
        return screen
    }
}

private struct HUDView: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.callout.weight(.medium))
            .padding(20)
            .frame(minWidth: 210)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}
