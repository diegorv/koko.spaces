/// The code of a failed reply. The code is the contract scripts read; the
/// exit status only groups codes for shells (`.scratch/cli-evolution/spec.md`,
/// the exit-code table).
package enum CommandErrorCode: String, Codable, CaseIterable, Sendable {
    /// The request, or the reply, is in a protocol the other side does not speak.
    case protocolMismatch = "protocol_mismatch"
    /// koko is quitting: its Engine answers no more requests.
    case shuttingDown = "shutting_down"
    /// koko cannot carry out the request; the message says why.
    case refused

    /// The exit status `koko` ends with for this code.
    package var exitStatus: Int32 {
        switch self {
        case .shuttingDown, .refused: 4
        case .protocolMismatch: 69
        }
    }
}
