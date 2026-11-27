import Foundation
import KokoCore
import KokoPlatform
import Testing

/// The live files on a real disk, in a temporary folder of its own.
struct EventLogFileTests {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "koko-event-log-\(UUID().uuidString)", directoryHint: .isDirectory)
        .appending(path: "dev.diegorv.koko-spaces", directoryHint: .isDirectory)

    /// 2026-11-27 10:15:30 UTC: the clock the file reads, so the retention cuts
    /// are the same on every day the tests run.
    private let today = Date(timeIntervalSince1970: 1_795_774_530)

    private func removeFolder() {
        try? FileManager.default.removeItem(at: folder.deletingLastPathComponent())
    }

    private func record(_ index: Int, at time: Date? = nil) -> EventLogRecord {
        EventLogRecord(
            time: (time ?? today).addingTimeInterval(Double(index)), category: .events, level: .notice,
            text: "#\(index) switchToNumber 3 queued 1 effects 4")
    }

    private func daysAgo(_ days: Int) -> Date {
        today.addingTimeInterval(-Double(days) * 86_400)
    }

    private func mode(_ url: URL) throws -> Int {
        try #require(FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? Int)
    }

    private func names() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
    }

    @Test func `the folder is named after the bundle id in Application Support`() {
        #expect(
            EventLogFile.folder(bundleID: "dev.diegorv.koko-spaces")
                == URL.applicationSupportDirectory.appending(
                    path: "dev.diegorv.koko-spaces", directoryHint: .isDirectory))
    }

    @Test func `the first record creates the folder and a file only its owner can read`() async throws {
        defer { removeFolder() }
        let file = EventLogFile(folder: folder, now: { today })

        file.write(record(1))
        await file.finish()

        let url = folder.appending(path: "events-2026-11-27.jsonl")
        #expect(try Data(contentsOf: url) == record(1).line())
        #expect(try mode(url) == 0o600)
    }

    @Test func `each record goes to the file of its UTC day, and reading gives them oldest day first`() async throws {
        defer { removeFolder() }
        let file = EventLogFile(folder: folder, now: { today })
        let nextDay = record(2, at: today.addingTimeInterval(86_400))

        file.write(nextDay)
        file.write(record(1))
        await file.finish()

        #expect(try names() == ["events-2026-11-27.jsonl", "events-2026-11-28.jsonl"])
        let data = try #require(try EventLogFile.read(folder: folder))
        #expect(EventLogRecord.records(in: data) == [record(1), nextDay])
    }

    @Test func `a day file older than 30 days is removed when a new day's file is written`() async throws {
        defer { removeFolder() }
        let file = EventLogFile(folder: folder, now: { today })
        let old = record(1, at: daysAgo(31))
        let kept = record(2, at: daysAgo(29))

        file.write(old)
        file.write(kept)
        file.write(record(3))
        await file.finish()

        #expect(try names() == ["events-2026-10-29.jsonl", "events-2026-11-27.jsonl"])
        let data = try #require(try EventLogFile.read(folder: folder))
        let records = EventLogRecord.records(in: data)
        #expect(records.contains(kept))
        #expect(!records.contains(old))
    }

    @Test func `past the size cap, the oldest day files go first and today's is kept`() async throws {
        defer { removeFolder() }
        let lineLength = try record(1).line().count
        let file = EventLogFile(folder: folder, maxTotalBytes: lineLength * 2, now: { today })
        let yesterday = record(2, at: daysAgo(1))
        let newest = record(3)

        file.write(record(1, at: daysAgo(2)))
        file.write(yesterday)
        file.write(newest)
        await file.finish()

        let data = try #require(try EventLogFile.read(folder: folder))
        #expect(EventLogRecord.records(in: data) == [yesterday, newest])
        #expect(try names().count == 2)
    }

    @Test func `reading gives nil when the folder holds no day file`() throws {
        defer { removeFolder() }
        #expect(try EventLogFile.read(folder: folder) == nil)
    }
}
