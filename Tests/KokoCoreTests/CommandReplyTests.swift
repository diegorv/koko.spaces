import Foundation
import KokoCore
import Testing

struct CommandReplyTests {
    private func text(_ data: Data) -> String { String(decoding: data, as: UTF8.self) }

    @Test func `a ping reply encodes as one sorted line`() throws {
        let reply = CommandReply.ping(
            app: "0.4.0 (57)", pid: 68444, isReady: true, trust: .trusted, revision: "68444:13")

        let line = try reply.line()

        #expect(
            text(line)
                == #"{"app":"0.4.0 (57)","ok":true,"pid":68444,"protocol":1,"ready":true,"revision":"68444:13","trust":"trusted"}"#
        )
        #expect(try CommandReply.decode(line: line) == reply)
    }

    /// The read model travels as the text `encoded()` gave, so the client
    /// prints the same bytes `koko state` prints from the file.
    @Test func `a state reply carries the read model's text as it is`() throws {
        let model = "{\n  \"schemaVersion\" : 6,\n  \"source\" : \"live\"\n}"
        let reply = CommandReply(app: "0.4.0 (57)", outcome: .state(model))

        let line = try reply.line()

        #expect(!text(line).contains("\n"))
        #expect(text(line).hasPrefix(#"{"app":"0.4.0 (57)","ok":true,"protocol":1,"state":"#))
        #expect(try CommandReply.decode(line: line) == reply)
    }

    @Test(arguments: [(CommandErrorCode.shuttingDown, "shutting_down"), (.refused, "refused")])
    func `shutting down and refused are exit 4`(code: CommandErrorCode, text: String) {
        #expect(code.rawValue == text)
        #expect(code.exitStatus == 4)
    }

    @Test(arguments: [
        (AccessibilityTrust.trusted, "trusted"), (.untrusted, "untrusted"), (.revoked, "revoked"),
    ])
    func `each trust reading has its own text`(trust: AccessibilityTrust, expected: String) throws {
        let reply = CommandReply.ping(app: "0.4.0 (57)", pid: 1, isReady: false, trust: trust, revision: "1:0")

        let line = try reply.line()

        #expect(text(line).contains(#""trust":"\#(expected)""#))
        #expect(try CommandReply.decode(line: line) == reply)
    }

    @Test func `an error reply encodes with its code, message and choices`() throws {
        let reply = CommandReply(
            app: "0.4.0 (57)",
            outcome: .failure(.init(code: .protocolMismatch, message: "No workspace 7", choices: ["1", "id:9"])))

        let line = try reply.line()

        #expect(
            text(line)
                == #"{"app":"0.4.0 (57)","error":{"choices":["1","id:9"],"code":"protocol_mismatch","message":"No workspace 7"},"ok":false,"protocol":1}"#
        )
        #expect(try CommandReply.decode(line: line) == reply)
    }

    @Test func `the server's protocol mismatch reply names both protocols`() throws {
        let reply = CommandReply.protocolMismatch(app: "0.4.0 (57)", requestProtocol: 2)

        #expect(reply.protocolVersion == 1)
        #expect(
            reply.outcome
                == .failure(
                    .init(
                        code: .protocolMismatch, message: "koko speaks protocol 1, and this request used protocol 2",
                        choices: [])))
    }

    @Test func `a reply in another protocol decodes as a protocol mismatch, whatever its other keys`() throws {
        let line = Data(#"{"app":"0.5.0 (60)","protocol":2,"shape":"new"}"#.utf8)

        let reply = try CommandReply.decode(line: line)

        #expect(reply.app == "0.5.0 (60)")
        #expect(reply.protocolVersion == 2)
        #expect(
            reply.outcome
                == .failure(
                    .init(
                        code: .protocolMismatch,
                        message: "koko answered in protocol 2, and this client speaks protocol 1", choices: [])))
    }
}
