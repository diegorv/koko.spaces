import Foundation

/// `state.json` in the folder named after the bundle id in Application
/// Support (SW-32). Every call waits on the disk, so it runs off the main
/// actor (SW-3, SW-45).
package final class LiveRuntimeStateFile: RuntimeStateFile {
    package nonisolated let url: URL
    /// Where an undecodable file is kept.
    package nonisolated var badURL: URL { url.appendingPathExtension("bad") }

    package init(folder: URL) {
        url = folder.appending(path: "state.json")
    }

    /// The file for `bundleID` in the user's Application Support folder.
    package convenience init(bundleID: String) {
        self.init(folder: URL.applicationSupportDirectory.appending(path: bundleID, directoryHint: .isDirectory))
    }

    @concurrent package nonisolated func read() async throws -> Data? {
        do {
            return try Data(contentsOf: url)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return nil
        }
    }

    @concurrent package nonisolated func write(_ data: Data) async throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        // Through a symbolic link, so a file kept elsewhere and linked here stays linked.
        try data.write(to: url.resolvingSymlinksInPath(), options: .atomic)
    }

    @concurrent package nonisolated func setAside() async throws {
        let files = FileManager.default
        if files.fileExists(atPath: badURL.path) { try files.removeItem(at: badURL) }
        try files.moveItem(at: url, to: badURL)
    }
}
