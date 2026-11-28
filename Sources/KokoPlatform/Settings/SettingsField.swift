import KokoCore

/// A top-level entry of `settings.json` that a change writes. A save takes
/// koko's value of the fields its change touched and keeps the file's value
/// of the others, so a hand edit made since launch survives.
package enum SettingsField: CaseIterable, Hashable, Sendable {
    case focusBorderColor
    case focusBorderWidth
    case barTopInset
    case accordionPadding
    case templates
    /// The hotkeys as a set: a set is used or refused whole.
    case hotkeys
    /// Every numbered workspace's variants, written whole from the runtime state.
    case variants
    /// The app rules as a list, in order.
    case appRules
    /// The preferred display of every numbered workspace.
    case preferredDisplays
    /// The display profiles as a list, in order, with their rules.
    case profiles
    /// The name of the active profile.
    case activeProfile
}

extension UserSettings {
    /// Replaces the values of `fields` with those of `other`.
    mutating func take(_ fields: Set<SettingsField>, from other: UserSettings) {
        for field in fields {
            switch field {
            case .focusBorderColor: focusBorderColor = other.focusBorderColor
            case .focusBorderWidth: focusBorderWidth = other.focusBorderWidth
            case .barTopInset: barTopInset = other.barTopInset
            case .accordionPadding: accordionPadding = other.accordionPadding
            case .templates: templates = other.templates
            case .hotkeys: hotkeys = other.hotkeys
            case .variants:
                variants = other.variants
                variantMirrorReceipt = other.variantMirrorReceipt
            case .appRules: appRules = other.appRules
            case .preferredDisplays: preferredDisplays = other.preferredDisplays
            case .profiles: profiles = other.profiles
            case .activeProfile: activeProfile = other.activeProfile
            }
        }
    }
}
