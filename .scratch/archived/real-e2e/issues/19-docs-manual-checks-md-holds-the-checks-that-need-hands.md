# 19: docs/manual-checks.md holds the checks that need hands

**What to build:** A permanent page, [`docs/manual-checks.md`](../../../../docs/manual-checks.md), that lists every check the AFK e2e suite cannot run because it needs a person's hands, a cable, the lid, a reboot or a macOS dialog. Today these steps are spread over Issue Comments, release gates and the smoke's `unplug`. Each check on the page has the same parts, so a person can run any one of them alone, months from now:

- `## N. <title>`
- **Why by hand:** one sentence.
- **Points here:** the release gate items, Issues and `docs/spec/` sections that send a person to this check, as links.
- **Setup:** the desk it needs before the first step.
- **Steps:** numbered, each one a single action.
- **Expected:** what koko does as built, in the spec's words, with a link to the spec section that says so.
- **Record:** what to write down, and where.
- **Last done:** the date and the place it was recorded, or "not recorded".

`docs/spec/README.md` links to the page where it explains hand checks.

The page opens with **Rules for every check**, before check 1:
1. **Never close or quit Herdr or T3 Code.** Herdr holds the live Claude session. Either may be moved. Quit only apps the check launched, and close only windows the check opened.
2. **No e2e run in progress and no pending e2e backup.** `~/Library/Application Support/koko-spaces-e2e/pending/` must not exist. If it does, run `cd e2e && bun run e2e:restore --dry-run`, read the plan, then `bun run e2e:restore`, before anything else.
3. **Back up first.** Set `B="$TMPDIR/koko-manual-$(date +%Y%m%d-%H%M)"` and run `mkdir -p "$B"`. Copy `state.json`, `settings.json` and `snapshot.json` from `~/Library/Application Support/dev.diegorv.koko-spaces/` with `cp -p` (copy the files, not the folder: the folder holds koko's socket). Then run `defaults export dev.diegorv.koko-spaces "$B/defaults.plist"`. Several checks write `settings.json` (a colour, a seat recorded by a drop or ⌃⌥⌘F-n).
4. **Restore at the end.** Quit koko from its menu (Quit puts every window back on screen), copy the three files back with `cp -p`, check that `cmp` prints nothing for each, run `defaults import dev.diegorv.koko-spaces "$B/defaults.plist"`, and start koko. Then switch each display away and back, so the shown windows go back to their placements (daily-workflow-gaps Issue 20 Notes).
5. **Keys go only where you mean them.** Before pressing any key, click the window it is for and see that it has the keyboard. On 2026-11-23 a stray ⌃⌥⌘F2 snapped the owner's Chrome.
6. **Arrangement A** unless a check says otherwise: the MacBook Air main, the AW2724HF above at (-242,-1080). Put the displays back in A at the end.
7. **Reading the desk:** `koko state` (schema 6) prints the displays with `frame` and `visibleFrame`, and every window's `key`, workspace and placement. A membership snapshot is `koko state | jq -S '[.workspaces[] | {number, name, windows: [.windows[].key]}]' > "$B/<name>.json"`. Two snapshots are compared with `diff`. koko's log: `log show --last 10m --predicate 'subsystem == "dev.diegorv.koko-spaces"'`; its events alone add `AND category == "events"`.
8. **Results** go into the Comments of the Issue that points at the check, or into the release-gate record that does, with the date, the installed commit (`koko --version`), the arrangement and what was seen. Then update the check's **Last done** line here.

The checks, in this order. The sources for each are listed in Notes, and the spec sections cited carry the exact as-built wording to copy into **Expected**.

1. **Unplug and replug the AW2724HF.**
   - Setup: the AW shows a workspace with at least two zoned windows, and the MacBook shows one with members.
   - Steps: snapshot; unplug the AW's cable; wait about 10 s; snapshot; replug; wait; snapshot. Then repeat with the MacBook on an empty workspace.
   - Expected (displays.md "Plugging in, unplugging, closing and opening the lid"): on the unplug, the AW's workspace becomes its returning workspace and hides; its windows, moved by macOS onto the MacBook, park at the MacBook's corner and keep their workspace; the MacBook keeps its own workspace while that one has members. On the replug, the AW shows that workspace again, every window back at its zone frame, and the MacBook keeps its own. With the MacBook on an empty workspace, the MacBook takes the AW's workspace until the replug gives it back. No membership changes across it (the three snapshots' window keys per workspace are equal). At most one `effect not carried out` line per display change.
   - Record: whether macOS came back in arrangement A or B, and `koko state | jq '.displays'` with the AW alone gone, in B if it came back in B, and with the lid closed (check 2). This replaces the visible frames that the old `probe` gave.
2. **Close the lid while docked, then open it.** Two runs: once with the AW's workspace holding members, and once with it empty.
   - Setup: on power.
   - Expected (same section): with members, the AW keeps its workspace and the MacBook's workspace hides. Empty, the MacBook's work shows on the AW. Opening the lid gives each display its own workspace back, and no membership changes.
   - Record: if the Mac sleeps instead of staying on the AW, write that down and stop.
3. **Unplug during show all, and during a drag.**
   - Steps (a): ⌃⌥⌘0, unplug the AW, replug it, then leave show all with ⌃⌥⌘0.
   - Steps (b): hold a MacBook window by its title bar with the mouse button down, have a second person unplug or replug the AW (or use the other hand), keep holding about 3 s, then drop the window on a MacBook zone.
   - Expected (displays.md "A display change while you drag"; switching-and-show-all.md "What works differently during show all" and "How show all ends"): during show all a member of a hidden workspace keeps its workspace; after show all ends every workspace keeps its members. During the drag no window changes workspace, is re-parked or joins until the button is up, and the drop then follows the drop rule. Not hand-checked before.
4. **fn+⌃⌥⌘F1 on the MacBook's own keyboard.** F1–F9 are media keys on this Mac (`com.apple.keyboard.fnState` unset), and a synthesized key skips the fn layer.
   - Setup: a Halves workspace shown on the MacBook, a window focused.
   - Steps: press fn+⌃⌥⌘F1, then ⌃⌥⌘F1 without fn. Then the same with a window focused on the AW.
   - Expected (send-and-hotkeys.md "Putting the front window in a zone"): ⌃⌥⌘F1 as koko receives it puts the front window in zone 1 of the workspace shown on the focused display.
   - Record: which of the two presses koko gets, and what macOS does with the other.
5. **The Settings colour well.** The SwiftUI colour picker cannot be reached by AX.
   - Steps: open Settings… › Appearance and pick another border colour; read `focusBorderColor` in `settings.json`; quit and relaunch; type a width of 0 and then `abc`; turn "Show focus border" off and on; press Restore defaults.
   - Expected (focus-border.md "Changing the border in the Settings window"): the border changes at once and `settings.json` holds the new colour; it is kept after the relaunch; a width that is not finite and positive is refused and changes nothing; turning it back on gives back the colour it had; Restore defaults keeps the colour and sets the width to 3.
   - The restore at the end puts the owner's #00AE75 back.
6. **The Accessibility grant, revocation and re-grant.**
   - Steps: quit koko; in System Settings › Privacy & Security › Accessibility, turn koko.spaces off; launch koko; turn it on; with windows parked, turn it off again while koko runs; turn it on again. After each change, run `koko ping` and open koko's menu.
   - Expected (permissions-and-setup.md "Launching without the permission", "The setup window opens at launch while untrusted", "Granting the permission while koko runs", "Revoking the permission while koko runs", "Granting the permission again after a revocation"; menu-bar-and-login.md "Without the Accessibility permission the glyph turns into a warning" and "Which items are enabled while not trusted"):
     - Untrusted: the setup window opens, the glyph is a warning, the menu's first row is "Accessibility Permission Needed", and `koko ping` shows `trust` untrusted.
     - The grant: the setup window closes, the tip "Drag a window to see zones. Hold ⇧ to place it freely." shows for about 2 s, and the hotkeys work with no restart.
     - The revocation: every window stays where it is, parked ones stay parked, the Accessibility row gains "Windows stay parked until the permission is granted again.", and `koko ping` shows revoked.
     - The re-grant: the services and the tip come back.
   - Revoking parks nothing new, but parked windows stay out of sight until the re-grant.
7. **macOS window tiling toggled by a person.** The e2e harness turns tiling off by script (spec decision 10). This check is the person's toggle in System Settings.
   - Before: record `defaults read com.apple.WindowManager` for `EnableTilingByEdgeDrag`, `EnableTopTilingByEdgeDrag` and `EnableTilingOptionAccelerator` (a missing key counts as on).
   - Steps: turn tiling on in System Settings › Desktop & Dock; open koko's menu; choose the row; drop a window near a screen edge; turn tiling off; open the menu again; drop near an edge again. Put the recorded values back at the end.
   - Expected (permissions-and-setup.md "Detecting macOS's own window tiling" and "What you are told when tiling is on"; menu-bar-and-login.md "The macOS tiling row"): the row "macOS Window Tiling Is On…" appears the next time the menu opens and opens the setup window with its tiling section; with tiling off the row is gone, and a drop near an edge snaps only to koko's zones.
8. **A reboot, and a logout.** Only after a restart the owner chose.
   - Before: a snapshot with several workspaces holding windows, some parked.
   - Expected (persistence-and-recovery.md "After the Mac restarts" and "Logging back in is like a restart for window membership"): workspaces, numbers, names, zone layouts and the active workspace are kept; every window open on the main display joins the active workspace free where it is; no window sits at a park point; the other workspaces come back empty. Matching windows across a reboot by fingerprint is not built (real-e2e spec, Out of Scope), so this is the as-built result, not a bug.
   - Restoring `state.json` after a reboot gives the same result, because the file is from the earlier boot. Restore only what the check changed.
9. **A real ⌘Tab.** A synthesized ⌘Tab does not reach the app switcher, and the e2e suite uses `NSRunningApplication.activate` as its stand-in (real-e2e spec, implementer decisions).
   - Steps, with the AW focused (click an AW window) and `log stream --level info --predicate 'subsystem == "dev.diegorv.koko-spaces" AND category == "events"'` running:
     - (a) ⌘Tab by hand to an app whose windows are all parked.
     - (b) ⌘Tab to an app whose focused window is shown, on either display.
     - (c) ⌘Tab to an app whose focused window is parked while another of its windows is shown.
   - Expected (switching-and-show-all.md "⌘-Tab to an app whose windows are all elsewhere: the desk follows", "⌘-Tab, the Dock or a click on a window that is shown" and "⌘-Tab to an app that also has a window here"):
     - (a) The focused display switches to the workspace that owns the window, and the window is focused.
     - (b) Nothing moves.
     - (c) koko focuses the shown window and switches nothing.
   - Record: the events lines of each.
10. **An app that resizes itself after a restore** (daily-workflow-gaps Issue 16). The e2e suite has no self-resizing test app (spec, Out of Scope). Optional.
    - Setup: the owner's T3 Code free on the AW about 1712 pt wide. Never close it.
    - Steps: ⌃⌥⌘→ then ⌃⌥⌘←, three times. Read the frame after each with `osascript -e 'tell application "System Events" to get {position, size} of window 1 of process "<T3 Code's process name>"'` (read-only).
    - Expected (zones-drag-and-snap.md "A free window keeps the frame another app gives it"): if T3 Code widens itself to 1920 after a restore, koko keeps 1920 through the round trips.
    - Record: whether it widened at all; on 2026-11-23 it did not.
11. **`koko focus` from a terminal that has the keyboard** (cli-evolution Release gate item 8, Issue 14's command).
    - Setup: a Terminal or iTerm2 window on the MacBook, never the Herdr session.
    - Steps: in that window, read the key of a window shown on the AW from `koko state`, then run `koko focus '<key>'`.
    - Expected: what `docs/spec/cli.md` documents for `focus`: that window comes forward and takes the keyboard, and nothing switches.

Last done, from the records today (the builder checks each and corrects it):
- 1 and 2: see mvp-03-multi-display Issue 07's Comments (`docs/spec/displays.md` names them); otherwise not recorded.
- 3: not recorded.
- 4: not recorded (daily-workflow-gaps Issue 20 criterion 5 is open).
- 5: not recorded (daily-workflow-gaps Issue 21 criterion 1 is open).
- 6: the mvp-01 release gate (items 1 and 17).
- 7: the mvp-01 release gate (item 19).
- 8: the mvp-01 release gate (item 12, the reboot part).
- 9: the mvp-01 release gate (item 6, one display only); with two displays, not recorded.
- 10: 2026-11-23, not reproduced (daily-workflow-gaps Issue 16's Comments).
- 11: not recorded.

In `docs/spec/README.md`:
- Under "How to read a behavior", after the `hand-checked` bullet (`:25`), add the line: `The checks only a person can run (unplugging, the lid, the fn key, the colour well, the Accessibility grant, tiling toggled by hand, a reboot, a real ⌘Tab) are listed with their steps in [Manual checks](../manual-checks.md).`
- In "Multiple displays at a glance" (`:70`), after the sentence that begins "Not checked by hand:", add: `Their steps are in [Manual checks](../manual-checks.md).` Change nothing else in that paragraph: Issue 20 edits its smoke reference.

**Files:** docs/manual-checks.md, docs/spec/README.md

**File notes:** New file: `docs/manual-checks.md`. Read only, for the wording of each **Expected** and **Points here**: `docs/spec/displays.md`, `docs/spec/switching-and-show-all.md`, `docs/spec/send-and-hotkeys.md`, `docs/spec/focus-border.md`, `docs/spec/permissions-and-setup.md`, `docs/spec/menu-bar-and-login.md`, `docs/spec/persistence-and-recovery.md`, `docs/spec/zones-drag-and-snap.md`, `docs/spec/cli.md`, `.scratch/mvp-01-one-display/spec.md` (Release gate), `.scratch/cli-evolution/spec.md` (Release gate), and the Issues named under Notes.

**Blocked by:** none

**Status:** resolved

**Notes:**

- Spec: `.scratch/real-e2e/spec.md`, Owner decision 17 (the list), Out of Scope (tiling toggled by a person, the self-resizing app, fingerprint re-match not built), implementer decisions (the ⌘Tab stand-in, decision 10's scripted tiling), and the "What exists" row "Manual checks".
- Sources for the checks: `work/design/D7-day-in-life-and-coverage.md` §3 "Manual checks outside the AFK suite" (items 1–8), `work/design/D4-two-displays.md` "Manual checks (not AFK; need hands)" (items 1–7), and `work/research/09-real-desk-history.md` §(d) (the steps a person still has to do, and the backup and restore rules). The rules at the top come from `.scratch/daily-workflow-gaps/issues/20-the-open-hand-checks-of-daily-workflow-gaps.md` (Notes, "Setup and rules") and the cli-evolution Release gate's preamble.
- Points here, per check, to check and link:
  - 1 and 2: mvp-01 Release gate item 14; daily-workflow-gaps Issue 21 criteria 3–4 (`mvp-03-multi-display` Issues 03 and 07); `mvp-03-multi-display` Issue 17 "Checks to run".
  - 3: D4 manual item 5.
  - 4: daily-workflow-gaps Issue 06 and Issue 20 criterion 5; D4 manual item 6.
  - 5: daily-workflow-gaps Issue 21 criterion 1 (`mvp-02-daily-polish` Issue 13).
  - 6: mvp-01 Release gate items 1 and 17; cli-evolution Release gate item 6.
  - 7: mvp-01 Release gate item 19.
  - 8: mvp-01 Release gate item 12.
  - 9: mvp-01 Release gate item 6; `mvp-03-multi-display` Issue 18; D4 manual item 7.
  - 10: daily-workflow-gaps Issue 16 and Issue 20 criterion 6.
  - 11: cli-evolution Release gate item 8.
- The page says nothing about `scripts/smoke.sh`: Issue 20 deletes it. The old `smoke.sh unplug` steps are check 1, with `koko state` snapshots in place of the smoke's membership diff and `probe`.
- Default taken: check 11 (`koko focus` from a terminal) is on the page, although decision 17's list does not name it. D7 §3 item 8 and research 09 §(d) list it as a hands-only release-gate step.
- Default taken: results go into the pointing Issue's Comments, or into the release-gate record, and the page keeps only a **Last done** line per check. D7 §3 left this to the owner (option A, B or hybrid), and decision 17 chose the page. The page has no status of its own.
- Left out on purpose: the JankyBorders drag (wontfix in zone-resize), the lock-screen check (mvp-01 gate item 13, which the suite's lock guard does not exercise but needs no hands beyond a lock), and the "Click wallpaper to reveal desktop" precondition, which the harness sets and undoes itself (decision 10).
- macOS labels such as "Privacy & Security › Accessibility" and "Desktop & Dock" are written from memory for macOS 26. The builder writes the labels that `docs/spec/permissions-and-setup.md` uses where it names them.

No code; no test. Checks in place of tests (results pasted in Comments):
- `test -f docs/manual-checks.md`, and `rg -n '^## ' docs/manual-checks.md` lists "Rules for every check" and checks 1–11 in the order above.
- `rg -c '^\*\*(Why by hand|Points here|Setup|Steps|Expected|Record|Last done):\*\*' docs/manual-checks.md` gives at least 77 (seven parts × eleven checks; `Setup` may be "None.", but it is present).
- Every relative link in `docs/manual-checks.md` resolves: for each target from `rg -o '\]\(([^)#]+)' -r '$1' docs/manual-checks.md`, `test -e "docs/<target>"` succeeds.
- Every spec heading quoted in an **Expected** exists: for each, `rg -n '^### <heading>$' docs/spec/<file>` prints one line.
- `rg -n -i 'smoke' docs/manual-checks.md` prints nothing.
- `rg -n 'manual-checks.md' docs/spec/README.md` prints two lines, at the `hand-checked` bullet and in "Multiple displays at a glance".

- [x] `docs/manual-checks.md` opens with "Rules for every check" holding the eight rules above. Never close Herdr or T3 Code, the pending-e2e-backup check, the backup and the restore come first.
- [x] Checks 1–11 each have Why by hand, Points here, Setup, Steps, Expected, Record and Last done. Each **Expected** is the as-built behaviour, linked to the spec section it comes from.
- [x] Each check's **Points here** names the release gate items, Issues and spec sections listed in Notes, as links that resolve.
- [x] **Last done** is filled from the records named above, checked against each Issue's Comments.
- [x] `docs/spec/README.md` links to the page in the two places above, and nothing else in it changes.
- [x] The checks above pass, and their output is pasted in Comments.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-24, build (branch issue/19-docs-manual-checks-md-holds-the-checks-that-need-hands): `docs/manual-checks.md` written; `docs/spec/README.md` links to it in the two places. Defaults and the records behind each **Last done** are in `.scratch/real-e2e/work/19/discovery.md`. Check output at f3f8788:
  - `test -f docs/manual-checks.md`: exit 0. `rg -n '^## ' docs/manual-checks.md`: `7:## Rules for every check`, `40:## 1. Unplug and replug the AW2724HF`, `79:## 2. Close the lid while docked, then open it`, `113:## 3. Unplug during show all, and during a drag`, `156:## 4. fn+⌃⌥⌘F1 on the MacBook's own keyboard`, `180:## 5. The Settings colour well`, `218:## 6. The Accessibility grant, revocation and re-grant`, `258:## 7. macOS window tiling toggled by a person`, `292:## 8. A reboot, and a logout`, `326:## 9. A real ⌘Tab`, `359:## 10. An app that resizes itself after a restore`, `383:## 11. \`koko focus\` from a terminal that has the keyboard`.
  - `rg -c '^\*\*(Why by hand|Points here|Setup|Steps|Expected|Record|Last done):\*\*' docs/manual-checks.md`: `77`.
  - Every target from `rg -o '\]\(([^)#]+)' -r '$1' docs/manual-checks.md` passes `test -e "docs/<target>"`: 0 missing. Every `#anchor` matches a heading of its target file: 0 failures.
  - Each spec heading quoted in an **Expected** (29 distinct) gives one line with `rg -n -x -F '### <heading>' docs/spec/<file>`: 0 failures.
  - `rg -n -i 'smoke' docs/manual-checks.md`: no output (exit 1).
  - `rg -n 'manual-checks.md' docs/spec/README.md`: line 27 (after the `hand-checked` bullet) and line 72 ("Multiple displays at a glance").
  - `swift build --build-tests`: exit 0. `scripts/lint.sh`: exit 0. The full suite runs in deliver.
- 2026-11-24, deliver (branch issue/19-docs-manual-checks-md-holds-the-checks-that-need-hands): review round 1 CHANGES_REQUESTED, fixed (checks 7, 8, 9 and the cp/first-run rules); round 2 APPROVED with no findings, so this step changed no source. Full suite at d97527f: `swift test` 1129 tests in 80 suites passed; `bun test` 283 pass, 1 skip, 0 fail; `bun run typecheck` exit 0 (log `test-logs/real-e2e/19-deliver.log`).
