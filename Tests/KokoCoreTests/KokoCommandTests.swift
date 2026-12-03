import Foundation
import KokoCore
import Testing

struct KokoCommandTests {
    private struct ReadFailure: Error {}

    private let path = "/Users/someone/Library/Application Support/dev.diegorv.koko-spaces/state.json"

    private func appName(_ bundleID: BundleID) -> String? {
        bundleID.rawValue == "com.apple.Terminal" ? "Terminal" : nil
    }

    private let version = AppVersion(shortVersion: "0.4.0", build: "57")
    private let pingReply = CommandReply.ping(
        app: "0.4.0 (57)", pid: 68444, isReady: true, trust: .trusted, revision: "68444:13")

    private var fallbackLine: String {
        "koko: koko is not running, so this is the desk from \(path) as koko last saw it\n"
    }

    /// A launched state with one titled Terminal window, as `state.json` holds it.
    private func stateFile() throws -> Data {
        let state = Fixtures.launchedState(apps: [
            Fixtures.app(
                pid: 501, bundleID: "com.apple.Terminal",
                windows: [Fixtures.window(11, Frame(x: 40, y: 60, width: 800, height: 500), title: "~")])
        ])
        expectInvariantsHold(state)
        return try RuntimeStateCodec.encode(state)
    }

    /// Runs `arguments` with koko answering `answer` and the state file
    /// `file`, and records whether either was used.
    private func run(
        _ arguments: [String], answer: CommandTransportResult, file: Data?
    ) -> (outcome: KokoCommand.Outcome, didAsk: Bool, didRead: Bool) {
        var (didAsk, didRead) = (false, false)
        let outcome = KokoCommand.run(
            arguments: arguments, stateFilePath: path,
            readStateFile: {
                didRead = true
                return file
            }, appName: appName, version: version,
            ask: { _ in
                didAsk = true
                return answer
            })
        return (outcome, didAsk, didRead)
    }

    private func run(_ arguments: [String], file: Data?) -> KokoCommand.Outcome {
        KokoCommand.run(
            arguments: arguments, stateFilePath: path, readStateFile: { file }, appName: appName, version: version,
            ask: { _ in .notRunning })
    }

    /// Runs `arguments` with koko answering `answer`, and records what was asked.
    private func run(
        _ arguments: [String], answer: CommandTransportResult, version: AppVersion? = nil
    ) -> (outcome: KokoCommand.Outcome, asked: [CommandRequest]) {
        var asked: [CommandRequest] = []
        let outcome = KokoCommand.run(
            arguments: arguments, stateFilePath: path, readStateFile: { nil }, appName: appName,
            version: version ?? self.version,
            ask: {
                asked.append($0)
                return answer
            })
        return (outcome, asked)
    }

    @Test func `koko state prints the read model of the state file, decoded with the runtime state's codec`() throws {
        let file = try stateFile()

        let outcome = run(["state"], file: file)

        let expected = try ReadModel(state: RuntimeStateCodec.decode(file), appName: appName).encoded()
        #expect(outcome.status == 0)
        #expect(outcome.error == fallbackLine)
        #expect(outcome.output == String(decoding: expected, as: UTF8.self) + "\n")
        #expect(outcome.output.contains(#""title" : "~""#))
    }

    @Test func `state prints the live read model when koko answers`() throws {
        let model = try ReadModel(
            state: Fixtures.launchedState(), appName: appName,
            live: ReadModelLiveInputs(revision: "68444:13", pid: 68444, trust: .trusted, displayNames: [:])
        ).encoded()
        let text = String(decoding: model, as: UTF8.self)

        let (outcome, didAsk, didRead) = run(
            ["state"], answer: .reply(CommandReply(app: "0.4.0 (57)", outcome: .state(text))), file: nil)

        #expect(didAsk)
        #expect(!didRead)
        #expect(outcome.output == text + "\n")
        #expect(outcome.error == "")
        #expect(outcome.status == 0)
    }

    @Test func `state falls back to state.json with source file and a line on stderr when koko is not running`()
        throws
    {
        let (outcome, didAsk, didRead) = run(["state"], answer: .notRunning, file: try stateFile())

        #expect(didAsk && didRead)
        #expect(outcome.output.contains(#""source" : "file""#))
        #expect(outcome.error == fallbackLine)
        #expect(outcome.status == 0)
    }

    @Test func `state --offline never asks koko`() throws {
        let file = try stateFile()

        let (outcome, didAsk, didRead) = run(["state", "--offline"], answer: .reply(pingReply), file: file)

        let expected = try ReadModel(state: RuntimeStateCodec.decode(file), appName: appName).encoded()
        #expect(!didAsk)
        #expect(didRead)
        #expect(outcome.output == String(decoding: expected, as: UTF8.self) + "\n")
        #expect(outcome.output.contains(#""source" : "file""#))
        #expect(outcome.error == "")
        #expect(outcome.status == 0)
    }

    @Test func `state with koko not responding exits 69 and reads no file`() throws {
        let (outcome, _, didRead) = run(["state"], answer: .notResponding, file: try stateFile())

        #expect((outcome.output, outcome.error, outcome.status) == ("", "koko: koko is not responding\n", 69))
        #expect(!didRead)
    }

    /// The app is running, so the file would show a desk it has moved on from.
    @Test func `state with a protocol mismatch reply exits 69 and reads no file`() throws {
        let reply = CommandReply.protocolMismatch(app: "0.4.0 (57)", requestProtocol: 2)

        let (outcome, _, didRead) = run(["state"], answer: .reply(reply), file: try stateFile())

        #expect(outcome.output == "")
        #expect(outcome.error == "koko: koko speaks protocol 1, and this request used protocol 2\n")
        #expect(outcome.status == 69)
        #expect(!didRead)
    }

    @Test func `a missing state file exits non-zero with a message naming the path`() {
        let outcome = run(["state"], file: nil)

        #expect(outcome.status == 1)
        #expect(outcome.output == "")
        #expect(outcome.error == "koko: no runtime state at \(path); koko has not run yet\n")
    }

    @Test(arguments: [
        Data("not json".utf8), Data(#"{"schemaVersion": 99}"#.utf8), Data(#"{"schemaVersion": 1}"#.utf8),
    ])
    func `an undecodable state file exits non-zero with a message naming the path`(file: Data) {
        let outcome = run(["state"], file: file)

        #expect(outcome.status == 1)
        #expect(outcome.output == "")
        #expect(outcome.error.hasPrefix("koko: cannot decode \(path): "))
    }

    @Test func `a state file that cannot be read exits non-zero with a message naming the path`() {
        let outcome = KokoCommand.run(
            arguments: ["state"], stateFilePath: path, readStateFile: { throw ReadFailure() }, appName: appName,
            version: version, ask: { _ in .notRunning })

        #expect(outcome.status == 1)
        #expect(outcome.output == "")
        #expect(outcome.error.hasPrefix("koko: cannot read \(path): "))
    }

    /// The preferred displays are kept in the profiles of `settings.json`, not in `state.json`, so the file's read
    /// takes the active profile's from there.
    @Test func `state from the file gives each workspace's preferred slot from the active profile of settings.json`()
        throws
    {
        let settings = try SettingsCodec.encode(
            UserSettings(
                profiles: [
                    DisplayProfile(name: "casa", preferredDisplays: [1: "built-in"]),
                    DisplayProfile(name: "trabalho", preferredDisplays: [1: "externo 01"]),
                ], activeProfile: "trabalho"))

        let outcome = runOffline(file: try stateFile(), settings: { settings })

        #expect(outcome.status == 0)
        #expect(outcome.output.contains(#""preferredDisplay" : "externo 01""#))
    }

    @Test(arguments: [nil, Data("not json".utf8)] as [Data?])
    func `state from the file gives a null preferred display when settings.json is missing or undecodable`(
        settings: Data?
    ) throws {
        let outcome = runOffline(file: try stateFile(), settings: { settings })

        #expect(outcome.status == 0)
        #expect(outcome.output.contains(#""preferredDisplay" : null"#))
    }

    @Test func `state from the file gives a null preferred display when settings.json cannot be read`() throws {
        let outcome = runOffline(file: try stateFile(), settings: { throw ReadFailure() })

        #expect(outcome.status == 0)
        #expect(outcome.output.contains(#""preferredDisplay" : null"#))
    }

    private func runOffline(file: Data, settings: () throws -> Data?) -> KokoCommand.Outcome {
        KokoCommand.run(
            arguments: ["state", "--offline"], stateFilePath: path, readStateFile: { file }, appName: appName,
            version: version, ask: { _ in .notRunning }, readSettingsFile: settings)
    }

    @Test func `templates prints each template with its zones`() {
        let full = Template(name: "Full", zones: [ZoneRect(0, 0, 1, 1)])
        let stack = Template(
            name: "Code stack", zones: [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)],
            accordions: [TemplateAccordion(zone: 2, direction: .vertical)])
        let reply = CommandReply(
            app: "0.4.0 (57)",
            outcome: .templates([.init(full, isBuiltIn: true), .init(stack, isBuiltIn: false)]))

        let (outcome, asked) = run(["templates"], answer: .reply(reply))

        #expect(asked == [.templates])
        #expect(outcome.status == 0)
        #expect(outcome.error == "")
        #expect(
            outcome.output == """
                [
                  {
                    "builtIn" : true,
                    "name" : "Full",
                    "zones" : [
                      {
                        "accordion" : null,
                        "height" : 1,
                        "number" : 1,
                        "width" : 1,
                        "x" : 0,
                        "y" : 0
                      }
                    ]
                  },
                  {
                    "builtIn" : false,
                    "name" : "Code stack",
                    "zones" : [
                      {
                        "accordion" : null,
                        "height" : 1,
                        "number" : 1,
                        "width" : 0.5,
                        "x" : 0,
                        "y" : 0
                      },
                      {
                        "accordion" : "vertical",
                        "height" : 1,
                        "number" : 2,
                        "width" : 0.5,
                        "x" : 0.5,
                        "y" : 0
                      }
                    ]
                  }
                ]

                """)
    }

    @Test func `templates with koko not running exits 69`() {
        let (outcome, asked) = run(["templates"], answer: .notRunning)

        #expect(asked == [.templates])
        #expect(outcome.status == 69)
        #expect(outcome.output == "")
        #expect(outcome.error == "koko: koko is not running\n")
    }

    private static let rulesOutputs: [(CommandTransportResult, String, String, Int32)] = [
        (
            .reply(
                CommandReply(
                    app: "0.4.0 (57)",
                    outcome: .rules(
                        .init(
                            appRules: [AppRule(app: BundleID(rawValue: "com.tinyspeck.slackmacgap"), workspace: 3)],
                            preferredDisplays: [4: "externo 01"],
                            displays: [
                                CommandReply.DisplaySlot(
                                    display: Fixtures.macBookID.key, slot: "built-in", uuid: Fixtures.macBookID.uuid),
                                CommandReply.DisplaySlot(
                                    display: Fixtures.externalID.key, slot: "unclassified",
                                    uuid: Fixtures.externalID.uuid),
                            ])))),
            """
            {
              "appRules" : [
                {
                  "app" : "com.tinyspeck.slackmacgap",
                  "workspace" : 3
                }
              ],
              "displays" : [
                {
                  "display" : "6B1F0C2E-8A3D-4E5F-9B7A-2C4D6E8F0A13#0",
                  "slot" : "built-in",
                  "uuid" : "6B1F0C2E-8A3D-4E5F-9B7A-2C4D6E8F0A13"
                },
                {
                  "display" : "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0",
                  "slot" : "unclassified",
                  "uuid" : "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21"
                }
              ],
              "preferredDisplays" : [
                {
                  "slot" : "externo 01",
                  "workspace" : 4
                }
              ]
            }

            """, "", 0
        ),
        (
            .reply(
                CommandReply(
                    app: "0.4.0 (57)",
                    outcome: .rules(
                        .init(
                            appRules: [
                                AppRule(app: BundleID(rawValue: "com.google.Chrome"), workspace: 2, switch: true)
                            ],
                            preferredDisplays: [:])))),
            """
            {
              "appRules" : [
                {
                  "app" : "com.google.Chrome",
                  "switch" : true,
                  "workspace" : 2
                }
              ],
              "displays" : [

              ],
              "preferredDisplays" : [

              ]
            }

            """, "", 0
        ),
        (
            .reply(CommandReply(app: "0.4.0 (57)", outcome: .rules(.init(appRules: [], preferredDisplays: [:])))),
            """
            {
              "appRules" : [

              ],
              "displays" : [

              ],
              "preferredDisplays" : [

              ]
            }

            """, "", 0
        ),
        (.notRunning, "", "koko: koko is not running\n", 69),
    ]

    @Test(arguments: rulesOutputs)
    func `rules prints the live app rules and preferred displays`(
        answer: CommandTransportResult, output: String, error: String, status: Int32
    ) {
        let (outcome, asked) = run(["rules"], answer: answer)

        #expect(asked == [.rules])
        #expect(outcome.output == output)
        #expect(outcome.error == error)
        #expect(outcome.status == status)
    }

    @Test func `arrangement list prints each entry's save time to the second, null for a save without one`() throws {
        let listing = CommandReply.ArrangementsListing(
            active: "home", combination: "built-in",
            arrangements: [
                CommandReply.SavedArrangementEntry(
                    profile: "home", combination: "Alienware,built-in", shown: ["built-in": 5], workspaces: [5],
                    savedAt: Fixtures.savedAt),
                CommandReply.SavedArrangementEntry(
                    profile: "home", combination: "built-in", shown: ["built-in": 2], workspaces: [2]),
            ])
        // Through the wire line, as the socket carries it.
        let reply = try CommandReply.decode(
            line: CommandReply(app: "0.4.0 (57)", outcome: .arrangements(listing)).line())

        let (outcome, asked) = run(["arrangement", "list"], answer: .reply(reply))

        #expect(asked == [.arrangements])
        #expect(
            outcome.output == """
                {
                  "active" : "home",
                  "arrangements" : [
                    {
                      "combination" : "Alienware,built-in",
                      "profile" : "home",
                      "savedAt" : "2026-11-28T23:20:05Z",
                      "shown" : {
                        "built-in" : 5
                      },
                      "workspaces" : [
                        5
                      ]
                    },
                    {
                      "combination" : "built-in",
                      "profile" : "home",
                      "savedAt" : null,
                      "shown" : {
                        "built-in" : 2
                      },
                      "workspaces" : [
                        2
                      ]
                    }
                  ],
                  "combination" : "built-in"
                }

                """)
        #expect((outcome.error, outcome.status) == ("", 0))
    }

    @Test func `arrangement show prints the saved arrangement it is answered, every missing value as null`() throws {
        let detail = CommandReply.SavedArrangementDetail(
            combination: "Alienware,built-in", profile: "home", savedAt: nil,
            shown: ["Alienware": .init(id: 2, number: 2, name: "Code"), "built-in": nil],
            workspaces: [
                .init(
                    id: 2, number: 2, name: "Code", variant: 1, variantName: "Variant 1",
                    zones: [.init(number: 1, x: 0, y: 0, width: 1, height: 1, accordion: nil, apps: [])],
                    windows: [
                        .init(
                            app: nil, bundleId: nil, title: nil, key: nil, placement: .free, zoneNumber: nil,
                            frame: Frame(x: 1, y: 2, width: 3, height: 4), slot: "Alienware")
                    ])
            ])
        let reply = try CommandReply.decode(
            line: CommandReply(app: "0.4.0 (57)", outcome: .arrangement(detail)).line())
        #expect(reply.outcome == .arrangement(detail))

        let (outcome, asked) = run(["arrangement", "show", "Alienware,built-in"], answer: .reply(reply))

        #expect(asked == [.arrangementShow(combination: "Alienware,built-in")])
        #expect(
            outcome.output == """
                {
                  "combination" : "Alienware,built-in",
                  "profile" : "home",
                  "savedAt" : null,
                  "shown" : {
                    "Alienware" : {
                      "id" : 2,
                      "name" : "Code",
                      "number" : 2
                    },
                    "built-in" : null
                  },
                  "workspaces" : [
                    {
                      "id" : 2,
                      "name" : "Code",
                      "number" : 2,
                      "variant" : 1,
                      "variantName" : "Variant 1",
                      "windows" : [
                        {
                          "app" : null,
                          "bundleId" : null,
                          "frame" : {
                            "height" : 4,
                            "width" : 3,
                            "x" : 1,
                            "y" : 2
                          },
                          "key" : null,
                          "placement" : "free",
                          "slot" : "Alienware",
                          "title" : null,
                          "zoneNumber" : null
                        }
                      ],
                      "zones" : [
                        {
                          "accordion" : null,
                          "apps" : [

                          ],
                          "height" : 1,
                          "number" : 1,
                          "width" : 1,
                          "x" : 0,
                          "y" : 0
                        }
                      ]
                    }
                  ]
                }

                """)
        #expect((outcome.error, outcome.status) == ("", 0))
    }

    @Test(arguments: [["arrangement", "show", "a", "b"], ["arrangement", "show", "--json"]])
    func `an arrangement show usage error is decided before any connection`(arguments: [String]) {
        let (outcome, asked) = run(arguments, answer: .notRunning)

        #expect(asked == [])
        #expect(outcome.status == 2)
    }

    /// `state --json` is in `offlineCommands`: with `--json` among the
    /// arguments, standard output gets the usage error's JSON.
    @Test(arguments: [[], ["status"], ["state", "extra"], ["state", "--offline", "extra"]])
    func `a usage error exits 2 with the help on standard error`(arguments: [String]) {
        let (outcome, didAsk, didRead) = run(arguments, answer: .notRunning, file: nil)

        #expect(outcome.status == 2)
        #expect(outcome.output == "")
        #expect(outcome.error.hasSuffix(KokoCommandHelp.forArguments(arguments)))
        #expect(!didAsk)
        #expect(!didRead)
    }

    @Test func `ping prints koko's reply and exits 0`() {
        let (outcome, asked) = run(["ping"], answer: .reply(pingReply))

        #expect(asked == [.ping])
        #expect(
            outcome.output
                == #"{"app":"0.4.0 (57)","ok":true,"pid":68444,"protocol":1,"ready":true,"revision":"68444:13","trust":"trusted"}"#
                + "\n")
        #expect(outcome.error == "")
        #expect(outcome.status == 0)
    }

    @Test func `ping with koko not running says so on stderr and exits 69`() {
        let (outcome, _) = run(["ping"], answer: .notRunning)

        #expect((outcome.output, outcome.error, outcome.status) == ("", "koko: koko is not running\n", 69))
    }

    @Test func `ping with koko not answering says so and exits 69`() {
        let (outcome, _) = run(["ping"], answer: .notResponding)

        #expect((outcome.output, outcome.error, outcome.status) == ("", "koko: koko is not responding\n", 69))
    }

    @Test func `a socket path that is too long is named and exits 69`() {
        let (outcome, _) = run(["ping"], answer: .pathTooLong("/very/long/koko.sock"))

        #expect(
            (outcome.output, outcome.error, outcome.status) == (
                "", "koko: socket path too long: /very/long/koko.sock\n", 69
            ))
    }

    @Test(arguments: [
        (
            #"{"app":"0.4.0 (57)","error":{"choices":[],"code":"protocol_mismatch","#
                + #""message":"koko speaks protocol 1, and this request used protocol 2"},"ok":false,"protocol":1}"#,
            "koko: koko speaks protocol 1, and this request used protocol 2\n"
        ),
        (
            #"{"app":"0.4.0 (57)","ok":true,"protocol":2}"#,
            "koko: koko answered in protocol 2, and this client speaks protocol 1\n"
        ),
    ])
    func `a protocol mismatch reply prints its message and exits 69`(line: String, error: String) throws {
        let reply = try CommandReply.decode(line: Data(line.utf8))

        let (outcome, _) = run(["ping"], answer: .reply(reply))

        #expect((outcome.output, outcome.error, outcome.status) == ("", error, 69))
    }

    /// The arguments, the standard output and the status of each command koko need not run for.
    private static let offlineCommands: [([String], String, Int32)] = [
        (["--help"], KokoCommand.help, 0), (["-h"], KokoCommand.help, 0), (["help"], KokoCommand.help, 0),
        (["state", "--help"], KokoCommandHelp.forArguments(["state"]), 0),
        (["state", "-h"], KokoCommandHelp.forArguments(["state"]), 0),
        (["ping", "--help"], KokoCommandHelp.forArguments(["ping"]), 0),
        (["ping", "-h"], KokoCommandHelp.forArguments(["ping"]), 0),
        (["--version"], "koko 0.4.0 (57)\n", 0), ([], "", 2), (["status"], "", 2), (["state", "extra"], "", 2),
        (["state", "--offline", "extra"], "", 2),
        (["state", "--json"], usageJSON("unknown arguments: state --json"), 2),
        (["ping", "--json"], usageJSON("unknown arguments: ping --json"), 2), (["ping", "extra"], "", 2),
        (["--version", "extra"], "", 2), (["switch", "--help"], KokoCommandHelp.forArguments(["switch"]), 0),
        (["switch", "-h"], KokoCommandHelp.forArguments(["switch"]), 0), (["switch"], "", 2),
        (["switch", "--json"], usageJSON("switch needs a workspace"), 2),
        (["switch", "2", "--if-rev"], "", 2),
        (["delete", "3"], "", 2), (["rename", "2", " "], "", 2), (["new", "--name", " "], "", 2),
        (["variant-delete", "2"], "", 2), (["variant-add", " "], "", 2),
        (["seat", "--help"], KokoCommandHelp.forArguments(["seat"]), 0),
        (["unseat", "-h"], KokoCommandHelp.forArguments(["unseat"]), 0),
        (["seat", "com.a", "0"], "", 2), (["unseat"], "", 2),
        (["move-workspace", "2"], "", 2),
        (["move-workspace", "--help"], KokoCommandHelp.forArguments(["move-workspace"]), 0),
        (["swap", "2"], "", 2), (["swap", "--help"], KokoCommandHelp.forArguments(["swap"]), 0),
        (["renumber", "2", "10"], "", 2), (["renumber", "--help"], KokoCommandHelp.forArguments(["renumber"]), 0),
        (["focus-display"], "", 2), (["focus-display", "--help"], KokoCommandHelp.forArguments(["focus-display"]), 0),
        (["focus-display", "main", "-h"], KokoCommandHelp.forArguments(["focus-display"]), 0),
    ]

    /// What a usage error prints on standard output with `--json` among the arguments.
    private static func usageJSON(_ message: String) -> String {
        #"{"error":{"choices":[],"code":"usage","message":"\#(message)"},"ok":false}"# + "\n"
    }

    @Test(arguments: offlineCommands)
    func `help, a command's help, --version and usage errors never ask koko`(
        arguments: [String], output: String, status: Int32
    ) {
        var didRead = false
        var didAsk = false

        let outcome = KokoCommand.run(
            arguments: arguments, stateFilePath: path,
            readStateFile: {
                didRead = true
                return nil
            }, appName: appName, version: version,
            ask: { _ in
                didAsk = true
                return .notRunning
            })

        #expect(outcome.output == output)
        #expect(outcome.status == status)
        #expect(status == 0 ? outcome.error == "" : outcome.error.hasSuffix(KokoCommandHelp.forArguments(arguments)))
        #expect(!didRead)
        #expect(!didAsk)
    }

    /// The exit status of each code, from the spec's exit-code table.
    private static let specExits: [String: Int32] = [
        "no_such_workspace": 3, "no_such_display": 3, "no_such_zone": 3, "no_such_template": 3,
        "no_such_variant": 3, "no_such_window": 3, "ambiguous": 3, "not_trusted": 4, "not_ready": 4, "refused": 4,
        "shutting_down": 4, "revision_conflict": 5, "not_running": 69, "not_responding": 69,
        "protocol_mismatch": 69, "usage": 2,
    ]

    private static let errorResults: [(String, CommandTransportResult)] =
        CommandErrorCode.allCases.map { code in
            let failure = CommandReply.Failure(code: code, message: "Refused", choices: [])
            return (code.rawValue, .reply(CommandReply(app: "0.4.0 (57)", outcome: .failure(failure))))
        } + [("not_running", .notRunning), ("not_responding", .notResponding)]

    @Test(arguments: errorResults)
    func `each error code maps to its exit code`(code: String, result: CommandTransportResult) throws {
        let expected = try #require(Self.specExits[code], "\(code) is not in the spec's table")

        let (outcome, _) = run(["switch", "2", "--display", "main"], answer: result)

        #expect(result.exitStatus == expected)
        #expect(outcome.status == expected)
    }

    private static let switched = CommandReply(
        app: "0.4.0 (57)",
        outcome: .mutation(
            .init(
                changed: true, revision: "68444:13", isDryRun: false, isFocusOnly: false,
                display: "37D8832A-2D66-02CA-B9F7-8F30A301B230#0", messages: [], workspace: nil,
                acted: CommandReply.Acted())))
    private static let noWorkspace = CommandReply(
        app: "0.4.0 (57)",
        outcome: .failure(
            .init(code: .noSuchWorkspace, message: "No workspace 9", choices: ["1", "2"]), revision: "68444:13"))
    private static let mismatched = CommandReply(
        app: "0.4.0 (57)", protocolVersion: 2,
        outcome: .failure(.init(code: .protocolMismatch, message: "koko answered in protocol 2", choices: [])))

    private static func line(_ reply: CommandReply) -> String {
        String(decoding: (try? reply.line()) ?? Data(), as: UTF8.self) + "\n"
    }

    private static func clientJSON(_ code: String, _ message: String) -> String {
        #"{"error":{"choices":[],"code":"\#(code)","message":"\#(message)"},"ok":false}"# + "\n"
    }

    /// Arguments, koko's answer, then the expected standard output, standard error and status.
    private static let outputs: [([String], CommandTransportResult, String, String, Int32)] = [
        (["switch", "2", "--display", "main"], .reply(switched), "", "", 0),
        (["switch", "2", "--display", "main", "--json"], .reply(switched), line(switched), "", 0),
        (["switch", "9", "--display", "main"], .reply(noWorkspace), "", "koko: No workspace 9\n", 3),
        (
            ["switch", "9", "--display", "main", "--json"], .reply(noWorkspace), line(noWorkspace),
            "koko: No workspace 9\n", 3
        ),
        (["switch", "2", "--display", "main"], .notRunning, "", "koko: koko is not running\n", 69),
        (
            ["switch", "2", "--display", "main", "--json"], .notRunning,
            clientJSON("not_running", "koko is not running"),
            "koko: koko is not running\n", 69
        ),
        (
            ["switch", "2", "--display", "main", "--json"], .notResponding,
            clientJSON("not_responding", "koko is not responding"),
            "koko: koko is not responding\n", 69
        ),
        (
            ["switch", "2", "--display", "main", "--json"], .pathTooLong("/long/koko.sock"),
            // JSONEncoder escapes a slash; any JSON reader reads it back.
            clientJSON("path_too_long", #"socket path too long: \/long\/koko.sock"#),
            "koko: socket path too long: /long/koko.sock\n", 69
        ),
        (
            ["switch", "2", "--display", "main", "--json"], .reply(mismatched),
            clientJSON("protocol_mismatch", "koko answered in protocol 2"), "koko: koko answered in protocol 2\n", 69
        ),
        (
            ["switch"], .notRunning, "",
            "koko: switch needs a workspace\n\n" + KokoCommandHelp.forArguments(["switch"]), 2
        ),
        (
            ["switch", "--json"], .notRunning, clientJSON("usage", "switch needs a workspace"),
            "koko: switch needs a workspace\n\n" + KokoCommandHelp.forArguments(["switch"]), 2
        ),
    ]

    @Test(arguments: outputs)
    func `success prints nothing, --json prints the reply, an error prints its message on stderr`(
        arguments: [String], answer: CommandTransportResult, output: String, error: String, status: Int32
    ) {
        let (outcome, _) = run(arguments, answer: answer)

        #expect(outcome.output == output)
        #expect(outcome.error == error)
        #expect(outcome.status == status)
    }

    @Test func `switch asks koko with its selectors and flags`() {
        let (_, asked) = run(
            ["switch", "Mail", "--display", "main", "--dry-run", "--if-rev", "68444:13", "--json"],
            answer: .reply(Self.switched))

        #expect(asked == [.switch(workspace: "Mail", display: "main", isDryRun: true, ifRevision: "68444:13")])
    }

    @Test func `focus-display asks koko with its display and flags`() {
        let (_, asked) = run(
            ["focus-display", "2", "--dry-run", "--if-rev", "68444:13", "--json"], answer: .reply(Self.switched))

        #expect(asked == [.focusDisplay(display: "2", isDryRun: true, ifRevision: "68444:13")])
    }

    @Test(arguments: [
        (
            AppVersion(shortVersion: "0.4.1", build: "58"),
            "koko: warning: koko 0.4.0 (57) is running, and this is koko 0.4.1 (58)\n"
        ),
        (AppVersion(shortVersion: "0.4.0", build: "57"), ""),
        (AppVersion(shortVersion: nil, build: nil), ""),
    ])
    func `a reply from another build prints a warning on stderr`(client: AppVersion, warning: String) {
        let (outcome, _) = run(["ping"], answer: .reply(pingReply), version: client)

        #expect(outcome.error == warning)
        #expect(outcome.output.hasPrefix(#"{"app":"0.4.0 (57)","ok":true"#))
        #expect(outcome.status == 0)
    }

    private let eventLogPath = "/Users/someone/Library/Application Support/dev.diegorv.koko-spaces/events.jsonl"

    /// Five records a second apart from 2026-11-27 10:15:31 UTC, the fourth in
    /// `socket`; the third and the fourth have a private part.
    private func eventLog() throws -> Data {
        let lines: [(text: String, privatePart: String?)] = [
            ("hotkey switchToNumber 3", nil), ("#12 switchToNumber 3 queued 1 effects 4", nil),
            ("announce on AW2724HF", "No workspace 4"), ("ping -> ok rev 1:2 wait 0 ms took 1 ms", "Secret Mail"),
            ("#13 sendWindow 41 to 2 queued 1 effects 1", nil),
        ]
        return try lines.enumerated().reduce(Data()) { data, entry in
            let record = EventLogRecord(
                time: Date(timeIntervalSince1970: 1_795_774_531 + Double(entry.offset)),
                category: entry.offset == 3 ? .socket : .events, level: .notice, text: entry.element.text,
                privatePart: entry.element.privatePart)
            return data + (try record.line())
        }
    }

    /// Runs `arguments` with the event log `file` as one day file, and records whether koko was asked.
    private func runLog(_ arguments: [String], file: Data?) -> (outcome: KokoCommand.Outcome, didAsk: Bool) {
        runLog(arguments, days: file.map { [EventLogDayFile(name: "events-2026-11-27.jsonl", contents: .success($0))] })
    }

    /// Runs `arguments` with the day files `days`, and records whether koko was asked.
    private func runLog(_ arguments: [String], days: [EventLogDayFile]?) -> (
        outcome: KokoCommand.Outcome, didAsk: Bool
    ) {
        var didAsk = false
        let outcome = KokoCommand.run(
            arguments: arguments, stateFilePath: path, readStateFile: { nil }, appName: appName, version: version,
            ask: { _ in
                didAsk = true
                return .notRunning
            }, eventLogPath: eventLogPath, readEventLog: { days })
        return (outcome, didAsk)
    }

    /// 2026-11-27 10:15:31.482 UTC as a day file writes it: `.482` has no
    /// exact binary form, so a truncating printer would show `.481`.
    private let numberedLine =
        #"{"category":"events","level":"notice","seq":7,"text":"hotkey switchToNumber 3","time":"2026-11-27T10:15:31.482Z"}"#
        + "\n"

    @Test func `log prints the time to the millisecond, and only --json shows seq`() {
        let text = runLog(["log"], file: Data(numberedLine.utf8)).outcome
        let json = runLog(["log", "--json"], file: Data(numberedLine.utf8)).outcome

        #expect(text.output == "2026-11-27T10:15:31.482Z events notice hotkey switchToNumber 3\n")
        #expect(json.output == numberedLine)
        #expect(text.status == 0 && json.status == 0)
    }

    @Test func `log prints a record of a category and level it does not know, and --json keeps their text`() {
        let line =
            #"{"category":"future","level":"trace","seq":3,"text":"something new","time":"2026-11-27T10:15:31.000Z"}"#
            + "\n"

        let text = runLog(["log"], file: Data(line.utf8)).outcome
        let json = runLog(["log", "--json"], file: Data(line.utf8)).outcome

        #expect(text.output == "2026-11-27T10:15:31.000Z future trace something new\n")
        #expect(text.error == "")
        #expect(json.output == line)
    }

    @Test func `log prints the readable day files, counts a torn line and names the file it cannot read`() throws {
        let first = try eventLog().prefix(while: { $0 != UInt8(ascii: "\n") })
        let torn = first + Data("\n".utf8) + Data(#"{"category":"ev"#.utf8)
        let days = [
            EventLogDayFile(name: "events-2026-11-25.jsonl", contents: .failure(ReadFailure())),
            EventLogDayFile(name: "events-2026-11-26.jsonl", contents: .success(Data(torn))),
            EventLogDayFile(name: "events-2026-11-27.jsonl", contents: .success(Data(numberedLine.utf8))),
        ]

        let (outcome, _) = runLog(["log"], days: days)

        #expect(
            outcome.output == """
                2026-11-27T10:15:31.000Z events notice hotkey switchToNumber 3
                2026-11-27T10:15:31.482Z events notice hotkey switchToNumber 3

                """)
        #expect(outcome.error.hasPrefix("koko: warning: cannot read events-2026-11-25.jsonl: "))
        #expect(outcome.error.hasSuffix("\nkoko: skipped 1 unreadable lines\n"))
        #expect(outcome.status == 0)
    }

    @Test func `log with no readable day file exits 1 with cannot_read_event_log`() {
        let days = [
            EventLogDayFile(name: "events-2026-11-26.jsonl", contents: .failure(ReadFailure())),
            EventLogDayFile(name: "events-2026-11-27.jsonl", contents: .failure(ReadFailure())),
        ]

        let (outcome, _) = runLog(["log", "--json"], days: days)

        #expect(outcome.output.hasPrefix(#"{"error":{"choices":[],"code":"cannot_read_event_log","message":"#))
        #expect(outcome.error.contains("cannot read events-2026-11-26.jsonl: "))
        #expect(outcome.error.contains("cannot read events-2026-11-27.jsonl: "))
        #expect(outcome.error.contains("koko: cannot read \(eventLogPath): "))
        #expect(outcome.status == 1)
    }

    @Test func `log --last 3 prints the last three records, oldest first, without asking koko`() throws {
        let (outcome, didAsk) = runLog(["log", "--last", "3"], file: try eventLog())

        #expect(
            outcome.output == """
                2026-11-27T10:15:33.000Z events notice announce on AW2724HF
                2026-11-27T10:15:34.000Z socket notice ping -> ok rev 1:2 wait 0 ms took 1 ms
                2026-11-27T10:15:35.000Z events notice #13 sendWindow 41 to 2 queued 1 effects 1

                """)
        #expect(outcome.error == "")
        #expect(outcome.status == 0)
        #expect(!didAsk)
    }

    @Test func `log without --last prints every record`() throws {
        let (outcome, _) = runLog(["log"], file: try eventLog())

        #expect(outcome.output.split(separator: "\n").count == 5)
        #expect(outcome.output.hasPrefix("2026-11-27T10:15:31.000Z events notice hotkey switchToNumber 3\n"))
        #expect(outcome.status == 0)
    }

    @Test func `log --category keeps one category, and --last counts within it`() throws {
        let (outcome, _) = runLog(["log", "--category", "events", "--last", "2"], file: try eventLog())

        #expect(
            outcome.output == """
                2026-11-27T10:15:33.000Z events notice announce on AW2724HF
                2026-11-27T10:15:35.000Z events notice #13 sendWindow 41 to 2 queued 1 effects 1

                """)
    }

    @Test func `log --json prints each record as one line of JSON`() throws {
        let (outcome, _) = runLog(["log", "--json", "--category", "socket"], file: try eventLog())

        #expect(
            outcome.output
                == #"{"category":"socket","level":"notice","text":"ping -> ok rev 1:2 wait 0 ms took 1 ms","time":"2026-11-27T10:15:34.000Z"}"#
                + "\n")
        #expect(outcome.status == 0)
    }

    @Test func `log --private prints each private part after a bar, and a line without one as it is`() throws {
        let (outcome, _) = runLog(["log", "--private", "--last", "3"], file: try eventLog())

        #expect(
            outcome.output == """
                2026-11-27T10:15:33.000Z events notice announce on AW2724HF | No workspace 4
                2026-11-27T10:15:34.000Z socket notice ping -> ok rev 1:2 wait 0 ms took 1 ms | Secret Mail
                2026-11-27T10:15:35.000Z events notice #13 sendWindow 41 to 2 queued 1 effects 1

                """)
        #expect(outcome.status == 0)
    }

    @Test func `log --private --category keeps one category's private parts`() throws {
        let (outcome, _) = runLog(["log", "--category", "socket", "--private"], file: try eventLog())

        #expect(
            outcome.output
                == "2026-11-27T10:15:34.000Z socket notice ping -> ok rev 1:2 wait 0 ms took 1 ms | Secret Mail\n")
    }

    @Test func `log --json without --private leaves the private key out`() throws {
        let (outcome, _) = runLog(["log", "--json", "--last", "3"], file: try eventLog())

        #expect(!outcome.output.contains("private"))
        #expect(!outcome.output.contains("No workspace 4"))
        #expect(outcome.output.split(separator: "\n").count == 3)
    }

    @Test func `log --private --json keeps the private key`() throws {
        let (outcome, _) = runLog(["log", "--private", "--json", "--category", "socket"], file: try eventLog())

        #expect(
            outcome.output
                == #"{"category":"socket","level":"notice","private":"Secret Mail","text":"ping -> ok rev 1:2 wait 0 ms took 1 ms","time":"2026-11-27T10:15:34.000Z"}"#
                + "\n")
    }

    @Test func `log with no file names it and exits 1`() {
        let (outcome, didAsk) = runLog(["log"], file: nil)

        #expect(outcome.output == "")
        #expect(outcome.error == "koko: no event log at \(eventLogPath); koko has not written one yet\n")
        #expect(outcome.status == 1)
        #expect(!didAsk)
    }

    @Test func `log --json with no file prints the client error object and exits 1`() throws {
        let (outcome, _) = runLog(["log", "--json"], file: nil)

        let message = "no event log at \(eventLogPath); koko has not written one yet"
        #expect(outcome.output.hasPrefix(#"{"error":{"choices":[],"code":"no_event_log","message":"#))
        #expect(outcome.output.hasSuffix(#"},"ok":false}"# + "\n"))
        let printed = try JSONSerialization.jsonObject(with: Data(outcome.output.utf8)) as? [String: Any]
        #expect((printed?["error"] as? [String: Any])?["message"] as? String == message)
        #expect(outcome.error == "koko: \(message)\n")
        #expect(outcome.status == 1)
    }

    @Test func `log --json with a file that cannot be read prints the client error object and exits 1`() {
        let outcome = KokoCommand.run(
            arguments: ["log", "--json"], stateFilePath: path, readStateFile: { nil }, appName: appName,
            version: version, ask: { _ in .notRunning }, eventLogPath: eventLogPath,
            readEventLog: { throw ReadFailure() })

        #expect(outcome.output.hasPrefix(#"{"error":{"choices":[],"code":"cannot_read_event_log","message":"#))
        #expect(outcome.output.hasSuffix(#"},"ok":false}"# + "\n"))
        #expect(outcome.error.hasPrefix("koko: cannot read \(eventLogPath): "))
        #expect(outcome.status == 1)
    }

    @Test func `log with a file that cannot be read names it and exits 1`() {
        var didAsk = false
        let outcome = KokoCommand.run(
            arguments: ["log"], stateFilePath: path, readStateFile: { nil }, appName: appName, version: version,
            ask: { _ in
                didAsk = true
                return .notRunning
            }, eventLogPath: eventLogPath, readEventLog: { throw ReadFailure() })

        #expect(outcome.output == "")
        #expect(outcome.error.hasPrefix("koko: cannot read \(eventLogPath): "))
        #expect(outcome.status == 1)
        #expect(!didAsk)
    }
}
