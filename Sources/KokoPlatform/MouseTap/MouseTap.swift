/// The seam through which koko listens to the mouse (SW-15). The live
/// implementation is a listen-only event tap for mouse events only; a fake
/// sends whatever events a test tells it to.
@MainActor
package protocol MouseTap: AnyObject {
    /// Starts listening; `onEvent` gets every mouse event on the main actor
    /// until `stop()`. Starting a tap that is listening already does nothing.
    func start(onEvent: @escaping @MainActor (MouseEvent) -> Void) throws(MouseTapError)
    func stop()
}
