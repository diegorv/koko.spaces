import CoreGraphics

/// One left-button event from the mouse tap, with the cursor location in the
/// core's coordinate space (SW-41). Modifier keys are not part of it: they are
/// read from the combined session state, never from a keyboard tap.
package enum MouseEvent: Equatable, Sendable {
    case down(at: CGPoint)
    case dragged(to: CGPoint)
    case up(at: CGPoint)
}
