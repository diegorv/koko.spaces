# 05: Saved arrangements on the Profiles page: save, apply, remove

**What to build:** A "Saved arrangements" section on the Profiles page shows the connected combination, whether it has a saved arrangement in the active profile, and buttons to save, apply and remove it, plus the list of everything saved.

**Blocked by:** 02

**Status:** resolved

**Notes:**

- The top of the section names the connected combination (such as `built-in,externo 01`, or `externo 01` with the lid closed) and says "Saved" or "Not saved", as `koko state`'s `arrangement` does.
- "Save current arrangement" is `koko arrangement save`; when the combination already has one, it asks for confirmation first, since the save replaces it. "Apply" is `koko arrangement apply` and is enabled only when the connected combination has one. "Remove" is `koko arrangement remove` and asks for confirmation.
- Below, the list of saved arrangements of the active profile, one row per combination, from the same listing as `koko arrangement list`, each with "Remove". Applying one that is not connected is not offered, as the CLI refuses it.
- Every action goes through `CommandResolver.resolveArrangement` and the Engine's arrangement path, so a refusal (no active profile, a desk with no window) is shown in place with the CLI's text.
- With no active profile the section says `koko profile use <name>` or the picker above chooses one, and its buttons are disabled.
- The section follows the state live: closing the lid or plugging in a monitor changes the combination shown.
- Apply moves windows exactly as `koko arrangement apply` does; this Issue changes nothing on the desk, so it has no `E2E:` line.
- Removing a profile deletes its saved arrangements (the owner's decision on Issue 02's open question). Today `koko profile remove` keeps them in the state under the profile's name (`displayProfilesChanged` in `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift` only replaces the profiles), and they apply again if a profile of that name is added. The change is in the core, so the CLI and the window delete them alike. Then the remove alert's text (`SettingsWindowModel.removeProfileDetail`) says they are removed, and `docs/spec/menu-bar-and-login.md`, the `koko profile remove` section of `docs/spec/cli.md` and `docs/spec/displays.md` say so too. Manual check 13 in `docs/manual-checks.md` quotes the alert, so update it as well.

- [x] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: with `pessoal` active on `built-in,externo 01` and nothing saved, the section shows the combination, "Not saved", Save enabled and Apply and Remove disabled; with one saved, "Saved" and all three enabled.
- [x] Test first: the list gives one row per saved combination of the active profile only.
- [x] Test first, in `Tests/KokoPlatformTests`: saving through the window's Engine method stores the same saved arrangement in `state.json` as `koko arrangement save`; removing it forgets it.
- [x] Test first: saving with no active profile is refused with the CLI's text and saves nothing.
- [x] Test first, in the core: removing a profile with saved arrangements deletes them from the state; adding a profile of the same name afterwards finds none, and another profile's saved arrangements stay.
- [x] Test first: the remove profile alert's text says its saved arrangements are removed.
- [ ] The confirmations, Apply and the live combination are hand-checked (`docs/manual-checks.md`), with the lid open and closed.
- [x] `docs/spec/` (the Settings window's section) updated.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-28: opened from the settings-profiles-ui spec (`.scratch/settings-profiles-ui/spec.md`).
- 2026-11-28: the owner answered Issue 02's open question: removing a profile should delete its saved arrangements. That change is in this Issue (see Notes).

- 2026-11-28, branch `issue/05-saved-arrangements`: docs(settings-profiles-ui): Issue 05 discovery; feat: removing a profile deletes its saved arrangements; feat: saved arrangements in the Settings window model; feat: Engine.changeArrangement on the koko arrangement path; feat: saved arrangements section on the Profiles page; docs: saved arrangements on the Profiles page, and a removed profile's go with it; docs(settings-profiles-ui): Issue 05 review; fix: guard the Replace confirmation, and document saved-arrangement removal; docs(settings-profiles-ui): Issue 05 re-review round 2. Deliver: Review round 1 (claude, .scratch/settings-profiles-ui/work/05/review.md): APPROVED with 3 minor findings. This fix round fixed all three in commit 811b8ca0. 1. Fixed (minor, KokoCommandHelp.swift): the `koko help profile` page now says "Removing a profile deletes its saved arrangements (koko arrangement)." No help test asserts that page's wording. 2. Fixed (minor, SettingsWindowView.swift): when you confirm Replace, it reads `model.currentArrangement` again and saves nothing if the combination or profile differs from the ones the alert named. docs/spec/menu-bar-and-login.md now says this. No automated test covers it because it is SwiftUI view code; manual check 16 is the hand check. The new check assumes SwiftUI rebuilds the open alert's button action with the latest model when the Engine's state changes. That has not been tried with a real lid close. 3. Fixed in docs (minor, docs/spec/displays.md): the spec now says saved arrangements left by profile removals made before this change stay in state.json and come back when that name is added again. Adding that profile and removing it once more deletes them. It also says koko does not prune them at launch, so a settings.json that fails to decode cannot wipe them. No nits were raised. Checks: typecheck plus lint exit 0; KokoCommandHelpTests 11/11, KokoCommandTests 35/35, CommandParserTests 47/47, all pass. Tests: exit=0 at 23b9c447 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/settings-profiles-ui/05-deliver.log). Reviews: round 1: APPROVED (.scratch/settings-profiles-ui/work/05/review.md, by claude); round 2: APPROVED (.scratch/settings-profiles-ui/work/05/review-2.md, by claude). Left open: minor, docs/manual-checks.md:541-561: manual check 16 is cited as the hand check for the Replace guard (SettingsWindowView.swift:654), but none of its steps opens the Replace alert and then changes the combination before confirming; add a step (open the Replace alert for built-in,externo 01, close the lid, click Replace, and check with koko arrangement list that the externo 01 save is unchanged and nothing new was saved). Owner-only..
