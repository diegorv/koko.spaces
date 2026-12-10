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

    @Test func `a write through a linked snapshot.json writes the linked file and keeps the link`() async throws {
        defer { removeFolder() }
        let elsewhere = folder.deletingLastPathComponent().appending(path: "dotfiles", directoryHint: .isDirectory)
        let linked = elsewhere.appending(path: "snapshot.json")
        let link = folder.appending(path: "snapshot.json")
        try FileManager.default.createDirectory(at: elsewhere, withIntermediateDirectories: true)
        try Data("first".utf8).write(to: linked)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: linked)

        try await LiveBarSnapshotFile(folder: folder).write(Data("second".utf8))

        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: link.path) == linked.path)
        #expect(try Data(contentsOf: linked) == Data("second".utf8))
    }
}
