import Foundation
import KokoCore
import KokoPlatform
import Testing

/// The live file on a real disk, in a temporary folder of its own.
struct EventLogFileTests {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "koko-event-log-\(UUID().uuidString)", directoryHint: .isDirectory)
        .appending(path: "dev.diegorv.koko-spaces", directoryHint: .isDirectory)

    private func removeFolder() {
        try? FileManager.default.removeItem(at: folder.deletingLastPathComponent())
    }

    private func record(_ index: Int) -> EventLogRecord {
        EventLogRecord(
            time: Date(timeIntervalSince1970: 1_795_774_530 + Double(index)), category: .events, level: .notice,
            text: "#\(index) switchToNumber 3 queued 1 effects 4")
    }

    private func mode(_ url: URL) throws -> Int {
        try #require(FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? Int)
    }

    @Test func `the file is events.jsonl in the folder named after the bundle id in Application Support`() {
        let url = EventLogFile.url(bundleID: "dev.diegorv.koko-spaces")

        #expect(url == URL.applicationSupportDirectory.appending(path: "dev.diegorv.koko-spaces/events.jsonl"))
        #expect(EventLogFile.rotatedURL(of: url).lastPathComponent == "events.jsonl.1")
    }

    @Test func `the first record creates the folder and a file only its owner can read`() async throws {
        defer { removeFolder() }
        let file = EventLogFile(folder: folder)

        file.write(record(1))
        await file.finish()

        let url = folder.appending(path: "events.jsonl")
        #expect(try Data(contentsOf: url) == record(1).line())
        #expect(try mode(url) == 0o600)
    }

    @Test func `a record that would pass the cap rotates the file to .1, so at most two files exist`() async throws {
        defer { removeFolder() }
        let lineLength = try record(1).line().count
        let file = EventLogFile(folder: folder, cap: lineLength * 3)

        for index in 1...10 { file.write(record(index)) }
        await file.finish()

        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
        #expect(names == ["events.jsonl", "events.jsonl.1"])
        let url = folder.appending(path: "events.jsonl")
        let rotated = folder.appending(path: "events.jsonl.1")
        #expect(EventLogRecord.records(in: try Data(contentsOf: url)) == [record(10)])
        #expect(EventLogRecord.records(in: try Data(contentsOf: rotated)) == [7, 8, 9].map(record))
        #expect(try mode(url) == 0o600)
        #expect(try mode(rotated) == 0o600)
    }

    @Test func `reading gives the rotated file, then the current one, and nil when neither exists`() async throws {
        defer { removeFolder() }
        let url = folder.appending(path: "events.jsonl")
        #expect(try EventLogFile.read(at: url) == nil)
        let lineLength = try record(1).line().count
        let file = EventLogFile(folder: folder, cap: lineLength * 2)

        for index in 1...3 { file.write(record(index)) }
        await file.finish()

        #expect(EventLogRecord.records(in: try #require(try EventLogFile.read(at: url))) == [1, 2, 3].map(record))
    }

    @Test func `with only the current file, reading gives it`() async throws {
        defer { removeFolder() }
        let file = EventLogFile(folder: folder)

        file.write(record(1))
        await file.finish()

        let data = try EventLogFile.read(at: folder.appending(path: "events.jsonl"))
        #expect(data == (try record(1).line()))
    }
}
