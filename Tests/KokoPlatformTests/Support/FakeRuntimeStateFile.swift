import Foundation
import KokoCore
import KokoPlatform

/// A runtime-state file in memory (SW-22): it holds the bytes, the copy set
/// aside under the `.bad` name, and counts reads and writes. It can hold
/// its writes until a test releases them. Given a call log, it records each
/// write that lands there.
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
    /// While true, each write is counted, then waits until `release()`
    /// before it lands.
    var holdsWrites = false
    private var held: [CheckedContinuation<Void, Never>] = []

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
        if holdsWrites { await withCheckedContinuation { held.append($0) } }
        if let writeError { throw writeError }
        contents = data
        log?.record(.stateWritten)
    }

    /// Lets every held write land, and stops holding new ones.
    func release() {
        holdsWrites = false
        let held = held
        self.held = []
        for write in held { write.resume() }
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
