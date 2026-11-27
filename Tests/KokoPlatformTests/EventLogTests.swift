import Foundation
import KokoCore
import KokoPlatform
import Testing

/// What a category's log writes to `events.jsonl`, read back from a real file
/// in a temporary folder of its own.
struct EventLogTests {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "koko-event-log-\(UUID().uuidString)", directoryHint: .isDirectory)

    private func removeFolder() {
        try? FileManager.default.removeItem(at: folder)
    }

    private func written(by file: EventLogFile) async throws -> [EventLogRecord] {
        await file.finish()
        let data = try EventLogFile.read(at: folder.appending(path: "events.jsonl")) ?? Data()
        return EventLogRecord.records(in: data)
    }

    @Test func `a HUD line and a socket line with names write only their public text`() async throws {
        defer { removeFolder() }
        let file = EventLogFile(folder: folder)
        let events = EventLog(.events, file: file)
        let socket = EventLog(.socket, file: file)
        let hud = EventLogLine.announced(on: "AW2724HF")
        let request = CommandLogLine.handled(
            .rename(workspace: "Secret Mail", name: "Private Inbox", isDryRun: false, ifRevision: nil),
            reply: CommandReply(
                app: "1.0",
                outcome: .failure(
                    CommandReply.Failure(code: .noSuchWorkspace, message: "no workspace Secret Mail", choices: []),
                    revision: "812:58")),
            waited: .zero, took: .milliseconds(2))

        events.log(hud, private: EventLogLine.oneLine("Workspace 2\nSecret Mail"), separator: ": ")
        socket.log(request.publicPart, private: request.privatePart)

        let records = try await written(by: file)
        #expect(records.map(\.text) == [hud, request.publicPart])
        #expect(records.map(\.category) == [.events, .socket])
        #expect(records.map(\.level) == [.notice, .notice])
        let data = try #require(try EventLogFile.read(at: folder.appending(path: "events.jsonl")))
        #expect(!String(decoding: data, as: UTF8.self).contains("Secret"))
        #expect(!String(decoding: data, as: UTF8.self).contains("Private"))
    }

    @Test func `only notice and the levels above it are written`() async throws {
        defer { removeFolder() }
        let file = EventLogFile(folder: folder)
        let events = EventLog(.events, file: file)

        events.log(level: .debug, "#1 pointer queued 1 effects 0")
        events.log(level: .info, "#2 activated queued 1 effects 0")
        events.log(level: .default, "#3 switchToNumber 2 queued 1 effects 3")
        events.log(level: .error, "#4 error")
        events.log(level: .fault, "#5 fault")

        let records = try await written(by: file)
        #expect(records.map(\.text) == ["#3 switchToNumber 2 queued 1 effects 3", "#4 error", "#5 fault"])
        #expect(records.map(\.level) == [.notice, .error, .fault])
    }
}
