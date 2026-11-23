import Foundation
import KokoCore
import Testing

struct CommandRequestTests {
    @Test func `ping encodes as one sorted line with the protocol`() throws {
        let line = try CommandRequest.ping.line()

        #expect(String(decoding: line, as: UTF8.self) == #"{"command":"ping","protocol":1}"#)
        #expect(CommandRequest.decode(line: line) == .request(.ping))
    }

    @Test func `state encodes as one sorted line with the protocol`() throws {
        let line = try CommandRequest.state.line()

        #expect(String(decoding: line, as: UTF8.self) == #"{"command":"state","protocol":1}"#)
        #expect(CommandRequest.decode(line: line) == .request(.state))
    }

    @Test(arguments: [
        (#"{"command":"ping","protocol":2}"#, 2),
        (#"{"command":"warp","protocol":7,"extra":[1]}"#, 7),
    ])
    func `another protocol is a mismatch even when the rest does not decode`(line: String, version: Int) {
        #expect(CommandRequest.decode(line: Data(line.utf8)) == .protocolMismatch(version))
    }

    @Test(arguments: [
        "not json", #"{"command":"ping"}"#, #"{"command":"warp","protocol":1}"#, #"{"protocol":"1"}"#, "",
    ])
    func `a line that is not request JSON is invalid`(line: String) {
        #expect(CommandRequest.decode(line: Data(line.utf8)) == .invalid)
    }
}
