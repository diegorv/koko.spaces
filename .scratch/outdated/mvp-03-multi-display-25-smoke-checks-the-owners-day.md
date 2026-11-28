# 25: The smoke suite runs the owner's day

**What to build:** The smoke checks each drive one behaviour with a short fixed script. The owner (2026-11-22) wants scenarios that look like their real day on two displays and their real apps, and that keep running after each change. Add `scripts/smoke/daily.py` (`scripts/smoke.sh daily`), built from the draft the agent ran on 2026-11-22 (`.scratch/mvp-03-multi-display/work/25/daily-draft.py`, 31 of 39 steps passed; the results are below), plus the scenarios listed here.

The owner's day, from their AeroSpace setup (`~/dotfiles/aerospace/.aerospace.toml`) and their words:
- Workspace 1 on the AW2724HF: Herdr, VS Code and GitHub Desktop (Herdr on the left half, VS Code and GitHub Desktop stacked on the right, "accordion").
- Workspace 2 on the AW2724HF: Chrome alone, Full.
- Workspace 3 on the MacBook: KokoBrain and Claude, either side by side (Halves) or stacked in one zone (Full).
- Workspace 4: Spotify alone, sometimes on the AW, sometimes on the MacBook.
- T3 Code waits in a workspace of its own.

**Files:** scripts/smoke/, scripts/smoke.sh, docs/spec/

**Blocked by:** none

**Status:** wontfix

**Notes:**

- Order (owner, 2026-11-22): this Issue runs after every Issue of `.scratch/daily-workflow-gaps/` (06, 01, 05, 04, 03, 02), just before Issue 17, not right after Issue 24. Then the scenarios also cover what the gaps add: ⌃⌥⌘F1-F9 into a zone (06), the variants and ⌃⌥⌘L (01), an accordion zone (05), presets that seat each app (04), app rules and preferred displays (03), and ⌃⌥⌘→/← moving a workspace (02); the matching `GAP` lines become checks.

- Owner rules (Issue 20): move any app's windows, never close or quit Herdr or T3 Code, quit only the apps the check launched, close only the windows it opened, record them for teardown. Every label names the app it drove.
- Scenarios, each its own section with its own label prefix, run in this order on arrangement A, and the whole check again on arrangement B (displayplacer, as `displays` does):
  1. Placing: each app sent to its workspace with ⌃⌥⌘⇧ and a digit after a real activation; each display then shows its two workspaces in turn.
  2. Presets: Halves on workspace 1, Full on 2, Halves on 3, Full on 4, each chosen in build mode on its own display (Issue 14). Apps dragged into zones by their title bars.
  3. Two workspaces per display: ⌃⌥⌘ and the digits flip one display while the other keeps its workspace; ⌃⌥⌘B goes back on that display only.
  4. Stacked zone: VS Code and GitHub Desktop share workspace 1's right half; ⌃⌥⌘C moves the keyboard to the other one and back (check the focused window with `ax focused`; CoreGraphics' window list order is not the on-screen order, which made the draft report a false failure).
  5. Template change with apps seated: Halves → 60/40 → Full → Halves on workspace 3. Today Full → Halves puts both windows in the first zone (Claude, on the right before Full, ended on the left): the check reports this as `GAP` (a known product gap, see below), not as a failure, and says what it saw.
  6. Divider: drag the edge between KokoBrain and Claude by 180 pt; the sizes stay after a switch away and back, after workspace 3 moves to the other display and back (frames scale with the display), and after a koko relaunch.
  7. A workspace changes display: workspace 4 (Spotify) leaves the MacBook (the MacBook switches away), the AW shows it (a click on the AW, ⌃⌥⌘4), Spotify fills the AW's zone; and back. Two steps today: there is no "move this workspace to the other display" command yet (owner answer 9, after MVP 03); the check says so.
  8. Arrangement A → B → A with the whole day on screen: every app keeps its workspace and its zone, each display keeps its workspace.
  9. Run twice: a second run from the state the first left changes nothing it did not mean to (the aeroespace-space idea of an idempotent live run, `test/live/workspace-2.test.ts` there).
  10. The bar: with barTopInset 54, every shown window's top is at or below each display's visible top plus 54 (Issue 24); the check runs after each section.
- Dragging some apps by a fixed point of their title bar fails: the draft could not grab a maximized Chrome window (its tab strip) or KokoBrain (its own title bar) at any of six points. Pick each app's grab point from its title bar's AX element (the window's title bar or toolbar frame) when there is one, else a table per app; a window it cannot grab is a check failure that names the app and says the grab, not koko, failed. Un-maximize a window first when it covers the whole display.
- Results of the draft on 2026-11-22 (main at 8cd19d8 plus Issue 22): placing, flipping both displays, the stacked pair in workspace 1, Spotify's workspace moving to the AW and back, and every desk-consistency check passed. Failures were the Chrome and KokoBrain grabs (above), what followed from KokoBrain staying free (60/40, Full, divider), the ⌃⌥⌘C false failure (above), and the Full → Halves gap.
- Known gaps the check reports as `GAP`, for the owner to prioritise (not fixed here): Full → Halves does not put windows back on their sides; no command moves a shown workspace to the other display; no rule sends an app's new window to its workspace (AeroSpace's `on-window-detected`); no preset that seats apps in zones by app (the owner's aeroespace-space presets).
- In docs/spec/, change only the lines that name the smoke checks.
- Multiple displays: the whole check is two-display; it says so when it finds one display and stops.

- [ ] `scripts/smoke.sh daily` runs the ten scenarios above on arrangement A and then B, with labels naming each app and scenario, and prints `GAP` lines apart from failures.
- [ ] Each app is grabbed for a drag through its title bar's AX frame or a per-app table; a failed grab fails with the app's name and "grab".
- [ ] Teardown after `daily` closes only its windows and quits only the apps it launched; Herdr and T3 Code keep running.
- [ ] Manual check (agent on the owner's Mac, arrangement A then B; recorded in Comments): `daily` passes except the known gaps, which it lists; with Issue 24 installed the bar check passes.
- [ ] `python3 -m py_compile` passes on every changed script, and the typecheck check and the full suite pass.

## Comments
- 2026-11-28: closed as wontfix by the owner and moved to `.scratch/outdated/`, so mvp-03-multi-display could be archived.
