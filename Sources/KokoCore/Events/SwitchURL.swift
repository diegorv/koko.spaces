import Foundation

/// `koko://switch?number=N[&display=<uuid>%23<index>]` (ADR-0009): the URL
/// the bar's pills open to switch workspaces, handled as
/// `Event.switchToNumber(N, display:)`.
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

    /// The display the first `display` query item names by its key
    /// (`DisplayID.key`), or nil when there is none or it is malformed. A raw
    /// `#` starts the URL's fragment, so the key's `#` must come as `%23`;
    /// unencoded, the value has no index and is malformed. Whether that
    /// display is connected is the core's to decide.
    package static func display(in url: URL) -> DisplayID? {
        URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?
            .first(where: { $0.name == "display" })?.value
            .flatMap(DisplayID.init(key:))
    }
}
