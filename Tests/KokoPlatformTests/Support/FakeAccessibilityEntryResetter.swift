import KokoPlatform

/// Counts resets instead of touching TCC.
@MainActor
final class FakeAccessibilityEntryResetter: AccessibilityEntryResetter {
    private(set) var resets = 0

    func resetEntry() {
        resets += 1
    }
}
