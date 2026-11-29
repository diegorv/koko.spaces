/// What asking the running app gave the `koko` binary.
package enum CommandTransportResult: Equatable, Sendable {
    /// koko answered, perhaps with an error reply.
    case reply(CommandReply)
    /// No socket file, or the connection was refused.
    case notRunning
    /// No complete reply line before the deadline, or the connection closed first.
    case notResponding
    /// The socket path is longer than `sun_path` holds; nothing was tried.
    case pathTooLong(String)

    /// The exit status `koko` ends with, from the spec's exit-code table.
    package var exitStatus: Int32 {
        switch self {
        case .reply(let reply):
            switch reply.outcome {
            case .ping, .state, .templates, .rules, .profiles, .arrangements, .arrangement, .mutation: 0
            case .failure(let failure, _, _): failure.code.exitStatus
            }
        case .notRunning, .notResponding, .pathTooLong: 69
        }
    }
}
