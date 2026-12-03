import Foundation
import KokoCore
import Testing

struct EventLogRecordTests {
    /// 2026-11-27 10:15:30 UTC.
    private let time = Date(timeIntervalSince1970: 1_795_774_530)

    @Test func `a record is one line of sorted JSON with the time in ISO 8601 to the millisecond`() throws {
        let record = EventLogRecord(
            time: time, category: .events, level: .notice,
            text: "#12 switchToNumber 3 queued 1 shown [a#0:1] -> [a#0:3] effects 4")

        let line = try record.line()

        #expect(
            String(decoding: line, as: UTF8.self)
                == ##"{"category":"events","level":"notice","text":"#12 switchToNumber 3 queued 1 shown [a#0:1] -> [a#0:3] effects 4","time":"2026-11-27T10:15:30.000Z"}"##
                + "\n")
    }

    @Test func `a socket record keeps its slashes and quotes readable`() throws {
        let record = EventLogRecord(time: time, category: .socket, level: .error, text: "? dropped \"x\" a/b")

        let line = try record.line()

        #expect(
            String(decoding: line, as: UTF8.self)
                == #"{"category":"socket","level":"error","text":"? dropped \"x\" a/b","time":"2026-11-27T10:15:30.000Z"}"#
                + "\n")
    }

    @Test func `a record with a private part keeps it under the private key, next to the public text`() throws {
        let record = EventLogRecord(
            time: time, category: .events, level: .notice, text: "announce on AW2724HF", privatePart: "No workspace 4")

        let line = try record.line()

        #expect(
            String(decoding: line, as: UTF8.self)
                == #"{"category":"events","level":"notice","private":"No workspace 4","text":"announce on AW2724HF","time":"2026-11-27T10:15:30.000Z"}"#
                + "\n")
        #expect(EventLogRecord.records(in: line) == [record])
    }

    @Test func `a record with no private part has no private key`() throws {
        let record = EventLogRecord(time: time, category: .trust, level: .notice, text: "Accessibility granted")

        let line = String(decoding: try record.line(), as: UTF8.self)

        #expect(!line.contains("private"))
        #expect(record.privatePart == nil)
    }

    @Test func `a line from an older file, whole seconds and no seq or private key, still decodes`() {
        let old = Data(
            #"{"category":"socket","level":"notice","text":"ping -> ok rev 1:2 wait 0 ms took 1 ms","time":"2026-11-27T10:15:30Z"}"#
                .utf8)

        #expect(
            EventLogRecord.records(in: old) == [
                EventLogRecord(
                    time: time, category: .socket, level: .notice, text: "ping -> ok rev 1:2 wait 0 ms took 1 ms")
            ])
    }

    /// `.482` has no exact binary form: a decode gives a time a hair under it,
    /// which a truncating encoder would write as `.481`.
    @Test func `a record with seq and a millisecond time re-encodes to the same line`() throws {
        let text =
            #"{"category":"events","level":"notice","seq":7,"text":"hotkey switchToNumber 3","time":"2026-11-27T10:15:31.482Z"}"#
            + "\n"

        let records = EventLogRecord.records(in: Data(text.utf8))

        let record = try #require(records.first)
        #expect(record.seq == 7)
        #expect(abs(record.time.timeIntervalSince(time) - 1.482) < 0.000_001)
        #expect(String(decoding: try record.line(), as: UTF8.self) == text)
    }

    @Test(arguments: [
        (0.0, "2026-11-27T10:15:30.000Z"), (0.0004, "2026-11-27T10:15:30.000Z"), (0.0005, "2026-11-27T10:15:30.001Z"),
        (0.4819, "2026-11-27T10:15:30.482Z"), (0.9996, "2026-11-27T10:15:31.000Z"),
    ])
    func `the time is written in UTC to the millisecond, rounded half-up`(offset: Double, written: String) {
        #expect(EventLogRecord.timeText(time.addingTimeInterval(offset)) == written)
    }

    @Test func `an unknown category and level decode with their text and re-encode unchanged`() throws {
        let text =
            #"{"category":"future","level":"trace","seq":3,"text":"something new","time":"2026-11-27T10:15:30.000Z"}"#
            + "\n"

        let record = try #require(EventLogRecord.records(in: Data(text.utf8)).first)

        #expect(record.category == .unknown("future"))
        #expect(record.category.rawValue == "future")
        #expect(record.level == .unknown("trace"))
        #expect(record.level.rawValue == "trace")
        #expect(String(decoding: try record.line(), as: UTF8.self) == text)
    }

    @Test func `only the categories koko writes are named by their text`() {
        #expect(EventLogRecord.Category(rawValue: "events") == .events)
        #expect(EventLogRecord.Category(rawValue: "future") == nil)
        #expect(!EventLogRecord.Category.allCases.contains(.unknown("future")))
        #expect(EventLogRecord.Level(rawValue: "trace") == nil)
    }

    @Test(arguments: [
        ("effects", EventLogRecord.Category.effects), ("trust", .trust), ("termination", .termination),
        ("runtime-state", .runtimeState), ("bar-snapshot", .barSnapshot), ("variant-recovery", .variantRecovery),
        ("observing", .observing), ("app", .app), ("url", .url), ("settings", .settings), ("hotkeys", .hotkeys),
        ("mouse-tap", .mouseTap), ("pointer", .pointer),
    ])
    func `each routed category is named as its unified-log category`(name: String, category: EventLogRecord.Category) {
        #expect(category.rawValue == name)
    }

    @Test func `the records of a file decode in order and a broken line is skipped`() throws {
        let first = EventLogRecord(time: time, category: .events, level: .notice, text: "hotkey switchToNumber 3")
        let second = EventLogRecord(
            time: time.addingTimeInterval(1), category: .socket, level: .fault, text: "? dropped request too long")
        let file = try first.line() + Data(#"{"category":"events","lev"#.utf8) + Data("\n".utf8) + second.line()

        #expect(EventLogRecord.records(in: file) == [first, second])
    }

    @Test func `a file's lines that do not decode are counted, and blank lines are not`() throws {
        let first = EventLogRecord(time: time, category: .events, level: .notice, text: "hotkey switchToNumber 3")
        let file =
            try first.line() + Data(#"{"category":"events","lev"#.utf8) + Data("\n\n".utf8)
            + Data("not json\n".utf8)

        let decoded = EventLogRecord.decoded(from: file)

        #expect(decoded.records == [first])
        #expect(decoded.unreadable == 2)
    }
}
