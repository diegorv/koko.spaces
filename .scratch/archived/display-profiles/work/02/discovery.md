# Issue 02 discovery: automatic profile choice

Builds on `work/01` (slots, profiles, `displayProfilesChanged`, `WorkspaceState.activeProfile`). Only the differences are listed.

## Files that change

- `Sources/KokoCore/Displays/DisplayProfile.swift:25`: a pure `chosen(by:among:)`: the one profile whose rules classify a connected display other than the built-in panel (`SlotRule.slots(of:rules:)`), with the first such display; nil when none or more than one does.
- New `Sources/KokoCore/Workspace/WorkspaceState+ProfileChoice.swift`: `chooseProfile(for:)`, run on an `observed` event whose displays differ from the state's by UUID key or name, before `observe`; it sets `activeProfile` and returns one `.announce` when the profile changes.
- `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:57` (`.observed` case): calls it and appends its announcement after the rule's effects.
- `Sources/KokoPlatform/Engine/Engine.swift:460` (`process`): after an `observed` event that changed `state.activeProfile`, the settings take it and `activeProfile` is written (as `renumberRuleSettings` does for rules).
- `Sources/KokoCore/Events/Effect.swift:4`: the doc's "announcement stands alone" exception gains the profile line.
- Docs: `docs/spec/displays.md:21`, `docs/spec/cli.md:682`, `docs/spec/persistence-and-recovery.md:135`, `GLOSSARY.md:122`, `skills/koko/SKILL.md:58`.

## Plan

1. Core tests first, new `Tests/KokoCoreTests/ProfileChoiceTests.swift` (copy `DisplaySlotTests` helpers and `Fixtures.observation`): DELL gives `trabalho`, LG gives `casa`; built-in alone keeps; portable in both keeps; one announcement on change, none when it stays; `displayProfilesChanged` (what `koko profile use` sends) holds until the next display change, which follows the rules.
2. Implement `chosen(by:among:)` and `chooseProfile(for:)`.
3. Platform test first in `Tests/KokoPlatformTests/EngineProfilesTests.swift`: an observation adding the DELL writes `activeProfile: trabalho` to `settings.json`, and an Engine launched from that file on the built-in panel alone has `trabalho` active. Then the Engine write.
4. Docs and skill.

## Defaults taken

- "A change" is an observation whose displays differ from the state's by UUID key or by name (a name that arrives on a later observation lets a name rule match). A frame change alone (resolution, arrangement) is not one, so it does not undo `koko profile use`.
- No choice at launch: the `launched` event comes before the Engine sends the profiles, and the note says a relaunch keeps the saved profile. A cold launch at another place keeps the saved profile until the next display change.
- Editing rules (`koko display-rule`) does not run the choice; only a display change does.
- HUD text in English, as every other HUD string: `Profile: trabalho (DELL P2725HE)`; the display is the first matched one in the observation's order, by name, else its key.
- A locked session or an observation with no display runs no choice, as the `observed` rule ignores them.

## Risks

- Effects of an `observed` batch may now hold two announcements (misfit lines and the profile line); the dispatcher shows each at once (`EffectDispatcher.swift:202`), so the later one wins the HUD.
- `RandomSequenceTests` invariants: profiles are empty there, so the choice returns nothing.
