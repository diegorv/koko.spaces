import KokoCore

/// The seam through which the Engine reads observations (SW-15). The live
/// implementation reads Accessibility and the CoreGraphics window list; a fake
/// keeps an in-memory window table.
@MainActor
package protocol WindowSystem: AnyObject {
    /// Takes one observation of every window. The Engine passes in the
    /// displays and the observation time, and they come back in the
    /// observation unchanged, so the core reads no clock (SW-43).
    func observe(displays: [Display], time: Duration) async -> Observation
}
