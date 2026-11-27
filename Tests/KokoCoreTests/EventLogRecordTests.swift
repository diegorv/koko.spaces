import Foundation
import KokoCore
import Testing

struct EventLogRecordTests {
    /// 2026-11-27 10:15:30 UTC.
    private let time = Date(timeIntervalSince1970: 1_795_774_530)

    @Test func `a record is one line of sorted JSON with the time in ISO 8601`() throws {
        let record = EventLogRecord(
            time: time, category: .events, level: .notice,
            text: "#12 switchToNumber 3 queued 1 shown [a#0:1] -> [a#0:3] effects 4")

        let line = try record.line()

        #expect(
            String(decoding: line, as: UTF8.self)
                == ##"{"category":"events","level":"notice","text":"#12 switchToNumber 3 queued 1 shown [a#0:1] -> [a#0:3] effects 4","time":"2026-11-27T10:15:30Z"}"##
                + "\n")
    }

    @Test func `a socket record keeps its slashes and quotes readable`() throws {
        let record = EventLogRecord(time: time, category: .socket, level: .error, text: "? dropped \"x\" a/b")

        let line = try record.line()

        #expect(
            String(decoding: line, as: UTF8.self)
                == #"{"category":"socket","level":"error","text":"? dropped \"x\" a/b","time":"2026-11-27T10:15:30Z"}"#
                + "\n")
    }

    @Test func `the records of a file decode in order and a broken line is skipped`() throws {
        let first = EventLogRecord(time: time, category: .events, level: .notice, text: "hotkey switchToNumber 3")
        let second = EventLogRecord(
            time: time.addingTimeInterval(1), category: .socket, level: .fault, text: "? dropped request too long")
        let file = try first.line() + Data(#"{"category":"events","lev"#.utf8) + Data("\n".utf8) + second.line()

        #expect(EventLogRecord.records(in: file) == [first, second])
    }
}
