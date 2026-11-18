/// Why the mouse tap did not start (SW-27).
package enum MouseTapError: Error, Equatable {
    /// The system refused to create the tap, as it does without Accessibility.
    case cannotCreate
}
