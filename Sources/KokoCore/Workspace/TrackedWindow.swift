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

    package init(
        key: WindowKey, binding: LiveBinding, fingerprint: Fingerprint, display: DisplayID,
        visibility: Visibility, isLeftAlone: Bool
    ) {
        self.key = key
        self.binding = binding
        self.fingerprint = fingerprint
        self.display = display
        self.visibility = visibility
        self.isLeftAlone = isLeftAlone
    }
}
