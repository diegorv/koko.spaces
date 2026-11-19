import Foundation
import KokoCore
import KokoPlatform

/// A runtime-state file in memory (SW-22): it holds the bytes, the copy set
/// aside under the `.bad` name, and counts reads and writes. Given a call
/// log, it records each write that lands there.
@MainActor
final class FakeRuntimeStateFile: RuntimeStateFile {
    private let log: CallLog?
    /// The file's bytes; nil when there is no file.
    var contents: Data?
    /// The bytes last set aside under the `.bad` name.
    private(set) var badContents: Data?
    private(set) var readCount = 0
    private(set) var writeCount = 0
    /// The error every write fails with, after it is counted; nil lets them succeed.
    var writeError: (any Error)?

    init(contents: Data? = nil, log: CallLog? = nil) {
        self.contents = contents
        self.log = log
    }

    func read() async throws -> Data? {
        readCount += 1
        return contents
    }

    func write(_ data: Data) async throws {
        writeCount += 1
        if let writeError { throw writeError }
        contents = data
        log?.record(.stateWritten)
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
