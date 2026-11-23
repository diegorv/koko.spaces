import Foundation
import KokoCore
import Testing

/// The `koko` arguments read before any I/O: a request for the running app,
/// help, or a usage error.
struct CommandParserTests {
    private static func switching(
        _ workspace: String, display: String? = nil, isDryRun: Bool = false, ifRevision: String? = nil,
        json: Bool = false
    ) -> CommandParser.Parsed {
        .socket(.switch(workspace: workspace, display: display, isDryRun: isDryRun, ifRevision: ifRevision), json: json)
    }

    @Test(arguments: [
        (["switch", "2"], switching("2")),
        (["switch", "2", "--display", "main"], switching("2", display: "main")),
        (["switch", "Mail", "--dry-run", "--json"], switching("Mail", isDryRun: true, json: true)),
        (
            ["switch", "id:9", "--if-rev", "68444:13", "--display", "2"],
            switching("id:9", display: "2", ifRevision: "68444:13")
        ),
        (
            ["switch", "2", "--json", "--display", "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0", "--dry-run"],
            switching("2", display: "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0", isDryRun: true, json: true)
        ),
        (
            ["switch", "--dry-run", "--if-rev", "1:2", "3", "--json"],
            switching("3", isDryRun: true, ifRevision: "1:2", json: true)
        ),
    ])
    func `switch takes a workspace, a display and the mutation flags`(
        arguments: [String], expected: CommandParser.Parsed
    ) {
        #expect(CommandParser.parse(arguments) == expected)
    }

    @Test(arguments: [
        ["switch"], ["switch", "--json"], ["switch", "--dry-run"], ["switch", "2", "--force"], ["switch", "2", "-x"],
        ["switch", "2", "--if-rev"], ["switch", "2", "--display"], ["switch", "2", "--display", "--json"],
        ["switch", "2", "3"],
    ])
    func `switch without a workspace, with an unknown flag or with --if-rev and no value is a usage error`(
        arguments: [String]
    ) {
        var didAsk = false

        let outcome = KokoCommand.run(
            arguments: arguments, stateFilePath: "/nowhere/state.json", readStateFile: { nil }, appName: { _ in nil },
            version: AppVersion(shortVersion: "0.4.0", build: "57"),
            ask: { _ in
                didAsk = true
                return .notRunning
            })

        guard case .usage(let problem?) = CommandParser.parse(arguments) else {
            Issue.record("\(arguments) is not a usage error with a problem")
            return
        }
        #expect(outcome.status == 2)
        #expect(outcome.error.hasPrefix("koko: \(problem)\n"))
        #expect(!didAsk)
    }

    @Test(arguments: [["switch", "--help"], ["switch", "-h"], ["switch", "2", "--help"]])
    func `switch --help is help`(arguments: [String]) {
        #expect(CommandParser.parse(arguments) == .help)
    }

    @Test(arguments: [
        (
            ["send", "3"],
            CommandParser.Parsed.socket(.send(workspace: "3", isDryRun: false, ifRevision: nil), json: false)
        ),
        (
            ["send", "--json", "Mail", "--if-rev", "68444:13", "--dry-run"],
            .socket(.send(workspace: "Mail", isDryRun: true, ifRevision: "68444:13"), json: true)
        ),
        (["zone", "2"], .socket(.zone(number: 2, isDryRun: false, ifRevision: nil), json: false)),
        (
            ["zone", "--dry-run", "12", "--json", "--if-rev", "1:2"],
            .socket(.zone(number: 12, isDryRun: true, ifRevision: "1:2"), json: true)
        ),
    ])
    func `send takes a workspace and zone a zone number, each with the mutation flags`(
        arguments: [String], expected: CommandParser.Parsed
    ) {
        #expect(CommandParser.parse(arguments) == expected)
    }

    @Test(arguments: [
        (["send", "3", "--display", "main"], "send acts on the focused display; it takes no --display"),
        (["send", "--display", "2", "3", "--json"], "send acts on the focused display; it takes no --display"),
        (["send", "3", "--display"], "send acts on the focused display; it takes no --display"),
        (["zone", "2", "--display", "main"], "zone acts on the focused display; it takes no --display"),
        (["zone", "--display", "main", "2"], "zone acts on the focused display; it takes no --display"),
        (["zone", "0"], "zone needs a zone number of 1 or more: 0"),
        (["zone", "x"], "zone needs a zone number of 1 or more: x"),
        (["zone", "-1"], "unknown option for zone: -1"),
        (["zone", "+1"], "zone needs a zone number of 1 or more: +1"),
        (["zone", "01"], "zone needs a zone number of 1 or more: 01"),
        (["zone", "99999999999999999999"], "zone needs a zone number of 1 or more: 99999999999999999999"),
        (["zone"], "zone needs a zone number"),
        (["zone", "--json"], "zone needs a zone number"),
        (["zone", "1", "2"], "zone takes one zone number: 1 2"),
        (["send"], "send needs a workspace"),
        (["send", "--dry-run"], "send needs a workspace"),
        (["send", "2", "3"], "send takes one workspace: 2 3"),
        (["send", "2", "--window", "4"], "unknown option for send: --window"),
    ])
    func `send and zone refuse --display`(arguments: [String], problem: String) {
        var didAsk = false

        let outcome = KokoCommand.run(
            arguments: arguments, stateFilePath: "/nowhere/state.json", readStateFile: { nil }, appName: { _ in nil },
            version: AppVersion(shortVersion: "0.4.0", build: "57"),
            ask: { _ in
                didAsk = true
                return .notRunning
            })

        #expect(CommandParser.parse(arguments) == .usage(problem: problem))
        #expect(outcome.status == 2)
        #expect(outcome.error.hasPrefix("koko: \(problem)\n"))
        #expect(!didAsk)
    }

    @Test(arguments: [
        ["send", "--help"], ["send", "3", "-h"], ["zone", "--help"], ["zone", "2", "--display", "-h"],
    ])
    func `send --help and zone --help are help`(arguments: [String]) {
        #expect(CommandParser.parse(arguments) == .help)
    }
}
