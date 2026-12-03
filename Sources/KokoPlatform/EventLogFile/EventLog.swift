import Foundation
import KokoCore
import os

/// Where one category's lines go: the unified log, with the public part
/// public and the private part private (SW-28), and, when koko keeps one, the
/// day files, at `.notice` and above, with the private part in its own field.
/// The composition root gives each its file, and `with(_:)` derives another
/// category's log on the same file; with none (the tests) a line goes to the
/// unified log only.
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
        file.write(
            EventLogRecord(
                time: Date(), category: category, level: recorded, text: publicPart, privatePart: privatePart))
    }

    /// Writes `<message>: <type> <code>` public and the error itself private,
    /// at `.error`: an error's description may hold a path or a name (SW-28).
    package func logError(_ message: String, _ error: any Error) {
        let type = String(describing: Swift.type(of: error))
        let code = (error as NSError).code
        log(level: .error, "\(message): \(type) \(code)", private: String(describing: error), separator: " ")
    }

    /// The log of `category`, on the same file.
    package func with(_ category: EventLogRecord.Category) -> EventLog {
        EventLog(category, file: file)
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
