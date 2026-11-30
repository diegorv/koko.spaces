import Foundation
import KokoCore
import Testing

/// The first-launch copy of the three defaults keys into the settings, the
/// border style the settings give, and restoring the default hotkeys and appearance.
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

    @Test func `no defaults values give the built-in settings with the border on in the default colour`() {
        let settings = UserSettings(
            defaultsFocusBorderColor: nil, defaultsFocusBorderWidth: nil, defaultsBarTopInset: nil)

        #expect(settings == UserSettings(focusBorderColor: FocusBorderSettings.defaultColor))
        #expect(
            settings.focusBorder
                == FocusBorderSettings.Style(
                    color: FocusBorderSettings.color(fromDefaultsValue: "#C4A7E7")!, width: 3))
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

    private var customised: UserSettings {
        UserSettings(
            focusBorderColor: orange, focusBorderWidth: 8, barTopInset: 54, accordionPadding: 20,
            templates: [
                Template(
                    name: "Code stack", zones: [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)],
                    accordions: [TemplateAccordion(zone: 2, direction: .vertical)])
            ],
            hotkeys: HotkeySettings(
                switchModifiers: [.control, .option], newWorkspace: KeyCombination("T", modifiers: [.command])),
            variants: [3: [VariantDefinition(name: "stacked", zones: [ZoneRect(0, 0, 1, 1)])]],
            appRules: [AppRule(app: BundleID(rawValue: "com.google.Chrome"), workspace: 2)],
            profiles: [DisplayProfile(name: "trabalho", preferredDisplays: [4: "externo 01"])],
            activeProfile: "trabalho")
    }

    @Test func `restoring the default hotkeys gives today's hotkeys table and changes nothing else`() {
        var settings = customised
        settings.variantMirrorReceipt = UUID()

        let restored = settings.withDefaultHotkeys

        var expected = settings
        expected.hotkeys = HotkeySettings()
        #expect(restored == expected)
        #expect(restored.variantMirrorReceipt == settings.variantMirrorReceipt)
        #expect(restored.hotkeys.bindings == HotkeySettings().bindings)
    }

    @Test func `restoring the default appearance resets only the border width to 3 and the padding to 30`() {
        var settings = customised
        settings.variantMirrorReceipt = UUID()

        let restored = settings.withDefaultAppearance

        var expected = settings
        expected.focusBorderWidth = 3
        expected.accordionPadding = 30
        #expect(restored == expected)
        #expect(restored.variantMirrorReceipt == settings.variantMirrorReceipt)
        #expect(restored.focusBorder == FocusBorderSettings.Style(color: orange, width: 3))
    }

    @Test func `restoring the default appearance keeps a border that is off, off`() {
        let settings = UserSettings(focusBorderColor: nil, focusBorderWidth: 8, accordionPadding: 12)

        let restored = settings.withDefaultAppearance

        #expect(restored == UserSettings(focusBorderColor: nil))
        #expect(restored.focusBorder == nil)
    }

    @Test(arguments: [false, true])
    func `the two resets together, in either order, reset the hotkeys, the width and the padding and keep the rest`(
        appearanceFirst: Bool
    ) {
        let settings = customised

        let restored =
            appearanceFirst
            ? settings.withDefaultAppearance.withDefaultHotkeys : settings.withDefaultHotkeys.withDefaultAppearance

        #expect(
            restored
                == UserSettings(
                    focusBorderColor: orange, barTopInset: 54, templates: settings.templates,
                    variants: settings.variants, appRules: settings.appRules, profiles: settings.profiles,
                    activeProfile: "trabalho"))
    }
}
