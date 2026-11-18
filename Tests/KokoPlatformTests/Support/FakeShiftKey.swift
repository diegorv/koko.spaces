/// The ⇧ key's state as a test sets it, read where the live code reads the
/// combined session state.
@MainActor
final class FakeShiftKey {
    var isDown = false
}
