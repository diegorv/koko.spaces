import CoreGraphics

/// What the listen-only mouse tap saw, as the Engine hands it to the core.
/// Window frames come from the CoreGraphics window list, never from
/// Accessibility, so a hung app costs nothing during a drag.
package enum PointerEvent: Equatable, Sendable {
    /// The left button went down at `location`. `window` is the window
    /// under the cursor (`windowUnderCursor`), nil over the bare desktop.
    /// `windowsUnderCursor` holds the CoreGraphics id of every listed
    /// window, at any layer, whose bounds contain `location`: a click on a
    /// floating window koko ignores (Meet's picture in picture) is one on
    /// that window, not on what is behind it.
    case down(location: CGPoint, window: WindowListEntry?, windowsUnderCursor: Set<UInt32> = [])
    /// The cursor moved with the button down; `frame` is the grabbed window's bounds now.
    case dragged(location: CGPoint, frame: Frame)
    /// The left button came up; `frame` is the grabbed window's bounds at the drop.
    case up(location: CGPoint, frame: Frame)
    /// ⇧ was pressed or released during a drag, read on the Engine's flags
    /// timer, so it arrives with or without a move. A grab starts with ⇧ up,
    /// so the Engine compares its first reading with up: a ⇧ already held at
    /// mouse-down arrives as `shiftChanged(isShiftDown: true)`.
    case shiftChanged(isShiftDown: Bool)
}
