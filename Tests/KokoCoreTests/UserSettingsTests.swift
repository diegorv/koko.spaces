import Foundation
import KokoCore
import Testing

/// The first-launch copy of the three defaults keys into the settings, the
/// border style the settings give, and restoring the defaults.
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

    @Test
    func
        `restoring defaults gives today's hotkeys table, the default width and padding, and keeps the inset, the colour, the templates and variants`()
    {
        let mine = Template(name: "Mine", zones: [ZoneRect(0, 0, 1, 1)])
        let settings = UserSettings(
            focusBorderColor: orange, focusBorderWidth: 8, barTopInset: 54, accordionPadding: 20, templates: [mine],
            hotkeys: HotkeySettings(
                switchModifiers: [.control, .option], newWorkspace: KeyCombination("T", modifiers: [.command])),
            variants: [3: [VariantDefinition(name: "stacked", zones: [ZoneRect(0, 0, 1, 1)])]])

        let restored = settings.withDefaultsRestored

        #expect(
            restored
                == UserSettings(
                    focusBorderColor: orange, barTopInset: 54, templates: [mine], variants: settings.variants))
        #expect(restored.variants == [3: [VariantDefinition(name: "stacked", zones: [ZoneRect(0, 0, 1, 1)])]])
        #expect(restored.hotkeys.bindings == HotkeySettings().bindings)
        #expect(
            restored.focusBorder == FocusBorderSettings.Style(color: orange, width: FocusBorderSettings.defaultWidth))
        #expect(restored.accordionPadding == AccordionPadding.defaultPoints)
        #expect(restored.barTopInset == 54)
    }

    @Test func `restoring defaults sets the accordion padding back to 30 and keeps the templates' accordions`() {
        let codeStack = Template(
            name: "Code stack", zones: [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)],
            accordions: [TemplateAccordion(zone: 2, direction: .vertical)])
        let settings = UserSettings(accordionPadding: 12, templates: [codeStack])

        let restored = settings.withDefaultsRestored

        #expect(restored.accordionPadding == 30)
        #expect(restored.templates == [codeStack])
    }

    @Test func `restoring defaults keeps the app rules and the preferred displays`() {
        let rules = [AppRule(app: BundleID(rawValue: "com.google.Chrome"), workspace: 2)]
        let preferred = [4: DisplayID(uuid: "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21", index: 0)]
        let settings = UserSettings(barTopInset: 54, appRules: rules, preferredDisplays: preferred)

        let restored = settings.withDefaultsRestored

        #expect(restored == UserSettings(barTopInset: 54, appRules: rules, preferredDisplays: preferred))
    }
}
