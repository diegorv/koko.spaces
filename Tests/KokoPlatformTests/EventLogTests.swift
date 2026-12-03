import Foundation
import KokoCore
import KokoPlatform
import Testing

/// What a category's log writes to the day files, read back from a real file
/// in a temporary folder of its own.
struct EventLogTests {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "koko-event-log-\(UUID().uuidString)", directoryHint: .isDirectory)

    private func removeFolder() {
        try? FileManager.default.removeItem(at: folder)
    }

    private func written(by file: EventLogFile) async throws -> [EventLogRecord] {
        await file.finish()
        let data = try EventLogFile.read(folder: folder) ?? Data()
        return EventLogRecord.records(in: data)
    }

    @Test func `a HUD line and a socket line with names keep their public text and their private part apart`()
        async throws
    {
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
        #expect(records.map(\.privatePart) == ["Workspace 2 / Secret Mail", request.privatePart])
        #expect(records.allSatisfy { !$0.text.contains("Secret") && !$0.text.contains("Private") })
    }

    @Test func `a log made for another category writes to the same file`() async throws {
        defer { removeFolder() }
        let file = EventLogFile(folder: folder)
        let events = EventLog(.events, file: file)
        let effects = events.with(.effects)

        events.log("hotkey switchToNumber 3")
        effects.log(level: .error, "effect not carried out: restore of window 7 (unknown app)")

        let records = try await written(by: file)
        #expect(effects.category == .effects)
        #expect(records.map(\.category) == [.events, .effects])
        #expect(records.map(\.level) == [.notice, .error])
    }

    @Test func `an error line keeps its type and code public and the error's text private`() async throws {
        defer { removeFolder() }
        let file = EventLogFile(folder: folder)
        EventLog(.runtimeState, file: file).logError("runtime state not written", WriteFailure())

        let records = try await written(by: file)
        #expect(records.map(\.text) == ["runtime state not written: WriteFailure 1"])
        #expect(records.map(\.level) == [.error])
        #expect(records.map(\.privatePart) == ["cannot write /Users/someone/state.json"])
    }

    /// An error whose description holds a path.
    private struct WriteFailure: Error, CustomStringConvertible {
        var description: String { "cannot write /Users/someone/state.json" }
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
