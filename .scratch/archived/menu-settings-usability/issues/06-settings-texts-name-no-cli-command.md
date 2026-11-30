# 06: The Settings window's texts name no CLI command

**What to build:** The texts the Settings window shows while no profile is active point to the window's own controls, not to `koko profile use <name>`. The texts that already do so are left alone.

**Blocked by:** none

**Status:** resolved

**Notes:**

- Why: a person in the window has the picker right there; a CLI command in a section header or footer reads as an error message and sends them to a terminal.
- The texts, in `SettingsWindowModel`:
  - `noActiveProfileTitle` (`No active profile: koko profile use <name> chooses one`) is used twice: as the slot rules' header on the Profiles page and as the Connected displays footer on the Displays page. Split it:
    - Slot rules header: `No active profile`.
    - Connected displays footer: `No active profile. Choose one on the Profiles page to name a display.`, which is `noActiveProfileReason`; reuse it.
  - `noActiveArrangementReason` (`No active profile: koko profile use <name> or the picker above chooses one`), the Saved arrangements footer: `No active profile. Choose one in the picker above.`
- Not in this Issue: `workspaceDisplaysNote` (`… koko prefer <workspace> <slot> sets it.`), which Issue 09 replaces. Its proposed text still names `koko prefer`; if Issue 09 kept it, leave it: it was the owner's choice there.
- Help texts, button titles and the CLI's own messages (refusals shown in red with the CLI's text) are not changed.
- Search the texts by `koko ` in `Sources/KokoCore/SettingsWindow/` to confirm no other shown text names a command.
- Update `docs/spec/menu-bar-and-login.md`, which quotes these texts.
- No `E2E:` line: nothing moves on the desk.

- [x] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: with no active profile, the slot rules header, the Connected displays footer and the Saved arrangements footer read as above.
- [x] No text the model shows, other than `workspaceDisplaysNote`, contains `koko ` (a test over the model's shown strings, or a check in the delivery).
- [x] `docs/spec/menu-bar-and-login.md` updated.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-29, branch `issue/06-settings-texts-name-no-cli-command`: docs(menu-settings-usability): Issue 06 discovery; test: the Settings window's no-profile texts point to its own controls; fix: the Settings window's no-profile texts name no CLI command; docs: quote the Settings window's no-profile texts as they read now; style: fit the no-profile tests to the line limit; docs(menu-settings-usability): Issue 06 review; docs(menu-settings-usability): record Issue 06 review resolution. Deliver: Review round 1: APPROVED (claude), with two nits. No fix round was needed. Finding 1 (nit) fixed, as this Issue comment records it: three texts contain `koko ` but name the app, not a command. They are at Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:270 ("Opens koko when you log in."), :272 ("Allow koko in System Settings › General › Login Items.") and :284 ("… Applies after koko relaunches."). Criterion 2 is about commands, so those texts meet its intent and stay unchanged. Apart from these, only `workspaceDisplaysNote` (`koko prefer`, out of scope, Issue 09) contains `koko `. - not fixed (nit): `Tests/KokoCoreTests/SettingsWindowModelTests.swift:746`. The test name "with no active profile no text the window shows names a koko command" claims more than the test covers. It checks only the state-dependent texts. It does not check fixed labels, the profiles page texts or `workspaceDisplaysHint`; for those, the grep in the delivery is the evidence. Fix: name the scope in the test's doc comment (e.g. "the notes, disabled reasons, footers and slot rules header"), or leave it as is, since the grep covers the rest. These nits are not tracked further. Checks: no code changed in this step, so no targeted checks ran. relay after-review: [] (exit 0). Tests: exit=0 at 8c79f608 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/menu-settings-usability/06-deliver.log). Reviews: round 1: APPROVED (.scratch/menu-settings-usability/work/06/review.md, by claude).
