import Foundation
import KokoPlatform
import Testing

/// The live file on a real disk, in a temporary folder of its own.
@MainActor
struct LiveBarSnapshotFileTests {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "koko-bar-snapshot-\(UUID().uuidString)", directoryHint: .isDirectory)
        .appending(path: "dev.diegorv.koko-spaces", directoryHint: .isDirectory)

    private func removeFolder() {
        try? FileManager.default.removeItem(at: folder.deletingLastPathComponent())
    }

    @Test func `the file is snapshot.json in the folder named after the bundle id in Application Support`() {
        let file = LiveBarSnapshotFile(bundleID: "dev.diegorv.koko-spaces")

        #expect(file.url == URL.applicationSupportDirectory.appending(path: "dev.diegorv.koko-spaces/snapshot.json"))
    }

    @Test func `a write creates the folder, and a later write replaces the file`() async throws {
        defer { removeFolder() }
        let file = LiveBarSnapshotFile(folder: folder)

        try await file.write(Data("first".utf8))
        try await file.write(Data("second".utf8))

        #expect(try Data(contentsOf: folder.appending(path: "snapshot.json")) == Data("second".utf8))
    }
}
