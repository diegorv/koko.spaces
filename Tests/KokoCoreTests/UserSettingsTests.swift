import Foundation
import KokoCore
import Testing

/// The first-launch copy of the three defaults keys into the settings, and
/// the border style the settings give.
struct UserSettingsTests {
    private let orange = FocusBorderSettings.Color(red: 1, green: 128 / 255, blue: 0, alpha: 1)
    private let blue = FocusBorderSettings.Color(red: 0, green: 0, blue: 1, alpha: 0.5)

    @Test func `a colour and a width give the border style`() {
        let settings = UserSettings(focusBorderColor: orange, focusBorderWidth: 6)

        #expect(settings.focusBorder == FocusBorderSettings.Style(color: orange, width: 6))
    }

    @Test func `updating the colour or the width gives the new border style`() {
        var settings = UserSettings(focusBorderColor: orange, focusBorderWidth: 6)

        settings.focusBorderColor = blue
        #expect(settings.focusBorder == FocusBorderSettings.Style(color: blue, width: 6))
        settings.focusBorderWidth = 2.5
        #expect(settings.focusBorder == FocusBorderSettings.Style(color: blue, width: 2.5))
    }

    @Test func `clearing the colour removes the border`() {
        var settings = UserSettings(focusBorderColor: orange, focusBorderWidth: 6)

        settings.focusBorderColor = nil

        #expect(settings.focusBorder == nil)
        #expect(UserSettings().focusBorder == nil)
    }

    @Test func `no defaults values give the built-in settings`() {
        #expect(
            UserSettings(defaultsFocusBorderColor: nil, defaultsFocusBorderWidth: nil, defaultsBarTopInset: nil)
                == UserSettings())
    }

    @Test func `the defaults values become the settings`() {
        let settings = UserSettings(
            defaultsFocusBorderColor: "#FF8000", defaultsFocusBorderWidth: "6",
            defaultsBarTopInset: NSNumber(value: 54))

        #expect(
            settings
                == UserSettings(
                    focusBorderColor: FocusBorderSettings.Color(red: 1, green: 128 / 255, blue: 0, alpha: 1),
                    focusBorderWidth: 6, barTopInset: 54))
    }

    @Test func `values the defaults keys rejected are rejected the same way`() {
        let settings = UserSettings(
            defaultsFocusBorderColor: "orange", defaultsFocusBorderWidth: NSNumber(value: 0),
            defaultsBarTopInset: "high")

        #expect(settings == UserSettings())
    }
}
