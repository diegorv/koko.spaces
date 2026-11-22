import Foundation

/// The `koko` command line as a pure function: the arguments, a reader of
/// `state.json` and the app-name lookup in, what to print and the exit
/// status out. The executable only does the I/O. It reads, never writes.
package enum KokoCommand {
    /// What the process prints on standard output and standard error, and its exit status.
    package struct Outcome: Equatable, Sendable {
        package let output: String
        package let error: String
        package let status: Int32
    }

    package static let help = """
        usage: koko state

        Prints koko's desk as JSON for agents and scripts: the displays and the
        workspace each display shows and, per workspace, its number, name, windows
        (app, bundle id, display, title), zones and where each window goes (a zone,
        or free). The JSON has its own schemaVersion; it is not the runtime state
        file, whose shape can change.

        It reads state.json in koko's Application Support folder, so koko does not
        need to be running, and it never writes anything. The data can lag the live
        desk by one delayed write: koko writes a change of window titles alone a few
        seconds late. When koko is not running, this is the desk as koko last saw it.

        Exit status: 0 printed, 1 no state file or one that cannot be read, 2 usage.

        """

    /// `readStateFile` gives the bytes of `state.json`, nil when there is no
    /// file; it is called only for `koko state`. `stateFilePath` names the
    /// file in messages.
    package static func run(
        arguments: [String], stateFilePath: String, readStateFile: () throws -> Data?,
        appName: (BundleID) -> String?
    ) -> Outcome {
        switch arguments {
        case ["state"]:
            return state(path: stateFilePath, readStateFile: readStateFile, appName: appName)
        case ["--help"], ["-h"], ["help"], ["state", "--help"], ["state", "-h"]:
            return Outcome(output: help, error: "", status: 0)
        case []:
            return Outcome(output: "", error: help, status: 2)
        default:
            let problem = "koko: unknown arguments: \(arguments.joined(separator: " "))\n\n"
            return Outcome(output: "", error: problem + help, status: 2)
        }
    }

    private static func state(
        path: String, readStateFile: () throws -> Data?, appName: (BundleID) -> String?
    ) -> Outcome {
        let data: Data?
        do {
            data = try readStateFile()
        } catch {
            return failure("koko: cannot read \(path): \(error.localizedDescription)")
        }
        guard let data else { return failure("koko: no runtime state at \(path); koko has not run yet") }
        let state: WorkspaceState
        do {
            state = try RuntimeStateCodec.decode(data)
        } catch {
            return failure("koko: cannot decode \(path): \(error)")
        }
        do {
            let json = try ReadModel(state: state, appName: appName).encoded()
            return Outcome(output: String(decoding: json, as: UTF8.self) + "\n", error: "", status: 0)
        } catch {
            return failure("koko: cannot encode the read model: \(error)")
        }
    }

    private static func failure(_ message: String) -> Outcome {
        Outcome(output: "", error: message + "\n", status: 1)
    }
}
