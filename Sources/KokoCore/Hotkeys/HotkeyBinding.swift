/// One row of the bindings table: a key combination and the event it sends.
package struct HotkeyBinding: Equatable, Sendable {
    package let keys: KeyCombination
    package let event: Event

    package init(keys: KeyCombination, event: Event) {
        self.keys = keys
        self.event = event
    }

    /// The bindings table: ⌃⌥⌘1–9 switch to workspace n,
    /// ⌃⌥⌘⇧1–9 send the front window to it, ⌃⌥⌘N creates a workspace,
    /// ⌃⌥⌘M toggles build mode, ⌃⌥⌘0 shows all, ⌃⌥⌘B switches back to
    /// the previous workspace and ⌃⌥⌘C cycles the windows stacked in the
    /// front window's zone. It is data, so that MVP 05 can make the hotkeys
    /// configurable.
    package static let table: [HotkeyBinding] = {
        let hyper: KeyCombination.Modifiers = [.control, .option, .command]
        let digits = (1...9).map { number in (number, Character(String(number))) }
        let switches = digits.map { number, digit in
            HotkeyBinding(keys: KeyCombination(digit, modifiers: hyper), event: .switchToNumber(number))
        }
        let sends = digits.map { number, digit in
            HotkeyBinding(
                keys: KeyCombination(digit, modifiers: hyper.union(.shift)), event: .sendFrontWindow(toNumber: number))
        }
        return switches + sends + [
            HotkeyBinding(keys: KeyCombination("N", modifiers: hyper), event: .newWorkspace),
            HotkeyBinding(keys: KeyCombination("M", modifiers: hyper), event: .toggleBuildMode),
            HotkeyBinding(keys: KeyCombination("0", modifiers: hyper), event: .showAll),
            HotkeyBinding(keys: KeyCombination("B", modifiers: hyper), event: .switchToPrevious),
            HotkeyBinding(keys: KeyCombination("C", modifiers: hyper), event: .cycleZone),
        ]
    }()

    /// The bindings that exist only while build mode is on: Esc leaves it,
    /// whatever app is focused. Return is never bound, so Spotlight can still
    /// open an app while the user builds (OQ-13).
    package static let buildMode = [HotkeyBinding(keys: .escape, event: .setBuildMode(false))]
}
