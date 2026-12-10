import Foundation
import KokoPlatform
import Testing

/// The live file on a real disk, in a temporary folder of its own.
@MainActor
struct LiveRuntimeStateFileTests {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "koko-runtime-state-\(UUID().uuidString)", directoryHint: .isDirectory)
        .appending(path: "dev.diegorv.koko-spaces", directoryHint: .isDirectory)

    private func removeFolder() {
        try? FileManager.default.removeItem(at: folder.deletingLastPathComponent())
    }

    @Test func `the file is state.json in the folder named after the bundle id in Application Support`() {
        let file = LiveRuntimeStateFile(bundleID: "dev.diegorv.koko-spaces")

        #expect(file.url == URL.applicationSupportDirectory.appending(path: "dev.diegorv.koko-spaces/state.json"))
        #expect(file.badURL.lastPathComponent == "state.json.bad")
    }

    @Test func `before the first write there is nothing to read`() async throws {
        defer { removeFolder() }
        let file = LiveRuntimeStateFile(folder: folder)

        #expect(try await file.read() == nil)
    }

    @Test func `a write creates the folder and reads back, and a later write replaces it`() async throws {
        defer { removeFolder() }
        let file = LiveRuntimeStateFile(folder: folder)

        try await file.write(Data("first".utf8))
        try await file.write(Data("second".utf8))

        #expect(try await file.read() == Data("second".utf8))
        #expect(try Data(contentsOf: folder.appending(path: "state.json")) == Data("second".utf8))
    }

    @Test func `a write through a linked state.json writes the linked file and keeps the link`() async throws {
        defer { removeFolder() }
        let elsewhere = folder.deletingLastPathComponent().appending(path: "dotfiles", directoryHint: .isDirectory)
        let linked = elsewhere.appending(path: "state.json")
        let link = folder.appending(path: "state.json")
        try FileManager.default.createDirectory(at: elsewhere, withIntermediateDirectories: true)
        try Data("first".utf8).write(to: linked)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: linked)

        try await LiveRuntimeStateFile(folder: folder).write(Data("second".utf8))

        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: link.path) == linked.path)
        #expect(try Data(contentsOf: linked) == Data("second".utf8))
    }

    @Test func `setting the file aside keeps its bytes under the bad name, replacing an older copy`() async throws {
        defer { removeFolder() }
        let file = LiveRuntimeStateFile(folder: folder)
        try await file.write(Data("older".utf8))
        try await file.setAside()
        try await file.write(Data("damaged".utf8))

        try await file.setAside()

        #expect(try await file.read() == nil)
        #expect(try Data(contentsOf: folder.appending(path: "state.json.bad")) == Data("damaged".utf8))
    }
}
