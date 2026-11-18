import KokoCore

/// The seam through which the Engine reads the connected displays (SW-15).
/// The live implementation reads macOS; a fake hands back fixed values.
package protocol DisplayProvider {
    /// A `Sendable` snapshot of the connected displays, in the core's
    /// top-left space (SW-41).
    @MainActor func currentDisplays() -> [Display]
}
