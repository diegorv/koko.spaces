import Foundation
import KokoCore

/// The `koko` binary's end of the command socket: one request line out, one
/// reply line back, then close. Synchronous, because `KokoCLI.main` is.
package struct LiveCommandSocketClient: Sendable {
    package let path: CommandSocketPath
    /// How long after the connect a complete reply line may take.
    package let timeout: Duration

    package init(path: CommandSocketPath, timeout: Duration = .seconds(5)) {
        self.path = path
        self.timeout = timeout
    }

    package func send(_ request: CommandRequest) -> CommandTransportResult {
        guard let line = try? request.line() else { return .notResponding }
        return send(line: line)
    }

    /// Sends `line` as it is, with a newline after it; the tests send lines
    /// no `CommandRequest` encodes to.
    package func send(line: Data) -> CommandTransportResult {
        guard !path.isTooLong else { return .pathTooLong(path.path) }
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { return .notResponding }
        defer { close(fd) }
        SocketCalls.setNoSigPipe(fd)
        // ENOENT and ECONNREFUSED are the usual failures; any failure to
        // connect means there is no koko to answer.
        guard path.withAddress({ connect(fd, $0, $1) }) == 0 else { return .notRunning }
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        SocketCalls.setTimeout(fd, option: SO_SNDTIMEO, timeout)
        // A server that closes while the line is still going out resets the
        // connection, so a failed write means no answer, not no koko.
        guard SocketCalls.writeAll(line + [UInt8(ascii: "\n")], to: fd) else { return .notResponding }
        var reply = Data()
        var chunk = [UInt8](repeating: 0, count: 4096)
        while true {
            let remaining = deadline - clock.now
            guard remaining > .zero else { return .notResponding }
            var waiting = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
            let ready = poll(&waiting, 1, Self.milliseconds(remaining))
            if ready < 0 && errno == EINTR { continue }
            guard ready > 0 else { return .notResponding }
            let count = read(fd, &chunk, chunk.count)
            if count < 0 && errno == EINTR { continue }
            guard count > 0 else { return .notResponding }
            guard let newline = chunk[..<count].firstIndex(of: UInt8(ascii: "\n")) else {
                reply.append(contentsOf: chunk[..<count])
                continue
            }
            reply.append(contentsOf: chunk[..<newline])
            guard let decoded = try? CommandReply.decode(line: reply) else { return .notResponding }
            return .reply(decoded)
        }
    }

    /// `remaining` for `poll`, rounded up so a wait never ends early.
    private static func milliseconds(_ remaining: Duration) -> Int32 {
        let (seconds, attoseconds) = remaining.components
        let total = seconds * 1000 + (attoseconds + 999_999_999_999_999) / 1_000_000_000_000_000
        return Int32(clamping: total)
    }
}
