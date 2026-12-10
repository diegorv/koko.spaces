import Foundation

/// `snapshot.json` in the folder named after the bundle id in Application
/// Support, next to `state.json`. Writing waits on the disk, so it runs off
/// the main actor (SW-3, SW-45).
package final class LiveBarSnapshotFile: BarSnapshotFile {
    package nonisolated let url: URL

    package init(folder: URL) {
        url = folder.appending(path: "snapshot.json")
    }

    /// The file for `bundleID` in the user's Application Support folder.
    package convenience init(bundleID: String) {
        self.init(folder: URL.applicationSupportDirectory.appending(path: bundleID, directoryHint: .isDirectory))
    }

    @concurrent package nonisolated func write(_ data: Data) async throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        // Through a symbolic link, so a file kept elsewhere and linked here stays linked.
        try data.write(to: url.resolvingSymlinksInPath(), options: .atomic)
    }
}
