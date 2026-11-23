/// Classifies the `koko` arguments before any I/O, so help, usage errors
/// and `--version` work with koko closed.
package enum CommandParser {
    package enum Parsed: Equatable, Sendable {
        /// Print the help on standard output and exit 0.
        case help
        /// Print the problem, if any, and the help on standard error, and exit 2.
        case usage(problem: String?)
        /// Answered without the running app.
        case offline(Offline)
        /// Asked of the running app over the socket.
        case socket(CommandRequest)
    }

    package enum Offline: Equatable, Sendable {
        /// `koko state --offline`: the read model of `state.json`.
        case state
        /// `koko --version`: the client's own build.
        case version
    }

    package static func parse(_ arguments: [String]) -> Parsed {
        switch arguments {
        case ["--help"], ["-h"], ["help"], ["state", "--help"], ["state", "-h"], ["ping", "--help"], ["ping", "-h"]:
            .help
        case ["state"]: .socket(.state)
        case ["state", "--offline"]: .offline(.state)
        case ["--version"]: .offline(.version)
        case ["ping"]: .socket(.ping)
        case []: .usage(problem: nil)
        default: .usage(problem: "unknown arguments: \(arguments.joined(separator: " "))")
        }
    }
}
