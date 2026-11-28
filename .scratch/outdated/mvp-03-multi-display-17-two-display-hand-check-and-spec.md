# 17: The spec records the two-display hand checks of MVP 03

**What to build:** On `main` at f63ce5a, `docs/spec/` describes one desk on the main display. `docs/spec/README.md:5` says the snapshot is MVP 02 Issue 17. `docs/spec/README.md:67` says koko manages the main display only. In `docs/spec/displays.md`, lines 3 and 47 say windows on another display are left alone, and lines 205 and 209 list "a window on a second display belongs to a workspace" (story 84) and "a separate active workspace per display" (ADR-0007) as not covered. Line 229 lists the checks never run: unplug and replug, the lid, ⌘Tab to the other display, the delete alert's display. Issues 02–16 change these behaviors and update their own spec lines, but none of them runs the full set on two real displays.

First, before this Issue is launched, the owner runs the checks under "Checks to run" on a build of `main` with Issues 01–16, writes each result in "Results" below (arrangement, date, and what was seen) and commits Results on main (see the Gate in Notes). Then every "Multiple displays" section in `docs/spec/`, and the README's "Multiple displays at a glance" and capability table, are rewritten in the spec's own format (`docs/spec/README.md`, "How to read a behavior"). For each MVP 03 behavior the section says what backs it, in the README's evidence tags: `tested` (a named core or Engine test), `hand-checked` (a smoke run or an owner check, with arrangement and date), or `untested`. A behavior is `hand-checked` when Results or the Comments of Issues 02–16 record the check with its arrangement and date. If they differ, Results wins and the spec names both.

**Files:** docs/spec/, .scratch/mvp-03-multi-display/issues/17-two-display-hand-check-and-spec.md

**Blocked by:** 15, 16, 18, 19, 20, 21, 22, 23, 24, 25

**Status:** wontfix

**Notes:**

- Order (owner, 2026-11-22): this check runs last of all, after MVP 03 Issues 24 and 25 and after every Issue of `.scratch/daily-workflow-gaps/` (06, 01, 05, 04, 03, 02), so one final hand check and one spec pass cover MVP 03 and the gaps together. The unplug and lid checks (`scripts/smoke.sh unplug` and `unplug --lid`, Issues 03 and 07) are done at that point too, not before.

- Gate: the owner fills in Results on main, in one commit that touches only this Issue file, before this Issue is launched. relay-lite turns any Status other than resolved or wontfix into a todo row, so ready-for-human alone does not hold this Issue back: a relay run stops after Issue 16, and this Issue is launched only by name. If any Results bullet is still the placeholder, the build refuses and changes no file.
- Ready-for-human (SW-24): real displays, the lid and Accessibility moves cannot be faked, so the checks need the owner. Once Results is filled in, the spec rewrite needs no hand work and an agent can do it.
- Arrangement A: the MacBook main at (0,0), 1470×956, the AW2724HF above at (-242,-1080), 1920×1080. Arrangement B: the AW2724HF main at (0,0), the MacBook below at (242,1080). Lid closed: the AW2724HF alone, as main.
- Precondition for every check that clicks the bare desktop: `defaults read com.apple.WindowManager EnableStandardClickToShowDesktop` reads 0 ("Only in Stage Manager"), as `scripts/smoke/pointer.swift` requires (Issue 09).
- Checks to run:
  - Laptop alone: a switch, ⌃⌥⌘B, a send, show all and a snap into a zone; `scripts/smoke.sh desk_check` passes.
  - A, first launch with both displays: quit koko, move `state.json` aside, and launch with a window on each display. Each display's workspace holds its own windows (Workspace 1 on the MacBook). Then quit, put `state.json` back and relaunch.
  - A: type in a window on the AW2724HF, then press ⌃⌥⌘2. Only the AW2724HF switches, and its old windows park out of sight. Then ⌃⌥⌘ plus the number of the MacBook's workspace: focus moves to the MacBook and no window moves. ⌃⌥⌘B on each display goes back on that display only.
  - A: a click on the bare desktop of the AW2724HF, then a hotkey: the hotkey acts on the AW2724HF.
  - A: drag a window from the MacBook onto the AW2724HF. It stays visible, `command koko state` lists it in the AW2724HF's workspace, and a switch on the MacBook leaves it in place.
  - A: ⌃⌥⌘⇧n twice to the workspace shown on the AW2724HF. Both windows appear on the AW2724HF, and the keyboard stays on the MacBook.
  - A and B: the zone overlay and the focus border appear on the AW2724HF with "Displays have separate Spaces" on. A drop snaps into an AW2724HF zone just below its bar. Moving a divider between two snapped windows on the AW2724HF resizes both, and the MacBook's windows do not move. In A, snap a window to the AW2724HF's bottom half and note whether the border's outer half shows on the MacBook.
  - A, owner answer 6: give the AW2724HF's workspace W the Quarters layout with a window in each zone, switch the AW2724HF away, then show W on the MacBook: Quarters is scaled to the MacBook with the windows in their zones. Switch it back to the AW2724HF.
  - A: with focus on the AW2724HF, ⌃⌥⌘N opens the name prompt and the build-mode panel on the AW2724HF. The template picker changes the AW2724HF's zones only.
  - A: delete the workspace shown on the AW2724HF. Note which display the delete alert opens on, and which workspace the AW2724HF shows afterwards. Delete is refused when there are only as many workspaces as displays.
  - A: show all with hidden workspaces from both displays, then a switch on the MacBook. The AW2724HF's hidden windows park at the AW2724HF's corner, and `scripts/smoke.sh desk_check` passes.
  - B: switching, the snap and the focus border with the AW2724HF as main, including the focus border's position.
  - A: lid closed, then lid open, with snapped windows on the MacBook and an empty workspace on the AW2724HF: the MacBook's work shows on the AW2724HF while the lid is closed, and it goes back to the MacBook, windows in their zones, when the lid opens.
  - A: unplug and replug the AW2724HF with zoned windows on it and windows in the MacBook's workspace: the AW2724HF's workspace hides on unplug, no window shows parked on the MacBook, and the workspace comes back to the AW2724HF on replug with its windows in their zones. No window changed workspace across the replug (member window keys in `state.json` before the unplug and 10 s after the replug).
  - A main-display change A → B → A: no workspace switches, and each window stays on its display.
  - A: with focus on the MacBook, ⌘Tab to a parked window last shown on the AW2724HF: its workspace shows on the MacBook (the focused display, Issue 09). With focus on the AW2724HF, the same ⌘Tab shows it on the AW2724HF. ⌘Tab to a window shown on the other display: no workspace switches, and the window takes focus. A Dock click on an app whose only window is parked in a hidden workspace: that workspace shows on the focused display.
  - A: both sketchybar bars. Click a pill on each bar five times and record how many clicks switched that bar's own display: until the dotfiles change, a display-less pill URL races the click (Issue 09, Notes), so a wrong display is a known race, not a failure. The top inset holds on both displays. The AW bar's highlight shows the main display's workspace until the dotfiles change; that is known, not a failure.
  - The koko label in both menu bars shows both shown workspaces, main display first (the MacBook in A, the AW in B). With one display it is unchanged.
  - A: ⌃⌥⌘C cycles within a zone on the AW2724HF. With focus on the MacBook, `open 'koko://switch?number=N&display=<AW id with # as %23>'` switches the AW. The bar snapshot (`snapshot.json`) lists both displays with their workspaces.
  - A: sleep the Mac and wake it with a window focused on the AW2724HF. Each display shows its workspace again, no parked window is visible, and no membership changed (`command koko state` before and after). The same after letting the displays sleep and waking them.
  - A: quit koko with the AW2724HF showing a workspace with windows and a hidden workspace last shown on the AW2724HF, then relaunch. The hidden workspace's windows are parked on the AW2724HF and nothing else moves.
  - Quit in A, unplug the AW2724HF, relaunch, then replug: the AW2724HF gets its workspace back with its windows, and no window changed workspace. Log in with the lid closed (AW2724HF alone): the AW2724HF shows its own workspace, or the MacBook's when its own has no members. Then open the lid: the MacBook gets its workspace back, and no membership changed.
  - A: unplug the AW2724HF while typing in one of its windows. The keyboard lands in a visible MacBook window or in koko.
  - Smoke: `scripts/smoke.sh` setup, desk_check, parking, zones, prompts, race, `displays` (Issue 06), `unplug` (Issues 03 and 07) and `inset` (Issue 13) in A and B, and `unplug --lid` in A only. Results records any assertion that does not apply in B. Scan `/usr/bin/log show --predicate 'subsystem == "dev.diegorv.koko-spaces"' --last 5m` for `effect not carried out` after each display change. The Calculator restore line (`AccessibilityError 0`, `docs/spec/parking-and-rescue.md:93`) is known and harmless.
- Results: _the owner fills this in on main before this Issue is launched. First the installed `main` commit, then one bullet per check under "Checks to run", with arrangement, date and what was seen, or "not checked". A failed check is recorded as seen and also listed in the spec's "Divergences"; the owner decides on a follow-up._
- Not checked in MVP 03 by design: three or more displays, identical twin monitors, mirroring and displays without a UUID. Results lists them as not checked.
- The line numbers in What to build are from main at f63ce5a, and Issues 03-07 rewrite `docs/spec/displays.md`. Find the passages by their quoted text; the third criterion is met whichever Issue removed them.
- `docs/spec/README.md:5` says "Evidence lines point at that code". Of the roughly 1046 `Sources` line references in `docs/spec/`, Issues 02-16 refresh only the ones they change, and this Issue does not refresh the rest. The README says so.
- Docs only: no source or test file changes, so there is no test-first step (SW-20 covers application code). The typecheck check and the suite only confirm that nothing else moved.
- Use the glossary's MVP 03 terms (Issue 01): shown workspace, focused display, returning workspace. Do not write "the active workspace" without a display.
- Outside this repo, the owner's note that multi-display is untested is updated by the main session after the merge, not by the build, and only for the behaviors that Results records as checked.
- Multiple displays: this Issue closes the multi-display status of MVP 03. Every behavior that depends on two displays ends with an explicit status, and the ones not checked by hand say so.

- [ ] Hand check (owner, SW-24): Results, committed on main before this Issue was launched, names the installed `main` commit with Issues 01–16 and has one bullet per check under "Checks to run", with its arrangement, its date and what was seen, or "not checked".
- [ ] Every MVP 03 behavior (the behaviors of the MVP 03 spec, `.scratch/mvp-03-multi-display/spec.md`) appears in the spec file it belongs to with one of the README's evidence tags: `tested` with a named core or Engine test, `hand-checked` with the smoke run or owner check, its arrangement and its date (from Results or the Comments of Issues 02–16; where they differ, Results wins and the spec names both), or `untested`. Every check Results records as failed is listed under that spec file's "Divergences".
- [ ] `docs/spec/displays.md` no longer says that windows on another display are untracked or left alone, or that there is one desk (the passages quoted in What to build). `docs/spec/README.md` no longer says koko manages the main display only. This is met whichever Issue removed them.
- [ ] `docs/spec/README.md:5` says that the "Multiple displays" sections and the behaviors MVP 03 changed reflect `main` after MVP 03 Issues 01–16 (commit <sha>), and that other evidence lines may point at earlier code. The capability table's counts and "Biggest gaps" match the files.
- [ ] Results lists what was not checked, at least three displays and identical twin monitors, and the spec's "Multiple displays" sections repeat it.
- [ ] No file outside `docs/spec/`, this Issue file and `.scratch/mvp-03-multi-display/work/17/` changes.
- [ ] The typecheck check and the full suite pass.

## Comments
- 2026-11-28: closed as wontfix by the owner and moved to `.scratch/outdated/`, so mvp-03-multi-display could be archived.
