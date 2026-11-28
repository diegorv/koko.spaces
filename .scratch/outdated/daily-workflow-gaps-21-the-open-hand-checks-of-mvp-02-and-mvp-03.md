# 21: The open hand checks of MVP 02 and MVP 03

**What to build:** Nothing in the code. Four delivered Issues of other features still have an unticked manual check: `mvp-02-daily-polish` 13, and `mvp-03-multi-display` 03, 07 and 24. This Issue gathers what is left of those checks, to run in the same kind of session as Issue 20, right after it, on the same install. Each result goes into the original Issue's Comments, and that Issue's manual box is ticked only when its whole check is met. This Issue is resolved when every criterion below is ticked or the owner closes one on purpose.

What already passed is recorded in each Issue's Comments (2026-11-21 and 2026-11-22). It is not repeated here.

**Files:** .scratch/mvp-02-daily-polish/issues/13-focus-border-and-bar-inset-in-settings.md, .scratch/mvp-03-multi-display/issues/03-every-display-shows-a-workspace.md, .scratch/mvp-03-multi-display/issues/07-display-changes-keep-each-displays-workspace.md, .scratch/mvp-03-multi-display/issues/24-no-window-sits-over-the-bar.md, .scratch/daily-workflow-gaps/issues/21-the-open-hand-checks-of-mvp-02-and-mvp-03.md

**Blocked by:** 20

**Status:** wontfix

**Notes:**

- Gate: not for an AFK build. It needs the owner's Mac, and the owner's hands for the unplug, the lid and the lid-closed `probe`. A relay-lite build that picks it must refuse it (`refused: true`) and change nothing.
- Order: run Issue 20 first, then this one, in the same session when possible. Issue 20's setup applies here unchanged: the fresh install, the backup and byte-for-byte restore of `settings.json` and `state.json`, the "Click wallpaper to reveal desktop" setting, Halves for `zones` and `inset`, the owner rules, and the focus check before every key. Issue 20's smoke runs (setup, desk_check, zones, inset, displays) also cover the smoke part of criterion 2 when they ran on the same install. Within this Issue, criteria 1 and 2 need no hands, so the agent runs them first. Criteria 3 and 4 need the owner at the Mac and come last.
- Known failure to expect: after a display arrangement change, the first per-display switch is sometimes lost (Issue 20, Notes). An unplug, a replug and a lid change are display changes, so `smoke.sh unplug` may hit it. Record a failure caused only by it as such.
- Related, not part of this Issue:
  - `mvp-03-multi-display` 17 (the final two-display hand check and spec pass, `ready-for-human`) also lists the unplug and lid checks. Record the results of criteria 3 and 4 so that 17's Results can cite them, with arrangement and date.
  - `mvp-03-multi-display` 25 (`smoke.sh daily`) is code, not a hand check. It is still `todo`, and its list of known gaps is out of date: daily-workflow-gaps Issues 01–04 closed several of them.
  - Open boxes that are not tests: `mvp-03-multi-display` 20 (only the 0 ms race corner case is left), `mvp-02-daily-polish` 16 (superseded by MVP 02 Issue 20, left open as a record) and `mvp-03-multi-display` 05 (a docs wording note at `docs/spec/parking-and-rescue.md:115`). The owner decides whether to close them.

- [ ] `mvp-02-daily-polish` 13, the colour: in the Settings window, change the focus border's colour with the colour well. The border changes at once, `settings.json` has the new `focusBorderColor`, and after a relaunch the border keeps it. A refused value (out of range) typed in the width or the inset field resets the field to the last saved value. Turning the border toggle off and on again brings the border back with its last colour. Width, the toggle and the inset passed on 2026-11-21.
- [x] `mvp-03-multi-display` 24: with `barTopInset` 54, Chrome and Spotify opened by the check, and a Terminal window opened by the check moved by Accessibility to y = the visible top, each window ends with its top at the bar's bottom (visible top + 54), on the MacBook and on the AW2724HF. `scripts/smoke.sh` setup, zones, inset and displays pass (Issue 20's runs count when on the same install).
- [ ] `mvp-03-multi-display` 03 (owner's hands): `scripts/smoke.sh unplug` passes for one unplug and replug of the AW2724HF. The visible frames from `scripts/smoke/probe` in arrangement B and with the lid closed (AW2724HF alone) are pasted into Issue 03's Comments. Its other steps passed on 2026-11-22, and Issue 20 re-runs the suite.
- [ ] `mvp-03-multi-display` 07 (owner's hands, starting in arrangement A): `scripts/smoke.sh unplug` passes (the same run as criterion 3 counts), the AW2724HF's workspace comes back on replug, and no window changed workspace across it. `scripts/smoke.sh unplug --lid` passes, and it runs once with the AW2724HF's windows moved off it first, so the MacBook's work shows on the AW2724HF with the lid closed. Record whether macOS reopened in A or B. `scripts/smoke.sh desk_check` passes after each change.
- [ ] `settings.json` and `state.json` are back byte for byte, the wallpaper setting is unset, the displays are back in arrangement A, and every window and app the check opened is closed or quit.

## Comments

- 2026-11-23: gathered from the unticked manual checks of `mvp-02-daily-polish` 13 and `mvp-03-multi-display` 03, 07 and 24, after reading every open box of `mvp-02-daily-polish`, `mvp-03-multi-display` and `zone-layout-editor` (the last is not built yet: its boxes are future criteria).
- 2026-11-23, Mac session (agent on the owner's Mac, main at 288abe5 installed with scripts/install.sh, arrangement A; settings.json and state.json backed up at 16:07; "Click wallpaper to reveal desktop" set to "Only in Stage Manager" by the owner for displays, race and prompts):
  - `mvp-03-multi-display` 24: met, see its Comments. The other criteria are open (the colour well and the unplug, lid and probe checks need the owner; the restore waits for the owner's go).
- 2026-11-28: closed as wontfix by the owner and moved to `.scratch/outdated/`, so its feature could be archived.
