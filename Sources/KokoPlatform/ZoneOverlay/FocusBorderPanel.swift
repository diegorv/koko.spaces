import AppKit

/// The focus border's panel: it goes exactly where it is put. AppKit
/// constrains a visible window's new frame to the screen it is on, so the
/// border moving from a window on the main display to one on a display above
/// it, whose outer edge reaches into the main display, was pulled onto the
/// main display (daily-workflow-gaps Issue 09).
@MainActor
package final class FocusBorderPanel: NSPanel {
    override package func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}
