import Foundation
import KokoCore
import os

/// Where an `events` or `socket` line goes: the unified log, with its public
/// part public and its private part private (SW-28), and, when koko keeps
/// one, `events.jsonl`, which gets the public part alone and only at
/// `.notice` and above. The composition root gives each its file; with none
/// (the tests) a line goes to the unified log only.
package struct EventLog: Sendable {
    package let category: EventLogRecord.Category
    private let logger: Logger
    private let file: EventLogFile?

    package init(_ category: EventLogRecord.Category, file: EventLogFile? = nil) {
        self.category = category
        logger = Logger(subsystem: "dev.diegorv.koko-spaces", category: category.rawValue)
        self.file = file
    }

    /// Writes `publicPart`, then `separator` and `privatePart` when there is one.
    package func log(
        level: OSLogType = .default, _ publicPart: String, private privatePart: String? = nil,
        separator: String = " | "
    ) {
        if let privatePart {
            logger.log(
                level: level,
                "\(publicPart, privacy: .public)\(separator, privacy: .public)\(privatePart, privacy: .private)")
        } else {
            logger.log(level: level, "\(publicPart, privacy: .public)")
        }
        guard let file, let recorded = Self.recorded(level) else { return }
        file.write(EventLogRecord(time: Date(), category: category, level: recorded, text: publicPart))
    }

    /// The file's level for `level`; nil for `.info` and `.debug`, which the
    /// file does not keep.
    private static func recorded(_ level: OSLogType) -> EventLogRecord.Level? {
        switch level {
        case .fault: .fault
        case .error: .error
        case .info, .debug: nil
        default: .notice
        }
    }
}
