/// The ⇧ key's state as a test sets it, read where the live code reads the
/// combined session state.
@MainActor
final class FakeShiftKey {
    var isDown = false
    /// How many times `read()` was called.
    private(set) var readCount = 0

    /// The state, counted as one read of the flags.
    func read() -> Bool {
        readCount += 1
        return isDown
    }
}
