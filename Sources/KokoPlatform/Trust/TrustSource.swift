/// The seam through which the Engine learns whether koko holds the
/// Accessibility permission (SW-15). The live implementation reads macOS; a
/// fake reports whatever a test tells it to.
@MainActor
package protocol TrustSource: AnyObject {
    /// Starts reading trust. `onChange` gets the first reading at once, then
    /// every reading that differs from the one before it.
    func start(onChange: @escaping @MainActor (Bool) -> Void)
}
