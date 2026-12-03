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

    @Test func `a record with a private part keeps it under the private key, next to the public text`() throws {
        let record = EventLogRecord(
            time: time, category: .events, level: .notice, text: "announce on AW2724HF", privatePart: "No workspace 4")

        let line = try record.line()

        #expect(
            String(decoding: line, as: UTF8.self)
                == #"{"category":"events","level":"notice","private":"No workspace 4","text":"announce on AW2724HF","time":"2026-11-27T10:15:30Z"}"#
                + "\n")
        #expect(EventLogRecord.records(in: line) == [record])
    }

    @Test func `a record with no private part has no private key`() throws {
        let record = EventLogRecord(time: time, category: .trust, level: .notice, text: "Accessibility granted")

        let line = String(decoding: try record.line(), as: UTF8.self)

        #expect(!line.contains("private"))
        #expect(record.privatePart == nil)
    }

    @Test func `a line written before the private key existed still decodes`() {
        let old = Data(
            #"{"category":"socket","level":"notice","text":"ping -> ok rev 1:2 wait 0 ms took 1 ms","time":"2026-11-27T10:15:30Z"}"#
                .utf8)

        #expect(
            EventLogRecord.records(in: old) == [
                EventLogRecord(
                    time: time, category: .socket, level: .notice, text: "ping -> ok rev 1:2 wait 0 ms took 1 ms")
            ])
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
}
