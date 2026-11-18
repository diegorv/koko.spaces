/// One left-button event from the mouse tap. Modifier keys are not part of it:
/// they are read from the combined session state, never from a keyboard tap.
package enum MouseEvent: Equatable, Sendable {
    case down
    case dragged
    case up
}
