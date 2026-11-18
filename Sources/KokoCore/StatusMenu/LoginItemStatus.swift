/// What macOS reports about koko's login item, which the Launch at login
/// checkbox mirrors (story 88).
package enum LoginItemStatus: Equatable, Sendable {
    /// koko starts at login: the checkbox is ticked.
    case enabled
    /// koko does not start at login: the checkbox is unticked.
    case notRegistered
    /// koko asked to start at login, and the user still has to allow it in
    /// System Settings > Login Items: the checkbox is unticked, and a row
    /// opens that pane.
    case requiresApproval
}
