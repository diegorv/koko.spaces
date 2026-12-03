import Foundation
import KokoCore
import KokoPlatform
import Synchronization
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

    /// The record of `index`; `seq` is the number the file stamps on it.
    private func record(_ index: Int, at time: Date? = nil, seq: Int? = nil) -> EventLogRecord {
        EventLogRecord(
            time: (time ?? today).addingTimeInterval(Double(index)), category: .events, level: .notice,
            text: "#\(index) switchToNumber 3 queued 1 effects 4", seq: seq)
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
        #expect(try Data(contentsOf: url) == record(1, seq: 1).line())
        #expect(try mode(url) == 0o600)
    }

    @Test func `each record goes to the file of its UTC day, and reading gives them oldest day first`() async throws {
        defer { removeFolder() }
        let file = EventLogFile(folder: folder, now: { today })
        let nextDay = today.addingTimeInterval(86_400)

        file.write(record(2, at: nextDay))
        file.write(record(1))
        await file.finish()

        #expect(try names() == ["events-2026-11-27.jsonl", "events-2026-11-28.jsonl"])
        let data = try #require(try EventLogFile.read(folder: folder))
        #expect(EventLogRecord.records(in: data) == [record(1, seq: 2), record(2, at: nextDay, seq: 1)])
    }

    @Test func `a day file older than 30 days is removed when a new day's file is written`() async throws {
        defer { removeFolder() }
        let file = EventLogFile(folder: folder, now: { today })
        let old = record(1, at: daysAgo(31))

        file.write(old)
        file.write(record(2, at: daysAgo(29)))
        file.write(record(3))
        await file.finish()

        #expect(try names() == ["events-2026-10-29.jsonl", "events-2026-11-27.jsonl"])
        let data = try #require(try EventLogFile.read(folder: folder))
        let records = EventLogRecord.records(in: data)
        #expect(records.contains(record(2, at: daysAgo(29), seq: 2)))
        #expect(!records.contains { $0.text == old.text })
    }

    @Test func `past the size cap, the oldest day files go first and today's is kept`() async throws {
        defer { removeFolder() }
        // seq 1 to 3 have the same width, so each stamped line is this long.
        let lineLength = try record(1, seq: 1).line().count
        let file = EventLogFile(folder: folder, maxTotalBytes: lineLength * 2, now: { today })

        file.write(record(1, at: daysAgo(2)))
        file.write(record(2, at: daysAgo(1)))
        file.write(record(3))
        await file.finish()

        let data = try #require(try EventLogFile.read(folder: folder))
        #expect(EventLogRecord.records(in: data) == [record(2, at: daysAgo(1), seq: 2), record(3, seq: 3)])
        #expect(try names().count == 2)
    }

    @Test func `reading gives nil when the folder holds no day file`() throws {
        defer { removeFolder() }
        #expect(try EventLogFile.read(folder: folder) == nil)
    }

    @Test func `each record gets the next seq in the order it is queued, also from two tasks at once`() async throws {
        defer { removeFolder() }
        let file = EventLogFile(folder: folder, now: { today })

        await withTaskGroup(of: Void.self) { group in
            for task in 0..<2 {
                group.addTask {
                    for index in 0..<100 { file.write(record(task * 100 + index)) }
                }
            }
        }
        await file.finish()

        let records = EventLogRecord.records(in: try #require(try EventLogFile.read(folder: folder)))
        #expect(records.map(\.seq) == Array(1...200).map { Optional($0) })
        #expect(Set(records.map(\.text)).count == 200)
    }

    /// Holds the writer in its second `now` read, the prune of the second
    /// new day, until released.
    private final class WriterHold: Sendable {
        let reads = Atomic(0)
        let released = Atomic(false)

        func now(_ time: Date) -> Date {
            if reads.add(1, ordering: .sequentiallyConsistent).newValue == 2 {
                while !released.load(ordering: .sequentiallyConsistent) { usleep(1_000) }
            }
            return time
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `finish returns once every queued record is on disk, with how many were still queued`() async throws {
        defer { removeFolder() }
        let hold = WriterHold()
        let file = EventLogFile(folder: folder, now: { [today] in hold.now(today) })
        file.write(record(1, at: daysAgo(1)))
        file.write(record(2))
        // Record 1 is written; record 2 is written and its prune holds the writer.
        while hold.reads.load(ordering: .sequentiallyConsistent) < 2 { await Task.yield() }
        file.write(record(3))
        // A timing margin, not a signal: `finish()` reads the count as soon as
        // it is called, well within the 200 ms before the release. Under heavy
        // load it could read it late and fail with `queued == 0`; it can never
        // pass falsely.
        let release = Task {
            try? await Task.sleep(for: .milliseconds(200))
            hold.released.store(true, ordering: .sequentiallyConsistent)
        }

        let queued = await file.finish()

        await release.value
        #expect(queued == 2)
        let records = EventLogRecord.records(in: try #require(try EventLogFile.read(folder: folder)))
        #expect(records.map(\.seq) == [1, 2, 3])
    }

    @Test func `reading the day files names one it cannot read and keeps the others`() async throws {
        defer { removeFolder() }
        let file = EventLogFile(folder: folder, now: { today })
        file.write(record(1, at: daysAgo(1)))
        file.write(record(2))
        await file.finish()
        let locked = folder.appending(path: "events-2026-11-26.jsonl")
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: locked.path)

        let days = try #require(try EventLogFile.readDayFiles(folder: folder))

        #expect(days.map(\.name) == ["events-2026-11-26.jsonl", "events-2026-11-27.jsonl"])
        #expect((try? days[0].contents.get()) == nil)
        #expect(try EventLogRecord.records(in: days[1].contents.get()) == [record(2, seq: 2)])
    }

    @Test func `reading the day files gives nil when the folder holds none`() throws {
        defer { removeFolder() }
        #expect(try EventLogFile.readDayFiles(folder: folder) == nil)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        #expect(try EventLogFile.readDayFiles(folder: folder) == nil)
    }
}
