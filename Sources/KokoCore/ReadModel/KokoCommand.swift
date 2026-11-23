import Foundation

/// The `koko` command line as a pure function: the arguments, a reader of
/// `state.json`, the app-name lookup, the client's own version and a way to
/// ask the running app in, what to print and the exit status out. The
/// executable only does the I/O. It reads, never writes.
package enum KokoCommand {
    /// What the process prints on standard output and standard error, and its exit status.
    package struct Outcome: Equatable, Sendable {
        package let output: String
        package let error: String
        package let status: Int32
    }

    package static let help = """
        usage: koko state [--offline]
               koko ping
               koko --version

        Prints koko's desk as JSON for agents and scripts: the displays and the
        workspace each display shows and, per workspace, its number, name, windows
        (app, bundle id, display, title), zones, variants and where each window goes
        (a zone, or free). The JSON has its own schemaVersion; it is not the runtime
        state file, whose shape can change.

        koko state asks the running koko first: its source is "live", with the
        revision, trust, readiness and focused display. When koko is not running, or
        with --offline, it reads state.json in koko's Application Support folder
        instead, never writing anything: its source is "file".
        When koko is not running, this is the desk as koko last saw it.
        A line on standard error then says so. A "file" desk can lag the live desk
        by one delayed write: koko writes a change of window titles alone a few
        seconds late. When koko does not answer within 5 seconds, koko state exits
        69 and reads no file.

        koko ping asks the running app for its version, pid, readiness, trust and
        revision, and prints its reply as one line of JSON; 69 means koko is not
        running or not responding. koko --version prints this koko's version and
        build.

        Exit status: 0 printed, 1 no state file or one that cannot be read, 2 usage,
        4 koko is shutting down, 69 koko is not running (for a command that needs
        it), not responding, or speaks another protocol.

        """

    /// `readStateFile` gives the bytes of `state.json`, nil when there is no
    /// file; it is called only for `koko state`. `stateFilePath` names the
    /// file in messages. `ask` sends a request to the running app; it is
    /// called only for a command the app answers. `version` is this client's
    /// own build, for `--version` and the warning when koko runs another build.
    package static func run(
        arguments: [String], stateFilePath: String, readStateFile: () throws -> Data?,
        appName: (BundleID) -> String?, version: AppVersion, ask: (CommandRequest) -> CommandTransportResult
    ) -> Outcome {
        switch CommandParser.parse(arguments) {
        case .help:
            return Outcome(output: help, error: "", status: 0)
        case .usage(let problem):
            return Outcome(output: "", error: (problem.map { "koko: \($0)\n\n" } ?? "") + help, status: 2)
        case .offline(.state):
            return state(path: stateFilePath, readStateFile: readStateFile, appName: appName)
        case .offline(.version):
            return Outcome(output: "koko \(version.wireText ?? "unknown")\n", error: "", status: 0)
        case .socket(.state):
            return liveState(
                ask(.state), path: stateFilePath, readStateFile: readStateFile, appName: appName, version: version)
        case .socket(let request):
            return answer(ask(request), version: version)
        }
    }

    /// The live read model, or the file's when koko is not running. Every
    /// other answer is the reply's own outcome and reads no file: a hung or
    /// mismatched koko is running, so the file would look like a stale desk.
    private static func liveState(
        _ result: CommandTransportResult, path: String, readStateFile: () throws -> Data?,
        appName: (BundleID) -> String?, version: AppVersion
    ) -> Outcome {
        guard result == .notRunning else { return answer(result, version: version) }
        let file = state(path: path, readStateFile: readStateFile, appName: appName)
        guard file.status == 0 else { return file }
        return Outcome(
            output: file.output,
            error: "koko: koko is not running, so this is the desk from \(path) as koko last saw it\n", status: 0)
    }

    private static func answer(_ result: CommandTransportResult, version: AppVersion) -> Outcome {
        let status = result.exitStatus
        switch result {
        case .notRunning:
            return Outcome(output: "", error: "koko: koko is not running\n", status: status)
        case .notResponding:
            return Outcome(output: "", error: "koko: koko is not responding\n", status: status)
        case .pathTooLong(let path):
            return Outcome(output: "", error: "koko: socket path too long: \(path)\n", status: status)
        case .reply(let reply):
            // The output and the status stay the same; a build with no
            // version of its own has nothing to compare.
            var warning = ""
            if let own = version.wireText, reply.app != own {
                warning = "koko: warning: koko \(reply.app) is running, and this is koko \(own)\n"
            }
            switch reply.outcome {
            case .ping:
                do {
                    let line = try reply.line()
                    return Outcome(output: String(decoding: line, as: UTF8.self) + "\n", error: warning, status: status)
                } catch {
                    return Outcome(output: "", error: "koko: cannot encode the reply: \(error)\n", status: 69)
                }
            case .state(let model):
                return Outcome(output: model + "\n", error: warning, status: status)
            case .failure(let failure):
                return Outcome(output: "", error: warning + "koko: \(failure.message)\n", status: status)
            }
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
