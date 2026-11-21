import Foundation

/// The user's settings, kept in `settings.json` next to the runtime state
/// (SW-34) and read once at launch. Named apart from SwiftUI's `Settings`
/// scene, which the app target also sees.
package struct UserSettings: Equatable, Sendable {
    /// The focus border's colour; nil means no border.
    package var focusBorderColor: FocusBorderSettings.Color?
    /// The focus border's width in points.
    package var focusBorderWidth: Double
    /// Points cut from the top of each display's visible frame (ADR-0009).
    package var barTopInset: Double

    /// The built-in settings by default: no border, a width of 4, no inset.
    package init(
        focusBorderColor: FocusBorderSettings.Color? = nil, focusBorderWidth: Double = FocusBorderSettings.defaultWidth,
        barTopInset: Double = 0
    ) {
        self.focusBorderColor = focusBorderColor
        self.focusBorderWidth = focusBorderWidth
        self.barTopInset = barTopInset
    }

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
