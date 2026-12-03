/// One broken invariant, with what broke it, so a failing test says where to
/// look. Two violations with the same invariant and detail are the same one.
package struct InvariantViolation: Hashable, Sendable, CustomStringConvertible {
    package let invariant: Invariant
    package let detail: String

    package init(_ invariant: Invariant, _ detail: String) {
        self.invariant = invariant
        self.detail = detail
    }

    package var description: String { "\(invariant): \(detail)" }
}
