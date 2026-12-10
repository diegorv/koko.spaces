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
        (["switch", "2", "--display", "focused"], switching("2", display: "focused")),
        (["switch", "2", "--display", "main"], switching("2", display: "main")),
        (
            ["switch", "Mail", "--dry-run", "--json", "--display", "focused"],
            switching("Mail", display: "focused", isDryRun: true, json: true)
        ),
        (
            ["switch", "id:9", "--if-rev", "68444:13", "--display", "2"],
            switching("id:9", display: "2", ifRevision: "68444:13")
        ),
        (
            ["switch", "2", "--json", "--display", "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0", "--dry-run"],
            switching("2", display: "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0", isDryRun: true, json: true)
        ),
        (
            ["switch", "--dry-run", "--if-rev", "1:2", "3", "--json", "--display", "main"],
            switching("3", display: "main", isDryRun: true, ifRevision: "1:2", json: true)
        ),
    ])
    func `switch takes a workspace, a display and the mutation flags`(
        arguments: [String], expected: CommandParser.Parsed
    ) {
        #expect(CommandParser.parse(arguments) == expected)
    }

    /// With no `--display` the app shows the workspace where it is, or a
    /// hidden one on its own display (ADR-0017), so it is no usage error.
    @Test(arguments: [
        (["switch", "3"], switching("3")),
        (["switch", "3", "--dry-run"], switching("3", isDryRun: true)),
        (["switch", "--if-rev", "68444:13", "3"], switching("3", ifRevision: "68444:13")),
        (["switch", "Mail", "--json"], switching("Mail", json: true)),
        (
            ["switch", "--json", "3", "--dry-run", "--if-rev", "1:2"],
            switching("3", isDryRun: true, ifRevision: "1:2", json: true)
        ),
    ])
    func `switch without --display takes the workspace and the mutation flags`(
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
            ["send", "3", "--window", "front"],
            CommandParser.Parsed.socket(.send(workspace: "3", isDryRun: false, ifRevision: nil), json: false)
        ),
        (
            ["send", "--json", "Mail", "--if-rev", "68444:13", "--window", "front", "--dry-run"],
            .socket(.send(workspace: "Mail", isDryRun: true, ifRevision: "68444:13"), json: true)
        ),
        (["zone", "2", "--window", "front"], .socket(.zone(number: 2, isDryRun: false, ifRevision: nil), json: false)),
        (
            ["zone", "--window", "front", "--dry-run", "12", "--json", "--if-rev", "1:2"],
            .socket(.zone(number: 12, isDryRun: true, ifRevision: "1:2"), json: true)
        ),
    ])
    func `send takes a workspace and zone a zone number, and --window front is the front-window request`(
        arguments: [String], expected: CommandParser.Parsed
    ) {
        #expect(CommandParser.parse(arguments) == expected)
    }

    @Test(arguments: [
        (["send", "3"], "send needs --window <key> or --window front"),
        (["send", "3", "--dry-run"], "send needs --window <key> or --window front"),
        (["send", "--json", "id:10", "--if-rev", "1:2"], "send needs --window <key> or --window front"),
        (["zone", "2"], "zone needs --window <key> or --window front"),
        (["zone", "--dry-run", "2"], "zone needs --window <key> or --window front"),
        (["zone", "2", "--json", "--if-rev", "1:2"], "zone needs --window <key> or --window front"),
    ])
    func `send and zone without --window are a usage error, also with --dry-run`(
        arguments: [String], problem: String
    ) {
        expectUsage(arguments, problem: problem)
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
        (
            ["send", "2", "--window", "4", "--display", "main"],
            "send acts on the focused display; it takes no --display"
        ),
        (
            ["zone", "2", "--display", "main", "--window", "4"],
            "zone acts on the focused display; it takes no --display"
        ),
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

    @Test func `send and zone take --window with a key, and a missing or non-numeric key is a usage error`() {
        let parsed: [([String], CommandParser.Parsed)] = [
            (
                ["send", "3", "--window", "7"],
                .socket(.send(workspace: "3", window: 7, isDryRun: false, ifRevision: nil), json: false)
            ),
            (
                ["send", "--window", "12", "id:10", "--json", "--dry-run", "--if-rev", "1:2"],
                .socket(.send(workspace: "id:10", window: 12, isDryRun: true, ifRevision: "1:2"), json: true)
            ),
            (
                ["zone", "2", "--window", "7"],
                .socket(.zone(number: 2, window: 7, isDryRun: false, ifRevision: nil), json: false)
            ),
            (
                ["zone", "--window", "7", "--json", "1"],
                .socket(.zone(number: 1, window: 7, isDryRun: false, ifRevision: nil), json: true)
            ),
            (
                ["zone", "2", "--window", "7", "--seat"],
                .socket(.zone(number: 2, window: 7, seats: true, isDryRun: false, ifRevision: nil), json: false)
            ),
            (
                ["zone", "--seat", "--window", "front", "--dry-run", "1"],
                .socket(.zone(number: 1, seats: true, isDryRun: true, ifRevision: nil), json: false)
            ),
        ]
        for (arguments, expected) in parsed {
            #expect(CommandParser.parse(arguments) == expected, "\(arguments)")
        }
        let usage: [([String], String)] = [
            (["send", "3", "--window"], "--window needs a value"),
            (["send", "3", "--window", "--json"], "--window needs a value"),
            (["zone", "1", "--window", "-1"], "--window needs a value"),
            (["send", "3", "--window", "x"], "send needs a window key of 1 or more: x"),
            (["send", "3", "--window", "0"], "send needs a window key of 1 or more: 0"),
            (["zone", "1", "--window", "07"], "zone needs a window key of 1 or more: 07"),
            (["zone", "1", "--window", "+7"], "zone needs a window key of 1 or more: +7"),
            (["send", "3", "--window", "abc"], "send needs a window key of 1 or more: abc"),
            (["zone", "1", "--window", "0"], "zone needs a window key of 1 or more: 0"),
            (["send", "3", "--window", "-1"], "--window needs a value"),
            (["send", "3", "--window", "Front"], "send needs a window key of 1 or more: Front"),
            (["zone", "1", "--window", "FRONT"], "zone needs a window key of 1 or more: FRONT"),
            (["send", "3", "--window", "7", "--seat"], "unknown option for send: --seat"),
            (["zone", "1", "--seat"], "zone needs --window <key> or --window front"),
            (
                ["zone", "1", "--window", "99999999999999999999"],
                "zone needs a window key of 1 or more: 99999999999999999999"
            ),
        ]
        for (arguments, problem) in usage {
            var didAsk = false
            let outcome = KokoCommand.run(
                arguments: arguments, stateFilePath: "/nowhere/state.json", readStateFile: { nil },
                appName: { _ in nil }, version: AppVersion(shortVersion: "0.4.0", build: "57"),
                ask: { _ in
                    didAsk = true
                    return .notRunning
                })

            #expect(CommandParser.parse(arguments) == .usage(problem: problem), "\(arguments)")
            #expect(outcome.status == 2, "\(arguments)")
            #expect(outcome.error.hasPrefix("koko: \(problem)\n"), "\(arguments)")
            #expect(!didAsk, "\(arguments)")
        }
    }

    @Test(arguments: [
        ["send", "--help"], ["send", "3", "-h"], ["zone", "--help"], ["zone", "2", "--display", "-h"],
    ])
    func `send --help and zone --help are help`(arguments: [String]) {
        #expect(CommandParser.parse(arguments) == .help)
    }

    // MARK: rename, delete and show-all

    /// Checks that `arguments` are the usage error `problem`, decided
    /// without asking koko, exit 2.
    private func expectUsage(_ arguments: [String], problem: String) {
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

    @Test(
        arguments: [
            (["rename", "2", "Mail"], nil),
            (["rename", "2"], "rename needs a name"),
            (["rename", "2", ""], "rename needs a name"),
            (["rename", "2", "  \n"], "rename needs a name"),
            (["rename", "2", "Mail", "extra"], "rename takes a workspace and a name: 2 Mail extra"),
            (["rename", "2", "Mail", "--display", "main"], "unknown option for rename: --display"),
            (["rename"], "rename needs a workspace"),
        ] as [([String], String?)])
    func `rename needs a name that is not blank`(arguments: [String], problem: String?) {
        guard let problem else {
            #expect(
                CommandParser.parse(arguments)
                    == .socket(.rename(workspace: "2", name: "Mail", isDryRun: false, ifRevision: nil), json: false))
            return
        }
        expectUsage(arguments, problem: problem)
    }

    @Test(arguments: [
        (
            ["rename", "id:4", "Deep work", "--json", "--if-rev", "1:2", "--dry-run"],
            CommandParser.Parsed.socket(
                .rename(workspace: "id:4", name: "Deep work", isDryRun: true, ifRevision: "1:2"), json: true)
        ),
        (
            ["rename", "Mail", " Mail "],
            .socket(.rename(workspace: "Mail", name: " Mail ", isDryRun: false, ifRevision: nil), json: false)
        ),
        (
            ["rename", "2", "--json", "--", "-wip"],
            .socket(.rename(workspace: "2", name: "-wip", isDryRun: false, ifRevision: nil), json: true)
        ),
        (
            ["rename", "--", "2", "--help"],
            .socket(.rename(workspace: "2", name: "--help", isDryRun: false, ifRevision: nil), json: false)
        ),
        (["show-all"], .socket(.showAll(isDryRun: false, ifRevision: nil), json: false)),
        (
            ["show-all", "--dry-run", "--json", "--if-rev", "1:2"],
            .socket(.showAll(isDryRun: true, ifRevision: "1:2"), json: true)
        ),
        (["show-all", "--off"], .socket(.showAll(off: true, isDryRun: false, ifRevision: nil), json: false)),
        (
            ["show-all", "--json", "--off", "--dry-run"],
            .socket(.showAll(off: true, isDryRun: true, ifRevision: nil), json: true)
        ),
    ])
    func `rename sends the name as typed and show-all takes --off and the mutation flags`(
        arguments: [String], expected: CommandParser.Parsed
    ) {
        #expect(CommandParser.parse(arguments) == expected)
    }

    @Test(arguments: [
        (["delete", "3"], "delete needs --yes"),
        (["delete", "3", "--json", "--display", "main"], "delete needs --yes"),
        (["delete"], "delete needs a workspace"),
        (["delete", "--yes"], "delete needs a workspace"),
        (["delete", "3", "4", "--yes"], "delete takes one workspace: 3 4"),
        (["delete", "3", "--yes", "--display", "main"], "delete needs --into <workspace>"),
        (["delete", "3", "--dry-run", "--display", "main"], "delete needs --into <workspace>"),
        (["delete", "3", "--yes", "--display", "main", "--into"], "--into needs a value"),
        (
            ["delete", "3", "--yes", "--display", "main", "--into", "3"],
            "delete --into names the workspace being deleted: 3"
        ),
        (
            ["delete", "Mail", "--dry-run", "--display", "main", "--into", "mail"],
            "delete --into names the workspace being deleted: mail"
        ),
        (["switch", "2", "--yes"], "unknown option for switch: --yes"),
        (["rename", "2", "Mail", "--yes"], "unknown option for rename: --yes"),
        (["show-all", "--yes"], "unknown option for show-all: --yes"),
        (["show-all", "--display", "main"], "unknown option for show-all: --display"),
        (["show-all", "2"], "show-all takes no arguments: 2"),
        (["switch", "2", "--off"], "unknown option for switch: --off"),
    ])
    func `delete without --yes is a usage error, with --dry-run it is not`(arguments: [String], problem: String) {
        expectUsage(arguments, problem: problem)
    }

    @Test(arguments: [
        (
            ["delete", "3", "--yes", "--display", "focused", "--into", "1"],
            CommandRequest.delete(workspace: "3", into: "1", display: "focused", isDryRun: false, ifRevision: nil),
            false
        ),
        (
            ["delete", "3", "--dry-run", "--into", "Mail", "--display", "main"],
            .delete(workspace: "3", into: "Mail", display: "main", isDryRun: true, ifRevision: nil), false
        ),
        (
            ["delete", "3", "--yes", "--dry-run", "--if-rev", "1:2", "--display", "2", "--into", "id:9"],
            .delete(workspace: "3", into: "id:9", display: "2", isDryRun: true, ifRevision: "1:2"), false
        ),
        (
            ["delete", "3", "--yes", "--display", "main", "--into", "1", "--json"],
            .delete(workspace: "3", into: "1", display: "main", isDryRun: false, ifRevision: nil), true
        ),
    ])
    func `delete with --yes or --dry-run parses`(arguments: [String], request: CommandRequest, json: Bool) {
        #expect(CommandParser.parse(arguments) == .socket(request, json: json))
    }

    @Test(arguments: [
        ["rename", "--help"], ["rename", "2", "-h"], ["delete", "--help"], ["delete", "3", "-h"],
        ["show-all", "--help"],
        ["show-all", "-h"],
    ])
    func `rename, delete and show-all --help are help`(arguments: [String]) {
        #expect(CommandParser.parse(arguments) == .help)
    }

    // MARK: new

    @Test(arguments: [
        (
            ["new", "--display", "focused"],
            CommandParser.Parsed.socket(
                .new(name: nil, display: "focused", isDryRun: false, ifRevision: nil), json: false)
        ),
        (
            ["new", "--name", "Mail", "--display", "2"],
            .socket(.new(name: "Mail", display: "2", isDryRun: false, ifRevision: nil), json: false)
        ),
        (
            ["new", "--name", "Mail", "--display", "main", "--dry-run", "--json", "--if-rev", "1:2"],
            .socket(.new(name: "Mail", display: "main", isDryRun: true, ifRevision: "1:2"), json: true)
        ),
        (
            ["new", "--name", " Mail ", "--display", "main"],
            .socket(.new(name: " Mail ", display: "main", isDryRun: false, ifRevision: nil), json: false)
        ),
        (["new", "--help"], .help),
        (["new", "--name", "  "], .usage(problem: "new needs a name that is not blank")),
        (["new", "Mail"], .usage(problem: "new takes no arguments: Mail")),
        (["new", "--name"], .usage(problem: "--name needs a value")),
        (["new", "--bogus"], .usage(problem: "unknown option for new: --bogus")),
    ])
    func `new takes a name, a display and the mutation flags, and a blank name is a usage error`(
        arguments: [String], expected: CommandParser.Parsed
    ) {
        guard case .usage(let problem?) = expected else {
            #expect(CommandParser.parse(arguments) == expected)
            return
        }
        expectUsage(arguments, problem: problem)
    }

    // MARK: template, variant, templates and save

    @Test(arguments: [
        (
            ["template", "Thirds", "--workspace", "2"],
            CommandParser.Parsed.socket(
                .template(name: "Thirds", workspace: "2", isDryRun: false, ifRevision: nil), json: false)
        ),
        (
            ["template", "60 / 40", "--workspace", "Mail", "--dry-run", "--json", "--if-rev", "1:2"],
            .socket(.template(name: "60 / 40", workspace: "Mail", isDryRun: true, ifRevision: "1:2"), json: true)
        ),
        (
            ["variant", "2", "--workspace", "Mail"],
            .socket(.variant(variant: "2", workspace: "Mail", isDryRun: false, ifRevision: nil), json: false)
        ),
        (
            ["variant", "--workspace", "id:9", "stacked", "--json"],
            .socket(.variant(variant: "stacked", workspace: "id:9", isDryRun: false, ifRevision: nil), json: true)
        ),
        (
            ["variant", "2", "--gather", "--workspace", "Mail"],
            .socket(
                .variant(variant: "2", workspace: "Mail", gathers: true, isDryRun: false, ifRevision: nil), json: false)
        ),
        (
            ["variant", "--gather", "--dry-run", "--workspace", "2", "Code"],
            .socket(
                .variant(variant: "Code", workspace: "2", gathers: true, isDryRun: true, ifRevision: nil),
                json: false)
        ),
        (["templates"], .socket(.templates, json: false)),
        (["template", "--help"], .help),
        (["variant", "2", "-h"], .help),
        (["templates", "--help"], .help),
        (["template"], .usage(problem: "template needs a name")),
        (["template", "Halves", "Thirds"], .usage(problem: "template takes one name: Halves Thirds")),
        (["template", "Thirds", "--bogus"], .usage(problem: "unknown option for template: --bogus")),
        (["template", "Thirds", "--yes"], .usage(problem: "unknown option for template: --yes")),
        (["template", "Thirds", "--gather"], .usage(problem: "unknown option for template: --gather")),
        (["variant-delete", "1", "--yes", "--gather"], .usage(problem: "unknown option for variant-delete: --gather")),
        (["variant"], .usage(problem: "variant needs a name or a number")),
        (["variant", "1", "2"], .usage(problem: "variant takes one name or number: 1 2")),
        (["variant", "1", "--overwrite"], .usage(problem: "unknown option for variant: --overwrite")),
        (["templates", "--json"], .usage(problem: "unknown arguments: templates --json")),
        (["templates", "Halves"], .usage(problem: "unknown arguments: templates Halves")),
    ])
    func `template and variant take a name and the mutation flags, and templates takes none`(
        arguments: [String], expected: CommandParser.Parsed
    ) {
        guard case .usage(let problem?) = expected else {
            #expect(CommandParser.parse(arguments) == expected)
            return
        }
        expectUsage(arguments, problem: problem)
    }

    @Test(arguments: [
        (
            ["save", "Reading", "--workspace", "2"],
            CommandParser.Parsed.socket(
                .save(name: "Reading", overwrite: false, workspace: "2", isDryRun: false, ifRevision: nil),
                json: false)
        ),
        (
            ["save", "reading", "--overwrite", "--workspace", "Mail", "--dry-run", "--json", "--if-rev", "1:2"],
            .socket(
                .save(name: "reading", overwrite: true, workspace: "Mail", isDryRun: true, ifRevision: "1:2"),
                json: true)
        ),
        (
            ["save", "--workspace", "Mail", "--", "-wide-"],
            .socket(
                .save(name: "-wide-", overwrite: false, workspace: "Mail", isDryRun: false, ifRevision: nil),
                json: false)
        ),
        (["save", "--help"], .help),
        (["save", "Reading", "-h"], .help),
        (["save"], .usage(problem: "save needs a name")),
        (["save", "  "], .usage(problem: "save needs a name that is not blank")),
        (["save", "Reading", "Wide"], .usage(problem: "save takes one name: Reading Wide")),
        (["save", "Reading", "--yes"], .usage(problem: "unknown option for save: --yes")),
    ])
    func `save takes a name, --overwrite and the mutation flags`(arguments: [String], expected: CommandParser.Parsed) {
        guard case .usage(let problem?) = expected else {
            #expect(CommandParser.parse(arguments) == expected)
            return
        }
        expectUsage(arguments, problem: problem)
    }

    // MARK: rules, rule-set, rule-remove and prefer

    @Test(arguments: [
        (
            ["rule-set", "com.tinyspeck.slackmacgap", "3"],
            CommandParser.Parsed.socket(
                .ruleSet(app: "com.tinyspeck.slackmacgap", workspace: "3", isDryRun: false, ifRevision: nil),
                json: false)
        ),
        (
            ["rule-set", "com.google.Chrome", "Mail", "--dry-run", "--json"],
            .socket(.ruleSet(app: "com.google.Chrome", workspace: "Mail", isDryRun: true, ifRevision: nil), json: true)
        ),
        (
            ["rule-set", "--json", "com.google.Chrome", "--if-rev", "1:2", "id:4"],
            .socket(
                .ruleSet(app: "com.google.Chrome", workspace: "id:4", isDryRun: false, ifRevision: "1:2"), json: true)
        ),
        (
            ["rule-set", "com.google.Chrome", "--switch", "2"],
            .socket(
                .ruleSet(app: "com.google.Chrome", workspace: "2", switches: true, isDryRun: false, ifRevision: nil),
                json: false)
        ),
        (
            ["rule-remove", "com.google.Chrome", "--if-rev", "68444:13"],
            .socket(.ruleRemove(app: "com.google.Chrome", isDryRun: false, ifRevision: "68444:13"), json: false)
        ),
        (
            ["prefer", "4", "externo 01"],
            .socket(.prefer(workspace: "4", slot: "externo 01", isDryRun: false, ifRevision: nil), json: false)
        ),
        (
            ["prefer", "4", "built-in", "--json"],
            .socket(.prefer(workspace: "4", slot: "built-in", isDryRun: false, ifRevision: nil), json: true)
        ),
        (
            ["prefer", "id:9", "--clear", "--dry-run"],
            .socket(.prefer(workspace: "id:9", slot: nil, isDryRun: true, ifRevision: nil), json: false)
        ),
        (
            ["prefer", "--dry-run", "--clear", "--if-rev", "1:2", "4"],
            .socket(.prefer(workspace: "4", slot: nil, isDryRun: true, ifRevision: "1:2"), json: false)
        ),
        (["rules"], .socket(.rules, json: false)),
        (["rules", "--help"], .help),
        (["rule-set", "--help"], .help),
        (["rule-remove", "com.google.Chrome", "-h"], .help),
        (["prefer", "4", "--help"], .help),
    ])
    func `rule-set, rule-remove and prefer take their arguments and the mutation flags`(
        arguments: [String], expected: CommandParser.Parsed
    ) {
        #expect(CommandParser.parse(arguments) == expected)
    }

    @Test(arguments: [
        (["rule-set", "com.google.Chrome"], "rule-set needs a bundle id and a workspace"),
        (["rule-set"], "rule-set needs a bundle id and a workspace"),
        (["rule-set", "", "3"], "a bundle id cannot be empty or contain spaces"),
        (["rule-set", "com.google Chrome", "3"], "a bundle id cannot be empty or contain spaces"),
        (
            ["rule-set", "com.google.Chrome", "3", "4"],
            "rule-set takes a bundle id and a workspace: com.google.Chrome 3 4"
        ),
        (["rule-remove"], "rule-remove needs a bundle id"),
        (["rule-remove", "com.google.Chrome", "3"], "rule-remove takes one bundle id: com.google.Chrome 3"),
        (["rule-remove", "com.google\tChrome"], "a bundle id cannot be empty or contain spaces"),
        (["prefer", "4"], "prefer needs a slot or --clear"),
        (["prefer"], "prefer needs a workspace"),
        (["prefer", "4", "built-in", "--clear"], "prefer takes a slot or --clear, not both"),
        (["prefer", "4", "externo", "01"], "prefer takes a workspace and a slot: 4 externo 01"),
        (["rule-set", "com.google.Chrome", "3", "--display", "main"], "unknown option for rule-set: --display"),
        (["prefer", "4", "main", "--display", "main"], "unknown option for prefer: --display"),
        (["rule-remove", "com.google.Chrome", "--clear"], "unknown option for rule-remove: --clear"),
        (["rule-remove", "com.google.Chrome", "--switch"], "unknown option for rule-remove: --switch"),
        (["prefer", "4", "main", "--switch"], "unknown option for prefer: --switch"),
        (["rules", "--json"], "rules takes no arguments: --json"),
        (["rules", "--dry-run"], "rules takes no arguments: --dry-run"),
        (["rules", "--if-rev", "1:2"], "rules takes no arguments: --if-rev 1:2"),
        (["rules", "extra"], "rules takes no arguments: extra"),
    ])
    func
        `a missing or extra argument, a blank or spaced bundle id, prefer with both or neither of a slot and --clear, --display, and any flag or argument on rules are usage errors`(
            arguments: [String], problem: String
        )
    {
        expectUsage(arguments, problem: problem)
    }

    // MARK: variant-add, variant-rename and variant-delete

    @Test(arguments: [
        (
            ["variant-add", "wide", "--workspace", "2"],
            CommandParser.Parsed.socket(
                .variantAdd(name: "wide", workspace: "2", isDryRun: false, ifRevision: nil), json: false)
        ),
        (
            ["variant-rename", "2", "tall", "--workspace", "Mail", "--json"],
            .socket(
                .variantRename(variant: "2", name: "tall", workspace: "Mail", isDryRun: false, ifRevision: nil),
                json: true)
        ),
        (
            ["variant-delete", "stacked", "--yes", "--if-rev", "68444:13", "--workspace", "id:9"],
            .socket(
                .variantDelete(variant: "stacked", workspace: "id:9", isDryRun: false, ifRevision: "68444:13"),
                json: false)
        ),
        (
            ["variant-delete", "2", "--dry-run", "--workspace", "Mail"],
            .socket(.variantDelete(variant: "2", workspace: "Mail", isDryRun: true, ifRevision: nil), json: false)
        ),
        (
            ["variant-add", "--workspace", "Mail", "--", "-wide-"],
            .socket(.variantAdd(name: "-wide-", workspace: "Mail", isDryRun: false, ifRevision: nil), json: false)
        ),
        (["variant-add", "--help"], .help),
        (["variant-rename", "2", "-h"], .help),
        (["variant-delete", "--help"], .help),
    ])
    func `variant-add, variant-rename and variant-delete take their names and the mutation flags`(
        arguments: [String], expected: CommandParser.Parsed
    ) {
        #expect(CommandParser.parse(arguments) == expected)
    }

    @Test(arguments: [
        (["variant-delete", "2"], "variant-delete needs --yes"),
        (["variant-add", " \n"], "variant-add needs a name"),
        (["variant-rename", "2", "  "], "variant-rename needs a name"),
        (["variant-add"], "variant-add needs a name"),
        (["variant-add", "a", "b"], "variant-add takes one name: a b"),
        (["variant-rename", "2"], "variant-rename needs a name"),
        (["variant-rename"], "variant-rename needs a name or a number"),
        (["variant-rename", "2", "tall", "wide"], "variant-rename takes a variant and a name: 2 tall wide"),
        (["variant-delete"], "variant-delete needs a name or a number"),
        (["variant-delete", "1", "2", "--yes"], "variant-delete takes one name or number: 1 2"),
        (["variant-add", "wide", "--yes"], "unknown option for variant-add: --yes"),
        (["variant-rename", "2", "tall", "--yes"], "unknown option for variant-rename: --yes"),
        (["variant-delete", "2", "--yes", "--window", "7"], "unknown option for variant-delete: --window"),
        (["variant-add", "wide", "--window", "7"], "unknown option for variant-add: --window"),
        (["variant-add", "wide", "--workspace"], "--workspace needs a value"),
        (["variant", "2", "--yes"], "unknown option for variant: --yes"),
    ])
    func `variant-delete needs --yes unless it is a dry run, and a blank or missing name is a usage error`(
        arguments: [String], problem: String
    ) {
        expectUsage(arguments, problem: problem)
    }

    // MARK: seat and unseat

    @Test(arguments: [
        (
            ["seat", "com.tinyspeck.slackmacgap", "2", "--workspace", "2"],
            CommandParser.Parsed.socket(
                .seat(
                    app: "com.tinyspeck.slackmacgap", zone: 2, variant: nil, workspace: "2", isDryRun: false,
                    ifRevision: nil), json: false)
        ),
        (
            ["seat", "com.tinyspeck.slackmacgap", "2", "--variant", "2", "--workspace", "Mail"],
            .socket(
                .seat(
                    app: "com.tinyspeck.slackmacgap", zone: 2, variant: "2", workspace: "Mail", isDryRun: false,
                    ifRevision: nil), json: false)
        ),
        (
            [
                "seat", "com.tinyspeck.slackmacgap", "1", "--variant", "Comms", "--dry-run", "--json", "--workspace",
                "Mail",
            ],
            .socket(
                .seat(
                    app: "com.tinyspeck.slackmacgap", zone: 1, variant: "Comms", workspace: "Mail", isDryRun: true,
                    ifRevision: nil), json: true)
        ),
        (
            ["unseat", "com.tinyspeck.slackmacgap", "--if-rev", "68444:13", "--workspace", "2"],
            .socket(
                .unseat(
                    app: "com.tinyspeck.slackmacgap", variant: nil, workspace: "2", isDryRun: false,
                    ifRevision: "68444:13"), json: false)
        ),
        (
            [
                "seat", "--json", "--variant", "2", "com.tinyspeck.slackmacgap", "--workspace", "id:9", "3", "--if-rev",
                "1:2",
            ],
            .socket(
                .seat(
                    app: "com.tinyspeck.slackmacgap", zone: 3, variant: "2", workspace: "id:9", isDryRun: false,
                    ifRevision: "1:2"), json: true)
        ),
        (
            ["unseat", "--workspace", "Mail", "--variant", "Comms", "--dry-run", "com.tinyspeck.slackmacgap"],
            .socket(
                .unseat(
                    app: "com.tinyspeck.slackmacgap", variant: "Comms", workspace: "Mail", isDryRun: true,
                    ifRevision: nil), json: false)
        ),
        (["seat", "--help"], .help),
        (["seat", "com.a", "1", "-h"], .help),
        (["unseat", "--help"], .help),
    ])
    func `seat and unseat take their arguments, --variant, --workspace and the mutation flags`(
        arguments: [String], expected: CommandParser.Parsed
    ) {
        #expect(CommandParser.parse(arguments) == expected)
    }

    @Test(arguments: [
        (["seat"], "seat needs a bundle id and a zone number"),
        (["seat", "com.a"], "seat needs a bundle id and a zone number"),
        (["seat", "com.a", "0"], "seat needs a zone number of 1 or more: 0"),
        (["seat", "com.a", "x"], "seat needs a zone number of 1 or more: x"),
        (["seat", "", "1"], "a bundle id cannot be empty or contain spaces"),
        (["seat", "com.a b", "1"], "a bundle id cannot be empty or contain spaces"),
        (["seat", "com.a", "1", "extra"], "seat takes a bundle id and a zone number: com.a 1 extra"),
        (["unseat"], "unseat needs a bundle id"),
        (["unseat", "com.a", "extra"], "unseat takes one bundle id: com.a extra"),
        (["seat", "com.a", "1", "--variant"], "--variant needs a value"),
        (["unseat", "com.a", "--variant"], "--variant needs a value"),
        (["seat", "com.a", "1", "--window", "7"], "unknown option for seat: --window"),
        (["unseat", "com.a", "--yes"], "unknown option for unseat: --yes"),
    ])
    func `seat and unseat with a missing, extra or malformed argument are usage errors`(
        arguments: [String], problem: String
    ) {
        expectUsage(arguments, problem: problem)
    }

    private static func focusing(
        _ key: Int, isDryRun: Bool = false, ifRevision: String? = nil, json: Bool = false
    ) -> CommandParser.Parsed {
        .socket(.focus(window: key, isDryRun: isDryRun, ifRevision: ifRevision), json: json)
    }

    @Test(arguments: [
        (["focus", "12"], focusing(12)),
        (["focus", "12", "--json"], focusing(12, json: true)),
        (["focus", "12", "--dry-run", "--if-rev", "68444:13"], focusing(12, isDryRun: true, ifRevision: "68444:13")),
        (["focus", "--json", "12"], focusing(12, json: true)),
        (
            ["focus", "12", "--if-rev", "68444:13", "--dry-run", "--json"],
            focusing(12, isDryRun: true, ifRevision: "68444:13", json: true)
        ),
        (["focus", "--help"], .help),
        (["focus", "12", "-h"], .help),
    ])
    func `focus takes one window key and the mutation flags`(arguments: [String], expected: CommandParser.Parsed) {
        #expect(CommandParser.parse(arguments) == expected)
    }

    @Test func `focus --help prints the help and never asks the app`() {
        var didAsk = false

        let outcome = KokoCommand.run(
            arguments: ["focus", "--help"], stateFilePath: "/nowhere/state.json", readStateFile: { nil },
            appName: { _ in nil }, version: AppVersion(shortVersion: "0.4.0", build: "57"),
            ask: { _ in
                didAsk = true
                return .notRunning
            })

        #expect(outcome.status == 0)
        #expect(outcome.output == KokoCommandHelp.topic("focus"))
        #expect(outcome.output.contains("koko focus <window-key> [options]"))
        #expect(outcome.output.contains("Raise the window"))
        #expect(!didAsk)
    }

    @Test(arguments: [
        (["focus"], "focus needs a window key"),
        (["focus", "abc"], "focus needs a window key of 1 or more: abc"),
        (["focus", "0"], "focus needs a window key of 1 or more: 0"),
        (["focus", "-3"], "unknown option for focus: -3"),
        (["focus", "1.5"], "focus needs a window key of 1 or more: 1.5"),
        (["focus", "12", "13"], "focus takes one window key: 12 13"),
        (["focus", "12", "--display", "main"], "unknown option for focus: --display"),
        (["focus", "--window", "12"], "unknown option for focus: --window"),
        (["focus", "12", "--yes"], "unknown option for focus: --yes"),
        (["focus", "12", "--if-rev"], "--if-rev needs a value"),
    ])
    func `focus without a whole-number key, with a second key, --display or --window is a usage error`(
        arguments: [String], problem: String
    ) {
        expectUsage(arguments, problem: problem)
    }

    private static func focusingDisplay(
        _ display: String, isDryRun: Bool = false, ifRevision: String? = nil, json: Bool = false
    ) -> CommandParser.Parsed {
        .socket(.focusDisplay(display: display, isDryRun: isDryRun, ifRevision: ifRevision), json: json)
    }

    @Test(arguments: [
        (["focus-display", "focused"], focusingDisplay("focused")),
        (["focus-display", "main", "--json"], focusingDisplay("main", json: true)),
        (
            ["focus-display", "2", "--dry-run", "--if-rev", "68444:13"],
            focusingDisplay("2", isDryRun: true, ifRevision: "68444:13")
        ),
        (["focus-display", "--json", displayKey], focusingDisplay(displayKey, json: true)),
        (
            ["focus-display", displayKey, "--if-rev", "68444:13", "--dry-run", "--json"],
            focusingDisplay(displayKey, isDryRun: true, ifRevision: "68444:13", json: true)
        ),
        (["focus-display", "--help"], .help),
        (["focus-display", "main", "-h"], .help),
    ])
    func `focus-display takes one display selector and the mutation flags`(
        arguments: [String], expected: CommandParser.Parsed
    ) {
        #expect(CommandParser.parse(arguments) == expected)
    }

    @Test(arguments: [
        (["focus-display"], "focus-display needs a display"),
        (["focus-display", "--dry-run"], "focus-display needs a display"),
        (["focus-display", "main", "2"], "focus-display takes one display: main 2"),
        (["focus-display", "--display", "main"], "unknown option for focus-display: --display"),
        (["focus-display", "main", "--yes"], "unknown option for focus-display: --yes"),
        (["focus-display", "main", "--if-rev"], "--if-rev needs a value"),
    ])
    func `focus-display without a display, with a second one or with --display is a usage error`(
        arguments: [String], problem: String
    ) {
        expectUsage(arguments, problem: problem)
    }

    private static let displayKey = "37D8832A-2D66-02CA-B9F7-8F30A301B230#0"

    private static func moving(
        _ workspace: String, to display: String, isDryRun: Bool = false, ifRevision: String? = nil,
        json: Bool = false
    ) -> CommandParser.Parsed {
        .socket(
            .moveWorkspace(workspace: workspace, display: display, isDryRun: isDryRun, ifRevision: ifRevision),
            json: json)
    }

    @Test(arguments: [
        (["move-workspace", "2", "--display", "main"], moving("2", to: "main")),
        (
            ["move-workspace", "Mail", "--display", "focused", "--dry-run", "--json"],
            moving("Mail", to: "focused", isDryRun: true, json: true)
        ),
        (
            ["move-workspace", "id:9", "--if-rev", "68444:13", "--display", displayKey],
            moving("id:9", to: displayKey, ifRevision: "68444:13")
        ),
        (
            ["move-workspace", "--json", "--display", "2", "--dry-run", "3"],
            moving("3", to: "2", isDryRun: true, json: true)
        ),
        (["move-workspace", "--help"], .help),
        (["move-workspace", "2", "-h"], .help),
    ])
    func `move-workspace takes a workspace, a required display and the mutation flags`(
        arguments: [String], expected: CommandParser.Parsed
    ) {
        #expect(CommandParser.parse(arguments) == expected)
    }

    @Test func `move-workspace --help prints the help with its line and the required display, and never asks the app`()
    {
        var didAsk = false

        let outcome = KokoCommand.run(
            arguments: ["move-workspace", "--help"], stateFilePath: "/nowhere/state.json", readStateFile: { nil },
            appName: { _ in nil }, version: AppVersion(shortVersion: "0.4.0", build: "57"),
            ask: { _ in
                didAsk = true
                return .notRunning
            })

        #expect(outcome.status == 0)
        #expect(outcome.output == KokoCommandHelp.topic("move-workspace"))
        #expect(
            outcome.output.contains(
                "koko move-workspace <workspace> --display <display> [options]"))
        #expect(outcome.output.replacingOccurrences(of: "\n", with: " ").contains("--display is required"))
        #expect(!didAsk)
    }

    @Test(arguments: [
        (["move-workspace", "2"], "move-workspace needs --display"),
        (["move-workspace", "2", "--dry-run"], "move-workspace needs --display"),
        (["move-workspace", "--display", "main"], "move-workspace needs a workspace"),
        (["move-workspace", "2", "3", "--display", "main"], "move-workspace takes one workspace: 2 3"),
        (["move-workspace", "2", "--display"], "--display needs a value"),
        (["move-workspace", "2", "--display", "main", "--if-rev"], "--if-rev needs a value"),
        (["move-workspace", "2", "--display", "main", "--yes"], "unknown option for move-workspace: --yes"),
        (["move-workspace", "2", "--display", "main", "--window", "5"], "unknown option for move-workspace: --window"),
        (["move-workspace", "2", "--display", "main", "--name", "Mail"], "unknown option for move-workspace: --name"),
        (
            ["move-workspace", "2", "--display", "main", "--overwrite"],
            "unknown option for move-workspace: --overwrite"
        ),
    ])
    func `move-workspace without --display, without a workspace or with a flag it does not take is a usage error`(
        arguments: [String], problem: String
    ) {
        expectUsage(arguments, problem: problem)
    }

    // MARK: swap

    private static func swapping(
        _ workspace: String, to display: String, isDryRun: Bool = false, ifRevision: String? = nil,
        json: Bool = false
    ) -> CommandParser.Parsed {
        .socket(.swap(workspace: workspace, display: display, isDryRun: isDryRun, ifRevision: ifRevision), json: json)
    }

    @Test(arguments: [
        (["swap", "3", "--display", "main"], swapping("3", to: "main")),
        (
            ["swap", "Mail", "--display", "focused", "--dry-run", "--json"],
            swapping("Mail", to: "focused", isDryRun: true, json: true)
        ),
        (
            ["swap", "id:9", "--if-rev", "68444:13", "--display", displayKey],
            swapping("id:9", to: displayKey, ifRevision: "68444:13")
        ),
        (["swap", "--help"], .help),
        (["swap", "2", "-h"], .help),
    ])
    func `swap takes a workspace, a required display and the mutation flags`(
        arguments: [String], expected: CommandParser.Parsed
    ) {
        #expect(CommandParser.parse(arguments) == expected)
    }

    @Test func `swap --help prints the help with its line and never asks the app`() {
        var didAsk = false

        let outcome = KokoCommand.run(
            arguments: ["swap", "--help"], stateFilePath: "/nowhere/state.json", readStateFile: { nil },
            appName: { _ in nil }, version: AppVersion(shortVersion: "0.4.0", build: "57"),
            ask: { _ in
                didAsk = true
                return .notRunning
            })

        #expect(outcome.status == 0)
        #expect(outcome.output == KokoCommandHelp.topic("swap"))
        #expect(
            outcome.output.contains(
                "koko swap <workspace> --display <display> [options]"))
        #expect(!didAsk)
    }

    @Test(arguments: [
        (["swap", "2"], "swap needs --display"),
        (["swap", "2", "--dry-run"], "swap needs --display"),
        (["swap", "--display", "main"], "swap needs a workspace"),
        (["swap", "2", "3", "--display", "main"], "swap takes one workspace: 2 3"),
        (["swap", "2", "--display"], "--display needs a value"),
        (["swap", "2", "--display", "main", "--yes"], "unknown option for swap: --yes"),
    ])
    func `swap without --display, without a workspace or with a flag it does not take is a usage error`(
        arguments: [String], problem: String
    ) {
        expectUsage(arguments, problem: problem)
    }

    // MARK: renumber

    private static func renumbering(
        _ workspace: String, to number: Int, isDryRun: Bool = false, ifRevision: String? = nil, json: Bool = false
    ) -> CommandParser.Parsed {
        .socket(.renumber(workspace: workspace, number: number, isDryRun: isDryRun, ifRevision: ifRevision), json: json)
    }

    @Test(arguments: [
        (["renumber", "3", "1"], renumbering("3", to: 1)),
        (["renumber", "Mail", "9", "--dry-run", "--json"], renumbering("Mail", to: 9, isDryRun: true, json: true)),
        (["renumber", "id:10", "--if-rev", "68444:13", "4"], renumbering("id:10", to: 4, ifRevision: "68444:13")),
        (["renumber", "--help"], .help),
        (["renumber", "2", "-h"], .help),
    ])
    func `renumber takes a workspace, a number from 1 to 9 and the mutation flags`(
        arguments: [String], expected: CommandParser.Parsed
    ) {
        #expect(CommandParser.parse(arguments) == expected)
    }

    @Test(arguments: [
        (["renumber"], "renumber needs a workspace"),
        (["renumber", "2"], "renumber needs a number"),
        (["renumber", "2", "3", "4"], "renumber takes a workspace and a number: 2 3 4"),
        (["renumber", "2", "0"], "renumber needs a number from 1 to 9: 0"),
        (["renumber", "2", "10"], "renumber needs a number from 1 to 9: 10"),
        (["renumber", "2", "03"], "renumber needs a number from 1 to 9: 03"),
        (["renumber", "2", "three"], "renumber needs a number from 1 to 9: three"),
        (["renumber", "2", "2.5", "--dry-run"], "renumber needs a number from 1 to 9: 2.5"),
        (["renumber", "2", "-1"], "unknown option for renumber: -1"),
        (["renumber", "2", "3", "--display", "main"], "unknown option for renumber: --display"),
    ])
    func `renumber with a number that is not 1 to 9, a missing operand or a flag it does not take is a usage error`(
        arguments: [String], problem: String
    ) {
        expectUsage(arguments, problem: problem)
    }

    // MARK: --display is required

    /// Each display-scoped command with every other argument it needs, and
    /// no `--display`. `switch` takes none: see "switch without --display
    /// takes the workspace and the mutation flags".
    private static let displayScoped: [[String]] = [
        ["new", "--name", "Mail"], ["delete", "3", "--yes"],
    ]

    @Test(arguments: displayScoped, [false, true])
    func `a display-scoped command without --display is a usage error, also with --dry-run`(
        arguments: [String], isDryRun: Bool
    ) {
        expectUsage(arguments + (isDryRun ? ["--dry-run"] : []), problem: "\(arguments[0]) needs --display")
    }

    @Test(arguments: displayScoped)
    func `a display-scoped command's --help needs no --display`(arguments: [String]) {
        #expect(CommandParser.parse(arguments + ["--help"]) == .help)
        #expect(CommandParser.parse([arguments[0], "-h"]) == .help)
    }

    // MARK: --workspace is required

    /// Each workspace-scoped command with every other argument it needs, and
    /// no `--workspace`.
    private static let workspaceScoped: [[String]] = [
        ["template", "Halves"], ["variant", "2"], ["variant-add", "wide"], ["variant-rename", "2", "tall"],
        ["variant-delete", "2", "--yes"], ["save", "Reading"], ["seat", "com.tinyspeck.slackmacgap", "2"],
        ["unseat", "com.tinyspeck.slackmacgap"],
    ]

    @Test(arguments: workspaceScoped, [false, true])
    func `a workspace-scoped command without --workspace, or with --display, is a usage error, also with --dry-run`(
        arguments: [String], isDryRun: Bool
    ) {
        let dryRun = isDryRun ? ["--dry-run"] : []
        let command = arguments[0]
        expectUsage(arguments + dryRun, problem: "\(command) needs --workspace <workspace>")
        for display in [["--display", "main"], ["--display"]] {
            expectUsage(
                arguments + dryRun + ["--workspace", "2"] + display,
                problem: "\(command) takes --workspace, not --display")
            expectUsage(
                [command] + display + arguments.dropFirst() + dryRun,
                problem: "\(command) takes --workspace, not --display")
        }
    }

    @Test(arguments: workspaceScoped)
    func `a workspace-scoped command's --help needs no --workspace`(arguments: [String]) {
        #expect(CommandParser.parse(arguments + ["--help"]) == .help)
        #expect(CommandParser.parse([arguments[0], "-h"]) == .help)
    }

    @Test(arguments: ["focused", "main", "2", displayKey])
    func `switch takes each kind of display selector`(display: String) {
        #expect(CommandParser.parse(["switch", "2", "--display", display]) == Self.switching("2", display: display))
    }

    // MARK: names of digits only

    /// Each command that sets a workspace or variant name, `<name>` where
    /// the name goes.
    private static let naming: [[String]] = [
        ["rename", "2", "<name>"], ["new", "--name", "<name>", "--display", "focused"],
        ["variant-add", "<name>", "--workspace", "2"], ["variant-rename", "2", "<name>", "--workspace", "2"],
    ]

    /// A name, and the name the usage error gives for it, nil when it is sent.
    @Test(arguments: naming, [("3", "3"), (" 12 ", "12"), ("3a", nil), ("Room 3", nil)] as [(String, String?)])
    func `a workspace or variant name of digits only is a usage error, also with --dry-run, and any other is sent`(
        command: [String], name: (typed: String, refused: String?)
    ) {
        let arguments = command.map { $0 == "<name>" ? name.typed : $0 }
        guard let refused = name.refused else {
            if case .socket = CommandParser.parse(arguments) { return }
            Issue.record("\(arguments) is not sent")
            return
        }
        let kind = command[0].hasPrefix("variant") ? "variant" : "workspace"
        for dryRun in [[], ["--dry-run"]] {
            expectUsage(arguments + dryRun, problem: "a \(kind) name cannot be only digits: \(refused)")
        }
    }

    /// `id:<n>` selects the workspace with id n, so a workspace name shaped
    /// like one is refused as a digits-only name is.
    @Test(arguments: [["rename", "2", "id:3"], ["new", "--name", "id:3", "--display", "focused"]])
    func `a workspace name shaped like an id selector is a usage error, also with --dry-run`(arguments: [String]) {
        for dryRun in [[], ["--dry-run"]] {
            expectUsage(arguments + dryRun, problem: "a workspace name cannot be an id: id:3")
        }
    }

    @Test func `a workspace name that only starts like an id selector is sent`() {
        #expect(
            CommandParser.parse(["rename", "2", "id:3 project"])
                == .socket(.rename(workspace: "2", name: "id:3 project", isDryRun: false, ifRevision: nil), json: false)
        )
        #expect(
            CommandParser.parse(["new", "--name", "id:3 project", "--display", "main"])
                == .socket(.new(name: "id:3 project", display: "main", isDryRun: false, ifRevision: nil), json: false))
    }

    // MARK: log

    @Test(arguments: [
        (["log"], CommandParser.Parsed.offline(.log(last: nil, category: nil, json: false, showsPrivate: false))),
        (["log", "--last", "3"], .offline(.log(last: 3, category: nil, json: false, showsPrivate: false))),
        (
            ["log", "--category", "socket"],
            .offline(.log(last: nil, category: .socket, json: false, showsPrivate: false))
        ),
        (
            ["log", "--json", "--category", "events", "--last", "20"],
            .offline(.log(last: 20, category: .events, json: true, showsPrivate: false))
        ),
        (["log", "--private"], .offline(.log(last: nil, category: nil, json: false, showsPrivate: true))),
        (
            ["log", "--last", "5", "--private", "--category", "effects", "--json"],
            .offline(.log(last: 5, category: .effects, json: true, showsPrivate: true))
        ),
        (["log", "--help"], .help), (["log", "-h"], .help), (["log", "--last", "3", "--help"], .help),
    ])
    func `log reads the file offline with --last, --category, --private and --json in any order`(
        arguments: [String], expected: CommandParser.Parsed
    ) {
        #expect(CommandParser.parse(arguments) == expected)
    }

    @Test(arguments: EventLogRecord.Category.allCases)
    func `log --category accepts every category koko writes`(category: EventLogRecord.Category) {
        #expect(
            CommandParser.parse(["log", "--category", category.rawValue])
                == .offline(.log(last: nil, category: category, json: false, showsPrivate: false)))
    }

    @Test(arguments: [
        (["log", "--last"], "--last needs a value"),
        (["log", "--last", "--json"], "--last needs a value"),
        (["log", "--last", "0"], "log --last needs a number of 1 or more: 0"),
        (["log", "--last", "x"], "log --last needs a number of 1 or more: x"),
        (["log", "--category"], "--category needs a value"),
        (["log", "--category", "x"], "log --category needs a category koko writes: x"),
        (["log", "--dry-run"], "unknown option for log: --dry-run"),
        (["log", "extra"], "log takes no arguments: extra"),
    ])
    func `log with a bad flag, value or operand is a usage error`(arguments: [String], problem: String) {
        expectUsage(arguments, problem: problem)
    }

    @Test(arguments: [
        (["state", "--private"], "unknown arguments: state --private"),
        (["switch", "2", "--private"], "unknown option for switch: --private"),
        (["rename", "2", "Mail", "--private"], "unknown option for rename: --private"),
        (["templates", "--private"], "unknown arguments: templates --private"),
    ])
    func `--private on any command but log is a usage error`(arguments: [String], problem: String) {
        expectUsage(arguments, problem: problem)
    }

    // MARK: profile and display-rule

    private static let dellUUID = "5E3B2C1A-0F9D-4E8B-A7C6-1D2E3F4A5B6C"

    @Test(arguments: [
        (["profile", "list"], CommandParser.Parsed.socket(.profiles, json: false)),
        (
            ["profile", "add", "trabalho", "--dry-run"],
            .socket(.profile(.add(name: "trabalho"), isDryRun: true, ifRevision: nil), json: false)
        ),
        (
            ["profile", "remove", "casa", "--json"],
            .socket(.profile(.remove(name: "casa"), isDryRun: false, ifRevision: nil), json: true)
        ),
        (
            ["profile", "use", "trabalho", "--if-rev", "1:2"],
            .socket(.profile(.use(name: "trabalho"), isDryRun: false, ifRevision: "1:2"), json: false)
        ),
        (["display-rule", "list", "trabalho"], .socket(.displayRules(profile: "trabalho"), json: false)),
        (
            ["display-rule", "add", "trabalho", "externo 01", "--name", "DELL"],
            .socket(
                .profile(
                    .addRule(profile: "trabalho", rule: SlotRule(slot: "externo 01", nameContains: "DELL")),
                    isDryRun: false, ifRevision: nil),
                json: false)
        ),
        (
            ["display-rule", "add", "--uuid", dellUUID.lowercased(), "trabalho", "externo 02"],
            .socket(
                .profile(
                    .addRule(profile: "trabalho", rule: SlotRule(slot: "externo 02", uuids: [dellUUID])),
                    isDryRun: false, ifRevision: nil),
                json: false)
        ),
        (
            ["display-rule", "remove", "trabalho", "externo 01", "--dry-run"],
            .socket(
                .profile(.removeRule(profile: "trabalho", slot: "externo 01"), isDryRun: true, ifRevision: nil),
                json: false)
        ),
        (
            ["display-rule", "add-uuid", "trabalho", "externo 01", dellUUID],
            .socket(
                .profile(
                    .addUUID(profile: "trabalho", slot: "externo 01", uuid: dellUUID), isDryRun: false, ifRevision: nil),
                json: false)
        ),
        (
            ["display-rule", "rename", "home", "Alienware", "Mesa", "--if-rev", "r7"],
            .socket(
                .profile(
                    .renameRule(profile: "home", slot: "Alienware", to: "Mesa"), isDryRun: false, ifRevision: "r7"),
                json: false)
        ),
        (
            ["display-rule", "rename", "home", "built-in", "Mesa"],
            .socket(
                .profile(.renameRule(profile: "home", slot: "built-in", to: "Mesa"), isDryRun: false, ifRevision: nil),
                json: false)
        ),
        (["profile", "--help"], .help),
        (["display-rule", "add", "-h"], .help),
    ])
    func `profile and display-rule take their arguments and the mutation flags`(
        arguments: [String], expected: CommandParser.Parsed
    ) {
        #expect(CommandParser.parse(arguments) == expected)
    }

    @Test(arguments: [
        (["profile"], "profile needs list, add, remove or use"),
        (["profile", "rename", "casa"], "profile needs list, add, remove or use"),
        (["profile", "list", "casa"], "profile list takes no arguments: casa"),
        (["profile", "add"], "profile add needs a profile name"),
        (["profile", "use", " "], "profile use needs a profile name that is not blank"),
        (["profile", "use", "casa", "trabalho"], "profile use takes one profile name: casa trabalho"),
        (["display-rule"], "display-rule needs list, add, remove, add-uuid or rename"),
        (["display-rule", "list"], "display-rule list takes one profile name"),
        (
            ["display-rule", "add", "trabalho", "externo 01"],
            "display-rule add needs --name <text> or --uuid <uuid>, not both"
        ),
        (
            ["display-rule", "add", "trabalho", "externo 01", "--name", "DELL", "--uuid", dellUUID],
            "display-rule add needs --name <text> or --uuid <uuid>, not both"
        ),
        (["display-rule", "add", "trabalho", "externo 01", "--uuid", "DELL"], "not a UUID: DELL"),
        (
            ["display-rule", "add", "trabalho", "built-in", "--name", "DELL"],
            "built-in is a slot name koko keeps for itself"
        ),
        (
            ["display-rule", "add", "trabalho", "externo#1", "--name", "DELL"],
            "a slot name cannot contain #: externo#1"
        ),
        (["display-rule", "remove", "trabalho"], "display-rule remove takes a profile and a slot"),
        (
            ["display-rule", "remove", "trabalho", "x", "--name", "DELL"],
            "unknown option for display-rule remove: --name"
        ),
        (
            ["display-rule", "add-uuid", "trabalho", "externo 01"],
            "display-rule add-uuid takes a profile, a slot and a UUID"
        ),
        (["display-rule", "add-uuid", "trabalho", "externo 01", "nope"], "not a UUID: nope"),
        (
            ["display-rule", "rename", "home", "Alienware"],
            "display-rule rename takes a profile, a slot and a new slot name"
        ),
        (
            ["display-rule", "rename", "home", "Alienware", "Unclassified"],
            "Unclassified is a slot name koko keeps for itself"
        ),
        (["display-rule", "rename", "home", "Alienware", " "], "a slot name cannot be blank"),
    ])
    func `a missing subcommand, name, rule or UUID, a reserved slot name and a stray flag are usage errors`(
        arguments: [String], problem: String
    ) {
        expectUsage(arguments, problem: problem)
    }

    @Test(
        arguments: [
            (["arrangement", "list"], .socket(.arrangements, json: false)),
            (["arrangement", "show"], .socket(.arrangementShow(combination: nil), json: false)),
            (
                ["arrangement", "show", "built-in,externo 01"],
                .socket(.arrangementShow(combination: "built-in,externo 01"), json: false)
            ),
            (["arrangement", "show", "--", "-wide-"], .socket(.arrangementShow(combination: "-wide-"), json: false)),
            (["arrangement", "show", "--"], .socket(.arrangementShow(combination: nil), json: false)),
            (["arrangement", "save"], .socket(.arrangement(.save, isDryRun: false, ifRevision: nil), json: false)),
            (
                ["arrangement", "save", "--dry-run", "--json"],
                .socket(.arrangement(.save, isDryRun: true, ifRevision: nil), json: true)
            ),
            (
                ["arrangement", "apply"],
                .socket(.arrangement(.apply(combination: nil), isDryRun: false, ifRevision: nil), json: false)
            ),
            (
                ["arrangement", "apply", "built-in,externo 01", "--if-rev", "1:2"],
                .socket(
                    .arrangement(.apply(combination: "built-in,externo 01"), isDryRun: false, ifRevision: "1:2"),
                    json: false)
            ),
            (
                ["arrangement", "remove", "built-in"],
                .socket(.arrangement(.remove(combination: "built-in"), isDryRun: false, ifRevision: nil), json: false)
            ),
            (["arrangement", "--help"], .help),
        ] as [([String], CommandParser.Parsed)])
    func `arrangement takes its subcommand, a combination for show, apply and remove, and the mutation flags`(
        arguments: [String], expected: CommandParser.Parsed
    ) {
        #expect(CommandParser.parse(arguments) == expected)
    }

    @Test(arguments: [
        (["arrangement"], "arrangement needs list, show, save, apply or remove"),
        (["arrangement", "keep"], "arrangement needs list, show, save, apply or remove"),
        (["arrangement", "show", "built-in", "x"], "arrangement show takes at most one combination: built-in x"),
        (["arrangement", "show", "--json"], "unknown option for arrangement show: --json"),
        (["arrangement", "show", "built-in", "--dry-run"], "unknown option for arrangement show: --dry-run"),
        (["arrangement", "show", "a", "--", "b"], "arrangement show takes at most one combination: a b"),
        (["arrangement", "list", "built-in"], "arrangement list takes no arguments: built-in"),
        (["arrangement", "save", "built-in"], "arrangement save takes no combination: built-in"),
        (["arrangement", "apply", "built-in", "x"], "arrangement apply takes at most one combination: built-in x"),
        (["arrangement", "remove", "--name", "x"], "unknown option for arrangement remove: --name"),
    ])
    func `a missing subcommand, an extra combination and a stray flag are arrangement usage errors`(
        arguments: [String], problem: String
    ) {
        expectUsage(arguments, problem: problem)
    }
}
