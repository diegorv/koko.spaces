import CoreGraphics
import Foundation
import KokoCore
import KokoPlatform
import Testing

@MainActor
struct LiveMouseTapTests {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "koko-mouse-tap-log-\(UUID().uuidString)", directoryHint: .isDirectory)

    private func bit(_ type: CGEventType) -> CGEventMask {
        1 << CGEventMask(type.rawValue)
    }

    @Test func `the event mask holds the left mouse down, dragged and up types and nothing else`() {
        #expect(LiveMouseTap.eventMask == bit(.leftMouseDown) | bit(.leftMouseDragged) | bit(.leftMouseUp))
    }

    @Test(arguments: [CGEventType.keyDown, .keyUp, .flagsChanged])
    func `the event mask holds no keyboard type`(type: CGEventType) {
        #expect(LiveMouseTap.eventMask & bit(type) == 0)
    }

    @Test func `a tap the system disables writes why, once per disable, at error`() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = EventLogFile(folder: folder)
        let tap = LiveMouseTap(eventLog: EventLog(.mouseTap, file: file))

        tap.handle(.tapDisabledByTimeout, at: .zero)
        tap.handle(.tapDisabledByUserInput, at: .zero)
        tap.handle(.leftMouseDown, at: .zero)

        await file.finish()
        let records = EventLogRecord.records(in: try EventLogFile.read(folder: folder) ?? Data())
        #expect(
            records.map(\.text) == [
                "mouse tap disabled by timeout; re-enabled", "mouse tap disabled by user input; re-enabled",
            ])
        #expect(records.map(\.level) == [.error, .error])
        #expect(records.map(\.category) == [.mouseTap, .mouseTap])
    }
}
