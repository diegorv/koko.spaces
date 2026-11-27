import Foundation
import KokoCore
import os

/// koko's own event log, `events.jsonl` in the folder named after the bundle
/// id in Application Support (SW-32), which `koko log` reads with no `sudo`
/// and while koko is not running. The unified log keeps `.notice` lines only
/// as long as macOS's shared store allows, about 16 hours on a busy Mac.
///
/// `write` never waits on the disk: it hands the record to one stream, and a
/// writer task appends the records in order off the caller (SW-7, SW-45).
/// The file is created with mode 0600. When the next line would take it past
/// `cap` bytes it becomes `events.jsonl.1`, replacing the one before, so at
/// most two files exist. Records still in the stream when koko quits are lost.
package final class EventLogFile: Sendable {
    /// 5 MB: with the rotated file, about 10 MB of lines in all.
    package static let defaultCap = 5_000_000

    private static let logger = Logger(subsystem: "dev.diegorv.koko-spaces", category: "event-log")

    package let url: URL
    private let continuation: AsyncStream<EventLogRecord>.Continuation
    /// Drains the stream; it ends when `continuation` finishes.
    private let writer: Task<Void, Never>

    package init(folder: URL, cap: Int = EventLogFile.defaultCap) {
        let url = folder.appending(path: "events.jsonl")
        self.url = url
        let (records, continuation) = AsyncStream.makeStream(of: EventLogRecord.self)
        self.continuation = continuation
        writer = Task {
            for await record in records { await Self.append(record, to: url, cap: cap) }
        }
    }

    /// The file for `bundleID` in the user's Application Support folder.
    package convenience init(bundleID: String) {
        self.init(folder: Self.url(bundleID: bundleID).deletingLastPathComponent())
    }

    deinit {
        continuation.finish()
    }

    /// Where the app with `bundleID` keeps the file; the CLI reads it from here.
    package static func url(bundleID: String) -> URL {
        URL.applicationSupportDirectory.appending(path: bundleID, directoryHint: .isDirectory)
            .appending(path: "events.jsonl")
    }

    /// The rotated file next to `url`.
    package static func rotatedURL(of url: URL) -> URL {
        url.appendingPathExtension("1")
    }

    /// Queues `record` to be appended; returns at once.
    package func write(_ record: EventLogRecord) {
        continuation.yield(record)
    }

    /// Stops taking records and returns once every queued one is on disk.
    package func finish() async {
        continuation.finish()
        await writer.value
    }

    /// The bytes of the rotated file, then of the file at `url`, so the
    /// records read oldest first; nil when neither exists.
    package static func read(at url: URL) throws -> Data? {
        let parts = try [rotatedURL(of: url), url].compactMap { part -> Data? in
            do {
                return try Data(contentsOf: part)
            } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
                return nil
            }
        }
        return parts.isEmpty ? nil : parts.reduce(Data(), +)
    }

    /// Appends `record`'s line, rotating first when the line would take the
    /// file past `cap`. A failure is logged and the record dropped: the log
    /// must never stop koko.
    @concurrent private static func append(_ record: EventLogRecord, to url: URL, cap: Int) async {
        do {
            let line = try record.line()
            let files = FileManager.default
            try files.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let size = (try? files.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0
            if size > 0, size + line.count > cap {
                let rotated = rotatedURL(of: url)
                if files.fileExists(atPath: rotated.path) { try files.removeItem(at: rotated) }
                try files.moveItem(at: url, to: rotated)
            }
            let fd = open(url.path, O_WRONLY | O_APPEND | O_CREAT | O_CLOEXEC, 0o600)
            guard fd >= 0 else { throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: url.path]) }
            try FileHandle(fileDescriptor: fd, closeOnDealloc: true).write(contentsOf: line)
        } catch {
            logger.error("cannot append to the event log: \(error, privacy: .public)")
        }
    }
}
