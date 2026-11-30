# Issue 06 discovery: one Displays page scoped by the profile

Pre-written against 7d2af8c6; re-checked in the worktree at eec4c5fa (after Issues 01-05). Uses 01's `DisplayNames.display(_:slot:)`/`parts`/`combination`, 03's `ProfileChange.renameRule(profile:slot:to:)` (sent through `Engine.changeProfile`, `Engine+Settings.swift:121`), 05's `state:` init parameter and `WorkspacesPageView`.

## Files that change

- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift`
  - `Page` (:24-69): drop `.profiles`, order General, Workspaces, Displays, Hotkeys, Appearance. Every note is nil now, so delete `Page.note`, `profilesNote` and the view's `note`.
  - `ConnectedDisplayItem` (:260-286, built at :734-748): `slot` becomes `kind` (`builtIn`, `named(slot:)` with the rule's own slot, `unnamed(NameDisplayAction)`); add `frame`, `model` (`Display.name`), `workspace` (title of the workspace `state.desk.shown` puts on it, `StatusMenuModel.title`). `name` is `DisplayNames.display(_, slot: slots[id])`. `uuid` stays as data. `SlotRule.rule(for:in:)` (`SlotRule.swift:95`) becomes `package`. `Frame` gains `Hashable`.
  - New `profileReason` (nil with no active profile) and `profileFooter` (or `noActiveProfileReason`).
  - `ProfileItem.rulesTitle` (:218): `No named displays` / `1 named display` / `N named displays`.
  - `CurrentArrangementItem` (:317) / `SavedArrangementItem` (:355): `shown` becomes `[ShownRow]` (`display`, `workspace`); current's `savedLine` reads `Saved <time>. koko also saves it when it quits.` from `SavedArrangement.savedTimeText(_:)` (new, `Saved` alone when the time is nil); `SavedArrangementItem.savedLine` and `status` go. Add `heading` (`Saved arrangement for <title>`).
  - Delete `SlotRuleItem`, `slotRulesTitle`/`slotRules`, `connectedDisplaysFooter`, `noActiveProfileTitle`, `activeProfileTitle`, `profilesEmptyNote`, `addRuleTitle`, `savedArrangementsTitle`, `noActiveArrangementReason` (merged into `noActiveProfileReason`, which names no page).
  - Texts: `noActiveProfilePickerTitle` `None`, `connectedDisplaysTitle` `Connected now`, `mainDisplayTitle` `Main display`, `noActivePreferenceReason` names the Displays page; add profile picker, built-in note, not-named title, Remove Name…, nothing saved, Replace with Current, `Remove…`, other arrangements (n), preferred displays + note, Show Workspaces, profiles (n).
- `Sources/KokoSpaces/SettingsWindowView.swift`: `.displays` draws the six sections; `.profiles` arm, `connectedDisplaysSection`, `profilesSections`, `slotRulesSection`, `savedArrangementsSection`, `arrangementSubtitle` replaced. New `DisplaysPageView.swift` holding the page and `DisplayMap` (prototype `DisplaysPage.swift:180`), moving `ProfileControl`, `RuleDraft`, `ruleSheet`, `ArrangementConfirmation` there, as 05 moved the Apps page to `WorkspacesPageView`.
- `Sources/KokoSpaces/StatusMenu.swift:77`: `openSettings(.profiles)` becomes `.displays`; docs at `StatusMenuModel.swift:75`, `Engine+Settings.swift:116`.
- Docs: `docs/spec/menu-bar-and-login.md`, `docs/spec/displays.md`, `docs/spec/cli.md`, `docs/spec/permissions-and-setup.md` (each "Profiles page"), `GLOSSARY.md` **Settings window**, `docs/manual-checks.md` 12-17 (13 and 16 rewritten, rename check added).

## Plan

1. Model tests first in `SettingsWindowModelTests` (one per criterion, `home` with `Alienware` on `Fixtures.arrangementB` so the combination reads `Alienware + Built-in`), watch them fail, change the model, adapt the old tests and `EngineProfilesTests` (:431, :453 read `.slot`). Commit.
2. Engine test: the name field's rename changes `koko state`'s slot and the saved arrangement row's name. Commit.
3. View (new `DisplaysPageView`), `StatusMenu.swift`. Commit.
4. Docs, glossary, manual checks. Commit.
5. Typecheck and the two test files.

## Defaults taken

- `profileReason` follows the Issue's wording (first connected display in reading order named by the active profile's rules), not `DisplayProfile.chosen(by:among:)`; nil with no active profile, where the footer says to choose one.
- Apply runs at once; Replace with Current and Remove… ask (today's alerts, attached to the page, not inside a `DisclosureGroup`).
- The name field commits on Return; Remove Name… is a button beside it, asking first with today's rule-removal alert. One rule matching two monitors: a rename changes both.
- The rule dialog, its prefill (`externo NN`) and the remove texts that say "slot" stay as they are.
- Not unit-tested: the drawing, the selection, the collapsed groups. Step 5 (rename on the page, then `koko state`) needs the running app; the Engine test covers the path.
