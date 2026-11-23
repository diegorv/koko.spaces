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
}
