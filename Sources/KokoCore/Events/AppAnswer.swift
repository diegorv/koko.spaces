/// What an app's Accessibility read gave in one observation.
package enum AppAnswer: Equatable, Sendable {
    /// The app's window candidates; may be empty.
    case answered([WindowCandidate])
    /// Its AX calls timed out or returned nothing usable. This never means "no
    /// windows": the app's windows keep their state.
    case notAnswering
}
