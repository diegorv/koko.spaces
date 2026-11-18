/// What happens to a member whose app closes. Stored per workspace from day
/// one; MVP 01 always acts as `.forget`.
package enum ClosedAppPolicy: Equatable, Sendable {
    case showMissing
    case reopen
    case forget
}
