import KokoPlatform

/// Reports whatever tiling state a test tells it to.
@MainActor
final class FakeNativeTilingDetector: NativeTilingDetector {
    private var onChange: (@MainActor (Bool) -> Void)?
    var initial: Bool

    init(initial: Bool) {
        self.initial = initial
    }

    func start(onChange: @escaping @MainActor (Bool) -> Void) {
        self.onChange = onChange
        onChange(initial)
    }

    func report(_ isOn: Bool) {
        onChange?(isOn)
    }
}
