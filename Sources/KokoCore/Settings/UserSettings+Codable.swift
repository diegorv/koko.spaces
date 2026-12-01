import Foundation

/// Flat keys named like the defaults keys they replace. Every field but
/// `schemaVersion` may be missing and then takes its built-in value (SW-35),
/// so a later field is an added key, not a new version. `preferredDisplays`
/// is read only, from a file an older build wrote: the preferences moved
/// into the profiles.
extension UserSettings: Codable {
    private enum CodingKeys: String, CodingKey {
        case schemaVersion, focusBorderColor, focusBorderWidth, barTopInset, accordionPadding, templates, hotkeys,
            variants, variantMirrorReceipt, appRules, preferredDisplays, profiles, activeProfile, waitingPlaceSeconds,
            provisionalPlaceSeconds, fillFrameTolerance, restoreBurstSeconds, restoreBurstGapSeconds,
            restoreBurstStartSeconds, pointerFollowsDisplay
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
                ?? builtIn.variants,
            // An entry koko cannot use is dropped alone, and a list or object
            // of the wrong type is none: the Settings window shows what is left.
            appRules: AppRule.decode(from: container, forKey: .appRules))
        variantMirrorReceipt = try? container.decodeIfPresent(UUID.self, forKey: .variantMirrorReceipt)
        // A profiles entry that does not decode is none, and an active
        // profile no profile is named is none, so the displays stay unclassified.
        profiles = Self.profiles(
            (try? container.decodeIfPresent([DisplayProfile].self, forKey: .profiles)) ?? [],
            takingPreferences: Self.preferredDisplays(
                (try? container.decodeIfPresent([String: String].self, forKey: .preferredDisplays)) ?? [:]))
        let active = try? container.decodeIfPresent(String.self, forKey: .activeProfile)
        activeProfile = profiles.contains { $0.name == active } ? active : nil
        // A time that does not decode, or that is negative, not finite or
        // above one day, is the default.
        waitingPlaceSeconds =
            (try? container.decodeIfPresent(Double.self, forKey: .waitingPlaceSeconds))
            .flatMap { WaitingPlaceSettings.isValid($0) ? $0 : nil } ?? builtIn.waitingPlaceSeconds
        provisionalPlaceSeconds =
            (try? container.decodeIfPresent(Double.self, forKey: .provisionalPlaceSeconds))
            .flatMap { WaitingPlaceSettings.isValid($0) ? $0 : nil } ?? builtIn.provisionalPlaceSeconds
        // A tolerance that does not decode, or that is negative, not finite
        // or above 1 000 pt, is the default.
        fillFrameTolerance =
            (try? container.decodeIfPresent(Double.self, forKey: .fillFrameTolerance))
            .flatMap { WaitingPlaceSettings.isValid($0, atMost: WaitingPlaceSettings.maximumFrameTolerance) ? $0 : nil }
            ?? builtIn.fillFrameTolerance
        // The burst times are read as the place times are.
        restoreBurstSeconds =
            (try? container.decodeIfPresent(Double.self, forKey: .restoreBurstSeconds))
            .flatMap { WaitingPlaceSettings.isValid($0) ? $0 : nil } ?? builtIn.restoreBurstSeconds
        restoreBurstGapSeconds =
            (try? container.decodeIfPresent(Double.self, forKey: .restoreBurstGapSeconds))
            .flatMap { WaitingPlaceSettings.isValid($0) ? $0 : nil } ?? builtIn.restoreBurstGapSeconds
        restoreBurstStartSeconds =
            (try? container.decodeIfPresent(Double.self, forKey: .restoreBurstStartSeconds))
            .flatMap { WaitingPlaceSettings.isValid($0) ? $0 : nil } ?? builtIn.restoreBurstStartSeconds
        // Anything but a JSON Boolean, `0` and `1` too, is the default.
        pointerFollowsDisplay =
            (try? container.decodeIfPresent(Bool.self, forKey: .pointerFollowsDisplay))
            ?? builtIn.pointerFollowsDisplay
    }

    /// `profiles` with an older build's preferred displays moved in: each
    /// display goes to every profile with a rule whose UUIDs hold its UUID,
    /// as the slot of the first such rule, unless the profile has its own
    /// preference for that number. A display no UUID rule names is dropped:
    /// a name rule cannot match a display key, since the settings keep no
    /// display names.
    private static func profiles(
        _ profiles: [DisplayProfile], takingPreferences preferred: [Int: DisplayID]
    ) -> [DisplayProfile] {
        guard !preferred.isEmpty else { return profiles }
        return profiles.map { profile in
            var profile = profile
            for (number, display) in preferred where profile.preferredDisplays[number] == nil {
                profile.preferredDisplays[number] = profile.rules.first { $0.uuids.contains(display.uuid) }?.slot
            }
            return profile
        }
    }

    /// The preferred displays of an older file's `preferredDisplays` object,
    /// from a workspace number to a `DisplayID.key`: a key that is not a
    /// number in `AppRule.numbers` or a value `DisplayID(key:)` refuses is dropped.
    private static func preferredDisplays(_ object: [String: String]) -> [Int: DisplayID] {
        var displays: [Int: DisplayID] = [:]
        for (key, value) in object {
            guard let number = Int(key), AppRule.numbers.contains(number), let display = DisplayID(key: value)
            else { continue }
            displays[number] = display
        }
        return displays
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
        try container.encodeIfPresent(variantMirrorReceipt, forKey: .variantMirrorReceipt)
        try container.encode(appRules, forKey: .appRules)
        try container.encode(profiles, forKey: .profiles)
        try container.encodeIfPresent(activeProfile, forKey: .activeProfile)
        try container.encode(waitingPlaceSeconds, forKey: .waitingPlaceSeconds)
        try container.encode(provisionalPlaceSeconds, forKey: .provisionalPlaceSeconds)
        try container.encode(fillFrameTolerance, forKey: .fillFrameTolerance)
        try container.encode(restoreBurstSeconds, forKey: .restoreBurstSeconds)
        try container.encode(restoreBurstGapSeconds, forKey: .restoreBurstGapSeconds)
        try container.encode(restoreBurstStartSeconds, forKey: .restoreBurstStartSeconds)
        try container.encode(pointerFollowsDisplay, forKey: .pointerFollowsDisplay)
    }

    /// `#RRGGBB` when opaque, else `#RRGGBBAA`: what `FocusBorderSettings.color` reads.
    private static func hex(_ color: FocusBorderSettings.Color) -> String {
        let pairs =
            color.alpha == 1
            ? [color.red, color.green, color.blue] : [color.red, color.green, color.blue, color.alpha]
        return "#" + pairs.map { String(format: "%02X", Int(($0 * 255).rounded())) }.joined()
    }
}
