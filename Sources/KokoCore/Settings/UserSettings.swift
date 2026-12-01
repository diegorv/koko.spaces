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
    /// The display profiles, in the order they were added, each with its
    /// slot rules and monitor preferences.
    package var profiles: [DisplayProfile]
    /// The name of the profile whose rules give the slots; nil for none.
    package var activeProfile: String?
    /// How long a waiting place is valid, in seconds
    /// (`WaitingPlaceSettings`). No Settings window row: a hand edit applies
    /// at the next launch.
    package var waitingPlaceSeconds: Double
    /// How long a provisional place whose process still runs is kept, in
    /// seconds (`WaitingPlaceSettings`). No Settings window row either.
    package var provisionalPlaceSeconds: Double
    /// How far, in points, a window's frame may be from a waiting place's for
    /// the fill's frame and size tiers (`WaitingPlaceSettings`). No Settings
    /// window row either.
    package var fillFrameTolerance: Double
    /// How long a process's restore burst lasts at least, in seconds
    /// (`WaitingPlaceSettings`). No Settings window row either.
    package var restoreBurstSeconds: Double
    /// How long a restore burst stays open after its last arrival, in
    /// seconds (`WaitingPlaceSettings`). No Settings window row either.
    package var restoreBurstGapSeconds: Double
    /// How long after koko first sees a process its first window may still
    /// start its restore burst, in seconds (`WaitingPlaceSettings`). No
    /// Settings window row either.
    package var restoreBurstStartSeconds: Double
    /// Whether a switch to the workspace another display shows moves the
    /// mouse pointer onto that display. No Settings window row: a hand edit
    /// applies at the next launch (`setPointerFollowsDisplay`).
    package var pointerFollowsDisplay: Bool

    /// The built-in settings by default: no border, a width of 3, no inset,
    /// an accordion padding of 30, no templates of your own, today's
    /// hotkeys, no variants, no app rules, no profiles, the waiting
    /// place times, fill tolerance and restore burst times of
    /// `WaitingPlaceSettings`, and the pointer following a switch to
    /// another display.
    package init(
        focusBorderColor: FocusBorderSettings.Color? = nil, focusBorderWidth: Double = FocusBorderSettings.defaultWidth,
        barTopInset: Double = 0, accordionPadding: Double = AccordionPadding.defaultPoints, templates: [Template] = [],
        hotkeys: HotkeySettings = HotkeySettings(), variants: [Int: [VariantDefinition]] = [:],
        appRules: [AppRule] = [], profiles: [DisplayProfile] = [], activeProfile: String? = nil,
        waitingPlaceSeconds: Double = WaitingPlaceSettings.defaultWaitingPlaceSeconds,
        provisionalPlaceSeconds: Double = WaitingPlaceSettings.defaultProvisionalPlaceSeconds,
        fillFrameTolerance: Double = WaitingPlaceSettings.defaultFrameTolerance,
        restoreBurstSeconds: Double = WaitingPlaceSettings.defaultRestoreBurstSeconds,
        restoreBurstGapSeconds: Double = WaitingPlaceSettings.defaultRestoreBurstGapSeconds,
        restoreBurstStartSeconds: Double = WaitingPlaceSettings.defaultRestoreBurstStartSeconds,
        pointerFollowsDisplay: Bool = true
    ) {
        self.focusBorderColor = focusBorderColor
        self.focusBorderWidth = focusBorderWidth
        self.barTopInset = barTopInset
        self.accordionPadding = accordionPadding
        self.templates = templates
        self.hotkeys = hotkeys
        self.variants = variants
        self.appRules = appRules
        self.profiles = profiles
        self.activeProfile = activeProfile
        self.waitingPlaceSeconds = waitingPlaceSeconds
        self.provisionalPlaceSeconds = provisionalPlaceSeconds
        self.fillFrameTolerance = fillFrameTolerance
        self.restoreBurstSeconds = restoreBurstSeconds
        self.restoreBurstGapSeconds = restoreBurstGapSeconds
        self.restoreBurstStartSeconds = restoreBurstStartSeconds
        self.pointerFollowsDisplay = pointerFollowsDisplay
    }

    /// The waiting place times, fill tolerance and restore burst times the core reads
    /// (`setWaitingPlaceSettings`).
    package var waitingPlaceSettings: WaitingPlaceSettings {
        WaitingPlaceSettings(
            waitingPlaceSeconds: waitingPlaceSeconds, provisionalPlaceSeconds: provisionalPlaceSeconds,
            frameTolerance: fillFrameTolerance, restoreBurstSeconds: restoreBurstSeconds,
            restoreBurstGapSeconds: restoreBurstGapSeconds, restoreBurstStartSeconds: restoreBurstStartSeconds)
    }

    /// The border the focus border draws; nil without a colour, so no
    /// colour, no border.
    package var focusBorder: FocusBorderSettings.Style? {
        focusBorderColor.map { FocusBorderSettings.Style(color: $0, width: focusBorderWidth) }
    }

    /// The Hotkeys page's Restore Default Hotkeys: the built-in hotkeys,
    /// every other setting kept.
    package var withDefaultHotkeys: UserSettings {
        var restored = self
        restored.hotkeys = HotkeySettings()
        return restored
    }

    /// The Appearance page's Restore Defaults: the built-in focus border
    /// width and accordion padding, every other setting kept, the border
    /// colour (so on or off) too.
    package var withDefaultAppearance: UserSettings {
        var restored = self
        restored.focusBorderWidth = FocusBorderSettings.defaultWidth
        restored.accordionPadding = AccordionPadding.defaultPoints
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
