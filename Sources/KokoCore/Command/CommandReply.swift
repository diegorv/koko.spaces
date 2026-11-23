import Foundation

/// The running app's one-line answer to a request. The client decodes it
/// and prints it again, so it is `Codable` both ways. A success and an
/// error share only `app`, `ok` and `protocol`: neither writes the other's
/// keys, and nothing is written as `null`.
package struct CommandReply: Equatable, Sendable {
    /// The app's version and build, as `AppVersion.wireText` gives them.
    package let app: String
    /// The protocol the reply is written in.
    package let protocolVersion: Int
    package let outcome: Outcome

    package enum Outcome: Equatable, Sendable {
        /// `koko ping`'s answer.
        case ping(Ping)
        /// A refused or failed request: `ok` is false.
        case failure(Failure)
    }

    package struct Ping: Equatable, Sendable {
        /// The app's process id.
        package let pid: Int32
        /// `state.isLaunched`: the first `launched` event gave koko its workspaces.
        package let isReady: Bool
        package let trust: AccessibilityTrust

        package init(pid: Int32, isReady: Bool, trust: AccessibilityTrust) {
            self.pid = pid
            self.isReady = isReady
            self.trust = trust
        }
    }

    /// The `error` object: `{"choices":[…],"code":"…","message":"…"}`.
    package struct Failure: Equatable, Sendable, Codable {
        package let code: CommandErrorCode
        /// One line for a person; the client prints it as `koko: <message>`.
        package let message: String
        /// The valid values when the request named one that does not exist.
        package let choices: [String]

        package init(code: CommandErrorCode, message: String, choices: [String]) {
            self.code = code
            self.message = message
            self.choices = choices
        }
    }

    package init(app: String, protocolVersion: Int = CommandProtocol.version, outcome: Outcome) {
        self.app = app
        self.protocolVersion = protocolVersion
        self.outcome = outcome
    }

    package static func ping(app: String, pid: Int32, isReady: Bool, trust: AccessibilityTrust) -> CommandReply {
        CommandReply(app: app, outcome: .ping(Ping(pid: pid, isReady: isReady, trust: trust)))
    }

    /// The server's answer to a request in `requestProtocol`.
    package static func protocolMismatch(app: String, requestProtocol: Int) -> CommandReply {
        let message =
            "koko speaks protocol \(CommandProtocol.version), and this request used protocol \(requestProtocol)"
        let failure = Failure(code: .protocolMismatch, message: message, choices: [])
        return CommandReply(app: app, outcome: .failure(failure))
    }

    /// The reply as one line, without its newline.
    package func line() throws -> Data { try CommandProtocol.encode(self) }

    package static func decode(line: Data) throws -> CommandReply {
        try JSONDecoder().decode(CommandReply.self, from: line)
    }
}

extension CommandReply: Codable {
    private enum CodingKeys: String, CodingKey {
        case app, error, ok, pid, ready, trust
        case protocolVersion = "protocol"
    }

    private enum Trust: String, Codable {
        case trusted, untrusted, revoked

        init(_ trust: AccessibilityTrust) {
            switch trust {
            case .trusted: self = .trusted
            case .untrusted: self = .untrusted
            case .revoked: self = .revoked
            }
        }

        var reading: AccessibilityTrust {
            switch self {
            case .trusted: .trusted
            case .untrusted: .untrusted
            case .revoked: .revoked
            }
        }
    }

    /// Decodes `protocol` first: a reply in another protocol becomes a
    /// `protocol_mismatch` failure whatever else it holds, since its shape
    /// may be one this client does not know.
    package init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let version = try container.decode(Int.self, forKey: .protocolVersion)
        guard version == CommandProtocol.version else {
            let message =
                "koko answered in protocol \(version), and this client speaks protocol \(CommandProtocol.version)"
            self.init(
                app: (try? container.decode(String.self, forKey: .app)) ?? "", protocolVersion: version,
                outcome: .failure(Failure(code: .protocolMismatch, message: message, choices: [])))
            return
        }
        let app = try container.decode(String.self, forKey: .app)
        let outcome: Outcome
        if try container.decode(Bool.self, forKey: .ok) {
            outcome = .ping(
                Ping(
                    pid: try container.decode(Int32.self, forKey: .pid),
                    isReady: try container.decode(Bool.self, forKey: .ready),
                    trust: try container.decode(Trust.self, forKey: .trust).reading))
        } else {
            outcome = .failure(try container.decode(Failure.self, forKey: .error))
        }
        self.init(app: app, protocolVersion: version, outcome: outcome)
    }

    package func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(app, forKey: .app)
        try container.encode(protocolVersion, forKey: .protocolVersion)
        switch outcome {
        case .ping(let ping):
            try container.encode(true, forKey: .ok)
            try container.encode(ping.pid, forKey: .pid)
            try container.encode(ping.isReady, forKey: .ready)
            try container.encode(Trust(ping.trust), forKey: .trust)
        case .failure(let failure):
            try container.encode(false, forKey: .ok)
            try container.encode(failure, forKey: .error)
        }
    }
}
