import Foundation
import KokoCore

/// The running app's end of the command socket (ADR-0013). It is not a
/// `Service`: services stop while koko is untrusted, and ping must answer
/// then too. It knows nothing about the Engine: the composition root passes
/// the handler that answers each request.
///
/// A dedicated thread does the blocking work: `accept`, the peer uid check
/// and the read of the one request line. It yields each request into one
/// ordered stream (SW-7), and a main-actor task answers them one at a time,
/// so replies keep the order of the requests, then writes the reply off the
/// main actor and closes the connection.
@MainActor
package final class LiveCommandSocketServer {
    /// The longest request line, not counting its newline.
    package nonisolated static let maxLineLength = 64 * 1024

    private let path: CommandSocketPath
    private let app: String
    private let handler: @MainActor (CommandRequest) async -> CommandReply
    private let idleTimeout: Duration
    /// Where the `socket` lines go, the requests (`CommandLogLine`) and the
    /// server's own lifecycle and failure lines: the unified log and, from
    /// the app, the event log files. A path or an error's text is private.
    private let requestLog: EventLog
    /// The write end of the pipe that wakes the listening thread; nil while
    /// the server does not listen.
    private var wakeFD: Int32?
    private var thread: Thread?
    private var task: Task<Void, Never>?
    private var continuation: AsyncStream<Connection>.Continuation?

    /// An accepted connection from koko's own user, with its decoded request line.
    /// `acceptedAt` starts the wait that the `socket` line reports.
    private struct Connection: Sendable {
        let fd: Int32
        let request: CommandRequest.Decoded
        let acceptedAt: ContinuousClock.Instant
    }

    /// `app` is the app's version text, for the `protocol_mismatch` reply the
    /// server writes itself. A client that sends no complete line within
    /// `idleTimeout` is dropped.
    package init(
        path: CommandSocketPath, app: String, handler: @escaping @MainActor (CommandRequest) async -> CommandReply,
        idleTimeout: Duration = .seconds(2), requestLog: EventLog = EventLog(.socket)
    ) {
        self.path = path
        self.app = app
        self.handler = handler
        self.idleTimeout = idleTimeout
        self.requestLog = requestLog
    }

    /// Starts listening; false, after logging why, when it does not: the path
    /// is too long, another server holds the socket, or a call failed.
    @discardableResult
    package func start() -> Bool {
        guard wakeFD == nil else { return true }
        guard !path.isTooLong else {
            requestLog.log(level: .error, "socket path too long, not listening:", private: path.path, separator: " ")
            return false
        }
        do {
            try FileManager.default.createDirectory(at: path.folder, withIntermediateDirectories: true)
        } catch {
            requestLog.log(
                level: .error, "cannot create the socket folder:", private: String(describing: error), separator: " ")
            return false
        }
        // The umask decides the mode of a new folder, and an existing one keeps
        // its own, so set it every time. It keeps others out between `bind`
        // and the socket's own `chmod`.
        guard chmod(path.folder.path, 0o700) == 0 else { return failed("chmod the socket folder") }
        guard removeStaleSocket() else { return false }
        guard let listener = bindListener() else { return false }
        var ends: [Int32] = [0, 0]
        guard pipe(&ends) == 0 else {
            close(listener)
            unlink(path.path)
            return failed("pipe")
        }
        // The thread closes the read end when it exits, early too (a failed
        // poll or listener), so `stop()` may write to a pipe with no reader:
        // without this the SIGPIPE kills koko before the windows come back.
        _ = fcntl(ends[1], F_SETNOSIGPIPE, 1)
        let (stream, continuation) = AsyncStream.makeStream(of: Connection.self)
        let thread = Thread { [idleTimeout, requestLog, wake = ends[0]] in
            Self.acceptConnections(
                on: listener, wake: wake, idleTimeout: idleTimeout, log: requestLog, continuation: continuation)
        }
        thread.name = "koko command socket"
        thread.start()
        task = Task { [handler, app, requestLog] in
            for await connection in stream {
                await Self.answer(connection, app: app, log: requestLog, handler: handler)
            }
        }
        wakeFD = ends[1]
        self.thread = thread
        self.continuation = continuation
        requestLog.log("listening")
        return true
    }

    /// Stops listening: removes the socket file, so no new client finds it,
    /// wakes the thread, which closes the listener, ends the stream and
    /// cancels the task. Does nothing when the server does not listen, so a
    /// server that found the socket held never removes it.
    package func stop() {
        guard let wakeFD else { return }
        unlink(path.path)
        var byte: UInt8 = 1
        write(wakeFD, &byte, 1)
        close(wakeFD)
        self.wakeFD = nil
        thread?.cancel()
        thread = nil
        continuation?.finish()
        continuation = nil
        task?.cancel()
        task = nil
        requestLog.log("stopped listening")
    }

    private func failed(_ call: String) -> Bool {
        let text = SocketCalls.errorText(errno)
        requestLog.log(level: .error, "cannot \(call), not listening:", private: text, separator: " ")
        return false
    }

    /// Probes a socket file already at the path: a refused connection means a
    /// file left by a crash, which is removed; an accepted one means another
    /// server owns the path, which is left alone. True when the path is free.
    private func removeStaleSocket() -> Bool {
        var info = stat()
        guard lstat(path.path, &info) == 0 else { return errno == ENOENT ? true : failed("stat the socket") }
        let probe = socket(AF_UNIX, SOCK_STREAM, 0)
        guard probe >= 0 else { return failed("open a probe socket") }
        let result = path.withAddress { connect(probe, $0, $1) }
        let code = errno
        close(probe)
        if result == 0 {
            requestLog.log(
                level: .error, "another server holds the socket, not listening:", private: path.path, separator: " ")
            return false
        }
        guard code == ECONNREFUSED else {
            errno = code
            return failed("probe the socket")
        }
        guard unlink(path.path) == 0 || errno == ENOENT else { return failed("remove the stale socket") }
        requestLog.log("removed a stale socket")
        return true
    }

    /// The bound, 0600, listening socket; nil after logging when a call fails.
    private func bindListener() -> Int32? {
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else {
            _ = failed("open the socket")
            return nil
        }
        guard path.withAddress({ bind(fd, $0, $1) }) == 0 else {
            _ = failed("bind the socket")
            close(fd)
            return nil
        }
        guard chmod(path.path, 0o600) == 0, Darwin.listen(fd, SOMAXCONN) == 0 else {
            _ = failed("chmod or listen on the socket")
            close(fd)
            unlink(path.path)
            return nil
        }
        return fd
    }

    /// The listening thread's loop. It owns `listener` and `wake` and closes
    /// both when `stop()` wakes it, so no other thread closes an fd it may be
    /// polling. Darwin's `close` does not wake a blocked `accept`, hence the poll.
    private nonisolated static func acceptConnections(
        on listener: Int32, wake: Int32, idleTimeout: Duration, log: EventLog,
        continuation: AsyncStream<Connection>.Continuation
    ) {
        defer {
            close(listener)
            close(wake)
            continuation.finish()
        }
        let serverUID = getuid()
        var watched = [
            pollfd(fd: listener, events: Int16(POLLIN), revents: 0),
            pollfd(fd: wake, events: Int16(POLLIN), revents: 0),
        ]
        while true {
            let ready = poll(&watched, 2, -1)
            if ready < 0 && errno == EINTR { continue }
            guard ready > 0 else {
                log.log(
                    level: .error, "cannot poll the socket:", private: SocketCalls.errorText(errno), separator: " ")
                return
            }
            guard watched[1].revents == 0 else { return }
            guard watched[0].revents & Int16(POLLIN) != 0 else {
                log.log(level: .error, "the listening socket failed, not listening any more")
                return
            }
            let fd = accept(listener, nil, nil)
            guard fd >= 0 else {
                let code = errno
                // The listener stays ready while accept keeps failing (EMFILE),
                // so poll returns at once: back off instead of spinning.
                if code != EINTR && code != ECONNABORTED {
                    log.log(
                        level: .error, "cannot accept a connection:", private: SocketCalls.errorText(code),
                        separator: " ")
                    usleep(100_000)
                }
                continue
            }
            let acceptedAt = ContinuousClock.now
            guard let request = admit(fd, serverUID: serverUID, idleTimeout: idleTimeout, log: log) else {
                close(fd)
                continue
            }
            if case .terminated = continuation.yield(Connection(fd: fd, request: request, acceptedAt: acceptedAt)) {
                close(fd)
                return
            }
        }
    }

    /// The decoded request line of a connection from koko's own user. Nil
    /// after logging the drop when the peer is another user, no line comes in
    /// time, the line is too long or it is not request JSON.
    private nonisolated static func admit(_ fd: Int32, serverUID: uid_t, idleTimeout: Duration, log: EventLog)
        -> CommandRequest.Decoded?
    {
        // Logs why the connection was dropped, and returns nil for the caller to return.
        func drop(_ reason: CommandLogLine.DropReason) -> CommandRequest.Decoded? {
            log.log(CommandLogLine.dropped(reason))
            return nil
        }
        var peerUID: uid_t = 0
        var peerGID: gid_t = 0
        guard getpeereid(fd, &peerUID, &peerGID) == 0 else { return drop(.unknownPeer) }
        guard CommandPeer.isAllowed(peerUID: peerUID, serverUID: serverUID) else {
            return drop(.otherUser(peerUID))
        }
        SocketCalls.setNoSigPipe(fd)
        SocketCalls.setTimeout(fd, option: SO_RCVTIMEO, idleTimeout)
        // Bounds the reply's write too, for a client that never reads.
        SocketCalls.setTimeout(fd, option: SO_SNDTIMEO, idleTimeout)
        let line: Data
        do throws(CommandLogLine.DropReason) {
            line = try readLine(fd)
        } catch {
            return drop(error)
        }
        let request = CommandRequest.decode(line: line)
        guard request != .invalid else { return drop(.badJSON) }
        return request
    }

    /// Reads up to `maxLineLength` + 1 bytes for one line. Throws why none
    /// came: the idle timeout passed, the peer closed or a read failed before
    /// a newline, or the line is longer than `maxLineLength`.
    private nonisolated static func readLine(_ fd: Int32) throws(CommandLogLine.DropReason) -> Data {
        var buffer = [UInt8](repeating: 0, count: maxLineLength + 1)
        var count = 0
        while count < buffer.count {
            let read = buffer.withUnsafeMutableBytes { bytes in
                Darwin.read(fd, bytes.baseAddress.map { $0 + count }, bytes.count - count)
            }
            if read < 0 && errno == EINTR { continue }
            if read < 0 && errno == EAGAIN { throw .timeout }
            guard read > 0 else { throw .closed }
            if let newline = buffer[count..<count + read].firstIndex(of: UInt8(ascii: "\n")) {
                return Data(buffer[..<newline])
            }
            count += read
        }
        throw .tooLong
    }

    /// Answers one request and writes its `socket` line. `admit` never passes
    /// `.invalid` on, so that case only closes.
    private static func answer(
        _ connection: Connection, app: String, log: EventLog,
        handler: @MainActor (CommandRequest) async -> CommandReply
    ) async {
        let reply: CommandReply
        switch connection.request {
        case .request(let request):
            let started = ContinuousClock.now
            reply = await handler(request)
            let line = CommandLogLine.handled(
                request, reply: reply, waited: started - connection.acceptedAt, took: ContinuousClock.now - started)
            log.log(
                level: CommandLogLine.level(for: request, reply: reply), line.publicPart, private: line.privatePart)
        case .protocolMismatch(let version):
            reply = .protocolMismatch(app: app, requestProtocol: version)
            log.log(CommandLogLine.protocolMismatch(version))
        case .invalid:
            close(connection.fd)
            return
        }
        await send(reply, to: connection.fd, log: log)
    }

    /// Encodes and writes the reply line, then closes the connection, off the
    /// main actor (SW-3, SW-45).
    @concurrent private nonisolated static func send(_ reply: CommandReply, to fd: Int32, log: EventLog) async {
        defer { close(fd) }
        do {
            let line = try reply.line()
            if !SocketCalls.writeAll(line + [UInt8(ascii: "\n")], to: fd) {
                log.log("could not write a reply:", private: SocketCalls.errorText(errno), separator: " ")
            }
        } catch {
            log.log(level: .error, "cannot encode a reply:", private: String(describing: error), separator: " ")
        }
    }
}
