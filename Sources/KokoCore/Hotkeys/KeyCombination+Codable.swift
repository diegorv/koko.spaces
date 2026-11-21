import Foundation

/// `{"key": "N", "modifiers": ["control", "option", "command"]}`: the key as
/// the one character `key` holds, the modifiers as their names. A letter
/// is read in either case, since its key is the same.
extension KeyCombination: Codable {
    private enum CodingKeys: String, CodingKey {
        case key, modifiers
    }

    package init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let key = try container.decode(String.self, forKey: .key).uppercased()
        guard key.count == 1, let character = key.first else {
            throw DecodingError.dataCorruptedError(
                forKey: .key, in: container, debugDescription: "A key is one character.")
        }
        self.init(character, modifiers: try container.decode(Modifiers.self, forKey: .modifiers))
    }

    package func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(String(key), forKey: .key)
        try container.encode(modifiers, forKey: .modifiers)
    }
}
