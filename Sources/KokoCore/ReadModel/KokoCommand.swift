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

    package static var help: String { KokoCommandHelp.overview }

    /// `readStateFile` gives the bytes of `state.json`, nil when there is no
    /// file; it is called only for `koko state`. `stateFilePath` names the
    /// file in messages. `ask` sends a request to the running app; it is
    /// called only for a command the app answers. `version` is this client's
    /// own build, for `--version` and the warning when koko runs another build.
    /// `readEventLog` gives the event log's day files oldest first, each with
    /// its bytes or why it could not be read, nil when there are none; it is
    /// called only for `koko log`, and `eventLogPath` names the folder in messages. `readSettingsFile` gives the
    /// bytes of `settings.json`, nil when there is none (a reader may throw for a
    /// missing file instead); it is called only for
    /// the file's `koko state`, for the preferred displays the state file does
    /// not keep. A file that cannot be read or decoded gives none.
    package static func run(
        arguments: [String], stateFilePath: String, readStateFile: () throws -> Data?,
        appName: (BundleID) -> String?, version: AppVersion, ask: (CommandRequest) -> CommandTransportResult,
        eventLogPath: String = "", readEventLog: () throws -> [EventLogDayFile]? = { nil },
        readSettingsFile: () throws -> Data? = { nil }
    ) -> Outcome {
        switch CommandParser.parse(arguments) {
        case .help:
            return Outcome(output: KokoCommandHelp.forArguments(arguments), error: "", status: 0)
        case .usage(let problem):
            let output = arguments.contains("--json") ? problem.map { clientError(code: "usage", message: $0) } : nil
            return Outcome(
                output: output ?? "",
                error: (problem.map { "koko: \($0)\n\n" } ?? "") + KokoCommandHelp.forArguments(arguments), status: 2)
        case .offline(.state):
            return state(
                path: stateFilePath, readStateFile: readStateFile, readSettingsFile: readSettingsFile,
                appName: appName)
        case .offline(.version):
            return Outcome(output: "koko \(version.wireText ?? "unknown")\n", error: "", status: 0)
        case .offline(.log(let last, let category, let json, let showsPrivate)):
            return log(
                last: last, category: category, json: json, showsPrivate: showsPrivate, path: eventLogPath,
                read: readEventLog)
        case .socket(.state, _):
            return liveState(
                ask(.state), path: stateFilePath, readStateFile: readStateFile, readSettingsFile: readSettingsFile,
                appName: appName, version: version)
        case .socket(let request, let json):
            return answer(ask(request), version: version, json: json)
        }
    }

    /// The live read model, or the file's when koko is not running. Every
    /// other answer is the reply's own outcome and reads no file: a hung or
    /// mismatched koko is running, so the file would look like a stale desk.
    private static func liveState(
        _ result: CommandTransportResult, path: String, readStateFile: () throws -> Data?,
        readSettingsFile: () throws -> Data?, appName: (BundleID) -> String?, version: AppVersion
    ) -> Outcome {
        guard result == .notRunning else { return answer(result, version: version, json: false) }
        let file = state(path: path, readStateFile: readStateFile, readSettingsFile: readSettingsFile, appName: appName)
        guard file.status == 0 else { return file }
        return Outcome(
            output: file.output,
            error: "koko: koko is not running, so this is the desk from \(path) as koko last saw it\n", status: 0)
    }

    /// What `result` prints. With `json`, standard output gets one JSON
    /// object whatever happened: the reply, or for an error decided here
    /// with no reply to print, `clientError(code:message:)`.
    private static func answer(_ result: CommandTransportResult, version: AppVersion, json: Bool) -> Outcome {
        let status = result.exitStatus
        func decidedHere(_ code: String, _ message: String, warning: String = "") -> Outcome {
            Outcome(
                output: json ? clientError(code: code, message: message) : "",
                error: warning + "koko: \(message)\n", status: status)
        }
        switch result {
        case .notRunning:
            return decidedHere("not_running", "koko is not running")
        case .notResponding:
            return decidedHere("not_responding", "koko is not responding")
        case .pathTooLong(let path):
            return decidedHere("path_too_long", "socket path too long: \(path)")
        case .reply(let reply):
            // The output and the status stay the same; a build with no
            // version of its own has nothing to compare.
            var warning = ""
            if let own = version.wireText, reply.app != own {
                warning = "koko: warning: koko \(reply.app) is running, and this is koko \(own)\n"
            }
            let line: String
            do {
                line = String(decoding: try reply.line(), as: UTF8.self) + "\n"
            } catch {
                return Outcome(output: "", error: "koko: cannot encode the reply: \(error)\n", status: 69)
            }
            switch reply.outcome {
            case .ping:
                return Outcome(output: line, error: warning, status: status)
            case .state(let model):
                return Outcome(output: model + "\n", error: warning, status: status)
            case .templates(let templates):
                return pretty(templates, named: "templates", warning: warning, status: status)
            case .rules(let rules):
                return pretty(rules, named: "rules", warning: warning, status: status)
            case .profiles(let profiles):
                return pretty(profiles, named: "profiles", warning: warning, status: status)
            case .arrangements(let arrangements):
                return pretty(arrangements, named: "arrangements", warning: warning, status: status)
            case .arrangement(let arrangement):
                return pretty(arrangement, named: "arrangement", warning: warning, status: status)
            case .mutation:
                return Outcome(output: json ? line : "", error: warning, status: status)
            case .failure(let failure, _, _) where reply.protocolVersion != CommandProtocol.version:
                // Its shape is not this client's, so it is not printed as a reply.
                return decidedHere(failure.code.rawValue, failure.message, warning: warning)
            case .failure(let failure, _, _):
                return Outcome(output: json ? line : "", error: warning + "koko: \(failure.message)\n", status: status)
            }
        }
    }

    /// What a read that prints JSON of its own prints: `value` pretty-printed
    /// with sorted keys and a trailing newline, as the encoder gives it.
    private static func pretty(
        _ value: some Encodable, named name: String, warning: String, status: Int32
    ) -> Outcome {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        do {
            let text = String(decoding: try encoder.encode(value), as: UTF8.self)
            return Outcome(output: text + "\n", error: warning, status: status)
        } catch {
            return Outcome(output: "", error: "koko: cannot encode the \(name): \(error)\n", status: 69)
        }
    }

    /// The error object printed for an error the client decides with no
    /// reply from koko, as one line: no `app`, `protocol` or `revision`.
    private static func clientError(code: String, message: String) -> String {
        struct Printed: Encodable {
            struct Body: Encodable {
                let choices: [String]
                let code: String
                let message: String
            }

            let error: Body
            let ok: Bool
        }
        let printed = Printed(error: Printed.Body(choices: [], code: code, message: message), ok: false)
        return (try? CommandProtocol.encode(printed)).map { String(decoding: $0, as: UTF8.self) + "\n" } ?? ""
    }

    private static func state(
        path: String, readStateFile: () throws -> Data?, readSettingsFile: () throws -> Data?,
        appName: (BundleID) -> String?
    ) -> Outcome {
        let data: Data?
        do {
            data = try readStateFile()
        } catch {
            return failure("koko: cannot read \(path): \(error.localizedDescription)")
        }
        guard let data else { return failure("koko: no runtime state at \(path); koko has not run yet") }
        var state: WorkspaceState
        do {
            state = try RuntimeStateCodec.decode(data)
        } catch {
            return failure("koko: cannot decode \(path): \(error)")
        }
        // The preferred displays live in the profiles of settings.json, not in the state file.
        let settings = try? readSettingsFile().flatMap { try SettingsCodec.decode($0) }
        state.displayProfiles = settings?.profiles ?? []
        state.activeProfile = settings?.activeProfile
        do {
            let json = try ReadModel(state: state, appName: appName).encoded()
            return Outcome(output: String(decoding: json, as: UTF8.self) + "\n", error: "", status: 0)
        } catch {
            return failure("koko: cannot encode the read model: \(error)")
        }
    }

    /// The last `last` records of `category` (every record and every
    /// category when nil), oldest first: one `<time> <category> <level>
    /// <text>` line each, or with `json` the record's own line. Only with
    /// `showsPrivate` does a record's private part show: after ` | `, or as
    /// the `private` key. Each day file is decoded on its own, so a torn last
    /// line costs only itself. A day file that cannot be read is named on
    /// standard error and the others still print; the lines that do not
    /// decode are counted there. A failure with `json` also prints its client
    /// error object on standard output.
    private static func log(
        last: Int?, category: EventLogRecord.Category?, json: Bool, showsPrivate: Bool, path: String,
        read: () throws -> [EventLogDayFile]?
    ) -> Outcome {
        func failed(code: String, message: String, warnings: String = "") -> Outcome {
            Outcome(
                output: json ? clientError(code: code, message: message) : "",
                error: warnings + "koko: \(message)\n", status: 1)
        }
        let days: [EventLogDayFile]?
        do {
            days = try read()
        } catch {
            return failed(code: "cannot_read_event_log", message: "cannot read \(path): \(error.localizedDescription)")
        }
        guard let days, !days.isEmpty else {
            return failed(code: "no_event_log", message: "no event log at \(path); koko has not written one yet")
        }
        var records: [EventLogRecord] = []
        var unreadable = 0
        var warnings = ""
        var readsAny = false
        var firstFailure: (any Error)?
        for day in days {
            switch day.contents {
            case .success(let data):
                let decoded = EventLogRecord.decoded(from: data)
                records += decoded.records
                unreadable += decoded.unreadable
                readsAny = true
            case .failure(let error):
                warnings += "koko: warning: cannot read \(day.name): \(error.localizedDescription)\n"
                firstFailure = firstFailure ?? error
            }
        }
        if !readsAny, let firstFailure {
            return failed(
                code: "cannot_read_event_log", message: "cannot read \(path): \(firstFailure.localizedDescription)",
                warnings: warnings)
        }
        let kept = records.filter { category == nil || $0.category == category }
        var output = ""
        for record in kept.suffix(last ?? kept.count) {
            let printed =
                showsPrivate
                ? record
                : EventLogRecord(
                    time: record.time, category: record.category, level: record.level, text: record.text,
                    seq: record.seq)
            if json {
                output += (try? printed.line()).map { String(decoding: $0, as: UTF8.self) } ?? ""
            } else {
                let time = EventLogRecord.timeText(printed.time)
                let privatePart = printed.privatePart.map { " | \($0)" } ?? ""
                output += "\(time) \(printed.category.rawValue) \(printed.level.rawValue) \(printed.text)"
                output += privatePart + "\n"
            }
        }
        let skipped = unreadable > 0 ? "koko: skipped \(unreadable) unreadable lines\n" : ""
        return Outcome(output: output, error: warnings + skipped, status: 0)
    }

    private static func failure(_ message: String) -> Outcome {
        Outcome(output: "", error: message + "\n", status: 1)
    }
}
