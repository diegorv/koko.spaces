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

    /// The built-in settings by default: no border, a width of 4, no inset,
    /// an accordion padding of 30, no templates of your own, today's
    /// hotkeys, no variants.
    package init(
        focusBorderColor: FocusBorderSettings.Color? = nil, focusBorderWidth: Double = FocusBorderSettings.defaultWidth,
        barTopInset: Double = 0, accordionPadding: Double = AccordionPadding.defaultPoints, templates: [Template] = [],
        hotkeys: HotkeySettings = HotkeySettings(), variants: [Int: [VariantDefinition]] = [:]
    ) {
        self.focusBorderColor = focusBorderColor
        self.focusBorderWidth = focusBorderWidth
        self.barTopInset = barTopInset
        self.accordionPadding = accordionPadding
        self.templates = templates
        self.hotkeys = hotkeys
        self.variants = variants
    }

    /// The border the focus border draws; nil without a colour, so no
    /// colour, no border.
    package var focusBorder: FocusBorderSettings.Style? {
        focusBorderColor.map { FocusBorderSettings.Style(color: $0, width: focusBorderWidth) }
    }

    /// The Settings window's Restore defaults: the built-in hotkeys, focus
    /// border, bar top inset and accordion padding, with your templates
    /// (their accordions too) and the variants kept.
    package var withDefaultsRestored: UserSettings { UserSettings(templates: templates, variants: variants) }

    /// The first-launch copy of the `focusBorderColor`, `focusBorderWidth`
    /// and `barTopInset` defaults keys' raw values, each nil when its key is
    /// absent. A value counts exactly as it did when koko read the keys.
    package init(defaultsFocusBorderColor: Any?, defaultsFocusBorderWidth: Any?, defaultsBarTopInset: Any?) {
        self.init(
            focusBorderColor: FocusBorderSettings.color(fromDefaultsValue: defaultsFocusBorderColor),
            focusBorderWidth: FocusBorderSettings.width(fromDefaultsValue: defaultsFocusBorderWidth),
            barTopInset: BarTopInset.points(fromDefaultsValue: defaultsBarTopInset))
    }
}
