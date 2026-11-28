# 04: A preferred-slot picker for each workspace

**What to build:** On the Displays page, each workspace's preferred slot becomes a picker instead of read-only text, so the owner sets it without `koko prefer`.

**Blocked by:** none

**Status:** resolved

**Notes:**

- One row per workspace number, as today, with a picker listing "None" and every slot `koko prefer` accepts in the active profile: `built-in`, each of its rules' slots, and each connected display's slot from `koko rules`.
- Choosing a slot is `koko prefer <ws> <slot>`; choosing "None" is `koko prefer <ws> --clear`. Both go through `CommandResolver.resolvePrefer` and the `profileReply` path. A refusal is shown in place with the CLI's text.
- With no active profile the pickers are disabled and the footer says why, as `koko prefer` refuses then.
- A preference is kept per profile, so changing the active profile changes what the pickers show.
- The page note stays as it is: it already says when the preference is read.

- [x] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: with `pessoal` active and a rule for `externo 01`, each workspace row offers None, `built-in` and `externo 01`, and shows the stored preference.
- [x] Test first: with no active profile, the rows are disabled with their reason.
- [x] Test first, in `Tests/KokoPlatformTests`: setting workspace 3 to `externo 01` through the window's Engine method writes `{"3": "externo 01"}` into `pessoal`'s `preferredDisplays` in `settings.json`, as `koko prefer 3 "externo 01"` does; "None" removes it.
- [x] The picker is hand-checked (`docs/manual-checks.md`).
- [x] `docs/spec/` (the Settings window's section) updated.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-28: opened from the settings-profiles-ui spec (`.scratch/settings-profiles-ui/spec.md`).

- 2026-11-28, branch `issue/04-preferred-slot-picker`: docs(settings-profiles-ui): Issue 04 discovery; feat: list the slots each workspace may prefer in the settings model; feat: set a workspace's preferred slot from the settings window through koko prefer's path; feat: a preferred-slot picker per workspace on the Displays page; docs: the preferred-slot picker in the spec and its manual check; docs(settings-profiles-ui): Issue 04 review; fix: hide the empty workspace footer and test the pickers per active profile; docs(settings-profiles-ui): Issue 04 re-review. Deliver: Review round 1 (claude, .scratch/settings-profiles-ui/work/04/review.md): APPROVED with 2 minor findings and 1 nit. This deliver step fixed all three in commit 308fc995. 1. Fixed (minor): the workspace section's footer in Sources/KokoSpaces/SettingsWindowView.swift now renders only when the disabled reason or the hint is set, so the grouped Form no longer gets an empty VStack. Step 1 of manual check 15 in docs/manual-checks.md now expects no footer and no blank gap while a profile is active. 2. Fixed (minor): added the SettingsWindowModelTests case "the pickers follow the active profile's slots and preferences". It makes casa active, then trabalho, each with its own rules and preferences, and checks `slots` and `preferredSlot` for each. 3. Fixed (nit, docs): the evidence ranges for SettingsWindowModel.swift in docs/spec/menu-bar-and-login.md moved to :232-261, :290-326 and :429-443. Checks: the typecheck (`swift build --build-tests && scripts/lint.sh`) exited 0. `scripts/test-file.sh Tests/KokoCoreTests/SettingsWindowModelTests.swift` exited 0, with 43/43 passing. Not verified: the footer change is SwiftUI with no unit test, so it waits on manual check 15, which needs the owner's Mac. The new model test checks behaviour that already worked, so it passed on its first run, and I did not mutate the code to watch it fail. Tests: exit=0 at 14e7f4b7 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/settings-profiles-ui/04-deliver.log). Reviews: round 1: APPROVED (.scratch/settings-profiles-ui/work/04/review.md, by claude); round 2: APPROVED (.scratch/settings-profiles-ui/work/04/review-2.md, by claude). not fixed (nit): nit, docs, docs/spec/menu-bar-and-login.md:104: the Evidence list leaves out the new SettingsWindowModelTests case "the pickers follow the active profile's slots and preferences". Fix: add that test name after "with no active profile the workspace rows are disabled with their reason".. These nits are not tracked further.
- 2026-11-28, manual check 15 on koko 0.1.1043-df4bf65, arrangement B (AW2724HF main), driven through the Accessibility tree with agent-desktop and the koko CLI; the owner unplugged the AW2724HF and closed the lid. Passed. All rows "None", as `koko rules`; scrolled to the bottom, the section ends at the Workspace 9 row with the form's usual margin, no footer and no blank gap (screenshot). Workspace 2's choices: None, built-in, externo 01; choosing built-in wrote it (`koko rules`), no window moved; `koko prefer 2 --clear` set the row back to None at once. Workspace 9 → built-in showed "No workspace 9" in red and saved nothing. With `check15` (no rules) every row None and workspace 2 offers None and built-in only. With no active profile every picker is disabled, help text and footer "No active profile. Choose one on the Profiles page to set a preferred slot."; the "No workspace 9" refusal stays on screen through CLI changes, until the next change made in the window, as the spec says.
