import Foundation
import KokoCore
import KokoPlatform

/// A runtime-state file in memory (SW-22): it holds the bytes, the copy set
/// aside under the `.bad` name, and counts reads and writes.
@MainActor
final class FakeRuntimeStateFile: RuntimeStateFile {
    /// The file's bytes; nil when there is no file.
    var contents: Data?
    /// The bytes last set aside under the `.bad` name.
    private(set) var badContents: Data?
    private(set) var readCount = 0
    private(set) var writeCount = 0

    init(contents: Data? = nil) {
        self.contents = contents
    }

    func read() async throws -> Data? {
        readCount += 1
        return contents
    }

    func write(_ data: Data) async throws {
        writeCount += 1
        contents = data
    }

    func setAside() async throws {
        badContents = contents
        contents = nil
    }

    /// The runtime state as last written.
    func writtenState() throws -> WorkspaceState? {
        try contents.map { try RuntimeStateCodec.decode($0) }
    }
}
