/// The seam through which the Engine learns whether macOS's own window tiling
/// is on (SW-15). The live implementation reads the system settings; a fake
/// reports whatever a test tells it to.
@MainActor
package protocol NativeTilingDetector: AnyObject {
    /// Starts reading. `onChange` gets the first reading at once, then every
    /// reading that differs from the one before it.
    func start(onChange: @escaping @MainActor (Bool) -> Void)
}
