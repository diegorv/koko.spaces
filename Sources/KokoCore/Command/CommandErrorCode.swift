/// The code of a failed reply. The code is the contract scripts read; the
/// exit status only groups codes for shells (`.scratch/cli-evolution/spec.md`,
/// the exit-code table). `not_running` and `not_responding` are not here:
/// no reply carries them (`CommandTransportResult`).
package enum CommandErrorCode: String, Codable, CaseIterable, Sendable {
    case noSuchWorkspace = "no_such_workspace"
    case noSuchDisplay = "no_such_display"
    case noSuchZone = "no_such_zone"
    case noSuchTemplate = "no_such_template"
    case noSuchVariant = "no_such_variant"
    case noSuchWindow = "no_such_window"
    /// A name that more than one workspace shares.
    case ambiguous
    /// Accessibility is not granted, or was revoked.
    case notTrusted = "not_trusted"
    /// koko has not had its first launch, so it has no workspace yet.
    case notReady = "not_ready"
    /// koko cannot carry out the request; the message says why.
    case refused
    /// koko is quitting: its Engine answers no more requests.
    case shuttingDown = "shutting_down"
    /// The request's `--if-rev` is not the current revision.
    case revisionConflict = "revision_conflict"
    /// The request, or the reply, is in a protocol the other side does not speak.
    case protocolMismatch = "protocol_mismatch"
    /// The request names a profile or a slot that does not exist: the
    /// app's own usage error, with the exit status of the client's.
    case usage

    /// The exit status `koko` ends with for this code.
    package var exitStatus: Int32 {
        switch self {
        case .noSuchWorkspace, .noSuchDisplay, .noSuchZone, .noSuchTemplate, .noSuchVariant, .noSuchWindow,
            .ambiguous:
            3
        case .notTrusted, .notReady, .refused, .shuttingDown: 4
        case .usage: 2
        case .revisionConflict: 5
        case .protocolMismatch: 69
        }
    }
}
