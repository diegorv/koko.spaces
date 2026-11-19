import Foundation
import KokoCore
import KokoPlatform

/// A snapshot file in memory (SW-22): it keeps each snapshot written, can
/// fail its writes, and can hold them until a test releases them.
@MainActor
final class FakeBarSnapshotFile: BarSnapshotFile {
    private let log: CallLog?
    /// Every snapshot written, in the order the writes finished.
    private(set) var written: [BarSnapshot] = []
    /// The error every write fails with; nil lets them succeed.
    var error: (any Error)?
    /// While true, each write waits until `release()` before it finishes.
    var holdsWrites = false
    private var held: [CheckedContinuation<Void, Never>] = []
    /// Writes started and not yet finished.
    private(set) var inFlight = 0
    /// The most writes ever in flight at once.
    private(set) var maxInFlight = 0

    init(log: CallLog? = nil) {
        self.log = log
    }

    func write(_ data: Data) async throws {
        inFlight += 1
        maxInFlight = max(maxInFlight, inFlight)
        defer { inFlight -= 1 }
        if holdsWrites { await withCheckedContinuation { held.append($0) } }
        if let error { throw error }
        written.append(try JSONDecoder().decode(BarSnapshot.self, from: data))
        log?.record(.snapshotWritten)
    }

    /// Lets every held write finish, and stops holding new ones.
    func release() {
        holdsWrites = false
        let held = held
        self.held = []
        for write in held { write.resume() }
    }
}
