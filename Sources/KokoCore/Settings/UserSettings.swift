import Foundation

/// The user's settings, kept in `settings.json` next to the runtime state
/// (SW-34), read once at launch and changed from the Settings window.
/// Named apart from SwiftUI's `Settings` scene, which the app target also
/// sees.
package struct UserSettings: Equatable, Sendable {
    /// The focus border's colour; nil means no border.
    package var focusBorderColor: FocusBorderSettings.Color?
    /// The focus border's width in points.
    package var focusBorderWidth: Double
    /// Points cut from the top of each display's visible frame (ADR-0009).
    package var barTopInset: Double
    /// How far each window of an accordion zone is offset from the next, in
    /// points (`AccordionPadding`).
    package var accordionPadding: Double
    /// Your own templates, in the order they were saved; the build-mode
    /// panel lists them after the built-in ones.
    package var templates: [Template]
    /// The hotkeys, read at launch and recorded in the Settings window.
    package var hotkeys: HotkeySettings
    /// The variants of each numbered workspace, by number, in order: a copy
    /// of the runtime state's, which koko writes and reads back at launch.
    package var variants: [Int: [VariantDefinition]]
    /// The runtime intent that wrote the current mirror. A hand edit may change its definitions later.
    package var variantMirrorReceipt: UUID?
    /// The app rules, in the order they were added, at most one per app.
    package var appRules: [AppRule]
    /// The display each numbered workspace prefers, by number: a hidden
    /// workspace a ruled window opens for is shown there when it is connected.
    package var preferredDisplays: [Int: DisplayID]
    /// The display profiles, in the order they were added, each with its
    /// slot rules.
    package var profiles: [DisplayProfile]
    /// The name of the profile whose rules give the slots; nil for none.
    package var activeProfile: String?

    /// The built-in settings by default: no border, a width of 3, no inset,
    /// an accordion padding of 30, no templates of your own, today's
    /// hotkeys, no variants, no app rules, no preferred displays, no profiles.
    package init(
        focusBorderColor: FocusBorderSettings.Color? = nil, focusBorderWidth: Double = FocusBorderSettings.defaultWidth,
        barTopInset: Double = 0, accordionPadding: Double = AccordionPadding.defaultPoints, templates: [Template] = [],
        hotkeys: HotkeySettings = HotkeySettings(), variants: [Int: [VariantDefinition]] = [:],
        appRules: [AppRule] = [], preferredDisplays: [Int: DisplayID] = [:], profiles: [DisplayProfile] = [],
        activeProfile: String? = nil
    ) {
        self.focusBorderColor = focusBorderColor
        self.focusBorderWidth = focusBorderWidth
        self.barTopInset = barTopInset
        self.accordionPadding = accordionPadding
        self.templates = templates
        self.hotkeys = hotkeys
        self.variants = variants
        self.appRules = appRules
        self.preferredDisplays = preferredDisplays
        self.profiles = profiles
        self.activeProfile = activeProfile
    }

    /// The border the focus border draws; nil without a colour, so no
    /// colour, no border.
    package var focusBorder: FocusBorderSettings.Style? {
        focusBorderColor.map { FocusBorderSettings.Style(color: $0, width: focusBorderWidth) }
    }

    /// The Settings window's Restore defaults: the built-in hotkeys, focus
    /// border width and accordion padding, with the focus border colour, the
    /// bar top inset, your templates (their accordions too), the variants,
    /// the app rules, the preferred displays and the profiles kept.
    package var withDefaultsRestored: UserSettings {
        var restored = UserSettings(
            focusBorderColor: focusBorderColor, barTopInset: barTopInset, templates: templates, variants: variants,
            appRules: appRules, preferredDisplays: preferredDisplays, profiles: profiles, activeProfile: activeProfile)
        restored.variantMirrorReceipt = variantMirrorReceipt
        return restored
    }

    /// The first-launch copy of the `focusBorderColor`, `focusBorderWidth`
    /// and `barTopInset` defaults keys' raw values, each nil when its key is
    /// absent. A value counts exactly as it did when koko read the keys,
    /// except that an absent colour key gives `FocusBorderSettings.defaultColor`,
    /// so a new install starts with the border on. Only this first launch
    /// does: in `settings.json` a missing colour is how off is written.
    package init(defaultsFocusBorderColor: Any?, defaultsFocusBorderWidth: Any?, defaultsBarTopInset: Any?) {
        self.init(
            focusBorderColor: defaultsFocusBorderColor == nil
                ? FocusBorderSettings.defaultColor
                : FocusBorderSettings.color(fromDefaultsValue: defaultsFocusBorderColor),
            focusBorderWidth: FocusBorderSettings.width(fromDefaultsValue: defaultsFocusBorderWidth),
            barTopInset: BarTopInset.points(fromDefaultsValue: defaultsBarTopInset))
    }
}
