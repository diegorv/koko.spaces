import Foundation
import KokoCore
import Testing

struct KokoCommandTests {
    private struct ReadFailure: Error {}

    private let path = "/Users/someone/Library/Application Support/dev.diegorv.koko-spaces/state.json"

    private func appName(_ bundleID: BundleID) -> String? {
        bundleID.rawValue == "com.apple.Terminal" ? "Terminal" : nil
    }

    private func run(_ arguments: [String], file: Data?) -> KokoCommand.Outcome {
        KokoCommand.run(arguments: arguments, stateFilePath: path, readStateFile: { file }, appName: appName)
    }

    @Test func `koko state prints the read model of the state file, decoded with the runtime state's codec`() throws {
        let state = Fixtures.launchedState(apps: [
            Fixtures.app(
                pid: 501, bundleID: "com.apple.Terminal",
                windows: [Fixtures.window(11, Frame(x: 40, y: 60, width: 800, height: 500), title: "~")])
        ])
        expectInvariantsHold(state)
        let file = try RuntimeStateCodec.encode(state)

        let outcome = run(["state"], file: file)

        let expected = try ReadModel(state: RuntimeStateCodec.decode(file), appName: appName).encoded()
        #expect(outcome.status == 0)
        #expect(outcome.error == "")
        #expect(outcome.output == String(decoding: expected, as: UTF8.self) + "\n")
        #expect(outcome.output.contains(#""title" : "~""#))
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
            arguments: ["state"], stateFilePath: path, readStateFile: { throw ReadFailure() }, appName: appName)

        #expect(outcome.status == 1)
        #expect(outcome.output == "")
        #expect(outcome.error.hasPrefix("koko: cannot read \(path): "))
    }

    @Test(arguments: [["--help"], ["-h"], ["help"], ["state", "--help"], ["state", "-h"]])
    func `help prints on standard output without reading the state file`(arguments: [String]) {
        var didRead = false

        let outcome = KokoCommand.run(
            arguments: arguments, stateFilePath: path,
            readStateFile: {
                didRead = true
                return nil
            }, appName: appName)

        #expect(outcome.status == 0)
        #expect(outcome.error == "")
        #expect(outcome.output == KokoCommand.help)
        #expect(!didRead)
    }

    @Test func `help says the data can lag the live desk`() {
        #expect(KokoCommand.help.contains("lag"))
    }

    @Test func `help says that without koko running the data is the desk as koko last saw it`() {
        #expect(KokoCommand.help.contains("When koko is not running, this is the desk as koko last saw it."))
    }

    @Test(arguments: [[], ["status"], ["state", "extra"]])
    func `a usage error exits 2 with the help on standard error`(arguments: [String]) {
        let outcome = run(arguments, file: nil)

        #expect(outcome.status == 2)
        #expect(outcome.output == "")
        #expect(outcome.error.hasSuffix(KokoCommand.help))
    }
}
