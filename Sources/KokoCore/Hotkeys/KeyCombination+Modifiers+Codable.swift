import Foundation

/// The modifier names, written in ⌃⌥⌘⇧ order and read in any order:
/// `control`, `option`, `command`, `shift`.
extension KeyCombination.Modifiers: Codable {
    private static let names: [(KeyCombination.Modifiers, String)] = [
        (.control, "control"), (.option, "option"), (.command, "command"), (.shift, "shift"),
    ]

    package init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        var modifiers: KeyCombination.Modifiers = []
        for name in try container.decode([String].self) {
            guard let modifier = Self.names.first(where: { $0.1 == name })?.0 else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown modifier \(name).")
            }
            modifiers.insert(modifier)
        }
        self = modifiers
    }

    package func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(Self.names.filter { contains($0.0) }.map(\.1))
    }
}
