import Foundation
import KokoCore
import KokoPlatform
import Testing

/// The real socket on a short temporary path of its own, removed after each
/// test. Every wait has a deadline (the client's, or a `poll`'s), never a
/// fixed sleep. The stub handler answers every request with one ping reply.
@MainActor
struct LiveCommandSocketTests {
    private static let app = "0.4.0 (57)"
    private static let pingReply = CommandReply.ping(
        app: app, pid: 68444, isReady: true, trust: .trusted, revision: "68444:13")

    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "k-\(UUID().uuidString.prefix(8))", directoryHint: .isDirectory)
    private var path: CommandSocketPath { CommandSocketPath(folder: folder) }

    private func removeFolder() {
        try? FileManager.default.removeItem(at: folder)
    }

    private func server(idleTimeout: Duration = .seconds(2)) -> LiveCommandSocketServer {
        LiveCommandSocketServer(
            path: path, app: Self.app, handler: { _ in Self.pingReply }, idleTimeout: idleTimeout)
    }

    /// Runs `body`, which blocks, on a thread of its own (SW-3). The
    /// cooperative pool has about one thread per core and the server writes
    /// its replies there, so clients blocked on pool threads can starve the
    /// server they wait for.
    private static func onOwnThread<Result: Sendable>(_ body: @escaping @Sendable () -> Result) async -> Result {
        await withCheckedContinuation { continuation in
            Thread { continuation.resume(returning: body()) }.start()
        }
    }

    /// The client blocks until the reply or its timeout, so it runs on its own thread.
    private static func ask(
        _ path: CommandSocketPath, request: CommandRequest = .ping, line: Data? = nil,
        timeout: Duration = .seconds(5)
    ) async -> CommandTransportResult {
        await onOwnThread {
            let client = LiveCommandSocketClient(path: path, timeout: timeout)
            guard let line else { return client.send(request) }
            return client.send(line: line)
        }
    }

    /// A socket bound at `path` in a folder it creates; the caller listens on it or closes it.
    private static func boundSocket(at path: CommandSocketPath) throws -> Int32 {
        try FileManager.default.createDirectory(at: path.folder, withIntermediateDirectories: true)
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        try #require(fd >= 0)
        try #require(path.withAddress { bind(fd, $0, $1) } == 0)
        return fd
    }

    /// A connection to `path` that sends nothing.
    private static func idleConnection(to path: CommandSocketPath) throws -> Int32 {
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        try #require(fd >= 0)
        try #require(path.withAddress { connect(fd, $0, $1) } == 0)
        return fd
    }

    private static func mode(of url: URL) throws -> mode_t {
        var info = stat()
        try #require(lstat(url.path, &info) == 0)
        return info.st_mode
    }

    @Test func `a client gets the server's reply`() async {
        defer { removeFolder() }
        let server = server()
        defer { server.stop() }

        #expect(server.start())

        #expect(await Self.ask(path) == .reply(Self.pingReply))
    }

    @Test func `more simultaneous clients than cores all get the reply`() async {
        defer { removeFolder() }
        let server = server()
        defer { server.stop() }
        #expect(server.start())
        let path = path
        let clients = 3 * ProcessInfo.processInfo.activeProcessorCount

        let answered = await withTaskGroup(of: CommandTransportResult.self) { group in
            for _ in 0..<clients {
                group.addTask { await Self.ask(path, timeout: .seconds(2)) }
            }
            var answered = 0
            for await result in group where result == .reply(Self.pingReply) { answered += 1 }
            return answered
        }

        #expect(answered == clients, "\(answered) of \(clients) clients answered")
    }

    @Test(arguments: [false, true])
    func `the socket is 0600 in a 0700 folder`(folderExisted: Bool) async throws {
        defer { removeFolder() }
        if folderExisted {
            try FileManager.default.createDirectory(
                at: path.folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o755])
            #expect(try Self.mode(of: path.folder) & 0o777 == 0o755)
        }
        let server = server()
        defer { server.stop() }

        #expect(server.start())

        #expect(try Self.mode(of: path.folder) & 0o777 == 0o700)
        #expect(try Self.mode(of: path.url) & S_IFMT == S_IFSOCK)
        #expect(try Self.mode(of: path.url) & 0o777 == 0o600)
    }

    @Test func `a stale socket file is replaced`() async throws {
        defer { removeFolder() }
        close(try Self.boundSocket(at: path))
        #expect(FileManager.default.fileExists(atPath: path.path))
        let server = server()
        defer { server.stop() }

        #expect(server.start())

        #expect(await Self.ask(path) == .reply(Self.pingReply))
    }

    @Test func `a socket another server holds is not taken`() async {
        defer { removeFolder() }
        let first = server()
        defer { first.stop() }
        #expect(first.start())
        let second = LiveCommandSocketServer(
            path: path, app: "9.9.9 (99)",
            handler: { _ in .ping(app: "9.9.9 (99)", pid: 1, isReady: false, trust: .revoked, revision: "1:0") })

        #expect(!second.start())
        second.stop()

        #expect(FileManager.default.fileExists(atPath: path.path))
        #expect(await Self.ask(path) == .reply(Self.pingReply))
    }

    @Test func `no server gives not running`() async throws {
        defer { removeFolder() }
        #expect(await Self.ask(path) == .notRunning)

        close(try Self.boundSocket(at: path))

        #expect(await Self.ask(path) == .notRunning)
    }

    @Test func `a server that never replies gives not responding within the timeout`() async throws {
        defer { removeFolder() }
        let fd = try Self.boundSocket(at: path)
        defer { close(fd) }
        try #require(listen(fd, 4) == 0)
        let clock = ContinuousClock()
        let start = clock.now

        let result = await Self.ask(path, timeout: .milliseconds(300))

        let elapsed = clock.now - start
        #expect(result == .notResponding)
        #expect(elapsed >= .milliseconds(300))
        #expect(elapsed < .seconds(2))
    }

    @Test func `a request line over 64 KiB is closed without a reply`() async throws {
        defer { removeFolder() }
        let server = server()
        defer { server.stop() }
        #expect(server.start())
        var longest = try CommandRequest.ping.line()
        longest.append(Data(repeating: UInt8(ascii: " "), count: 64 * 1024 - longest.count))

        // A valid request one byte past the cap, so only the cap closes it.
        let tooLong = longest + Data(" ".utf8)

        #expect(await Self.ask(path, line: tooLong) == .notResponding)
        #expect(await Self.ask(path, line: longest) == .reply(Self.pingReply))
    }

    @Test func `a request with another protocol gets protocol_mismatch`() async {
        defer { removeFolder() }
        let server = server()
        defer { server.stop() }
        #expect(server.start())

        let result = await Self.ask(path, line: Data(#"{"command":"warp","protocol":2}"#.utf8))

        #expect(result == .reply(.protocolMismatch(app: Self.app, requestProtocol: 2)))
    }

    @Test func `a request with names keeps its public part as text and its names in the private field`()
        async throws
    {
        defer { removeFolder() }
        let file = EventLogFile(folder: folder)
        let reply = CommandReply(
            app: Self.app,
            outcome: .failure(
                CommandReply.Failure(code: .noSuchWorkspace, message: "no workspace Secret Mail", choices: []),
                revision: "812:58"))
        let server = LiveCommandSocketServer(
            path: path, app: Self.app, handler: { _ in reply }, requestLog: EventLog(.socket, file: file))
        defer { server.stop() }
        #expect(server.start())

        let result = await Self.ask(
            path, request: .rename(workspace: "Secret Mail", name: "Private Inbox", isDryRun: false, ifRevision: nil))
        await file.finish()

        #expect(result == .reply(reply))
        let data = try #require(try EventLogFile.read(folder: folder))
        let records = EventLogRecord.records(in: data)
        #expect(records.map(\.category) == [.socket, .socket])
        #expect(records.first?.text == "listening")
        let request = try #require(records.last)
        #expect(request.text.hasPrefix("rename -> no_such_workspace rev 812:58 wait "))
        #expect(!request.text.contains("Secret") && !request.text.contains("Private"))
        #expect(request.privatePart?.contains("Secret Mail") == true)
        #expect(request.privatePart?.contains("Private Inbox") == true)
    }

    @Test func `a socket path too long writes its error line to the event log file, the path private`() async throws {
        defer { removeFolder() }
        let file = EventLogFile(folder: folder)
        let long = CommandSocketPath(folder: folder.appending(path: String(repeating: "x", count: 120)))
        let server = LiveCommandSocketServer(
            path: long, app: Self.app, handler: { _ in Self.pingReply }, requestLog: EventLog(.socket, file: file))

        #expect(!server.start())
        await file.finish()

        let records = EventLogRecord.records(in: try #require(try EventLogFile.read(folder: folder)))
        #expect(records.map(\.text) == ["socket path too long, not listening:"])
        #expect(records.map(\.level) == [.error])
        #expect(records.map(\.privatePart) == [long.path])
    }

    @Test func `a line that is not request JSON is closed without a reply`() async {
        defer { removeFolder() }
        let server = server()
        defer { server.stop() }
        #expect(server.start())

        #expect(await Self.ask(path, line: Data("not json".utf8)) == .notResponding)
        #expect(await Self.ask(path) == .reply(Self.pingReply))
    }

    @Test func `a client that sends nothing is dropped and the next client is answered`() async throws {
        defer { removeFolder() }
        let server = server(idleTimeout: .milliseconds(200))
        defer { server.stop() }
        #expect(server.start())
        let idle = try Self.idleConnection(to: path)
        defer { close(idle) }

        #expect(await Self.ask(path) == .reply(Self.pingReply))

        var waiting = pollfd(fd: idle, events: Int16(POLLIN), revents: 0)
        #expect(poll(&waiting, 1, 5000) == 1)
        var byte: UInt8 = 0
        #expect(read(idle, &byte, 1) == 0)
    }

    @Test func `stop removes the socket file`() async {
        defer { removeFolder() }
        let server = server()
        #expect(server.start())
        #expect(FileManager.default.fileExists(atPath: path.path))

        server.stop()

        #expect(!FileManager.default.fileExists(atPath: path.path))
        #expect(await Self.ask(path) == .notRunning)
    }

    @Test func `a path longer than 103 bytes is neither listened on nor connected to`() async {
        let long = CommandSocketPath(folder: folder.appending(path: String(repeating: "a", count: 100)))
        let server = LiveCommandSocketServer(path: long, app: Self.app, handler: { _ in Self.pingReply })

        #expect(!server.start())

        #expect(!FileManager.default.fileExists(atPath: folder.path))
        #expect(await Self.ask(long) == .pathTooLong(long.path))
    }

    /// `koko state` through the real client, which blocks, so on its own thread.
    private static func runState(_ path: CommandSocketPath) async -> KokoCommand.Outcome {
        await onOwnThread {
            let client = LiveCommandSocketClient(path: path)
            return KokoCommand.run(
                arguments: ["state"], stateFilePath: "/nowhere/state.json", readStateFile: { nil },
                appName: { _ in nil }, version: AppVersion(shortVersion: "0.4.0", build: "57"),
                ask: { client.send($0) })
        }
    }

    @Test func `state over the socket returns the engine's read model`() async throws {
        defer { removeFolder() }
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: [OwnerDisplays.arrangementA[0]]),
            windowSystem: FakeWindowSystem(apps: []), runtimeStateFile: FakeRuntimeStateFile(log: CallLog()),
            bootSession: BootSessionID(rawValue: 1), trustSource: FakeTrustSource(initial: true),
            nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [], hud: FakeHUD(),
            scheduler: FakeScheduler(), pid: 68_444)
        engine.start()
        defer { engine.finish() }
        await engine.launching?.value
        let server = LiveCommandSocketServer(path: path, app: Self.app) { await engine.reply(to: $0, app: Self.app) }
        defer { server.stop() }
        #expect(server.start())

        let outcome = await Self.runState(path)

        let model = try #require(await engine.readModel())
        #expect(model.ready)
        let expected = String(decoding: try model.encoded(), as: UTF8.self) + "\n"
        #expect(outcome.output == expected)
        #expect(outcome.output.contains(#""source" : "live""#))
        #expect(outcome.error == "")
        #expect(outcome.status == 0)
    }

    /// `koko <arguments>` through the real client, which blocks, so on its own thread.
    private static func runKoko(_ arguments: [String], _ path: CommandSocketPath) async -> KokoCommand.Outcome {
        await onOwnThread {
            let client = LiveCommandSocketClient(path: path)
            return KokoCommand.run(
                arguments: arguments, stateFilePath: "/nowhere/state.json", readStateFile: { nil },
                appName: { _ in nil }, version: AppVersion(shortVersion: "0.4.0", build: "57"),
                ask: { client.send($0) })
        }
    }

    @Test func `koko switch over the socket switches the desk and the windows get their restores`() async throws {
        defer { removeFolder() }
        let frame11 = Frame(x: 40, y: 60, width: 800, height: 500)
        let frame12 = Frame(x: 600, y: 200, width: 600, height: 400)
        let terminal = ObservedApp(
            bundleID: BundleID(rawValue: "com.apple.Terminal"), pid: 501, processStart: 5_010,
            activationPolicy: .regular, isKoko: false,
            answer: .answered([
                WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 11, frame: frame11),
                WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 12, frame: frame12),
            ]))
        let windowSystem = FakeWindowSystem(apps: [terminal])
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: OwnerDisplays.arrangementA), windowSystem: windowSystem,
            runtimeStateFile: FakeRuntimeStateFile(log: CallLog()), bootSession: BootSessionID(rawValue: 1),
            trustSource: FakeTrustSource(initial: true), nativeTilingDetector: FakeNativeTilingDetector(initial: false),
            services: [], hud: FakeHUD(), scheduler: FakeScheduler(), pid: 68_444)
        engine.start()
        defer { engine.finish() }
        await engine.launching?.value
        engine.send(.newWorkspace)
        engine.send(.switchToNumber(1, display: nil))
        #expect(await engine.read { $1 } == "68444:3")
        await engine.waitForEffects()
        let server = LiveCommandSocketServer(path: path, app: Self.app) { await engine.reply(to: $0, app: Self.app) }
        defer { server.stop() }
        #expect(server.start())
        let macBook = OwnerDisplays.macBookID.key

        let away = await Self.runKoko(["switch", "3", "--display", "focused", "--json"], path)
        await engine.waitForEffects()
        let start = windowSystem.calls.count
        let back = await Self.runKoko(["switch", "1", "--display", macBook], path)
        await engine.waitForEffects()

        #expect(
            away.output
                == #"{"acted":{"workspace":{"id":3,"name":"Workspace 3","number":3}},"app":"0.4.0 (57)","changed":true,"#
                + #""display":"\#(macBook)","dryRun":false,"ended":[],"focusOnly":false,"#
                + #""messages":[],"ok":true,"protocol":1,"revision":"68444:4","workspace":null}"# + "\n")
        #expect((away.error, away.status) == ("", 0))
        #expect((back.output, back.error, back.status) == ("", "", 0))
        #expect(engine.state.desk.shown[OwnerDisplays.macBookID] == WorkspaceID(rawValue: 1))
        let restored = windowSystem.calls[start...].compactMap { call -> UInt32? in
            if case .restore(let binding, _) = call { binding.windowID } else { nil }
        }
        #expect(Set(restored) == [11, 12])
    }
}
