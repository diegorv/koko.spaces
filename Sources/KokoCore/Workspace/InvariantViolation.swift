/// One broken invariant, with what broke it, so a failing test says where to look.
package struct InvariantViolation: Equatable, Sendable, CustomStringConvertible {
    package let invariant: Invariant
    package let detail: String

    package init(_ invariant: Invariant, _ detail: String) {
        self.invariant = invariant
        self.detail = detail
    }

    package var description: String { "\(invariant): \(detail)" }
}
