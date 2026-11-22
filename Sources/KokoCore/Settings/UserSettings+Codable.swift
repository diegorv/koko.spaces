import Foundation

/// Flat keys named like the defaults keys they replace. Every field but
/// `schemaVersion` may be missing and then takes its built-in value (SW-35),
/// so a later field is an added key, not a new version.
extension UserSettings: Codable {
    private enum CodingKeys: String, CodingKey {
        case schemaVersion, focusBorderColor, focusBorderWidth, barTopInset, accordionPadding, templates, hotkeys,
            variants
    }

    package init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let builtIn = UserSettings()
        // A hand-edited value counts as the defaults keys' did: a bad colour
        // is no border, a width that is not positive is the default.
        let color = try container.decodeIfPresent(String.self, forKey: .focusBorderColor)
        let width = try container.decodeIfPresent(Double.self, forKey: .focusBorderWidth)
        self.init(
            focusBorderColor: FocusBorderSettings.color(fromDefaultsValue: color),
            focusBorderWidth: width.map { FocusBorderSettings.width(fromDefaultsValue: $0) }
                ?? builtIn.focusBorderWidth,
            barTopInset: try container.decodeIfPresent(Double.self, forKey: .barTopInset) ?? builtIn.barTopInset,
            // A padding that does not decode, or that is negative or not finite, is the default.
            accordionPadding: (try? container.decodeIfPresent(Double.self, forKey: .accordionPadding))
                .flatMap { AccordionPadding.isValid($0) ? $0 : nil } ?? builtIn.accordionPadding,
            templates: try container.decodeIfPresent([Template].self, forKey: .templates) ?? builtIn.templates,
            // A hotkeys entry that does not decode is the default hotkeys, so a
            // typo in a hand-edited hotkey does not set the templates aside too.
            hotkeys: (try? container.decodeIfPresent(HotkeySettings.self, forKey: .hotkeys)) ?? builtIn.hotkeys,
            // Likewise a variants entry that does not decode is none; koko's
            // next variant write replaces it.
            variants: (try? container.decodeIfPresent([Int: [VariantDefinition]].self, forKey: .variants))
                ?? builtIn.variants)
    }

    package func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(SettingsCodec.currentSchemaVersion, forKey: .schemaVersion)
        try container.encodeIfPresent(focusBorderColor.map(Self.hex), forKey: .focusBorderColor)
        try container.encode(focusBorderWidth, forKey: .focusBorderWidth)
        try container.encode(barTopInset, forKey: .barTopInset)
        try container.encode(accordionPadding, forKey: .accordionPadding)
        try container.encode(templates, forKey: .templates)
        try container.encode(hotkeys, forKey: .hotkeys)
        try container.encode(variants, forKey: .variants)
    }

    /// `#RRGGBB` when opaque, else `#RRGGBBAA`: what `FocusBorderSettings.color` reads.
    private static func hex(_ color: FocusBorderSettings.Color) -> String {
        let pairs =
            color.alpha == 1
            ? [color.red, color.green, color.blue] : [color.red, color.green, color.blue, color.alpha]
        return "#" + pairs.map { String(format: "%02X", Int(($0 * 255).rounded())) }.joined()
    }
}
