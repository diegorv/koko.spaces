import CoreGraphics

/// A managed window koko currently knows. A window without a live binding is
/// not tracked, so the binding is never optional.
package struct TrackedWindow: Codable, Equatable, Sendable {
    package let key: WindowKey
    package var binding: LiveBinding
    package var fingerprint: Fingerprint
    package var display: DisplayID
    package var visibility: Visibility
    /// Minimized, app hidden, or in native fullscreen right now.
    package var isLeftAlone: Bool
    /// The top-left macOS reported for the window once its park landed
    /// (`Event.parkLanded`) or while it was seen parked, which can differ
    /// from the requested park point: macOS may refuse a park's y. Kept
    /// outside `visibility` so that it outlives the switch that restores the
    /// window, since a failed or in-flight restore leaves it there. Nil
    /// before either, and once the window is seen shown on the main display;
    /// a state saved without it loads as nil.
    package var parkedTopLeft: CGPoint?

    package init(
        key: WindowKey, binding: LiveBinding, fingerprint: Fingerprint, display: DisplayID,
        visibility: Visibility, isLeftAlone: Bool, parkedTopLeft: CGPoint? = nil
    ) {
        self.key = key
        self.binding = binding
        self.fingerprint = fingerprint
        self.display = display
        self.visibility = visibility
        self.isLeftAlone = isLeftAlone
        self.parkedTopLeft = parkedTopLeft
    }
}
