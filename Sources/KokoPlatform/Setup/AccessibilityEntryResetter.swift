/// Resets koko's own entry in the Accessibility list, and no other app's
/// (SW-15). Nothing resets it automatically: the setup window's "Reset
/// entry…" does, through `resetEntryAfterConfirming(_:)` (story 7).
@MainActor
package protocol AccessibilityEntryResetter: AnyObject {
    /// Resets the entry at once. Call `resetEntryAfterConfirming(_:)` instead.
    func resetEntry()
}

extension AccessibilityEntryResetter {
    /// Asks `confirm` first and resets the entry only on a yes; this is the
    /// one place that calls `resetEntry()`.
    package func resetEntryAfterConfirming(_ confirm: () -> Bool) {
        guard confirm() else { return }
        resetEntry()
    }
}
