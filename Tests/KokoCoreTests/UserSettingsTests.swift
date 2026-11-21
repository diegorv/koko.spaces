import Foundation
import KokoCore
import Testing

/// The first-launch copy of the three defaults keys into the settings.
struct UserSettingsTests {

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
