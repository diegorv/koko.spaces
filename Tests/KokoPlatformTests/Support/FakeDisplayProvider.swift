import KokoCore
import KokoPlatform

/// Hands the Engine a fixed set of displays, as if read from macOS.
struct FakeDisplayProvider: DisplayProvider {
    var displays: [Display]

    func currentDisplays() -> [Display] {
        displays
    }
}
