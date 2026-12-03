import Foundation

/// One line of koko's own event log, one of its day files: its number in the
/// run, when it was written, its log category and level, the line's public
/// text and, when it has one, its private part, kept apart under the `private`
/// key so `koko log` prints it only when asked (`--private`). The file is JSON
/// Lines, one record per line, so a torn line costs only itself; it has no
/// `schemaVersion` (SW-35), since each record stands alone and the files are
/// only appended and pruned.
package struct EventLogRecord: Codable, Equatable, Sendable {
    /// The unified-log category the line was also written in. A name koko
    /// does not know, from another build's file, decodes as `unknown` and
    /// keeps its text.
    package enum Category: Codable, Equatable, CaseIterable, Sendable {
        case events
        case socket
        case effects
        case trust
        case termination
        case runtimeState
        case barSnapshot
        case variantRecovery
        case observing
        case app
        case url
        case settings
        case hotkeys
        case mouseTap
        case pointer
        case unknown(String)

        /// The categories koko writes, the only names `init?(rawValue:)` takes.
        package static let allCases: [Category] = [
            .events, .socket, .effects, .trust, .termination, .runtimeState, .barSnapshot, .variantRecovery,
            .observing, .app, .url, .settings, .hotkeys, .mouseTap, .pointer,
        ]

        /// A category koko writes; nil for any other name.
        package init?(rawValue: String) {
            guard let named = Self.allCases.first(where: { $0.rawValue == rawValue }) else { return nil }
            self = named
        }

        package var rawValue: String {
            switch self {
            case .events: "events"
            case .socket: "socket"
            case .effects: "effects"
            case .trust: "trust"
            case .termination: "termination"
            case .runtimeState: "runtime-state"
            case .barSnapshot: "bar-snapshot"
            case .variantRecovery: "variant-recovery"
            case .observing: "observing"
            case .app: "app"
            case .url: "url"
            case .settings: "settings"
            case .hotkeys: "hotkeys"
            case .mouseTap: "mouse-tap"
            case .pointer: "pointer"
            case .unknown(let text): text
            }
        }

        package init(from decoder: any Decoder) throws {
            let text = try decoder.singleValueContainer().decode(String.self)
            self = Self(rawValue: text) ?? .unknown(text)
        }

        package func encode(to encoder: any Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(rawValue)
        }
    }

    /// The unified-log level of the line. Only the levels that persist are
    /// recorded: the file keeps no `.info` or `.debug` line. A level koko does
    /// not know decodes as `unknown` and keeps its text.
    package enum Level: Codable, Equatable, Sendable {
        case notice
        case error
        case fault
        case unknown(String)

        /// A level koko writes; nil for any other name.
        package init?(rawValue: String) {
            switch rawValue {
            case "notice": self = .notice
            case "error": self = .error
            case "fault": self = .fault
            default: return nil
            }
        }

        package var rawValue: String {
            switch self {
            case .notice: "notice"
            case .error: "error"
            case .fault: "fault"
            case .unknown(let text): text
            }
        }

        package init(from decoder: any Decoder) throws {
            let text = try decoder.singleValueContainer().decode(String.self)
            self = Self(rawValue: text) ?? .unknown(text)
        }

        package func encode(to encoder: any Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(rawValue)
        }
    }

    /// The record's number in its run, from 1 in the order the records were
    /// queued; nil in a file written before koko numbered them.
    package let seq: Int?
    package let time: Date
    package let category: Category
    package let level: Level
    /// The line's public part only, never its private part.
    package let text: String
    /// The line's private part, the part the unified log writes private; nil
    /// when the line has none, and then the record has no `private` key.
    package let privatePart: String?

    private enum CodingKeys: String, CodingKey {
        case seq, time, category, level, text
        case privatePart = "private"
    }

    package init(
        time: Date, category: Category, level: Level, text: String, privatePart: String? = nil, seq: Int? = nil
    ) {
        self.seq = seq
        self.time = time
        self.category = category
        self.level = level
        self.text = text
        self.privatePart = privatePart
    }

    /// The record as one line of JSON with sorted keys, ending in a newline.
    /// The time is `timeText(_:)`.
    package func line() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(Self.timeText(date))
        }
        return try encoder.encode(self) + Data("\n".utf8)
    }

    /// `time` in ISO 8601, UTC, to the millisecond, rounded half-up:
    /// `2026-11-27T10:15:31.482Z`. Rounded in whole milliseconds, since a
    /// decoded `.482` is a hair under it and a formatter that truncates would
    /// write `.481`.
    package static func timeText(_ time: Date) -> String {
        let milliseconds = Int64((time.timeIntervalSince1970 * 1000 + 0.5).rounded(.down))
        let (seconds, fraction) = milliseconds.quotientAndRemainder(dividingBy: 1000)
        let whole = Date(timeIntervalSince1970: Double(seconds)).formatted(.iso8601)
        return "\(whole.dropLast())." + String(format: "%03ld", Int(fraction)) + "Z"
    }

    /// The records of a file's bytes, in order. A line that does not decode,
    /// such as one torn by a crash, is skipped. The tests' reader: `koko log`
    /// uses `decoded(from:)`, which also counts the skipped lines.
    package static func records(in data: Data) -> [EventLogRecord] {
        decoded(from: data).records
    }

    /// The records of a file's bytes, in order, and the number of non-blank
    /// lines that did not decode.
    package static func decoded(from data: Data) -> (records: [EventLogRecord], unreadable: Int) {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        var records: [EventLogRecord] = []
        var unreadable = 0
        for line in data.split(separator: UInt8(ascii: "\n")) {
            if let record = try? decoder.decode(Self.self, from: line) {
                records.append(record)
            } else {
                unreadable += 1
            }
        }
        return (records, unreadable)
    }
}
