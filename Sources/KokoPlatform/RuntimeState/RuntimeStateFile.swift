import Foundation

/// The one file that holds the runtime state (SW-15, SW-34). The live
/// implementation is `state.json` in Application Support; a fake keeps the
/// bytes in memory. Coding is the Engine's, so both share it.
@MainActor
package protocol RuntimeStateFile: AnyObject {
    /// The file's bytes; nil when there is no file yet.
    func read() async throws -> Data?

    /// Replaces the file's bytes atomically, so a crash never leaves half a file (SW-33).
    func write(_ data: Data) async throws

    /// Keeps the file's bytes aside under a `.bad` name, replacing an older
    /// copy, and leaves no runtime state behind (story 83).
    func setAside() async throws
}
