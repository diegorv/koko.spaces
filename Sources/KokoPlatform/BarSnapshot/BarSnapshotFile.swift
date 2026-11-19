import Foundation

/// `snapshot.json`, the desk the status bar reads (SW-15, ADR-0009). The
/// live implementation sits next to `state.json`; a fake keeps the bytes in
/// memory. koko only writes it, never reads it back.
@MainActor
package protocol BarSnapshotFile: AnyObject {
    /// Replaces the file's bytes atomically, so the bar never reads half a file (SW-33).
    func write(_ data: Data) async throws
}
