import KokoCore
import KokoPlatform

/// Hands the Engine the displays a test sets, as if read from macOS. A
/// class, so a test can plug and unplug displays while koko runs.
@MainActor
final class FakeDisplayProvider: DisplayProvider {
    var displays: [Display]

    init(displays: [Display]) {
        self.displays = displays
    }

    func currentDisplays() -> [Display] {
        displays
    }
}
