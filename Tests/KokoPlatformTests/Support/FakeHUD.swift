import KokoPlatform

/// Records every announcement instead of drawing it.
@MainActor
final class FakeHUD: HUD {
    private(set) var announcements: [String] = []

    func announce(_ text: String) {
        announcements.append(text)
    }
}
