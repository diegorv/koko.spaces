import Foundation
import KokoCore
import KokoPlatform
import Testing

@MainActor
struct CarbonHotkeyRegistryTests {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "koko-hotkey-registry-log-\(UUID().uuidString)", directoryHint: .isDirectory)

    @Test func `a refused switch and a refused send on the same digit write different lines`() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = EventLogFile(folder: folder)
        // `eventHotKeyExistsErr`, from Carbon's CarbonEvents.h.
        let registry = CarbonHotkeyRegistry(eventLog: EventLog(.hotkeys, file: file)) { _, _ in (-9878, nil) }
        let switchTo1 = Hotkey.controlOptionCommand1
        let sendTo1 = Hotkey(keyCode: 0x12, modifiers: [.control, .option, .command, .shift])

        for hotkey in [switchTo1, sendTo1, .escape] {
            #expect(throws: HotkeyError.registrationFailed(status: -9878)) { _ = try registry.register(hotkey) {} }
        }

        await file.finish()
        let records = EventLogRecord.records(in: try EventLogFile.read(folder: folder) ?? Data())
        #expect(
            records.map(\.text) == [
                "Hotkey 18 modifiers ⌃⌥⌘ not registered: status -9878",
                "Hotkey 18 modifiers ⌃⌥⌘⇧ not registered: status -9878",
                "Hotkey 53 modifiers none not registered: status -9878",
            ])
        #expect(records.map(\.level) == [.error, .error, .error])
    }
}
