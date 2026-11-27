import Foundation

/// One line of koko's own event log, one of its day files: when it was written,
/// its log category and level, and the public text of an `events` or
/// `socket` line. The file is JSON Lines, one record per line, so a torn
/// line costs only itself; it has no `schemaVersion` (SW-35), since each
/// record stands alone and the files are only appended and pruned.
package struct EventLogRecord: Codable, Equatable, Sendable {
    /// The unified-log category the line was also written in.
    package enum Category: String, Codable, CaseIterable, Sendable {
        case events
        case socket
    }

    /// The unified-log level of the line. Only the levels that persist are
    /// recorded: the file keeps no `.info` or `.debug` line.
    package enum Level: String, Codable, Sendable {
        case notice
        case error
        case fault
    }

    package let time: Date
    package let category: Category
    package let level: Level
    /// The line's public part only, never its private part.
    package let text: String

    package init(time: Date, category: Category, level: Level, text: String) {
        self.time = time
        self.category = category
        self.level = level
        self.text = text
    }

    /// The record as one line of JSON with sorted keys, ending in a newline.
    /// The time is ISO 8601 in UTC, to the second.
    package func line() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(self) + Data("\n".utf8)
    }

    /// The records of a file's bytes, in order. A line that does not decode,
    /// such as one torn by a crash, is skipped.
    package static func records(in data: Data) -> [EventLogRecord] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return data.split(separator: UInt8(ascii: "\n")).compactMap { try? decoder.decode(Self.self, from: $0) }
    }
}
