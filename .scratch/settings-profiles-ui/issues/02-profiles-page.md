# 02: Profiles page: list, add, remove and choose the active profile

**What to build:** A new Profiles page in the Settings sidebar where the owner sees every profile, picks the active one, adds a profile and removes one, without the CLI.

**Blocked by:** none

**Status:** resolved

**Notes:**

- A new `SettingsWindowModel.Page.profiles`, after Displays in the sidebar, with its own SF Symbol and note.
- A picker for the active profile, listing every profile plus "None". Choosing one is `koko profile use <name>`; "None" leaves no profile active, as removing the active profile does today. If the core has no way to clear the active profile without removing it, say so in discovery and leave "None" out rather than adding a new command.
- A list of the profiles in the order added, each with the number of slot rules it has. An "Add profile" button asks for a name; a "Remove" action on each row asks for confirmation first, naming what goes with the profile: its slot rules, its monitor preferences and its saved arrangements.
- Every change goes through `CommandResolver.resolveProfileChange` and the Engine's `profileReply` path (or one Engine method both share), so the settings file and the core change exactly as with `koko profile`. A refusal (a duplicate or blank name) is shown next to the control with the CLI's text.
- The slot rules section moves from the Displays page to this page, read-only for now (Issue 03 makes it editable).
- The page follows the state live: a profile the displays choose, or a `koko profile use` from a terminal, updates the picker.

- [x] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: the Profiles page is listed after Displays; the model gives each profile with its rule count and the active one.
- [x] Test first, in `Tests/KokoPlatformTests`: the Engine method the picker calls makes `pessoal` active and writes `activeProfile` to the real `settings.json`, as `koko profile use pessoal` does.
- [x] Test first: adding a profile through the window's Engine method writes it to `settings.json`; adding a duplicate name is refused with the CLI's text and writes nothing.
- [x] Test first: removing a profile through the window's Engine method removes it from `settings.json` and leaves no profile active when it was the active one.
- [x] The slot rules section is on the Profiles page and no longer on Displays.
- [ ] The confirmation and the live update are hand-checked (`docs/manual-checks.md`).
- [x] `docs/spec/` (the Settings window's section) updated.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-28: opened from the settings-profiles-ui spec (`.scratch/settings-profiles-ui/spec.md`).
- 2026-11-28: open question for the owner. The spec's decision says a removed profile's saved arrangements go with it, but `koko profile remove` (`displayProfilesChanged` in `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift`) keeps them under the profile's name, and they apply again if a profile of that name is added. The window takes the CLI's path and says they stay. Should `profile remove` delete them? If yes, it is a core change for the CLI and the window together (likely with Issue 05).

- 2026-11-28, branch `issue/02-profiles-page`: docs(settings-profiles-ui): Issue 02 discovery; feat: Profiles page in the Settings model, slot rules moved to it; feat: Engine.changeProfile for the Settings window, through profileReply; test: a refused profile change writes no settings at all; feat: Profiles page with the active profile picker, add and remove; docs: the Profiles page in the Settings window spec and manual check 13; docs(settings-profiles-ui): Issue 02 review; fix: the remove alert says saved arrangements stay, Add needs a name; docs(settings-profiles-ui): Issue 02 re-review. Deliver: Review round 1 (claude, .scratch/settings-profiles-ui/work/02/review.md): APPROVED, with 2 minor findings and 3 nits. This deliver step fixed the 2 minors and 2 docs nits (commit 2820431a). Because code changed, it needs a re-review. Fixed: 1. (minor) The remove alert's `removeProfileDetail` now reads "Its slot rules and its workspaces' preferred slots are removed. Its saved arrangements stay saved under its name and apply again if a profile of that name is added. If it is the active profile, none is active afterwards." The model test, the spec paragraph (docs/spec/menu-bar-and-login.md) and manual check 13 now use the same text. The open question for the owner is in the Issue's Comments: should `profile remove` delete saved arrangements, as the spec's decision assumed? If so, the CLI and the window need a core change together. The spec paragraph links to that question. 2. (minor) The New Profile alert's Add button is disabled while the name is blank once trimmed. The check is the new `SettingsWindowModel.canAddProfile(named:)`, with its test written first. The window never sends a blank name, and the spec says so. 3. (nit, docs) Refreshed the Evidence line numbers in docs/spec/menu-bar-and-login.md and cited the new test. 4. (nit, docs) docs/spec/persistence-and-recovery.md now lists profile add, remove and use among the Settings window changes that write settings.json, writing the `profiles` and `activeProfile` entries. - not fixed (nit): `Sources/KokoSpaces/SettingsWindowView.swift:419`. While the remove alert closes, `removingProfile` goes back to nil and the alert's title becomes `""`, so the title may flash empty during the dismissal animation. Fix, if manual check 13 shows it: keep the name in the presenting value and take the title from it. These nits are not tracked further. Checks run: - scripts/test-file.sh Tests/KokoCoreTests/SettingsWindowModelTests.swift failed first as expected, then passed (exit 0, 31/31). - Typecheck plus lint passed (exit 0). - EngineProfilesTests was not re-run because the Engine path did not change. Not checked: the disabled Add button in the alert has not been looked at in the running app. No unit test covers the view, so manual check 13 (still never done) is where it would show. Tests: exit=0 at fc2fa942 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/settings-profiles-ui/02-deliver.log). Reviews: round 1: APPROVED (.scratch/settings-profiles-ui/work/02/review.md, by claude); round 2: APPROVED (.scratch/settings-profiles-ui/work/02/review-2.md, by claude).
