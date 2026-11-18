import KokoPlatform

/// Reports whatever trust a test tells it to.
@MainActor
final class FakeTrustSource: TrustSource {
    private var onChange: (@MainActor (Bool) -> Void)?
    /// The reading `start` reports first.
    var initial: Bool

    init(initial: Bool) {
        self.initial = initial
    }

    func start(onChange: @escaping @MainActor (Bool) -> Void) {
        self.onChange = onChange
        onChange(initial)
    }

    /// Reports a new reading, as the live source does only when it changed.
    func report(_ isTrusted: Bool) {
        onChange?(isTrusted)
    }
}
