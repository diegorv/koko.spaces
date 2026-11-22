/// The accordion padding: how far, in points, each window of an accordion
/// zone is offset from the next, the same on every display.
package enum AccordionPadding {
    /// AeroSpace's `accordion-padding`, which the owner uses.
    package static let defaultPoints: Double = 30

    /// Finite and not negative; any other value changes nothing.
    package static func isValid(_ points: Double) -> Bool {
        points.isFinite && points >= 0
    }
}
