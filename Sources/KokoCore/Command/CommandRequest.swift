import Foundation

/// What the `koko` binary asks the running app, one request per connection.
package enum CommandRequest: Equatable, Sendable {
    /// Whether koko is running and answering; it needs no trust and no launch.
    case ping
    /// The live read model; it needs no trust and no launch either.
    case state

    /// What the server makes of one request line.
    package enum Decoded: Equatable, Sendable {
        case request(CommandRequest)
        /// The line names another protocol; the rest need not decode.
        case protocolMismatch(Int)
        /// Not request JSON: the server closes the connection without a reply.
        case invalid
    }

    /// The request as one line, without its newline: `{"command":"ping","protocol":1}`.
    package func line() throws -> Data { try CommandProtocol.encode(self) }

    /// Decodes `protocol` first, so a request in another protocol gets the
    /// `protocol_mismatch` reply even when nothing else in it decodes.
    package static func decode(line: Data) -> Decoded {
        let decoder = JSONDecoder()
        guard let header = try? decoder.decode(Header.self, from: line) else { return .invalid }
        guard header.protocolVersion == CommandProtocol.version else {
            return .protocolMismatch(header.protocolVersion)
        }
        guard let request = try? decoder.decode(CommandRequest.self, from: line) else { return .invalid }
        return .request(request)
    }

    private struct Header: Decodable {
        let protocolVersion: Int

        private enum CodingKeys: String, CodingKey {
            case protocolVersion = "protocol"
        }
    }
}

extension CommandRequest: Codable {
    private enum CodingKeys: String, CodingKey {
        case command
        case protocolVersion = "protocol"
    }

    private enum Command: String, Codable {
        case ping, state
    }

    package init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(Command.self, forKey: .command) {
        case .ping: self = .ping
        case .state: self = .state
        }
    }

    package func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .ping: try container.encode(Command.ping, forKey: .command)
        case .state: try container.encode(Command.state, forKey: .command)
        }
        try container.encode(CommandProtocol.version, forKey: .protocolVersion)
    }
}
