# 14: The spec records the two-display hand checks of MVP 03

**What to build:** On `main` today, `docs/spec/` describes one desk on the main display. `docs/spec/README.md:5` says the snapshot is MVP 02 Issue 17. `docs/spec/README.md:67` says koko manages the main display only. In `docs/spec/displays.md`, lines 3 and 47 say windows on another display are left alone, and lines 205 and 209 list "a window on a second display belongs to a workspace" (story 84) and "a separate active workspace per display" (ADR-0007) as not covered. Line 229 lists the checks never run: unplug and replug, the lid, ⌘Tab to the other display, the delete alert's display. Issues 02–13 change these behaviors and update their own spec lines, but none of them runs the full set on two real displays.

First the owner runs the checks under "Checks to run" on a build of `main` with Issues 01–13, and writes each result in "Results" below: arrangement, date, and what was seen. Then every "Multiple displays" section in `docs/spec/`, and the README's "Multiple displays at a glance" and capability table, are rewritten in the spec's own format (`docs/spec/README.md`, "How to read a behavior"). For each MVP 03 behavior the section says what backs it: a named core test, a named Engine test, a smoke run, a hand check with arrangement and date, or nothing ("not checked"). A behavior is tagged `hand-checked` only when Results records the check.

**Files:** docs/spec/, .scratch/mvp-03-multi-display/issues/14-two-display-hand-check-and-spec.md

**Blocked by:** 12, 13

**Status:** ready-for-human

**Notes:**

- Ready-for-human (SW-24): real displays, the lid and Accessibility moves cannot be faked, so the checks need the owner. Once Results is filled in, the spec rewrite needs no hand work and an agent can do it.
- Arrangement A: the MacBook main at (0,0), 1470×956, the AW2724HF above at (-242,-1080), 1920×1080. Arrangement B: the AW2724HF main at (0,0), the MacBook below at (242,1080). Lid closed: the AW2724HF alone, as main.
- Checks to run:
  - Laptop alone: a switch, ⌃⌥⌘B, a send, show all and a snap into a zone; `scripts/smoke.sh desk_check` passes.
  - A, first launch with both displays (a fresh state.json): Workspace 1 shows on the MacBook with its windows, and Workspace 2 (empty) shows on the AW2724HF.
  - A: type in a window on the AW2724HF, then press ⌃⌥⌘2. Only the AW2724HF switches, and its old windows park out of sight. Then ⌃⌥⌘ plus the number of the MacBook's workspace: focus moves to the MacBook and no window moves. ⌃⌥⌘B on each display goes back on that display only.
  - A: a click on the bare desktop of the AW2724HF, then a hotkey: the hotkey acts on the AW2724HF.
  - A: drag a window from the MacBook onto the AW2724HF. It stays visible, `koko state` lists it in the AW2724HF's workspace, and a switch on the MacBook leaves it in place.
  - A: ⌃⌥⌘⇧n twice to the workspace shown on the AW2724HF. Both windows appear on the AW2724HF, and the keyboard stays on the MacBook.
  - A and B: the zone overlay and the focus border appear on the AW2724HF with "Displays have separate Spaces" on. A drop snaps into an AW2724HF zone just below its bar. Moving a divider between two snapped windows on the AW2724HF resizes both, and the MacBook's windows do not move.
  - A: with focus on the AW2724HF, ⌃⌥⌘N opens the name prompt and the build-mode panel on the AW2724HF, below its bar. The template picker changes the AW2724HF's zones only.
  - A: delete the workspace shown on the AW2724HF. Note which display the delete alert opens on, and which workspace the AW2724HF shows afterwards. Delete is refused when there are only as many workspaces as displays.
  - B: switching, the snap and the focus border with the AW2724HF as main, including the focus border's position.
  - Lid closed, then lid open, with windows on the MacBook and an empty workspace on the AW2724HF: the MacBook's work shows on the AW2724HF while the lid is closed and goes back to the MacBook when it opens.
  - Unplug and replug the AW2724HF with zoned windows on it: its workspace hides on unplug, no window shows parked on the MacBook, and the workspace comes back to the AW2724HF on replug with its windows in their zones. No window changed workspace across the replug (`koko state` before the unplug and 10 s after the replug).
  - A main-display change A → B → A: no workspace switches, and each window stays on its display.
  - ⌘Tab to a parked window last shown on the AW2724HF: its workspace shows on the AW2724HF. ⌘Tab to a window shown on the other display: it only takes focus. A Dock click on an app whose window is on the other display.
  - Both sketchybar bars: each bar's pill click switches its own display, and the top inset holds on both displays. The AW bar's highlight shows the main display's workspace until the dotfiles change; that is known, not a failure.
  - The koko label in both menu bars shows both shown workspaces, main display first (the MacBook in A, the AW in B). With one display it is unchanged.
  - A: ⌃⌥⌘C cycles within a zone on the AW2724HF. With focus on the MacBook, `open 'koko://switch?number=N&display=<AW id with # as %23>'` switches the AW. The bar snapshot (`snapshot.json`) lists both displays with their workspaces.
  - A: sleep the Mac and wake it with a window focused on the AW2724HF. Each display shows its workspace again, no parked window is visible, and no membership changed (`koko state` before and after). The same after letting the displays sleep and waking them.
  - A: quit koko with the AW2724HF showing a workspace with windows and a hidden workspace last shown on the AW2724HF, then relaunch. The hidden workspace's windows are parked on the AW2724HF and nothing else moves.
  - Quit in A, unplug the AW2724HF, relaunch, then replug: the AW2724HF gets its workspace back. Log in with the lid closed (AW2724HF alone), then open the lid.
  - A: unplug the AW2724HF while typing in one of its windows. The keyboard lands in a visible MacBook window or in koko.
  - Smoke, in A and B: `scripts/smoke.sh` setup, desk_check, parking, zones, prompts and race, plus the MVP 03 additions `displays` (Issue 05), `unplug` and `unplug --lid` (Issues 03 and 06) and `inset` (Issue 11). Scan `/usr/bin/log show --predicate 'subsystem == "dev.diegorv.koko-spaces"' --last 5m` for `effect not carried out` after each display change. The Calculator restore line (`AccessibilityError 0`, `docs/spec/parking-and-rescue.md:93`) is known and harmless.
- Results: _the owner fills this in, one bullet per check, with arrangement, date and what was seen. A check not run is listed as not checked._
- Not checked in MVP 03 by design: three or more displays, identical twin monitors, mirroring and displays without a UUID. Results lists them as not checked.
- Docs only: no source or test file changes, so there is no test-first step (SW-20 covers application code). The typecheck check and the suite only confirm that nothing else moved.
- Use the glossary's MVP 03 terms (Issue 01): shown workspace, focused display, returning workspace. Do not write "the active workspace" without a display.
- Outside this repo, the owner's note that multi-display is untested is updated only for the behaviors that Results records as checked.
- Multiple displays: this Issue closes the multi-display status of MVP 03. Every behavior that depends on two displays ends with an explicit status, and the ones not checked by hand say so.

- [ ] Hand check (owner, SW-24): every check under "Checks to run" is run on a build of `main` with Issues 01–13, and Results records each one with its arrangement, its date and what was seen, or "not checked".
- [ ] Every MVP 03 behavior (the behaviors of the MVP 03 spec, `.scratch/mvp-03-multi-display/spec.md`) appears in the spec file it belongs to with a multi-display status: named core test, named Engine test, smoke run, hand check with arrangement and date, or not checked. It is `hand-checked` only where Results records the check.
- [ ] `docs/spec/displays.md` no longer says that windows on another display are untracked or left alone, or that there is one desk (today `displays.md:3`, `:47`, `:205`, `:209`). `docs/spec/README.md:67` no longer says koko manages the main display only.
- [ ] `docs/spec/README.md:5` states the snapshot (`main` after MVP 03 Issues 01–13, commit <sha>), and the capability table's counts and "Biggest gaps" match the files.
- [ ] Results lists what was not checked, at least three displays and identical twin monitors, and the spec's "Multiple displays" sections repeat it.
- [ ] No file outside `docs/spec/` and this Issue file changes.
- [ ] The typecheck check and the full suite pass.

## Comments
