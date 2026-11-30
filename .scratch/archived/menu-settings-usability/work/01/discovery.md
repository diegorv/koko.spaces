# Issue 01 discovery: removing an app rule or a slot rule asks first

## Files that change

- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:298` (beside `removeAppLabel`) and `:386` (beside `removeRuleLabel`): add `removeAppQuestion(_:)`, `removeAppDetail`, `removeSlotRuleQuestion(_:)`, `removeSlotRuleDetail`. Buttons reuse the `Remove` title pattern (`removeProfileButtonTitle` style) and the view's `"Cancel"` literal.
- `Sources/KokoSpaces/SettingsWindowView.swift:247-254` (`appsSection` button): set `@State removingApp: SettingsWindowModel.AppRuleItem?` instead of calling `engine.setAppRule(for:workspace: nil)`; an `.alert(... presenting:)` on the Section calls it on Remove.
- `Sources/KokoSpaces/SettingsWindowView.swift:523-526` (`slotRulesSection` button): set `@State removingSlotRule: (profile, slot)` instead of `changeProfile(.removeRule…)`; the alert's Remove calls `changeProfile(.removeRule(profile:slot:), from: .removeRule(slot))`, so a refusal still shows under the row.
- `Tests/KokoCoreTests/SettingsWindowModelTests.swift:295-300` and `:480-487`: expect the new texts for `Google Chrome` and `externo 01`.
- `docs/spec/menu-bar-and-login.md:110`: Apps paragraph gains the question; Profiles' "does not ask first" becomes the question and detail.
- `docs/manual-checks.md:486,496` (manual check 14 step 6): the slot rule's remove now opens an alert; the step reads it, cancels, then removes.

## Plan

1. Test first: add expectations for the four texts, run `SettingsWindowModelTests`, see it fail to compile/fail.
2. Add the constants; run the test green.
3. Wire both buttons to the `removingProfile` pattern (optional state + `.alert(_:isPresented:presenting:)` with destructive Remove and Cancel).
4. Update the two docs. Run the typecheck and the touched test file.

## Prior art

- The profile remove alert: `SettingsWindowView.swift:482-493` and `removeProfileQuestion`/`removeProfileDetail` tests at `SettingsWindowModelTests.swift:244-248`.

## Checks on the Issue's texts

- App rule detail vs glossary **App rule** ("never moves a window koko already tracks"): "Windows already open stay where they are." holds; without the rule a new window joins the workspace shown where it opened, so "open where they appear" holds.
- Slot rule detail: `ProfileChange.apply`'s `.removeRule` (`ProfileChange.swift:88`) removes only the rule; `DisplayProfile.preferredDisplays` is untouched, and the Displays picker keeps a stored slot whose rule was removed. The second sentence holds, so the text is kept as written.

## Risks / defaults

- Alert state is cleared by the `isPresented` binding's setter, as for `removingProfile`; Cancel does nothing, so `settings.json` is unchanged (the only write path is the Remove action).
- If the active profile changes while the slot rule alert is open, Remove removes from the profile captured on click (same as today's button, which used the profile at click time); the Engine refuses an unknown profile or slot and the refusal shows under the row.
- The by-hand criterion (agent-desktop / clicking the alert) is not run in this step; it is left for the owner.
