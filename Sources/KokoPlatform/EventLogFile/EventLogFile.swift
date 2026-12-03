import Foundation
import KokoCore
import Synchronization
import os

/// koko's own event log: one `events-AAAA-MM-DD.jsonl` file per UTC day in the
/// folder named after the bundle id in Application Support (SW-32). `koko log`
/// reads them with no `sudo` and while koko is not running. The unified log
/// keeps `.notice` lines only as long as macOS's shared store allows, about
/// 16 hours on a busy Mac.
///
/// `write` never waits on the disk: it numbers the record, `seq` from 1 per
/// file object and so per run, and hands it to one stream in the same lock, so
/// the numbers follow the queue order whichever thread writes; a writer task
/// appends the records in order off the caller (SW-7, SW-45).
/// Files are created with mode 0600. Each record goes to the file of its own
/// day. When a day's file is first created, the files of days older than
/// `retentionDays` are removed, and then the oldest are removed while the
/// folder is over `maxTotalBytes`. The quit waits for the stream, at most
/// `Engine.flushTimeout`, through `finish()`; records still in it when the
/// process ends are lost.
package final class EventLogFile: Sendable {
    /// Days of records kept, counted back from the day a new file starts.
    package static let retentionDays = 30
    /// The most the day files may hold together, checked when a new day starts.
    package static let defaultMaxTotalBytes = 100_000_000

    private static let logger = Logger(subsystem: "dev.diegorv.koko-spaces", category: "event-log")

    /// The records queued and not yet appended or dropped. A class, so the
    /// writer task, started before `self` exists, shares it.
    private final class Backlog: Sendable {
        let count = Atomic(0)
    }

    private let continuation: AsyncStream<EventLogRecord>.Continuation
    /// The `seq` of the last record queued, 0 before the first.
    private let lastSeq = Mutex(0)
    private let backlog = Backlog()
    /// Drains the stream; it ends when `continuation` finishes.
    private let writer: Task<Void, Never>

    package init(
        folder: URL, maxTotalBytes: Int = EventLogFile.defaultMaxTotalBytes,
        now: @escaping @Sendable () -> Date = { .now }
    ) {
        let (records, continuation) = AsyncStream.makeStream(of: EventLogRecord.self)
        self.continuation = continuation
        writer = Task { [backlog] in
            for await record in records {
                await Self.append(record, to: folder, maxTotalBytes: maxTotalBytes, now: now)
                backlog.count.subtract(1, ordering: .relaxed)
            }
        }
    }

    /// The folder for `bundleID` in the user's Application Support folder.
    package convenience init(bundleID: String) {
        self.init(folder: Self.folder(bundleID: bundleID))
    }

    deinit {
        continuation.finish()
    }

    /// Where the app with `bundleID` keeps its day files; the CLI reads them from here.
    package static func folder(bundleID: String) -> URL {
        URL.applicationSupportDirectory.appending(path: bundleID, directoryHint: .isDirectory)
    }

    /// Queues `record`, with the next `seq` in place of its own, to be
    /// appended; returns at once.
    package func write(_ record: EventLogRecord) {
        lastSeq.withLock { last in
            last += 1
            // Before the yield, so the writer never takes the count below 0.
            backlog.count.add(1, ordering: .relaxed)
            continuation.yield(
                EventLogRecord(
                    time: record.time, category: record.category, level: record.level, text: record.text,
                    privatePart: record.privatePart, seq: last))
        }
    }

    /// Stops taking records and returns once every queued one is on disk,
    /// with how many were queued and not yet appended when it was called.
    @discardableResult package func finish() async -> Int {
        // In the lock, so no record is queued between the count and the end.
        let queued = lastSeq.withLock { _ in
            continuation.finish()
            return backlog.count.load(ordering: .relaxed)
        }
        await writer.value
        return queued
    }

    /// The bytes of every day file in `folder`, oldest day first; nil when the
    /// folder holds none. Throws on the first file it cannot read. The tests'
    /// reader: `koko log` uses `readDayFiles(folder:)`, which keeps the
    /// readable files when one fails.
    package static func read(folder: URL) throws -> Data? {
        let files = FileManager.default
        guard files.fileExists(atPath: folder.path) else { return nil }
        let parts = try dayFileNames(in: folder).map { try Data(contentsOf: folder.appending(path: $0)) }
        return parts.isEmpty ? nil : parts.reduce(Data(), +)
    }

    /// Every day file in `folder`, oldest day first, each with its bytes or
    /// why it could not be read; nil when the folder is missing or holds none.
    /// Throws only when the folder cannot be listed.
    package static func readDayFiles(folder: URL) throws -> [EventLogDayFile]? {
        guard FileManager.default.fileExists(atPath: folder.path) else { return nil }
        let days = try dayFileNames(in: folder).map { name in
            EventLogDayFile(name: name, contents: Result { try Data(contentsOf: folder.appending(path: name)) })
        }
        return days.isEmpty ? nil : days
    }

    /// The names of the day files in `folder`, which sort oldest first.
    private static func dayFileNames(in folder: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: folder.path)
            .filter { $0.hasPrefix("events-") && $0.hasSuffix(".jsonl") }
            .sorted()
    }

    /// The file for the UTC day of `time`, `events-AAAA-MM-DD.jsonl`.
    private static func fileName(of time: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        let day = calendar.dateComponents([.year, .month, .day], from: time)
        return String(format: "events-%04d-%02d-%02d.jsonl", day.year ?? 0, day.month ?? 0, day.day ?? 0)
    }

    /// Appends `record`'s line to its day's file. A failure is logged and the
    /// record dropped: the log must never stop koko.
    @concurrent private static func append(
        _ record: EventLogRecord, to folder: URL, maxTotalBytes: Int, now: @Sendable () -> Date
    ) async {
        do {
            let line = try record.line()
            let files = FileManager.default
            try files.createDirectory(at: folder, withIntermediateDirectories: true)
            let url = folder.appending(path: fileName(of: record.time))
            let isNewDay = !files.fileExists(atPath: url.path)
            let fd = open(url.path, O_WRONLY | O_APPEND | O_CREAT | O_CLOEXEC, 0o600)
            guard fd >= 0 else { throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: url.path]) }
            try FileHandle(fileDescriptor: fd, closeOnDealloc: true).write(contentsOf: line)
            if isNewDay { prune(folder: folder, maxTotalBytes: maxTotalBytes, now: now()) }
        } catch {
            // The unified log only, since the day file is what failed. The
            // error's description holds the file's path, so it stays private.
            let typeAndCode = "\(Swift.type(of: error)) \((error as NSError).code)"
            logger.error("cannot append to the event log: \(typeAndCode, privacy: .public) \(error, privacy: .private)")
        }
    }

    /// Removes the day files older than `retentionDays`, then the oldest while
    /// the rest hold more than `maxTotalBytes`. Day file names sort by day, so
    /// the cutoff is compared as text. A file that cannot be removed is kept.
    private static func prune(folder: URL, maxTotalBytes: Int, now: Date) {
        let files = FileManager.default
        guard var names = try? dayFileNames(in: folder) else { return }
        let cutoff = fileName(of: now.addingTimeInterval(-Double(retentionDays) * 86_400))
        while let oldest = names.first, oldest < cutoff {
            try? files.removeItem(at: folder.appending(path: oldest))
            names.removeFirst()
        }
        var sizes = names.map { name in
            (name, (try? files.attributesOfItem(atPath: folder.appending(path: name).path)[.size] as? Int) ?? 0)
        }
        var total = sizes.reduce(0) { $0 + $1.1 }
        while total > maxTotalBytes, let oldest = sizes.first {
            try? files.removeItem(at: folder.appending(path: oldest.0))
            total -= oldest.1
            sizes.removeFirst()
        }
    }
}
