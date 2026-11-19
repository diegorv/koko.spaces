import Foundation

/// `koko://switch?number=N` (ADR-0009): the URL the bar's pills open to
/// switch workspaces, handled as `Event.switchToNumber(N)`.
package enum SwitchURL {
    /// The workspace number a switch URL names, or nil for any other URL.
    /// The scheme and host compare case-insensitively, as URL schemes and
    /// hosts do; any path, a slash alone included, makes it not a switch URL.
    /// The number is the first `number` query item, in 1...9 like the hotkeys.
    package static func number(in url: URL) -> Int? {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
            components.scheme?.lowercased() == "koko",
            components.host?.lowercased() == "switch",
            components.path.isEmpty,
            let value = components.queryItems?.first(where: { $0.name == "number" })?.value,
            let number = Int(value),
            (1...9).contains(number)
        else { return nil }
        return number
    }
}
