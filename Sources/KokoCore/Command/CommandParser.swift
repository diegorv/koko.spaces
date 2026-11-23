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
        /// Asked of the running app over the socket. `json` prints the reply
        /// on standard output.
        case socket(CommandRequest, json: Bool)
    }

    package enum Offline: Equatable, Sendable {
        /// `koko state --offline`: the read model of `state.json`.
        case state
        /// `koko --version`: the client's own build.
        case version
    }

    package static func parse(_ arguments: [String]) -> Parsed {
        if arguments.first == "switch" { return parseSwitch(Array(arguments.dropFirst())) }
        return switch arguments {
        case ["--help"], ["-h"], ["help"], ["state", "--help"], ["state", "-h"], ["ping", "--help"], ["ping", "-h"]:
            .help
        case ["state"]: .socket(.state, json: false)
        case ["state", "--offline"]: .offline(.state)
        case ["--version"]: .offline(.version)
        case ["ping"]: .socket(.ping, json: false)
        case []: .usage(problem: nil)
        default: .usage(problem: "unknown arguments: \(arguments.joined(separator: " "))")
        }
    }

    /// `switch <workspace> [--display <display>] [--dry-run] [--if-rev <revision>] [--json]`,
    /// the flags in any order.
    private static func parseSwitch(_ arguments: [String]) -> Parsed {
        if arguments.contains("--help") || arguments.contains("-h") { return .help }
        let flags: MutationFlags
        switch MutationFlags.read(arguments, command: "switch", valueFlags: ["--display", "--if-rev"]) {
        case .success(let read): flags = read
        case .failure(let problem): return .usage(problem: problem.text)
        }
        switch flags.operands.count {
        case 0: return .usage(problem: "switch needs a workspace")
        case 1: break
        default: return .usage(problem: "switch takes one workspace: \(flags.operands.joined(separator: " "))")
        }
        let request = CommandRequest.switch(
            workspace: flags.operands[0], display: flags.values["--display"], isDryRun: flags.isDryRun,
            ifRevision: flags.values["--if-rev"])
        return .socket(request, json: flags.json)
    }

    /// The flags every command that may change the desk takes, `--json`,
    /// `--dry-run` and `--if-rev`, plus the command's own, read in any order.
    private struct MutationFlags {
        struct Problem: Error {
            let text: String
        }

        var json = false
        var isDryRun = false
        /// The value given to each flag that takes one; the last wins.
        var values: [String: String] = [:]
        /// The arguments that are not flags, in order.
        var operands: [String] = []

        /// A flag's value is the next argument; one that starts with `-`
        /// is the next flag, so the value is missing.
        static func read(_ arguments: [String], command: String, valueFlags: Set<String>) -> Result<Self, Problem> {
            var flags = MutationFlags()
            var remaining = arguments[...]
            while let argument = remaining.popFirst() {
                switch argument {
                case "--json": flags.json = true
                case "--dry-run": flags.isDryRun = true
                case _ where valueFlags.contains(argument):
                    guard let value = remaining.first, !value.hasPrefix("-") else {
                        return .failure(Problem(text: "\(argument) needs a value"))
                    }
                    remaining = remaining.dropFirst()
                    flags.values[argument] = value
                case _ where argument.hasPrefix("-"):
                    return .failure(Problem(text: "unknown option for \(command): \(argument)"))
                default: flags.operands.append(argument)
                }
            }
            return .success(flags)
        }
    }
}
