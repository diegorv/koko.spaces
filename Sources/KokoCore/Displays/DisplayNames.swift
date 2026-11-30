import Foundation

/// What the screen (the status menu, the Settings window, the HUD) shows for
/// a slot, a display and a combination
/// (`.scratch/settings-ux-redesign/spec.md`, "Words"). The CLI, `state.json`
/// and `settings.json` keep slots and combinations as they are; no screen
/// text shows a display key.
package enum DisplayNames {
    /// What a display with no slot and no name from macOS reads.
    package static let unnamed = "Unnamed display"

    /// A slot as the screen shows it: `built-in` reads `Built-in`, any other
    /// slot (`Alienware`, a duplicate-rule `Alienware#0`) as written.
    package static func slot(_ slot: String) -> String {
        slot == SlotRule.builtIn ? "Built-in" : slot
    }

    /// One connected display: its slot (`slot(_:)`), else the name macOS
    /// gives it, else `unnamed`.
    package static func display(_ display: Display, slot: String?) -> String {
        if let slot { return Self.slot(slot) }
        if let name = display.name, !name.isEmpty { return name }
        return unnamed
    }

    /// The parts of `combination`, each its raw key (a slot, or an
    /// unclassified display's key) and its screen name. When `connected`
    /// (in reading order) is that combination, by their slots in `slots` or
    /// display keys, the parts follow `connected` and are named by
    /// `display(_:slot:)`; otherwise they are the stored parts in stored
    /// order, a display key reading `unnamed`.
    package static func parts(_ combination: String, connected: [Display], slots: [DisplayID: String])
        -> [(key: String, name: String)]
    {
        guard !combination.isEmpty else { return [] }
        let keys = connected.map { slots[$0.id] ?? $0.id.key }
        if keys.sorted().joined(separator: ",") == combination {
            return zip(connected, keys).map { display, key in
                (key, Self.display(display, slot: slots[display.id]))
            }
        }
        return combination.split(separator: ",", omittingEmptySubsequences: false).map { part in
            let key = String(part)
            return (key, isDisplayKey(key) ? unnamed : slot(key))
        }
    }

    /// `combination` as the screen shows it: its parts' names (`parts`)
    /// joined by ` + `, such as `Alienware + Built-in`; `""` for `""`.
    package static func combination(_ combination: String, connected: [Display], slots: [DisplayID: String])
        -> String
    {
        parts(combination, connected: connected, slots: slots).map(\.name).joined(separator: " + ")
    }

    /// An unclassified display's key, `<uuid>#<index>`, as a combination
    /// stores it; a duplicate-rule slot such as `Alienware#0` is not one.
    private static func isDisplayKey(_ key: String) -> Bool {
        guard let id = DisplayID(key: key) else { return false }
        return UUID(uuidString: id.uuid) != nil
    }
}
