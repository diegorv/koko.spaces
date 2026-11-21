/// One row of the bindings table: a key combination and the event it sends.
package struct HotkeyBinding: Equatable, Sendable {
    package let keys: KeyCombination
    package let event: Event

    package init(keys: KeyCombination, event: Event) {
        self.keys = keys
        self.event = event
    }

    /// The bindings that exist only while build mode is on: Esc leaves it,
    /// whatever app is focused. Return is never bound, so Spotlight can still
    /// open an app while the user builds (OQ-13).
    package static let buildMode = [HotkeyBinding(keys: .escape, event: .setBuildMode(false))]
}
