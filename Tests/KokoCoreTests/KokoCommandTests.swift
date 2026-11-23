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

    @Test(arguments: [["--help"], ["-h"], ["help"], ["state", "--help"], ["state", "-h"]])
    func `help prints on standard output without reading the state file`(arguments: [String]) {
        let (outcome, didAsk, didRead) = run(arguments, answer: .notRunning, file: nil)

        #expect(outcome.status == 0)
        #expect(outcome.error == "")
        #expect(outcome.output == KokoCommand.help)
        #expect(!didRead)
        #expect(!didAsk)
    }

    @Test func `help says the data can lag the live desk`() {
        #expect(KokoCommand.help.contains("lag"))
    }

    @Test func `help says that without koko running the data is the desk as koko last saw it`() {
        #expect(KokoCommand.help.contains("When koko is not running, this is the desk as koko last saw it."))
    }

    @Test(arguments: [[], ["status"], ["state", "extra"], ["state", "--offline", "extra"], ["state", "--json"]])
    func `a usage error exits 2 with the help on standard error`(arguments: [String]) {
        let (outcome, didAsk, didRead) = run(arguments, answer: .notRunning, file: nil)

        #expect(outcome.status == 2)
        #expect(outcome.output == "")
        #expect(outcome.error.hasSuffix(KokoCommand.help))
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
        (["state", "--help"], KokoCommand.help, 0), (["state", "-h"], KokoCommand.help, 0),
        (["ping", "--help"], KokoCommand.help, 0), (["ping", "-h"], KokoCommand.help, 0),
        (["--version"], "koko 0.4.0 (57)\n", 0), ([], "", 2), (["status"], "", 2), (["state", "extra"], "", 2),
        (["state", "--offline", "extra"], "", 2), (["state", "--json"], "", 2),
        (["ping", "--json"], "", 2), (["ping", "extra"], "", 2), (["--version", "extra"], "", 2),
    ]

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
        #expect(status == 0 ? outcome.error == "" : outcome.error.hasSuffix(KokoCommand.help))
        #expect(!didRead)
        #expect(!didAsk)
    }

    @Test func `help names ping, what 69 means and --version`() {
        #expect(KokoCommand.help.contains("koko ping"))
        #expect(KokoCommand.help.contains("69"))
        #expect(KokoCommand.help.contains("koko --version"))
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
}
