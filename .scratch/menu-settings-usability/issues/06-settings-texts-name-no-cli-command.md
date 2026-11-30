# 06: The Settings window's texts name no CLI command

**What to build:** The texts the Settings window shows while no profile is active point to the window's own controls, not to `koko profile use <name>`. The texts that already do so are left alone.

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- Why: a person in the window has the picker right there; a CLI command in a section header or footer reads as an error message and sends them to a terminal.
- The texts, in `SettingsWindowModel`:
  - `noActiveProfileTitle` (`No active profile: koko profile use <name> chooses one`) is used twice: as the slot rules' header on the Profiles page and as the Connected displays footer on the Displays page. Split it:
    - Slot rules header: `No active profile`.
    - Connected displays footer: `No active profile. Choose one on the Profiles page to name a display.`, which is `noActiveProfileReason`; reuse it.
  - `noActiveArrangementReason` (`No active profile: koko profile use <name> or the picker above chooses one`), the Saved arrangements footer: `No active profile. Choose one in the picker above.`
- Not in this Issue: `workspaceDisplaysNote` (`… koko prefer <workspace> <slot> sets it.`), which `.scratch/arrangement-details-ui/` Issue 03 replaces. If that Issue has landed when this one runs and its note still names `koko prefer`, leave it: it was the owner's choice there.
- Help texts, button titles and the CLI's own messages (refusals shown in red with the CLI's text) are not changed.
- Search the texts by `koko ` in `Sources/KokoCore/SettingsWindow/` to confirm no other shown text names a command.
- Update `docs/spec/menu-bar-and-login.md`, which quotes these texts.
- No `E2E:` line: nothing moves on the desk.

- [ ] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: with no active profile, the slot rules header, the Connected displays footer and the Saved arrangements footer read as above.
- [ ] No text the model shows, other than `workspaceDisplaysNote`, contains `koko ` (a test over the model's shown strings, or a check in the delivery).
- [ ] `docs/spec/menu-bar-and-login.md` updated.
- [ ] The typecheck check and the full suite pass.

## Comments
