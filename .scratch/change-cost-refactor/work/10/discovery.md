Filed as Issue 10. This discovery was written under the draft number 09, so "ticket 09" in the text below means this Issue; the other ticket numbers it names are draft numbers too (draft 08 is Issue 09, 09 is 10, 10 is 11, 11 is 12).

# 09 discovery: one pure decision for how the settings follow an event

Lines at eb97bf0a (Engine.swift `process` is `:452-590`; log-architecture Issue 04 has not moved the log lines yet, so re-read every line number after it lands).

## Disagrees with the spec

- The spec says the function returns "the settings to keep". A whole `UserSettings` is unsafe: the step suspends in `await persist` (`Engine.swift:550`), and meanwhile `setAppRule` (`Engine+Settings.swift:57`), `restoreDefaultHotkeys` (`:245`), `restoreDefaultAppearance` (`:254`) and the mirror receipt (`Engine+VariantRecovery.swift:115`) replace fields. Assigning a snapshot afterwards would undo them. The result must be a patch: the variants, the renumbered rules and profiles, and the chosen profile, each applied as one field.
- "State after" is not one state. Variants are decided from the state after the core's `handle` and before the re-handle (`:525` before `:530-537`). The profile is read after the write (`:562`), but its events (`.observed`, `.displayProfilesChanged`, `:557-561`) and the re-handle's events (`.reorderWorkspace`, `.renumberWorkspace`, `.delete`, `:531`) never overlap. The re-handle changes only `appRules`, `displayProfiles`, `activeProfile`, `savedArrangements` (`WorkspaceState+Handle.swift:145-180`), none of which `variantDefinitions` reads (`WorkspaceState+VariantDefinitions.swift:10-24`). So one call at today's `updateVariantDefinitions` point is honest, with a test row that the two event sets are disjoint.
- "A quit writes no settings" is true of the file, not of `settings`: `:525` runs before the quit branch (`:541`), so a quit assigns `settings.variants` and drops the write.

## Files that change

- New `Sources/KokoPlatform/Engine/SettingsFollow.swift`, `package enum SettingsFollow` with `static func decide(...)`, plus `struct Result` (SW-30, SW-36). It goes in KokoPlatform, not KokoCore, because `SettingsField` is a `package` enum in KokoPlatform (`Settings/SettingsField.swift:6`); everything else it needs is in KokoCore (`UserSettings.swift:7`, `Event`, `WorkspaceState`, `AppRule`, `DisplayProfile`, `VariantDefinition`). KokoCore imports no platform types (SW-14, ADR-0006). `package` so `KokoPlatformTests` sees it (SW-26).
- `Engine.swift:525-537` and `:550-565`: call `decide` once where `updateVariantDefinitions()` is, apply the patch, `writeSettings(result.before)` if not empty, re-handle if `result.rehandles`; after `persist`, `writeSettings([.variants])` then the profile. The `mayChooseProfile` switch (`:557-561`) and the `switch event` (`:530-537`) move into `decide`.
- `Engine+Variants.swift:11-17` (`updateVariantDefinitions`) and `Engine+Settings.swift:224-235` (`renumberRuleSettings`) are deleted: each has this one caller. `takeRuleSettings` (`:202-214`) stays, three callers write through it (`:81`, `:178`, `:231`). `ruleSettingsEvent` (`:237`) and `profilesEvent` (`:196`) stay: `Engine.swift:388` and `Engine+Launch.swift:47` use them.
- New `Tests/KokoPlatformTests/SettingsFollowTests.swift`. No existing test is edited.

## What the three pieces read and write

- `updateVariantDefinitions`: reads `state.isLaunched` (`WorkspaceState.swift:194`), `state.variantDefinitions`, `settings.variants`; writes `settings.variants`; returns `mirrorChanged`. `mirrors` and `settingsWriting` are not read.
- `renumberRuleSettings(before:)`: reads `before.workspaces` and `state.workspaces` (ids and numbers), `settings.appRules`, `settings.profiles`; takes the first workspace whose number changed (`:225-229`); calls `AppRule.renumbered` (`AppRule.swift:67`) and `DisplayProfile.renumbered` (`DisplayProfile.swift:49`), both already pure; `takeRuleSettings` sets `settings.appRules` and `settings.profiles` and writes the ones that differ (none, no write). It returns true when a number moved, even if no field changed, and then `:533-534` hands the core `settings.appRules` and `settings.profiles`. The unlaunched state has no workspaces, so nothing moves and nothing is re-handled.
- The profile write (`:557-565`): reads `event`, `state.isLaunched`, `state.activeProfile`, `settings.activeProfile`; writes `settings.activeProfile` and `writeSettings([.activeProfile])`. The guard `state.isLaunched` is bug a1281ea8 (fix 6af5bfef): a scan before the launch reaches the unlaunched core, which drops it and holds a nil profile; copying that nil over the settings erased the saved choice (`Handle.swift:27`).
- `writeSettings` (`:271`) reads `settings`, `state.isLaunched`, `mirrors` and `settingsWriting` itself. It subtracts `.variants` from the fields (`:290`) and adds it back only from the mirror state, so `writeSettings([.variants])` must still be called even though the field set looks like a no-op. It stays in the Engine.
- Outside `process`: `updateVariantDefinitions` and `renumberRuleSettings` have no other caller. The Settings window, `ruleReply`, `profileReply`, `arrangementReply` (`Engine+Settings.swift:68-182`) and the launch (`Engine+Launch.swift:44-47`) use `takeRuleSettings`, `writeSettings`, `ruleSettingsEvent` and `profilesEvent` and stay as they are.

## Shape (SW-36, SW-40)

```swift
package enum SettingsFollow {
    package struct Result: Equatable {
        var variants: [Int: [VariantDefinition]]?    // nil: keep settings.variants
        var appRules: [AppRule]?, profiles: [DisplayProfile]?   // renumbered; nil: unchanged
        var activeProfile: Optional<String?>         // .some(x): settings.activeProfile = x after the write
        var writeBeforeStateWrite: Set<SettingsField>   // [.appRules, .profiles] subset
        var writeAfterStateWrite: Set<SettingsField>    // [.variants], then [.activeProfile]
        var rehandlesRuleAndProfileEvents: Bool
    }
    static func decide(_ event: Event, before: WorkspaceState, after: WorkspaceState,
                       settings: UserSettings) -> Result
}
```
Order of calls stays: `settings.variants`, then the rule patch and its write and re-handle, then `persist`, then the variants write, then the profile patch and write. The two event lists keep their inline `default:` (against SW-40) unless the M2 Engine switches have landed; then `decide` calls them.

## Plan (tests first, each seen failing)

1. Check that ticket 08's ordering test is merged and covers a reorder with a rule, a variant rename, an observation that chooses a profile, the launch events and a quit. Add what it lacks as Engine tests, seen failing by a deliberate swap (the profile write before `persist`; the re-handle before the renumber write): a quit with a changed variant assigns `engine.settings.variants` and writes nothing; a reorder moving a number that holds no rule re-handles (`engine.state.appRules == engine.settings.appRules`) and writes nothing.
2. `SettingsFollowTests` rows, one `@Test(arguments:)` each where it is a table (SW-19, SW-20), each seen failing against a stub of `decide`: (a) unlaunched `after`: no variants, no profile, no rehandle; (b) launched, definitions equal: nothing; changed: variants patch, `[.variants]` after; (c) reorder into a free number, an exchange (same result from either workspace), a delete (number to nil drops entries): renumbered rules and profiles, `[.appRules, .profiles]` before, rehandles; (d) a number moves, no rule or profile names it: rehandles, writes nothing; (e) no number moved: not a rehandle; (f) quit: variants patch present; (g) `.observed` or `.displayProfilesChanged`, launched, profile differs: patch and `[.activeProfile]`; same profile: none; unlaunched: none (a1281ea8); any other event: none; (h) no event is both a rehandle event and a profile event; (i) the three order facts: before-set never holds `.variants` or `.activeProfile`.
3. Extract and rewire in one `refactor:` commit; typecheck; run `EngineDispatchTests`, `EngineVariantsTests`, `EngineProfilesTests`, `EngineSettingsTests`, `EngineRequestTests`, `EngineRandomSequenceTests`.

## Defaults taken (open questions)

- A patch, not a whole settings value; one call, not two (see the disagreements).
- `AppRule.renumbered` and `DisplayProfile.renumbered` have no direct test in `Tests/`; rows (c) cover them through `decide`, no separate test.
- The `mirrorChanged` Bool becomes `writeAfterStateWrite.contains(.variants)`.
- The Engine, not `decide`, skips the after-write fields in the quit branch.

## Risks

- The profile is decided before `persist` and applied after it. This holds because only the loop mutates `state` and `settings.activeProfile` (`profileReply` runs on it); a second writer would break it. Row (h) guards the event sets.
- Existing coverage: `EngineDispatchTests.swift:989` (one change-line set after the re-handle), `EngineVariantsTests.swift:100,135,149,211`, `EngineProfilesTests.swift:142,167,188`, `EngineRequestTests.swift:2482,2525,2550,2569,2612,2698,2769`, and `RandomEngineRun.swift:959-967` (core copies equal the settings after every step).
- Pending Issues on the same lines: log-architecture 04 (must land first); bug-audit-2026-12-01 Issue 10 (changes the settings-before-runtime order at the renumber, against user story 25: re-plan whichever lands second) and Issue 14 (mirror ownership in `writeSettings`); the M2 Engine switches for the two event lists (`:530-537`, `:557-561`); zone-layout-editor Issue 01 (needs-triage) leans on the variants write in `EngineVariantsTests`.
