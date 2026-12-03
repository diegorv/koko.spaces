# Manual checks

The checks the AFK e2e suite cannot run, because each needs a person's hands, a cable, the lid, a reboot or a macOS dialog. Each check stands alone: read the rules below, then run any one check from its Setup to its Record.

Every check has the same parts. **Why by hand** says what the suite cannot do. **Points here** lists the release gate items, Issues and spec sections that send a person to the check. **Expected** is what koko does as built, in the spec's words, with a link to the spec section that says so. The **Last done** line identifies the recorded build and which steps it covered. Attach new runs to the active issue or release gate that requested them. The linked archived issues identify the original criteria and earlier results.

## Rules for every check

1. **Never close or quit Herdr or T3 Code.** Herdr holds the live Claude session. Either may be moved. Quit only apps the check launched, and close only windows the check opened. Check 8's logout and restart are the one exception, the owner's alone.
2. **No e2e run in progress and no pending e2e backup.** `~/Library/Application Support/koko-spaces-e2e/pending/` must not exist. If it does, run `cd e2e && bun run e2e:restore --dry-run`, read the plan, then `bun run e2e:restore`, before anything else.
3. **Back up first.** Copy the three files, not the folder: the folder holds koko's socket. Several checks write `settings.json` (a colour, a seat recorded by a drop or ⌃⌥⌘F-n).

   ```sh
   B="$TMPDIR/koko-manual-$(date +%Y%m%d-%H%M)"
   mkdir -p "$B"
   D="$HOME/Library/Application Support/dev.diegorv.koko-spaces"
   for f in state.json settings.json snapshot.json; do command cp -p "$D/$f" "$B/"; done
   defaults export dev.diegorv.koko-spaces "$B/defaults.plist"
   ```

4. **Restore at the end.** Quit koko from its menu (Quit asks macOS to restore parked windows before koko exits, see [Restoring parked windows on quit](spec/persistence-and-recovery.md#restoring-parked-windows-on-quit)), copy the three files back, check that `cmp` prints nothing for each, import the defaults and start koko. Then switch each display away and back, so the shown windows go back to their placements ([daily-workflow-gaps Issue 20](../.scratch/outdated/daily-workflow-gaps-20-the-open-hand-checks-of-daily-workflow-gaps.md) Notes).

   ```sh
   for f in state.json settings.json snapshot.json; do command cp -p "$B/$f" "$D/$f"; cmp "$B/$f" "$D/$f"; done
   defaults import dev.diegorv.koko-spaces "$B/defaults.plist"
   open /Applications/koko.spaces.app
   ```

5. **Keys go only where you mean them.** Before pressing any key, click the window it is for and see that it has the keyboard. On 2026-11-23 a stray ⌃⌥⌘F2 snapped the owner's Chrome.
6. **Arrangement A** unless a check says otherwise: the MacBook Air main, the AW2724HF above at (-242,-1080) ([MVP 03 scope](decisions/mvp-03-scope.md)). Arrangement B is the AW2724HF main at (0,0) with the MacBook below at (242,1080). Put the displays back in A at the end.
7. **Reading the desk.** `koko state` (schema 11) prints the displays with `frame` and `visibleFrame`, and every window's `key`, workspace and placement ([koko state](spec/koko-state.md)). A membership snapshot:

   ```sh
   koko state | jq -S '[.workspaces[] | {number, name, windows: [.windows[].key]}]' > "$B/<name>.json"
   ```

   Two snapshots are compared with `diff`. koko's log: `log show --last 10m --predicate 'subsystem == "dev.diegorv.koko-spaces" AND process == "KokoSpaces"'` (the `process` term leaves out the lines koko's tests write under the same subsystem); its events alone add `AND category == "events"` to the predicate.
8. **Results** go into the Comments of the Issue that points at the check, or into the release-gate record that does, with the date, the installed commit (`koko --version`), the arrangement and what was seen. When the **Record** section names an archived or closed issue, cite it as the original criterion from the active issue or release gate. Update the **Last done** line with the build and steps exercised.

## 1. Unplug and replug the AW2724HF

**Why by hand:** the cable has to come out of the Mac; no script can unplug a display.

**Points here:** [MVP 01 Release gate](../.scratch/archived/mvp-01-one-display/spec.md#release-gate) item 14; [daily-workflow-gaps Issue 21](../.scratch/outdated/daily-workflow-gaps-21-the-open-hand-checks-of-mvp-02-and-mvp-03.md) criteria 3 and 4, for [MVP 03 Issue 03](../.scratch/archived/mvp-03-multi-display/issues/03-every-display-shows-a-workspace.md) and [MVP 03 Issue 07](../.scratch/archived/mvp-03-multi-display/issues/07-display-changes-keep-each-displays-workspace.md); [MVP 03 Issue 17](../.scratch/outdated/mvp-03-multi-display-17-two-display-hand-check-and-spec.md) "Checks to run"; [Displays › Multiple displays](spec/displays.md#multiple-displays) and [Multiple displays at a glance](spec/README.md#multiple-displays-at-a-glance); [apps-come-back Issue 07](../.scratch/archived/apps-come-back/issues/07-a-workspace-with-waiting-places-is-kept.md), steps 17 to 20.

**Setup:** arrangement A. The AW2724HF shows a workspace with at least two zoned windows, and the MacBook shows a workspace with members.

**Steps:**

1. Take a membership snapshot `before`.
2. Run `koko state | jq '.displays' > "$B/displays-a.json"`.
3. Unplug the AW2724HF's cable.
4. Wait about 10 s.
5. Take a snapshot `unplugged`.
6. Run `koko state | jq '.displays' > "$B/displays-mb-alone.json"`.
7. Replug the cable.
8. Wait about 10 s.
9. Take a snapshot `replugged`.
10. Run `koko state | jq '.displays' > "$B/displays-replugged.json"` and note from it whether macOS came back in arrangement A or B.
11. If it came back in B, put the displays back in A.
12. Run `diff "$B/before.json" "$B/unplugged.json"`.
13. Run `diff "$B/before.json" "$B/replugged.json"`.
14. Count the `effect not carried out` lines in `log show --last 10m --predicate 'subsystem == "dev.diegorv.koko-spaces" AND process == "KokoSpaces"'`. `koko log --category effects` keeps them after the unified log drops them; count those with a time since step 1 (the times are UTC).
15. Switch the MacBook to an empty workspace.
16. Repeat steps 1 to 14, adding `-empty` to every file name (`before-empty.json`, `displays-a-empty.json` and so on), so the first run's files stay.
17. Switch the MacBook to a workspace whose only window belongs to an app with no other window on the desk (TextEdit with one document, for example), and quit that app with ⌘Q. The MacBook's workspace now has no members and one waiting place.
18. Note the MacBook's workspace (the menu's label). Within 10 minutes of the ⌘Q, take a snapshot `before-place`, unplug the AW2724HF's cable and wait about 10 s.
19. Take a snapshot `unplugged-place` and note which workspace the MacBook shows (the menu's label).
20. Replug the cable, wait about 10 s and take a snapshot `replugged-place`.

**Expected:** as built, from [Plugging in, unplugging, closing and opening the lid](spec/displays.md#plugging-in-unplugging-closing-and-opening-the-lid):

- On the unplug, the AW2724HF's workspace becomes its returning workspace and hides: its windows, which macOS has moved onto the MacBook, are parked at the MacBook's corner and keep their workspace. The MacBook keeps its own workspace while that one has members.
- On the replug, the AW2724HF gets its returning workspace back, with its windows restored on it at their zone frames, and the MacBook keeps its own.
- With the MacBook on an empty workspace, the MacBook takes the AW2724HF's workspace, as a switch would, until the replug gives it back.
- With the MacBook on a workspace whose only window quit with its app less than 10 minutes before (steps 17 to 20), the MacBook keeps that workspace and the AW2724HF's workspace hides: a workspace with a waiting place is not empty ([Every connected display shows a workspace](spec/displays.md#every-connected-display-shows-a-workspace)). On the replug the AW2724HF gets its workspace back.
- No membership changes across it: the three snapshots list the same window keys per workspace.
- At most one `effect not carried out` line per display change.

**Record:** Attach the display snapshots, arrangement on replug, membership diffs and failed-effect count to the issue or release gate that requested this run (rule 8). Include the MacBook’s workspace before and after unplugging in the waiting-place case. The archived MVP 03 tickets hold earlier evidence.

**Last done:** 2026-11-20, an unplug and replug with a window parked, on code before MVP 02 and MVP 03: no parked window showed, workspaces kept their windows, one `effect not carried out: AccessibilityError 0` per change ([MVP 02 scope, Checks on the real Mac](decisions/mvp-02-scope.md#checks-on-the-real-mac-2026-11-20)). On 2026-11-21, build f8e1447 logged a Calculator restore warning on both the first unplug and the first replug, with nothing visibly wrong. After the second cycle, TextEdit and Calculator were still parked and every workspace kept its windows. The zoned-window, empty-workspace and waiting-place cases above still need a recorded run. [MVP 02 Issue 03](../.scratch/archived/mvp-02-daily-polish/issues/03-a-failed-move-says-which-window-and-effect.md)

## 2. Close the lid while docked, then open it

**Why by hand:** someone has to close and open the MacBook's lid.

**Points here:** the same as check 1: [MVP 01 Release gate](../.scratch/archived/mvp-01-one-display/spec.md#release-gate) item 14; [daily-workflow-gaps Issue 21](../.scratch/outdated/daily-workflow-gaps-21-the-open-hand-checks-of-mvp-02-and-mvp-03.md) criteria 3 and 4, for [MVP 03 Issue 03](../.scratch/archived/mvp-03-multi-display/issues/03-every-display-shows-a-workspace.md) and [MVP 03 Issue 07](../.scratch/archived/mvp-03-multi-display/issues/07-display-changes-keep-each-displays-workspace.md); [MVP 03 Issue 17](../.scratch/outdated/mvp-03-multi-display-17-two-display-hand-check-and-spec.md) "Checks to run"; [Displays › Multiple displays](spec/displays.md#multiple-displays).

**Setup:** arrangement A, the MacBook on power. For the first run, the AW2724HF's workspace holds members; for the second, the AW2724HF shows an empty workspace and the MacBook's workspace holds members.

**Steps:**

1. Take a membership snapshot `before`.
2. Close the lid.
3. Wait about 10 s.
4. Take a snapshot `closed`.
5. Run `koko state | jq '.displays' > "$B/displays-lid-closed.json"`.
6. Open the lid.
7. Wait about 10 s.
8. Take a snapshot `open`.
9. Run `koko state | jq '.displays'` and note from it whether macOS came back in arrangement A or B.
10. Run `diff "$B/before.json" "$B/closed.json"`.
11. Run `diff "$B/before.json" "$B/open.json"`.
12. Set up the second run, then repeat steps 1 to 11, adding `-empty` to every file name, so the first run's files stay.

**Expected:** as built, from [Plugging in, unplugging, closing and opening the lid](spec/displays.md#plugging-in-unplugging-closing-and-opening-the-lid):

- With the AW2724HF's workspace holding members, the AW2724HF keeps it and the MacBook's workspace hides.
- With it empty, the MacBook's work shows on the AW2724HF.
- Opening the lid gives each display its own workspace back, with its windows restored on it.
- No membership changes: the snapshots list the same window keys per workspace.

**Record:** the lid-closed `displays` file, whether macOS reopened in A or B, and the four `diff` outputs from steps 10 and 11 (both setups), in the current issue or release gate (rule 8). If the Mac sleeps instead of staying on the AW2724HF, write that down and stop.

**Last done:** 2026-11-20, a lid close and open on code before MVP 02 and MVP 03: every workspace kept its windows, and zones snapped on the external display alone and on the built-in one ([MVP 02 scope, Checks on the real Mac](decisions/mvp-02-scope.md#checks-on-the-real-mac-2026-11-20)). On 2026-11-24, koko 0.5.0 in arrangement B (AW2724HF main) reported only the AW2724HF while the lid was closed; after the lid opened, the gate set arrangement A with displayplacer and `--display 1` followed the MacBook. The membership diffs for the two setups above still need a recorded run. [CLI release gate](../.scratch/archived/cli-evolution/work/release-gate.md)

## 3. Unplug during show all, and during a drag

**Why by hand:** it needs the cable out while the mouse button is held, or while show all lasts; neither the suite nor a script can pull the cable.

**Points here:** [D4 Manual checks](../.scratch/archived/real-e2e/work/design/D4-two-displays.md#manual-checks-not-afk-need-hands) item 5; [A display change while you drag](spec/displays.md#a-display-change-while-you-drag).

**Setup:** arrangement A. Each display shows a workspace with members, and at least one other workspace holds windows (so something is parked). For (b), the MacBook shows a workspace with at least one zone, and a second person is at the cable (or use the other hand).

**Steps:**

(a) During show all:

1. Take a membership snapshot `before`.
2. Press ⌃⌥⌘0.
3. Unplug the AW2724HF.
4. Wait about 10 s.
5. Read koko's menu bar label.
6. Replug the AW2724HF.
7. Wait about 10 s.
8. If the label still reads "All windows", record it before pressing ⌃⌥⌘0 to end Show All.
9. Take a snapshot `after`.
10. Run `diff "$B/before.json" "$B/after.json"`.

(b) During a drag:

1. Take a membership snapshot `before`.
2. Press the mouse button on a MacBook window's title bar and keep it down.
3. Have the AW2724HF unplugged (or replugged).
4. Keep holding about 3 s.
5. Drop the window on a MacBook zone.
6. Take a snapshot `after`.
7. Run `diff "$B/before.json" "$B/after.json"`.
8. Note the dropped window's workspace and zone in `koko state`.

**Expected:**

- (a) The display change ends show all, and windows are parked again on every display according to the workspace each display shows ([How show all ends](spec/switching-and-show-all.md#how-show-all-ends)). Show all changes no membership ([Show all](spec/switching-and-show-all.md#show-all)), and a display change keeps every window's workspace ([Plugging in, unplugging, closing and opening the lid](spec/displays.md#plugging-in-unplugging-closing-and-opening-the-lid)). Pressing ⌃⌥⌘0 a second time ends Show All ([What works differently during show all](spec/switching-and-show-all.md#what-works-differently-during-show-all) lists what else differs while it lasts).
- (b) koko takes the new displays at once, but the desk re-assert waits for the first observation with the button up: until then no window moves to another display's workspace, is re-parked or joins. The drop still follows the drop rule: a drop without ⇧ on a zone of the MacBook moves the window into the workspace shown there, in that zone ([A display change while you drag](spec/displays.md#a-display-change-while-you-drag)).

**Record:** the menu bar label after the unplug in (a), both `diff` outputs, and where the dropped window ended in (b), in the Comments of [MVP 03 Issue 07](../.scratch/archived/mvp-03-multi-display/issues/07-display-changes-keep-each-displays-workspace.md).

**Last done:** not recorded.

## 4. fn+⌃⌥⌘F1 on the MacBook's own keyboard

**Why by hand:** F1–F9 are media keys on this Mac (`com.apple.keyboard.fnState` unset), and a synthesized key skips the fn layer, so only a finger on the physical keyboard shows what macOS does.

**Points here:** [daily-workflow-gaps Issue 06](../.scratch/archived/daily-workflow-gaps/issues/06-a-hotkey-puts-the-focused-window-in-a-zone.md); [daily-workflow-gaps Issue 20](../.scratch/outdated/daily-workflow-gaps-20-the-open-hand-checks-of-daily-workflow-gaps.md) criterion 5; [D4 Manual checks](../.scratch/archived/real-e2e/work/design/D4-two-displays.md#manual-checks-not-afk-need-hands) item 6; [Putting the front window in a zone](spec/send-and-hotkeys.md#putting-the-front-window-in-a-zone).

**Setup:** arrangement A. A Halves workspace shown on the MacBook with a window of an app the check launched focused (click it first), and a Halves workspace shown on the AW2724HF with another such window.

**Steps:**

1. Click the MacBook window.
2. Press fn+⌃⌥⌘F1 on the MacBook's keyboard.
3. Note where the window went, and what else happened on screen.
4. Press ⌃⌥⌘F1 without fn.
5. Note what happened.
6. Click the AW2724HF window.
7. Repeat steps 2 to 5.

**Expected:** as built, from [Putting the front window in a zone](spec/send-and-hotkeys.md#putting-the-front-window-in-a-zone): ⌃⌥⌘F1, as koko receives it, puts the front window in zone 1 of the workspace shown on the focused display, restored to the zone's frame in that display's visible frame, and the focus border then outlines it.

**Record:** which of the two presses koko gets, and what macOS does with the other (brightness, a media key), in the Comments of daily-workflow-gaps Issue 06.

**Last done:** not recorded. On 2026-11-22 a synthesized key code 122 (what fn+F1 sends) reached koko; the physical press is still open (daily-workflow-gaps Issue 06's Comments).

## 5. The Settings colour well

**Why by hand:** the SwiftUI colour picker cannot be reached by Accessibility, so no script can pick a colour in it.

**Points here:** [daily-workflow-gaps Issue 21](../.scratch/outdated/daily-workflow-gaps-21-the-open-hand-checks-of-mvp-02-and-mvp-03.md) criterion 1, for [MVP 02 Issue 13](../.scratch/archived/mvp-02-daily-polish/issues/13-focus-border-and-bar-inset-in-settings.md); [Changing the border in the Settings window](spec/focus-border.md#changing-the-border-in-the-settings-window).

**Setup:** the focus border on (the owner's colour is #00AE75), and a zoned window focused, so the border shows. Note the width and the accordion padding (`jq '{focusBorderWidth, accordionPadding}' "$D/settings.json"`): step 18 puts them back.

**Steps:**

1. Open koko's menu › Settings… › Appearance.
2. In "Focus border", pick another colour with the "Color" well.
3. Look at the border.
4. Run `jq .focusBorderColor "$D/settings.json"`.
5. Quit koko from its menu.
6. Start koko.
7. Click the zoned window, and look at the border.
8. Open Settings… › Appearance, and read the colour in the well.
9. Type `0` in "Width (points)" and press Return.
10. Type `abc` in "Width (points)" and press Return.
11. Turn "Show focus border" off.
12. Turn "Show focus border" on.
13. Type `6` in "Width (points)" and press Return.
14. At the end of the Appearance page, click "Restore Defaults…". Read the alert, and click Cancel.
15. Run `jq '{focusBorderColor, focusBorderWidth, accordionPadding}' "$D/settings.json"`.
16. Click "Restore Defaults…" again, and click Restore Defaults in the alert.
17. Run `jq '{focusBorderColor, focusBorderWidth, accordionPadding, hotkeys}' "$D/settings.json"`.
18. Pick #00AE75 in the "Color" well, and type the width and the padding noted in Setup in "Width (points)" and "Accordion padding (points)", pressing Return after each.

**Expected:** as built, from [Changing the border in the Settings window](spec/focus-border.md#changing-the-border-in-the-settings-window), [Restore defaults](spec/menu-bar-and-login.md#restore-defaults):

- The border is restyled at once, with no relaunch, and `settings.json` holds the new colour.
- After the relaunch the border has the same colour.
- A width that is not finite and positive is refused and changes nothing.
- Turning the toggle off clears the colour, so no border; turning it on again gives back the colour it had when it was turned off.
- Restore Defaults… asks first, and its alert says the focus border width and the accordion padding go back to their defaults and the border colour and the hotkeys stay. After Cancel, step 15 reads the width 6 and the padding as it was.
- Confirming keeps the colour (on stays on) and sets the width to 3 and the accordion padding to 30; `hotkeys` reads as it did before.

**Record:** each step's result and the values read in steps 4, 15 and 17, in the Comments of MVP 02 Issue 13. Step 18 puts back the owner's #00AE75, width and padding, since Restore Defaults keeps the colour picked in step 2.

**Last done:** not recorded. The width, the toggle and the inset were checked on 2026-11-21; the colour well was never driven (MVP 02 Issue 13's Comments).

## 6. The Accessibility grant, revocation and re-grant

**Why by hand:** the Accessibility list in System Settings is a macOS dialog no script may change.

**Points here:** [MVP 01 Release gate](../.scratch/archived/mvp-01-one-display/spec.md#release-gate) items 1 and 17; [cli-evolution Release gate](../.scratch/archived/cli-evolution/spec.md#release-gate) item 6; [Launching without the permission](spec/permissions-and-setup.md#launching-without-the-permission); [The setup window opens at launch while untrusted](spec/permissions-and-setup.md#the-setup-window-opens-at-launch-while-untrusted).

**Setup:** koko running and trusted, with windows parked (at least one workspace hidden with members). Note which windows are parked.

**Steps:**

1. Quit koko from its menu.
2. In System Settings › Privacy & Security › Accessibility, turn koko.spaces off.
3. Start koko.
4. Run `koko ping`.
5. Open koko's menu.
6. Turn koko.spaces on.
7. Run `koko ping`.
8. Press ⌃⌥⌘ and the number of a hidden workspace that holds windows.
9. Turn koko.spaces off while koko runs.
10. Run `koko ping`.
11. Open koko's menu.
12. Turn koko.spaces on.
13. Run `koko ping`.
14. Press ⌃⌥⌘ and the number of another workspace.

End with the permission granted: quitting while it is revoked leaves the parked windows parked ([Quitting while the permission is revoked](spec/persistence-and-recovery.md#quitting-while-the-permission-is-revoked)).

**Expected:**

- Untrusted (steps 3–5): the setup window "koko.spaces setup" opens, the glyph is a warning, the menu's first row is "Accessibility Permission Needed", the workspace rows, New Workspace, the workspace section's Arrange on Screen… and Delete…, and Show All Windows are disabled, and `koko ping` shows `"trust":"untrusted"` ([Launching without the permission](spec/permissions-and-setup.md#launching-without-the-permission), [The setup window opens at launch while untrusted](spec/permissions-and-setup.md#the-setup-window-opens-at-launch-while-untrusted), [Without the Accessibility permission the glyph turns into a warning](spec/menu-bar-and-login.md#without-the-accessibility-permission-the-glyph-turns-into-a-warning), [Which items are enabled while not trusted](spec/menu-bar-and-login.md#which-items-are-enabled-while-not-trusted), [koko ping](spec/cli.md#koko-ping)).
- The grant (steps 6–8): with no restart, the setup window closes, the HUD tip "Drag a window to see zones. Hold ⇧ to place it freely." shows for about 2 s, the hotkeys work, and `koko ping` shows `"trust":"trusted"` ([Granting the permission while koko runs](spec/permissions-and-setup.md#granting-the-permission-while-koko-runs)).
- The revocation (steps 9–11): every window stays where it is and parked windows stay parked; the glyph is a warning again and the Accessibility row gets a second line, "Windows stay parked until the permission is granted again."; the setup window does not reopen by itself; `koko ping` shows `"trust":"revoked"` ([Revoking the permission while koko runs](spec/permissions-and-setup.md#revoking-the-permission-while-koko-runs)).
- The re-grant (steps 12–14): koko restarts every service and shows the HUD tip again, and the hotkeys work ([Granting the permission again after a revocation](spec/permissions-and-setup.md#granting-the-permission-again-after-a-revocation)).

Revoking parks nothing new, but parked windows stay out of sight until the re-grant.

**Record:** each step's result and the four `koko ping` lines, in the cli-evolution release-gate record (item 6) or the MVP release gate that runs it.

**Last done:** the MVP 01 release gate passed on 2026-11-19, items 1 and 17 included, with no notes per item ([MVP 01 ledger](https://github.com/diegorv/koko.spaces/blob/relay-ledger/.scratch/archived/mvp-01-one-display/ledger.md#L131), the "release gate passed" line). On 2026-11-24, koko 0.5.0 reported revoked trust, refused a switch, then reported trusted after the owner restored the grant. The fresh-install case without a prior grant remains open. [CLI release gate, item 6](../.scratch/archived/cli-evolution/work/release-gate.md)

## 7. macOS window tiling toggled by a person

**Why by hand:** the e2e harness turns tiling off by script (real-e2e spec, decision 10); this check is the person's own toggle in System Settings, which the suite leaves out ([real-e2e spec, Out of Scope](../.scratch/archived/real-e2e/spec.md#out-of-scope)).

**Points here:** [MVP 01 Release gate](../.scratch/archived/mvp-01-one-display/spec.md#release-gate) item 19; [Detecting macOS's own window tiling](spec/permissions-and-setup.md#detecting-macoss-own-window-tiling).

**Setup:** koko running and trusted, a workspace with zones shown on the MacBook. Record the three keys first (a missing key counts as on):

```sh
for k in EnableTilingByEdgeDrag EnableTopTilingByEdgeDrag EnableTilingOptionAccelerator; do echo "$k: $(defaults read com.apple.WindowManager "$k" 2>&1)"; done > "$B/tiling-before.txt"
```

**Steps:**

1. Turn tiling on in System Settings › Desktop & Dock.
2. Open koko's menu.
3. Choose the row "macOS Window Tiling Is On…".
4. Close the setup window.
5. Drag a window and drop it on a koko zone near a screen edge.
6. Turn tiling off in System Settings › Desktop & Dock.
7. Open koko's menu.
8. Drag a window and drop it on a koko zone near a screen edge.
9. Put each key back as `tiling-before.txt` recorded it (`defaults write com.apple.WindowManager <key> -bool <value>`, or `defaults delete com.apple.WindowManager <key>` for one that was missing).

**Expected:** as built, from [Detecting macOS's own window tiling](spec/permissions-and-setup.md#detecting-macoss-own-window-tiling), [What you are told when tiling is on](spec/permissions-and-setup.md#what-you-are-told-when-tiling-is-on), [The macOS tiling row](spec/menu-bar-and-login.md#the-macos-tiling-row):

- The row "macOS Window Tiling Is On…" appears the next time the menu opens, and opens the setup window, which shows the tiling section.
- Because step 1 turns tiling on while the menu is closed, the row may show cut short, as "macOS wind…tiling is on…": that is as built, not a new bug ([Permissions and setup, Not covered](spec/permissions-and-setup.md#not-covered); [MVP 01 Issue 29](../.scratch/archived/mvp-01-one-display/issues/29-menu-rows-added-on-open-are-not-cut-off.md), wontfix).
- While tiling is on, koko's zones and drags work as usual, and macOS's tiling may still grab the window.
- With tiling off, the row is gone the next time the menu opens, and the drop snaps into koko's zone ([Dropping on a zone snaps the window](spec/zones-drag-and-snap.md#dropping-on-a-zone-snaps-the-window)).

**Record:** whether the row appeared and went, what the setup window showed, and whether macOS grabbed the window in step 5, in the release-gate record of the release that runs it.

**Last done:** the MVP 01 release gate passed on 2026-11-19, item 19 included ([MVP 01 ledger](https://github.com/diegorv/koko.spaces/blob/relay-ledger/.scratch/archived/mvp-01-one-display/ledger.md#L131)); the row was then seen cut off ([MVP 01 Issue 29](../.scratch/archived/mvp-01-one-display/issues/29-menu-rows-added-on-open-are-not-cut-off.md), wontfix).

## 8. A reboot, and a logout

**Why by hand:** a restart ends the session that runs any script, and only the owner chooses when the Mac restarts.

**Points here:** [MVP 01 Release gate](../.scratch/archived/mvp-01-one-display/spec.md#release-gate) item 12; [apps-come-back Release gate](../.scratch/archived/apps-come-back/spec.md#release-gate) items 4 and 5; [After the Mac restarts](spec/persistence-and-recovery.md#after-the-mac-restarts); [Logging back in is like a restart for window membership](spec/persistence-and-recovery.md#logging-back-in-is-like-a-restart-for-window-membership).

**Setup:** the owner alone, at a time the owner chooses. For this check, use a backup directory that survives logout and restart. In rule 3, set `B=$(mktemp -d "$HOME/koko-manual.XXXXXXXX")`. The logout and the restart quit every app, Herdr and T3 Code included, so this check is the one exception to rule 1, and no agent runs it from a live session.

Start in normal view. If build mode is on, press the configured Arrange workspace hotkey (default ⌃⌥⌘M). If the new-workspace name prompt is open, that hotkey closes it and keeps the workspace. Close any remaining prompts, then run `koko show-all --off`. Before arranging the windows, select variant 1 in every workspace (including hidden ones) with `koko variant 1 --workspace id:<id>` for each workspace ID in `koko state`. A relaunch selects the first variant. Set up three Chrome windows: one in a zone of workspace 1, one in workspace 3, hidden, and one in workspace 5 on the built-in display; other workspaces hold windows of other apps, some of them parked.

Write down the folder `$B` names after rule 3's backup: `B` and `D` are shell variables and are gone after a logout, so after each login set `B` to that same folder and `D` as rule 3 does, before the next step. Window keys can change after the apps reopen. For each snapshot, substitute the requested name in the output filename. Compare the workspace shown on each display and each window’s app, title, workspace, placement, zone and visibility. Compare a window’s display only when shown. A window that fills a hidden workspace’s place can park on the display where it reopened. Take the after snapshots once the apps have finished restoring their windows. If the command fails, wait for koko to be ready and repeat that snapshot.

```sh
koko state | jq -eS '
if .source == "live" and .ready then . else error("koko is not live and ready") end |
{
  displays: ([.displays[] | {id, activeWorkspace}] | sort_by(.id)),
  workspaces: ([.workspaces[] | {
    id, number, name,
    windows: ([.windows[] | {bundleId, title, placement, zoneNumber, visibility}
      + (if .visibility == "shown" then {display} else {} end)] | sort),
    waiting: ([.waiting[] | {bundleId, title}] | sort),
    zones: [.zones[] | {number, x, y, width, height}]
  }] | sort_by(.id))
}' > "$B/<name>.json"
```

**Steps:**

1. Return to normal view as in Setup if you used build mode or show all to arrange the windows. Take a desk snapshot `before-logout`.
2. Look at each shown window and note its display and zone alongside the snapshot.
3. Log out.
4. Log back in, and set `B` and `D` again. Note whether koko or Chrome started first, and whether Chrome reopened its windows by itself.
5. Wait 60 s, then take a desk snapshot `after-logout`.
6. Look at each display's bottom corners for a window sitting at a park point.
7. Run `diff "$B/before-logout.json" "$B/after-logout.json"`.
8. Arrange the windows again as in Setup, return to normal view as in step 1, and take a desk snapshot `before-reboot`.
9. Restart the Mac.
10. Log in, and set `B` and `D` again. Note which started first, koko or Chrome.
11. Wait 60 s, then take a desk snapshot `after-reboot`.
12. Look at each display's bottom corners for a window sitting at a park point.
13. Run `diff "$B/before-reboot.json" "$B/after-reboot.json"`.
14. Compare the visible windows with step 2. The snapshot compares koko’s record of each workspace, zone and layout, and the display of each shown window. A window can still be physically elsewhere if macOS refused a move.

**Expected:** as built, from [Logging out, restarting or shutting down](spec/persistence-and-recovery.md#logging-out-restarting-or-shutting-down), [After the Mac restarts](spec/persistence-and-recovery.md#after-the-mac-restarts), [Logging back in is like a restart for window membership](spec/persistence-and-recovery.md#logging-back-in-is-like-a-restart-for-window-membership) and [An app that relaunches while koko runs fills its waiting places](spec/windows-come-and-go.md#an-app-that-relaunches-while-koko-runs-fills-its-waiting-places):

- At logout koko waits up to three seconds for the restores to finish. If an app hangs, logout can proceed with windows still parked. On the next launch koko uses the saved state for recovery. Record any window still at a park point after login.
- Workspaces, their numbers, names and zone layouts, and the active workspace are kept.
- With the default settings, a matching window that reopens during its app’s restore burst and within ten minutes of koko starting can fill its waiting place in either launch order. For the windows in this setup, expect Chrome's zoned window in its zone of workspace 1, its workspace 3 window parked, and its workspace 5 window on the built-in display. The HUD names the fills, for example `Chrome → Workspace 1, Chrome → Workspace 3 (hidden), Chrome → Workspace 5`: at koko's launch when the apps came first, or as each app's windows arrive when koko came first. A window the app did not reopen leaves a waiting place until it expires. Extra on-screen windows already present at koko’s launch join the workspace shown where they opened. At that first observation koko applies no app rules or seats. An extra window that arrives later follows the usual [new-window routing](spec/windows-come-and-go.md#a-window-you-open-joins-the-active-workspace-where-it-opened). Account for these differences in the `diff`.
- If Chrome’s profile picker fills a place, inspect the restored window again after the picker closes. Check 23 describes the give-back.

**Record:** the four snapshots, both `diff` outputs, which started first after each login, whether Chrome reopened its windows by itself and whether any window sat at a park point after each login, in the release-gate record of the release that runs it. Restoring `state.json` after a reboot gives the same result, because the file is from the earlier boot: restore only what the check changed.

**Last done:** the MVP 01 release gate passed on 2026-11-19, item 12 included (the logout and the reboot), with no notes per item ([MVP 01 ledger](https://github.com/diegorv/koko.spaces/blob/relay-ledger/.scratch/archived/mvp-01-one-display/ledger.md#L131)). The apps-come-back result (both start orders) is not recorded yet.

## 9. A real ⌘Tab

**Why by hand:** a synthesized ⌘Tab does not reach the app switcher, and the e2e suite uses `NSRunningApplication.activate` as its stand-in ([real-e2e spec](../.scratch/archived/real-e2e/spec.md), implementer decisions).

**Points here:** [MVP 01 Release gate](../.scratch/archived/mvp-01-one-display/spec.md#release-gate) item 6; [MVP 03 Issue 18](../.scratch/archived/mvp-03-multi-display/issues/18-cmd-tab-to-a-parked-window-with-the-other-display-focused.md); [D4 Manual checks](../.scratch/archived/real-e2e/work/design/D4-two-displays.md#manual-checks-not-afk-need-hands) item 7; [⌘-Tab to an app whose windows are all elsewhere: the desk follows](spec/switching-and-show-all.md#-tab-to-an-app-whose-windows-are-all-elsewhere-the-desk-follows); [Multiple displays at a glance](spec/README.md#multiple-displays-at-a-glance).

**Setup:** arrangement A, with apps the check launched: one with all its windows parked in a hidden workspace; one with its focused window shown on the MacBook; one with its focused window shown on the AW2724HF; one with its focused window parked while another of its windows is shown. Note the number of the workspace the AW2724HF shows. In a terminal that is not the Herdr session, run `log stream --level debug --predicate 'subsystem == "dev.diegorv.koko-spaces" AND category == "events" AND process == "KokoSpaces"'`.

**Steps:**

1. Click a window on the AW2724HF.
2. (a) ⌘Tab by hand to the app whose windows are all parked.
3. Note which display switched, to which workspace, and which window has focus.
4. Click a window on the AW2724HF, and press ⌃⌥⌘ and the number noted in Setup, so the AW2724HF shows its setup workspace again (step 9 needs that workspace's windows shown, not parked).
5. Click a window on the AW2724HF.
6. (b) ⌘Tab to the app whose focused window is shown on the MacBook.
7. Note whether anything moved.
8. Click a window on the AW2724HF that is not that app's.
9. (b) ⌘Tab to the app whose focused window is shown on the AW2724HF.
10. Note whether anything moved.
11. Click a window on the AW2724HF.
12. (c) ⌘Tab to the app whose focused window is parked while another of its windows is shown.
13. Note which window has focus and whether anything switched.

**Expected:**

- (a) The focused display switches to the workspace that owns the window, with every effect of a normal switch, and that window is focused ([⌘-Tab to an app whose windows are all elsewhere: the desk follows](spec/switching-and-show-all.md#-tab-to-an-app-whose-windows-are-all-elsewhere-the-desk-follows)).
- (b) Nothing moves; the window becomes its workspace's most recently focused member ([⌘-Tab, the Dock or a click on a window that is shown](spec/switching-and-show-all.md#-tab-the-dock-or-a-click-on-a-window-that-is-shown)).
- (c) koko focuses the shown window and switches nothing ([⌘-Tab to an app that also has a window here](spec/switching-and-show-all.md#-tab-to-an-app-that-also-has-a-window-here)).

**Record:** the events lines of each, in the Comments of MVP 03 Issue 18.

**Last done:** the MVP 01 release gate passed on 2026-11-19, item 6 included, on one display ([MVP 01 ledger](https://github.com/diegorv/koko.spaces/blob/relay-ledger/.scratch/archived/mvp-01-one-display/ledger.md#L131)). With two displays, not recorded: MVP 03 Issue 18's checks of 2026-11-22 activated the app by script, not with a real ⌘Tab.

## 10. An app that resizes itself after a restore

**Why by hand:** the e2e suite has no self-resizing test app ([real-e2e spec, Out of Scope](../.scratch/archived/real-e2e/spec.md#out-of-scope)), and the case comes from the owner's T3 Code alone. Optional.

**Points here:** [daily-workflow-gaps Issue 16](../.scratch/archived/daily-workflow-gaps/issues/16-koko-keeps-the-frame-an-app-settles-on-after-a-restore.md); [daily-workflow-gaps Issue 20](../.scratch/outdated/daily-workflow-gaps-20-the-open-hand-checks-of-daily-workflow-gaps.md) criterion 6; [A free window keeps the frame another app gives it](spec/zones-drag-and-snap.md#a-free-window-keeps-the-frame-another-app-gives-it).

**Setup:** arrangement A. The owner's T3 Code free on the AW2724HF, about 1712 pt wide. Never close it. Find its process name, read-only, with `osascript -e 'tell application "System Events" to get name of every process whose background only is false'`.

**Steps:**

1. Read its frame: `osascript -e 'tell application "System Events" to get {position, size} of window 1 of process "<T3 Code's process name>"'`.
2. Note the workspace T3 Code is in (n) from `koko state`.
3. Run `koko swap <n> --display '<MacBook key>'`.
4. Read the frame.
5. Run `koko swap <n> --display '<AW2724HF key>'`.
6. Read the frame.
7. Repeat steps 3 to 6 twice more.

**Expected:** as built, from [A free window keeps the frame another app gives it](spec/zones-drag-and-snap.md#a-free-window-keeps-the-frame-another-app-gives-it): when the first frame seen after a restore differs from the frame koko asked for (T3 Code, restored 1712 pt wide on the AW2724HF, widens itself to 1920 pt), its free placement takes that frame. So if T3 Code widens itself to 1920 after a restore, koko keeps 1920 through the round trips. The answer stays koko's own when the restore was mapped onto another display, so the leg on the MacBook, after the first swap, does not count. (Before ADR-0014 these steps pressed ⌃⌥⌘→ and ⌃⌥⌘←, which swapped; ⌃⌥⌘⇧→ now moves and hides instead.)

**Record:** each frame read, and whether T3 Code widened itself at all, in the Comments of daily-workflow-gaps Issue 16.

**Last done:** 2026-11-23, not reproduced: T3 Code did not widen itself to 1920 (daily-workflow-gaps Issue 16's Comments).

## 11. `koko focus` from a terminal that has the keyboard

**Why by hand:** whether macOS lets a terminal that has the keyboard give it to another app's window cannot be faked by a script, which is not a terminal a person types in.

**Points here:** [cli-evolution Release gate](../.scratch/archived/cli-evolution/spec.md#release-gate) item 8, for [cli-evolution Issue 14](../.scratch/archived/cli-evolution/issues/14-koko-focus-brings-a-window-forward-by-its-key.md); [koko focus](spec/cli.md#koko-focus).

**Setup:** arrangement A. A Terminal or iTerm2 window the check opened on the MacBook, never the Herdr session. A window shown on the AW2724HF that does not have the keyboard.

**Steps:**

1. Click the terminal window on the MacBook.
2. Run `koko state | jq '.workspaces[].windows[] | {key, app, title, display}'`, and find the key of the AW2724HF window.
3. Run `koko focus '<key>' --json`.
4. Note whether the window came forward and whether any workspace switched.
5. Type a few characters, and note which window gets them.
6. Check the log for a refused activation or a failed raise: `log show --last 2m --predicate 'subsystem == "dev.diegorv.koko-spaces" AND process == "KokoSpaces"'`, or later `koko log --category effects`, where a refused focus starts with `effect not carried out: focus of window <key> (<bundle id>)`.

**Expected:** as built, from [koko focus](spec/cli.md#koko-focus), [koko focus moves the keyboard on purpose](spec/cli.md#koko-focus-moves-the-keyboard-on-purpose): koko raises the window with that key and activates its app; the reply has `"focusOnly":true` and `"changed":false`. The keyboard leaves the terminal and goes to the window, and no switch, restore or park follows. macOS can refuse the activation, which is only logged.

**Record:** the reply, whether macOS refused the activation, and where the keyboard went, in the issue or release gate that requested the terminal check (rule 8).

**Last done:** On 2026-11-24, koko 0.5.0 brought GitHub Desktop on the AW2724HF to the front when an agent process ran the command. A run from the terminal that holds the keyboard remains open. [CLI release gate, item 8](../.scratch/archived/cli-evolution/work/release-gate.md)

## 12. Connected displays on the Displays page

**Why by hand:** the SwiftUI view has no unit test, and plugging a cable or closing the lid needs a person ([settings-profiles-ui spec, Testing](../.scratch/archived/settings-profiles-ui/spec.md#testing)).

**Points here:** [settings-profiles-ui Issue 01](../.scratch/archived/settings-profiles-ui/issues/01-connected-displays.md) criterion 4; [settings-ux-redesign Issue 06](../.scratch/archived/settings-ux-redesign/issues/06-one-displays-page-scoped-by-the-profile.md) (the drawing and the selected display); [Settings… opens the Settings window](spec/menu-bar-and-login.md#settings-opens-the-settings-window).

**Setup:** arrangement A. Note the active profile from `koko state | jq .arrangement.profile`, and the displays with `koko state | jq '.displays[] | {name, slot, isMain, uuid}'`.

**Steps:**

1. Open koko's menu › Settings… › Displays, and compare "Connected now" with the `koko state` output.
2. Click the AW2724HF in the drawing. Hover over its info button, click "Copy UUID", then run `pbpaste` in a terminal. Click the MacBook in the drawing.
3. With the window open, unplug the AW2724HF; then plug it back.
4. With the window open, close the lid; then open it.
5. With the window open, leave no profile active: `koko profile add check12 && koko profile use check12 && koko profile remove check12` (removing the active profile leaves none active). Click the AW2724HF. Then run `koko profile use <the profile noted in Setup>`.

**Expected:** as built, from [Settings… opens the Settings window](spec/menu-bar-and-login.md#settings-opens-the-settings-window):

- The drawing shows the AW2724HF above the MacBook, as System Settings › Displays places them, each box with its name (`Built-in`, the AW2724HF's slot, or its model when unnamed) and the workspace it shows. The MacBook, first in reading order, is selected.
- The AW2724HF's detail shows its model `AW2724HF`, an info button whose help text is the UUID, and "Copy UUID"; `pbpaste` prints that UUID. No row shows a UUID. The MacBook's detail reads `Built-in` with "The Mac's own panel is always Built-in, in every profile.", and has no name field and no UUID controls.
- After the unplug the AW2724HF's box goes away (the MacBook is selected), and it comes back after the replug, without reopening the window. With the lid closed the MacBook's box goes away, and it comes back when the lid opens.
- After step 5's remove the picker shows "None", the footer says "No active profile. Choose one in the Profile picker above.", the AW2724HF reads "Not named in this profile" with "Name This Display…" disabled; after the `use` the boxes show the noted profile's names again.

**Record:** what the drawing and the detail showed after each step, in the Comments of settings-ux-redesign Issue 06.

**Last done:** 2026-11-28, koko 0.1.1043-df4bf65, arrangement B, on the earlier Displays page. The drawing and the display detail changed with the redesign. [Original check](../.scratch/archived/settings-profiles-ui/issues/01-connected-displays.md)

## 13. The profile on the Displays page

**Why by hand:** the SwiftUI view has no unit test, and the displays choosing a profile needs a cable ([settings-profiles-ui spec, Testing](../.scratch/archived/settings-profiles-ui/spec.md#testing)).

**Points here:** [settings-profiles-ui Issue 02](../.scratch/archived/settings-profiles-ui/issues/02-profiles-page.md) criterion 6; [settings-ux-redesign Issue 06](../.scratch/archived/settings-ux-redesign/issues/06-one-displays-page-scoped-by-the-profile.md) (the Profiles page went into the Displays page); [Settings… opens the Settings window](spec/menu-bar-and-login.md#settings-opens-the-settings-window).

**Setup:** arrangement A, with an active profile whose slot rules match the AW2724HF. Note it and the profiles with `koko profile list`. No profile named `check13` exists.

**Steps:**

1. Open koko's menu › Settings… › Displays. Read the "Profile" picker, the line under it and the section's footer. Expand "Profiles (n)" and compare it with `koko profile list`.
2. Click "Add Profile…", type `check13` and click Add. Then click "Add Profile…" again, type `Check13` and click Add.
3. In the picker, choose `check13`, read the line under it, then run `koko profile list` in a terminal.
4. With the window open, run `koko profile use <the profile noted in Setup>` in a terminal.
5. Choose `check13` in the picker again. With the window open, unplug the AW2724HF; then plug it back.
6. On the `check13` row, click "Remove…", read the alert, and click Cancel.
7. Choose `check13` in the picker, click its "Remove…", and click Remove. Then run `koko profile use <the profile noted in Setup>`.

**Expected:** as built, from [Settings… opens the Settings window](spec/menu-bar-and-login.md#settings-opens-the-settings-window):

- The picker shows the active profile, with "Chosen by the connected displays: <the AW2724HF's name> is connected." under it, and the footer "Display names, saved arrangements and preferred displays on this page belong to profile <name>.". "Profiles (n)" is collapsed; expanded, it lists one row per profile in `koko profile list`'s order with its number of named displays, then "Add Profile…".
- After step 2 a `check13` row with "No named displays" is last; the second add changes nothing and "a profile named Check13 exists" shows in red under "Add Profile…".
- After step 3 the line reads "Kept from before: no connected display chooses another profile.", the footer names `check13`, and `koko profile list` marks `check13` active.
- After step 4 the picker shows the noted profile without reopening the window.
- After step 5's replug the picker shows the noted profile again, chosen by the displays.
- Step 6's alert reads "Remove the profile check13?" and "Its slot rules, its workspaces' preferred slots and its saved arrangements are removed. If it is the active profile, none is active afterwards."; Cancel keeps the row.
- After step 7's Remove the row goes away and the picker shows "None"; after the `use` it shows the noted profile.

**Record:** what the picker, the line, the footer and the rows showed after each step, in the Comments of settings-ux-redesign Issue 06.

**Last done:** 2026-11-28, koko 0.1.1043-df4bf65, arrangement B, on the former Profiles page. The full sequence on the combined Displays page still needs a recorded run. [Original check](../.scratch/archived/settings-profiles-ui/issues/02-profiles-page.md)

## 14. Naming displays on the Displays page

**Why by hand:** the SwiftUI view and its dialog have no unit test, and the page changing on screen needs a person to look ([settings-profiles-ui spec, Testing](../.scratch/archived/settings-profiles-ui/spec.md#testing)).

**Points here:** [settings-profiles-ui Issue 03](../.scratch/archived/settings-profiles-ui/issues/03-slot-rules-editing.md) criterion 6; [settings-ux-redesign Issue 06](../.scratch/archived/settings-ux-redesign/issues/06-one-displays-page-scoped-by-the-profile.md) criterion 5 (renaming a display on the page); [Settings… opens the Settings window](spec/menu-bar-and-login.md#settings-opens-the-settings-window).

**Setup:** arrangement A, on power. Note the active profile with `koko profile list`. No profile named `check14` exists. The desk has at least one window.

**Steps:**

1. Run `koko profile add check14 && koko profile use check14`. Open koko's menu › Settings… › Displays and click the AW2724HF in the drawing.
2. Click "Name This Display…", read the dialog, and click Cancel.
3. Click "Name This Display…" again, type `Alienware` in Slot, leave the match as it is, and click Add. Then run `koko display-rule list check14`.
4. Click "Save Current Arrangement".
5. In the name field, replace `Alienware` with `Mesa` and press Return. Then run `koko state | jq '.displays[] | {name, slot}'` and `koko arrangement list`.
6. Clear the name field and press Return.
7. Click "Remove Name…", read the alert, and click Cancel. Click it again and click Remove.
8. Leave no profile active: `koko profile remove check14`. Hover over the AW2724HF's "Name This Display…" button. Then run `koko profile use <the profile noted in Setup>`.

**Expected:** as built, from [Settings… opens the Settings window](spec/menu-bar-and-login.md#settings-opens-the-settings-window):

- After step 1 the AW2724HF's detail reads "Not named in this profile" with "Name This Display…", its model `AW2724HF`, the info button and "Copy UUID"; the MacBook's detail has no name control.
- Step 2's dialog is "New Slot Rule" with Slot `externo 01`, "Match by" on "Name contains" and `AW2724HF` in the match field; Cancel adds nothing.
- After step 3, without reopening the window, the AW2724HF's box and its name field read `Alienware`; `koko display-rule list check14` lists `Alienware` matching name text `AW2724HF`. No window moves.
- After step 4 the section reads "Saved arrangement for Built-in + Alienware" with a row per display.
- After step 5 the box, the field and the section's header read `Mesa` (`Built-in + Mesa`), with the same workspaces in its rows; `koko state` gives the AW2724HF the slot `Mesa`, and `koko arrangement list` lists the saved arrangement under `Mesa,built-in`. No window moves.
- In step 6 the empty name is refused: the text `koko display-rule rename` prints for it shows in red under the field, and the box still reads `Mesa`.
- Step 7's alert reads "Remove the slot rule Mesa?" and "A display it matches becomes unclassified until another rule names it. Workspaces that prefer Mesa keep that preference."; Cancel keeps the name. After Remove the AW2724HF reads "Not named in this profile" with "Name This Display…" again.
- In step 8 the button is disabled, with "No active profile. Choose one in the Profile picker above." as its help text.

**Record:** what the dialog, the drawing, the field and the help texts showed after each step, in the Comments of settings-ux-redesign Issue 06.

**Last done:** 2026-11-28, koko 0.1.1043-df4bf65, arrangement B, on the earlier page. On 2026-11-30, build 0.1.584-46243e8, the renamed slot appeared in `koko rules`, five preferred displays and two saved arrangements followed it, and restoring the name restored the settings. That run covered the rename portion of the current check. [Displays page check](../.scratch/archived/settings-ux-redesign/issues/06-one-displays-page-scoped-by-the-profile.md)

## 15. Preferred slots in the Settings window

**Why by hand:** the SwiftUI view has no unit test, and the picker following a change made elsewhere needs a person to look ([settings-profiles-ui spec, Testing](../.scratch/archived/settings-profiles-ui/spec.md#testing)).

**Points here:** [settings-profiles-ui Issue 04](../.scratch/archived/settings-profiles-ui/issues/04-preferred-slot-picker.md) criterion 4; [settings-ux-redesign Issue 05](../.scratch/archived/settings-ux-redesign/issues/05-the-workspaces-page-takes-over-the-apps-page.md) (the picker moved to the Workspaces page); [Settings… opens the Settings window](spec/menu-bar-and-login.md#settings-opens-the-settings-window). Until settings-ux-redesign Issue 05 the pickers were rows of the Displays page, with a saved-arrangement line above them ([menu-settings-usability Issue 09](../.scratch/archived/menu-settings-usability/issues/09-displays-page-names-the-saved-arrangement.md)) and a row for a number no workspace had ([menu-settings-usability Issue 07](../.scratch/archived/menu-settings-usability/issues/07-displays-page-lists-only-numbers-that-apply.md)); both went with them.

**Setup:** arrangement A, with an active profile whose slot rules give the AW2724HF a slot. Note the profile with `koko profile list`, and the preferences and slots with `koko rules`. Workspace 2 exists (`koko state`). No workspace is named `scratch15`. No profile named `check15` exists.

**Steps:**

1. Open koko's menu › Settings… › Workspaces. Pick each box in turn and compare its "Preferred display" with `koko rules`. Then open Displays to confirm it has no per-workspace preferred-display pickers, only the "Preferred displays" row whose Show Workspaces button leads back, and return to Workspaces.
2. Pick workspace 2's box, open its "Preferred display" picker and read its choices; choose `Built-in`. Then run `koko rules`.
3. With the window open, run `koko prefer 2 --clear` in a terminal.
4. With the window open, run `koko new --name scratch15 --display focused --json` and note the number N in `acted.workspace.number`. Pick the scratch15 box and choose `Built-in`. Delete scratch15 with its "Delete Workspace…" button on the page, then run `koko rules`.
5. Run `koko profile add check15 && koko profile use check15`, pick workspace 2's box and open its picker.
6. Leave no profile active: `koko profile remove check15`. Hover over the picker. Then run `koko profile use <the profile noted in Setup>`, and put workspace 2's noted preference back with `koko prefer 2 <slot>` (or `--clear` if it had none).

**Expected:** as built, from [Settings… opens the Settings window](spec/menu-bar-and-login.md#settings-opens-the-settings-window):

- In step 1 each numbered workspace's picker shows the slot `koko rules` lists for its number, else "None", with "Used when no saved arrangement decides what a display shows." under its title; an unnumbered workspace has no picker. The Displays page has no per-workspace preferred-display pickers, only a "Preferred displays" row with a Show Workspaces button.
- In step 2 the choices are "None", `Built-in`, the profile's rule slots, then any connected display's slot not already listed; after choosing, the picker shows `Built-in` and `koko rules` lists `built-in` for workspace 2. No window moves.
- After step 3 the picker shows "None" without reopening the window.
- In step 4, without reopening the window: after `koko new` a scratch15 box appears among the others in number order; after choosing, its picker shows `Built-in`. After the delete its box is gone, and `koko rules` lists no preference for N.
- In step 5 the picker shows "None", and its choices are "None" and `Built-in` only (the AW2724HF is `unclassified` in `check15`).
- In step 6 the picker is disabled and its help text reads "No active profile. Choose one on the Displays page to set a preferred display."; after the `use` it shows the noted profile's preference again.

**Record:** what the picker, its choices and its help text showed after each step, in the Comments of settings-ux-redesign Issue 05.

**Last done:** 2026-11-28, koko 0.1.1043-df4bf65, arrangement B, on the Displays page's rows (see settings-profiles-ui Issue 04's Comments); not run on the Workspaces page yet.

## 16. Saved arrangements on the Displays page

**Why by hand:** the SwiftUI view and its alerts have no unit test, and the combination following the lid and a cable, and Apply moving windows, need a person to look ([settings-profiles-ui spec, Testing](../.scratch/archived/settings-profiles-ui/spec.md#testing)).

**Points here:** [settings-profiles-ui Issue 05](../.scratch/archived/settings-profiles-ui/issues/05-saved-arrangements.md) criterion 7; [arrangement-details-ui Issue 01](../.scratch/archived/arrangement-details-ui/issues/01-saved-arrangement-shows-workspaces.md) (what each row lists); [arrangement-details-ui Issue 02](../.scratch/archived/arrangement-details-ui/issues/02-saved-arrangement-time-and-layouts.md) (the save time, `koko arrangement show`); [menu-settings-usability Issue 05](../.scratch/archived/menu-settings-usability/issues/05-the-connected-arrangement-is-listed-once.md) (the connected combination listed once); [settings-ux-redesign Issue 06](../.scratch/archived/settings-ux-redesign/issues/06-one-displays-page-scoped-by-the-profile.md) (the section and the other saved arrangements on the Displays page); [Settings… opens the Settings window](spec/menu-bar-and-login.md#settings-opens-the-settings-window).

**Setup:** arrangement A, on power, with an external keyboard and mouse so the MacBook can run with its lid closed. Note the active profile with `koko profile list`, and the app rules with `koko rules`: every save in this check updates the rules of the apps on the desk. No profile named `check16` exists. At least two workspaces exist (`koko state`).

**Steps:**

1. Run `koko profile add check16 && koko display-rule add check16 "externo 01" --name AW2724HF && koko profile use check16`. Open koko's menu › Settings… › Displays and scroll to "Saved arrangement for …".
2. Click "Save Current Arrangement". Then run `koko arrangement list`.
3. Click "Replace…", read the alert, and click Cancel.
4. Wait a minute. Move a window of the AW2724HF's workspace to another of its zones (⌃⌥⌘F and the zone's number), note the time, then choose koko's menu › Profile check16 · … › Replace Saved Arrangement. Read the section's footer, then run `koko arrangement show`.
5. Switch the AW2724HF to another workspace (focus it, then ⌃⌥⌘ and that workspace's digit). Click "Apply".
6. With the window open, close the lid, so the AW2724HF is the only display. Read the section and expand "Other saved arrangements", then click "Save Current Arrangement".
7. Open the lid. Read the section and "Other saved arrangements".
8. Run `koko arrangement list` and note what the `externo 01` entry's `shown` holds. Switch the AW2724HF to a workspace other than that one. Click "Replace…" so its alert opens for `Built-in + externo 01`, then, with the alert open, close the lid and click Replace. Open the lid, and run `koko arrangement list` again and `koko log --last 10`.
9. Click "Remove…", read the alert, and click Cancel. Click "Remove…" again and click Remove. In "Other saved arrangements", on the `externo 01` row, click "Remove…" and click Remove.
10. Click "Save Current Arrangement", then run `koko profile remove check16` and `koko arrangement list`. Read the section, then run `koko profile use <the profile noted in Setup>`. Restore the app rules: `koko rule-set <bundle-id> <workspace>` (with `--switch` where noted) for each rule noted in Setup, and `koko rule-remove <bundle-id>` for each rule `koko rules` lists that was not noted.

**Expected:** as built, from [Settings… opens the Settings window](spec/menu-bar-and-login.md#settings-opens-the-settings-window):

- After step 1 the section is headed "Saved arrangement for Built-in + externo 01" and says "Nothing saved for these displays yet.", with only "Save Current Arrangement" in its footer; "Other saved arrangements (0)" is collapsed.
- After step 2 the section lists `Built-in` then `externo 01`, each with the workspace it shows, titled by number and name (`2 · Web`, or `Workspace 2`), and its footer reads "Saved <date and time>. koko also saves it when it quits." with "Apply", "Replace…" and "Remove…"; `koko arrangement list` lists it for `check16`, with those workspaces' ids in its `shown` and that time in UTC in its `savedAt`. "Other saved arrangements" stays at 0. No window moves.
- Step 3's alert reads "Replace the saved arrangement of Built-in + externo 01?" and "The desk as it is now replaces what profile check16 saved for this combination, and the rules of the apps on the desk are updated."; Cancel saves nothing.
- After step 4 the HUD says, on two lines, "Saved the arrangement of Built-in + externo 01 in profile check16" and "App rules: <n> from the desk", and the footer's `Saved …` shows the time noted, not step 2's; `koko arrangement show` gives that time in UTC as `savedAt`, and in the AW2724HF's workspace the moved window's `zoneNumber` is the zone it was moved to, with `slot` `externo 01`.
- After step 5's Apply the AW2724HF shows the workspace it showed at step 2 again, its windows where step 4 saved them, as `koko arrangement apply` does.
- In step 6, without reopening the window, the section is headed "Saved arrangement for externo 01" and says "Nothing saved for these displays yet.", and "Other saved arrangements (1)" lists `Built-in + externo 01` with what step 4 saved and "Remove…", without an Apply; after the save the section lists only `externo 01` with the workspace the AW2724HF shows; the other saved arrangement still lists what step 4 saved.
- After step 7 the section is headed `Built-in + externo 01` again with step 4's rows; "Other saved arrangements (1)" lists only `externo 01`, with what step 6 saved.
- In step 8 Replace saves nothing, since the combination is no longer the one the alert named: `koko log` has no `saveArrangement` line after the `observed … displays changed` line of the lid closing, and the second `koko arrangement list` shows both entries as the first did. If the alert closes by itself when the lid closes, note it; nothing is saved then either.
- Step 9's alert reads "Remove the saved arrangement of Built-in + externo 01?" and "Profile check16 forgets the workspace each display showed and every workspace's layout for this combination. No window moves."; Cancel keeps it, Remove makes the section say "Nothing saved for these displays yet." without `Built-in + externo 01` appearing under "Other saved arrangements", and the `externo 01` row's "Remove…" asks the same for `externo 01` and removes it.
- In step 10 `koko arrangement list` lists nothing for `check16`; the picker shows "None", the section's button is disabled with "No active profile. Choose one in the Profile picker above." as its help text, and "Other saved arrangements (0)"; after the `use` it shows the noted profile's combination, and after the restore `koko rules` lists the rules noted in Setup.

**Record:** what the section, the alerts and the other saved arrangements showed after each step, with the lid open and closed, in the Comments of settings-ux-redesign Issue 06.

**Last done:** 2026-11-28, koko 0.1.1043-df4bf65, arrangement B, on the former Profiles page. The run covered Save, Apply, Replace, Remove and a lid change while the Replace alert was open. The timestamp, `arrangement show` zone detail and complete sequence on the redesigned Displays page still need a recorded run. [Profiles page check](../.scratch/archived/settings-profiles-ui/issues/05-saved-arrangements.md) · [Timestamp and layout criterion](../.scratch/archived/arrangement-details-ui/issues/02-saved-arrangement-time-and-layouts.md)

## 17. The workspace section and the profile submenu in the status menu

**Why by hand:** the SwiftUI menu has no unit test, and whether the section header draws, whether the rows fit, the HUD over the desk, the menu following the focus and the lid, and Display Settings… opening the window on its page need a person to look ([settings-profiles-ui spec, Testing](../.scratch/archived/settings-profiles-ui/spec.md#testing); [settings-ux-redesign spec](../.scratch/archived/settings-ux-redesign/spec.md)).

**Points here:** [settings-profiles-ui Issue 06](../.scratch/archived/settings-profiles-ui/issues/06-status-menu.md) criterion 3; [settings-ux-redesign Issue 07](../.scratch/archived/settings-ux-redesign/issues/07-the-status-menu-says-where-each-workspace-is.md) (the header draws and the rows fit); [The menu lists the workspaces by number, unnumbered ones last](spec/menu-bar-and-login.md#the-menu-lists-the-workspaces-by-number-unnumbered-ones-last); [The action items, in order](spec/menu-bar-and-login.md#the-action-items-in-order).

**Setup:** arrangement A, on power, with an external keyboard and mouse so the MacBook can run with its lid closed. Note the active profile with `koko profile list`, the app rules with `koko rules` (every save in this check updates the rules of the apps on the desk), and the workspace the AW2724HF shows and its name. No profile named `check17` exists. The desk has at least one window, and at least one workspace is hidden and empty (`koko new --name check17-empty --display focused`, then switch back).

**Steps:**

1. Run `koko profile add check17 && koko display-rule add check17 "externo 01" --name AW2724HF && koko profile use check17`. Click in the MacBook's menu bar to open koko's menu and read it top to bottom. Hover over the "Profile check17 · …" row and read its submenu.
2. Rename the AW2724HF's workspace to a long name: `koko rename <the AW2724HF's workspace> "A rather long workspace name here"`. Open the menu from the AW2724HF's menu bar and read its row and the section; then `agent-desktop snapshot --surface menu-bar-extras` if you want the text.
3. In the submenu, click "Save Arrangement". Then run `koko arrangement list`, and open the submenu again.
4. Click "Replace Saved Arrangement". Swap the two displays' workspaces (`koko swap <the MacBook's workspace> --display <the AW2724HF's key>`), then click the submenu's "Apply Saved Arrangement".
5. With the lid closed, so the AW2724HF is the only display, open the menu. Open the lid.
6. Click the submenu's "Display Settings…". Close the Settings window.
7. Run `koko profile remove check17` and open the menu. Then run `koko profile use <the profile noted in Setup>`, rename the AW2724HF's workspace back, delete `check17-empty` with its "Delete Workspace…" button on the Settings window's Workspaces page, and restore the app rules: `koko rule-set <bundle-id> <workspace>` (with `--switch` where noted) for each rule noted in Setup, and `koko rule-remove <bundle-id>` for each rule `koko rules` lists that was not noted.

**Expected:** as built, from [The action items, in order](spec/menu-bar-and-login.md#the-action-items-in-order):

- After step 1: the workspace rows in number order, each shown one checked and ending with four spaces and its display ("… · 1 window    on Built-in", "… · 2 windows    on externo 01"), the hidden empty one reading "check17-empty · empty" with no display; then New Workspace; then a greyed header "<the MacBook's workspace> · on Built-in" with Arrange on Screen… (⌃⌥⌘M), Rename… and Delete… under it; then Show All Windows; then "Profile check17 · Built-in + externo 01" with a submenu: a greyed "No saved arrangement for these displays", an enabled "Save Arrangement", a greyed "Apply Saved Arrangement", and "Display Settings…". No "Delete Workspace" submenu, no "Profiles…".
- In step 2 the header names the AW2724HF's workspace, "A rather long workspace name here · on externo 01", and its row shows the long name, the count and "    on externo 01" whole, with the ⌃⌥⌘ shortcut still beside it, not cut off.
- In step 3 the HUD shows, on two lines, "Saved the arrangement of Built-in + externo 01 in profile check17" and "App rules: <n> from the desk", and no window moves; `koko arrangement list` lists it for `check17`, and the submenu now reads "Saved <date and time>", "Replace Saved Arrangement" and an enabled "Apply Saved Arrangement".
- Step 4's Replace asks nothing: the HUD shows the same two lines, and no window moves. After the swap, Apply puts each display's workspace back, with no HUD line.
- In step 5 the submenu reads "Profile check17 · externo 01", with "No saved arrangement for these displays" and "Save Arrangement", since that combination has none; the section names the AW2724HF's workspace "· on externo 01".
- Step 6 opens the Settings window on its Displays page, whatever page it showed last.
- In step 7 the submenu is gone: a single "Display Settings…" row follows Show All Windows; after the `use` the submenu names the noted profile, and after the restore `koko rules` lists the rules noted in Setup.

**Record:** what the rows, the section, the submenu and the HUD showed after each step, with the lid open and closed, in the Comments of settings-ux-redesign Issue 07.

**Last done:** never in this form; the earlier form (a profile line, Save Arrangement and Profiles…) on 2026-11-28, koko 0.1.1043-df4bf65, arrangement B (see settings-profiles-ui Issue 06's Comments).

## 18. A save writes the app rules, and a reopened app follows them

**Why by hand:** the E2E catalogue's app rule scenario (presets-03) has no scenario file yet, and the HUD, the Workspaces page's rules and a real app opening a window need a person to look ([arrangement-app-rules spec, Testing](../.scratch/archived/arrangement-app-rules/spec.md#testing)).

**Points here:** [arrangement-app-rules Issue 01](../.scratch/archived/arrangement-app-rules/issues/01-saving-an-arrangement-writes-the-app-rules.md) (the hand step); [settings-ux-redesign Issue 02](../.scratch/archived/settings-ux-redesign/issues/02-a-save-keeps-the-rules-of-apps-not-on-the-desk.md) (a closed app's rule kept, a moved app's rule following it); [menu-settings-usability Issue 01](../.scratch/archived/menu-settings-usability/issues/01-removing-an-app-rule-or-a-slot-rule-asks-first.md) (the remove step, now on the Workspaces page); [A ruled app's new window opens in its workspace](spec/windows-come-and-go.md#a-ruled-apps-new-window-opens-in-its-workspace); [koko arrangement](spec/cli.md#koko-arrangement).

**Setup:** arrangement A, with a profile active (`koko profile list`). Note the app rules with `koko rules`: the saves in this check update the rules of the apps on the desk. If `koko rules` lists Spotify with `switch`, run `koko rule-set com.spotify.client 5` without `--switch` first (step 7 restores it): a save keeps an updated rule's `switch`. Workspaces 4 and 5 exist. Spotify is running with its one window alone in workspace 5 (`koko send 5 --window <key>`), and workspace 5 is hidden. Chrome has windows in two workspaces. Slack is not running; run `koko rule-set com.tinyspeck.slackmacgap 3 --switch`.

**Steps:**

1. Choose koko's menu › the Profile submenu › Replace Saved Arrangement (Save Arrangement when the combination has none) and read the HUD.
2. Run `koko rules`. Open koko's menu › Settings… › Workspaces, and pick the boxes of workspaces 5, 3 and the one Chrome's rule names, if any.
3. Quit Spotify. Keep workspace 5 hidden, then open Spotify.
4. Press ⌃⌥⌘5.
5. Send Spotify's window to workspace 4 (`koko send 4 --window <key>`), choose koko's menu › the Profile submenu › Replace Saved Arrangement, and run `koko rules`.
6. On the Workspaces page, pick workspace 4's box; on its Spotify rule, click the remove button, read the alert, and click Cancel. Click the remove button again and click Remove.
7. Restore the app rules: `koko rule-set <bundle-id> <workspace>` (with `--switch` where noted) for each rule noted in Setup, and `koko rule-remove <bundle-id>` for each rule `koko rules` lists that was not noted.

**Expected:** as built, from [koko arrangement](spec/cli.md#koko-arrangement) and [A ruled app's new window opens in its workspace](spec/windows-come-and-go.md#a-ruled-apps-new-window-opens-in-its-workspace):

- In step 1 the HUD shows, on two lines, "Saved the arrangement of <combination> in profile <profile>" and "App rules: <n> from the desk".
- In step 2 `koko rules` still lists Slack with workspace 3 and `switch`, though Slack is not running, and lists Spotify with workspace 5. Under "New windows of these apps open here", workspace 5 lists Spotify with "Switch to it" off, workspace 3 lists Slack (its name, else `com.tinyspeck.slackmacgap`) with the switch on, and Chrome is listed only when one was noted in Setup, under the noted workspace.
- In step 3 the HUD says "Spotify → <workspace 5 name> (hidden)": Spotify's window fills the waiting place it left in workspace 5 ([An app that relaunches while koko runs fills its waiting places](spec/windows-come-and-go.md#an-app-that-relaunches-while-koko-runs-fills-its-waiting-places)). No display switches and no Spotify window is visible. The rule's "Spotify opened in <workspace 5 name> (hidden)" line shows only for a reopen more than 10 min after the quit, once the place expired.
- In step 4 the display shows workspace 5 with the Spotify window.
- In step 5 `koko rules` lists Spotify with workspace 4, in the place it had in step 2, and Slack still with workspace 3 and `switch`.
- Step 6's alert reads "Remove the rule for Spotify?" and "Its new windows open where they appear. Windows already open stay where they are."; Cancel keeps the rule and `koko rules` still lists Spotify. After Remove workspace 4 no longer lists Spotify and `koko rules` no longer lists it.
- After step 7 `koko rules` lists the rules noted in Setup.

**Record:** the HUD lines, the Workspaces page's rules and where Spotify's window went, in the Comments of arrangement-app-rules Issue 01; what `koko rules` listed after steps 2 and 5, in the Comments of settings-ux-redesign Issue 02; the alert and the rows after Cancel and Remove, in the Comments of menu-settings-usability Issue 01.

**Last done:** not recorded.

## 19. The Debug submenu only while ⌥ is held

**Why by hand:** the SwiftUI menu has no unit test. The tests post menu-tracking notifications only, so they cannot show that AppKit opens a real menu with Debug, or that a probe chosen from it still runs: the menu closes, and koko hides Debug again, before AppKit sends the chosen item's action ([Peter Ammon, Apple, cocoa-dev](https://markmail.org/message/lyrehputclpweh6m)).

**Points here:** [menu-settings-usability Issue 03](../.scratch/archived/menu-settings-usability/issues/03-the-debug-submenu-shows-only-with-option.md) criterion 3; [Debug submenu: tracked windows](spec/menu-bar-and-login.md#debug-submenu-tracked-windows).

**Setup:** arrangement A, koko trusted, the desk has at least one tracked window.

**Steps:**

1. Click koko's menu bar item without any key held, and read the menu's last rows. Close the menu.
2. Hold ⌥ and click koko's menu bar item. Let ⌥ go and open the Debug submenu.
3. In it, choose "Move the front window" and read the HUD.
4. Open the menu again by a plain click.

**Expected:** as built, from [Debug submenu: tracked windows](spec/menu-bar-and-login.md#debug-submenu-tracked-windows) and [Debug submenu: platform probes](spec/menu-bar-and-login.md#debug-submenu-platform-probes):

- In step 1 the menu ends with "Settings…" and "Quit koko.spaces", with no Debug.
- In step 2 a separator and "Debug" sit between "Settings…" and "Quit koko.spaces"; the submenu lists the tracked windows and the three probes, enabled.
- In step 3 the front window moves 20 pt right and back, and the HUD shows "Moved window n by 20 pt and back" (or "No tracked window in front"). If nothing happens at all, the probe's action was lost when Debug was hidden: record that, since the reset of ⌥ then has to wait for the action.
- In step 4 there is no Debug again.

**Record:** the last rows after steps 1, 2 and 4, and the HUD after step 3, in the Comments of menu-settings-usability Issue 03.

**Last done:** not recorded.

## 20. Quitting koko saves the arrangement the lid brings back

**Why by hand:** the lid has to be closed and opened, and koko quit and started again as an app; the tests stop at the `state.json` the quit writes ([arrangement-autosave spec, Testing](../.scratch/archived/arrangement-autosave/spec.md#testing)).

**Points here:** [arrangement-autosave Issue 01](../.scratch/archived/arrangement-autosave/issues/01-save-arrangement-on-quit.md) (the hand step); [A saved arrangement per profile and monitor combination](spec/displays.md#a-saved-arrangement-per-profile-and-monitor-combination); [Restoring parked windows on quit](spec/persistence-and-recovery.md#restoring-parked-windows-on-quit).

**Setup:** arrangement A, on power, with an external keyboard and mouse so the MacBook can run with its lid closed. Note the active profile with `koko profile list`, and the app rules with `koko rules`: the save in step 1 updates the rules of the apps on the desk. No profile named `check20` exists. The desk has at least one window, and at least two workspaces exist.

**Steps:**

1. Run `koko profile add check20 && koko display-rule add check20 "externo 01" --name AW2724HF && koko profile use check20 && koko arrangement save`. Note the workspace the AW2724HF shows (`koko state`).
2. Switch the AW2724HF to another workspace, and note it.
3. Quit koko from its menu. Start it again: `open /Applications/koko.spaces.app`. Run `koko arrangement list`.
4. Close the lid, wait about 10 s, and open it. Wait about 10 s.
5. Run `koko profile remove check20`, then `koko profile use <the profile noted in Setup>`. Restore the app rules: `koko rule-set <bundle-id> <workspace>` (with `--switch` where noted) for each rule noted in Setup, and `koko rule-remove <bundle-id>` for each rule `koko rules` lists that was not noted.

**Expected:** as built, from [A saved arrangement per profile and monitor combination](spec/displays.md#a-saved-arrangement-per-profile-and-monitor-combination):

- In step 3 the quit puts every window back on screen and the HUD says nothing about the save; `koko arrangement list` shows `check20`'s `built-in,externo 01` saved at the time of the quit, not of step 1's save.
- In step 4, with the lid closed, the HUD says "externo 01: no saved arrangement" (that combination has none, and the quit created none). After the lid opens, the AW2724HF shows the workspace noted in step 2, the one it showed at the quit, not the one noted in step 1.
- After step 5 `koko arrangement list` has no `check20`, and `koko rules` lists the rules noted in Setup.

**Record:** the workspaces noted in steps 1 and 2, the save time step 3 listed, and the AW2724HF's workspace after the lid opened, in the Comments of arrangement-autosave Issue 01.

**Last done:** not recorded.

## 21. Restore Default Hotkeys

**Why by hand:** the alert is SwiftUI code no test drives; the tests stop at the Engine's reset ([settings-ux-redesign spec, Testing](../.scratch/archived/settings-ux-redesign/spec.md#testing)).

**Points here:** [settings-ux-redesign Issue 04](../.scratch/archived/settings-ux-redesign/issues/04-general-hotkeys-and-appearance-small-fixes.md); [Restore defaults](spec/menu-bar-and-login.md#restore-defaults).

**Setup:** note the hotkeys, the border width and the accordion padding: `jq '{hotkeys, focusBorderWidth, accordionPadding}' "$D/settings.json"`.

**Steps:**

1. Open koko's menu › Settings… › Hotkeys. Read the hint under "Switch to workspace", "Send window to workspace" and "Put window in zone".
2. Click the "Switch to workspace" combination, and press ⌃⌥ with a digit.
3. At the end of the page, click "Restore Default Hotkeys…". Read the alert, and click Cancel.
4. Run `jq '{hotkeys, focusBorderWidth, accordionPadding}' "$D/settings.json"`.
5. Click "Restore Default Hotkeys…" again, and click Restore Default Hotkeys in the alert.
6. Run step 4's command again.
7. If the hotkeys noted in Setup were not the defaults, click each row that differs and press the combination noted in Setup, then run step 4's command and compare `hotkeys` with Setup.

**Expected:** as built, from [Restore defaults](spec/menu-bar-and-login.md#restore-defaults) and [Recording a hotkey in the Settings window](spec/send-and-hotkeys.md#recording-a-hotkey-in-the-settings-window):

- The page has no note at the top. The switch and send rows read "Digits 1–9 · click to change the modifiers" and the zone row "F1–F9 · click to change the modifiers"; the last section reads "Click a hotkey, then press its new keys. Esc cancels.".
- After step 2 the row shows ⌃⌥ 1–9.
- The alert says every hotkey goes back to its default and the focus border and the accordion padding stay. After Cancel, step 4 reads `switchModifiers` as ⌃⌥ and the width and the padding as in Setup.
- After confirming, the row shows ⌃⌥⌘ 1–9, `hotkeys` holds the defaults, and the width and the padding are still as in Setup.

**Record:** each step's result and the values read in steps 4 and 6, in the Comments of settings-ux-redesign Issue 04. Step 7 puts the owner's hotkeys back.

**Last done:** not recorded.

## 22. The Workspaces page in the Settings window

**Why by hand:** the SwiftUI page has no unit test; the tests stop at the model and at the requests the Engine answers ([settings-ux-redesign spec, Testing](../.scratch/archived/settings-ux-redesign/spec.md#testing)). This can also be driven with `agent-desktop` (`agent-desktop snapshot --app koko.spaces`).

**Points here:** [settings-ux-redesign Issue 05](../.scratch/archived/settings-ux-redesign/issues/05-the-workspaces-page-takes-over-the-apps-page.md) (renaming, renumbering, a rule's switch and its removal); [Settings… opens the Settings window](spec/menu-bar-and-login.md#settings-opens-the-settings-window); [apps-come-back Issue 08](../.scratch/archived/apps-come-back/issues/08-koko-state-and-settings-show-waiting-places.md) (step 10, "N waiting" and `koko state`'s `waiting`).

**Setup:** arrangement A with a profile active, and at least three workspaces, one of them hidden (`koko state`). Note the hidden workspace's id `<id>`, number N (2 to 8) and name, and the app rules with `koko rules`. No workspace has the number N+1, or note the one that has it. No rule names `com.apple.TextEdit`.

**Steps:**

1. Open koko's menu › Settings… › Workspaces. Read the boxes, then pick the hidden workspace's box and read its detail.
2. In "Name", type `check22` and press Return. Run `koko state` and `jq '.appRules' "$D/settings.json"`.
3. Click the move right button. Run `koko state`.
4. Click the move left button. Run `koko state`.
5. Click "Add App…", choose TextEdit in /Applications, then run `koko rules`.
6. Turn on TextEdit's "Switch to it" switch, then run `koko rules` and `jq '.appRules' "$D/settings.json"`.
7. Click TextEdit's remove button, read the alert and click Cancel; click it again and click Remove. Run `koko rules`.
8. Clear the "Name" field and press Return. Then type the name noted in Setup and press Return.
9. Click "Arrange on Screen…" on the hidden workspace's detail; then pick a shown workspace's box and click it. Leave build mode with ⌃⌥⌘M.
10. Open TextEdit with a new document (an app the check launched, rule 1). Find its window's key in `koko state` and run `koko send id:<id> --window <key>`. Click TextEdit and quit it with ⌘Q. Within 10 min, pick the hidden workspace's box and read its detail, and run `koko state`. After 10 min, move any window (a window event), then read the detail and `koko state` again.

**Expected:** as built, from [Settings… opens the Settings window](spec/menu-bar-and-login.md#settings-opens-the-settings-window):

- In step 1 the boxes are in number order, each with its name and `Built-in`, the AW2724HF's slot, or `Hidden`, and the box of the workspace the focused display shows is outlined. The sidebar lists General, Workspaces, Displays, Hotkeys and Appearance, and the Displays page has no per-workspace preferred-display pickers, only a "Preferred displays" row with a Show Workspaces button. The hidden workspace's detail reads "Number N" with "⌃⌥⌘N switches to it", "Shown on" `Hidden`, its windows by app, and its rules as `koko rules` lists them for N.
- After step 2 its box and `koko state` read `check22`, exactly as `koko rename id:<id> check22` leaves it; `settings.json` is unchanged.
- After step 3 the detail reads "Number N+1" with the same workspace selected, and `koko state` shows it with N+1 (and the workspace that had N+1 with N), as `koko renumber id:<id> N+1` leaves it; its rules moved with it. After step 4 both are back.
- After step 5 `koko rules` lists TextEdit with workspace N and no `switch`; the rule shows under "New windows of these apps open here" with the TextEdit icon and its full name.
- After step 6 `koko rules` and `settings.json` list TextEdit with `"switch": true`, as `koko rule-set com.apple.TextEdit id:<id> --switch` writes it.
- In step 7 the alert reads "Remove the rule for TextEdit?" and "Its new windows open where they appear. Windows already open stay where they are."; Cancel keeps the rule. After Remove the rule is gone from the page and from `koko rules`.
- In step 8 the blank name shows "rename needs a name" in red under the field and changes nothing; then the noted name is back.
- In step 9 "Arrange on Screen…" is disabled with the help text "Show this workspace on a display to arrange it."; on the shown workspace it enters build mode on the display showing it.
- In step 10, within 10 min, the hidden workspace's detail shows a TextEdit row that reads "1 waiting" and no window count, and `koko state` lists `{"app": "TextEdit", "bundleId": "com.apple.TextEdit", "title": …}` in that workspace's `waiting`. After 10 min and the window event, the row and the entry are gone.

**Record:** each step's result, with the `koko state`, `koko rules` and `settings.json` lines read, in the Comments of settings-ux-redesign Issue 05. Step 10's result, with the hidden workspace's `waiting` from `koko state` before and after the 10 min, in the Comments of apps-come-back Issue 08.

**Last done:** 2026-11-30, koko 0.1.584-46243e8. The run covered rename, renumber, toggling an app rule and confirming removal of a temporary rule. The complete procedure, including waiting-place expiry, still needs a recorded run. [Workspaces page check](../.scratch/archived/settings-ux-redesign/issues/05-the-workspaces-page-takes-over-the-apps-page.md)

## 23. ⌘Q and reopen, and a simulated reboot in both orders

**Why by hand:** real apps restore their own windows at their own frames and times after a ⌘Q, which no fake app does, and Chrome's profile picker shows only on the owner's profiles ([apps-come-back spec, Testing](../.scratch/archived/apps-come-back/spec.md#testing)).

**Points here:** [apps-come-back Release gate](../.scratch/archived/apps-come-back/spec.md#release-gate) items 1 to 3; [An app that relaunches while koko runs fills its waiting places](spec/windows-come-and-go.md#an-app-that-relaunches-while-koko-runs-fills-its-waiting-places); [After the Mac restarts](spec/persistence-and-recovery.md#after-the-mac-restarts).

**Setup:** arrangement A. Start in normal view and select variant 1 in every workspace as in check 8’s Setup. Show workspace 1 on the AW2724HF and workspace 5 on the built-in display. Place one Chrome window in a zone of workspace 1, one in hidden workspace 3 and one in workspace 5. Slack, kitty and Terminal have one window each in a hidden workspace. If arranging the windows opened build mode or show all, return to normal view as in check 8’s Setup, with all prompts closed. Take check 8’s desk snapshot as `before`.

**Steps:**

1. ⌘Q Chrome. Within 10 min, open Chrome. If its profile picker shows, pick the profile. Read the HUD.
2. Take a desk snapshot `after-chrome`, and run `diff "$B/before.json" "$B/after-chrome.json"`.
3. ⌘Q Slack, kitty and Terminal, then open each again within 10 min. Take a desk snapshot `after-apps` and `diff` it with `before`.
4. Simulate a reboot with apps first. ⌘Q Chrome, quit koko from its menu, then open Chrome. If its profile picker shows, pick the profile. Wait until its restored windows show, then open koko. Take a desk snapshot `apps-first` and `diff` it with `before`.
5. Simulate a reboot with koko first. ⌘Q Chrome, quit koko, open koko, then open Chrome. If its profile picker shows, pick the profile. After its windows have returned, take a desk snapshot `koko-first` and `diff` it with `before`.
6. After the comparisons in steps 4 and 5, confirm that all three Chrome windows have returned and none of its places is still waiting. Press ⌘N in Chrome. Record the new window’s workspace and zone, and whether a display switched. Close that window.

**Expected:** as built, from [An app that relaunches while koko runs fills its waiting places](spec/windows-come-and-go.md#an-app-that-relaunches-while-koko-runs-fills-its-waiting-places) and [After the Mac restarts](spec/persistence-and-recovery.md#after-the-mac-restarts):

- In steps 1 and 2 each Chrome window goes back to its workspace: the zoned one in its zone, the workspace 3 one parked, the workspace 5 one on the built-in display. The fills switch no display and request no focus. One HUD line names them, for example `Chrome → Workspace 1, Chrome → Workspace 3 (hidden), Chrome → Workspace 5`. The `diff` is empty.
- In step 3 each app's window is parked back in its hidden workspace, and the `diff` is empty. Terminal reopens its window at its park point (it restores its exact frame): it is parked back in its workspace, not centred on the main display.
- In steps 4 and 5 the `diff` is empty in both orders. The fills happen at koko’s launch in step 4 and as Chrome’s windows arrive in step 5.
- In step 6 the ⌘N window has no place to fill. Chrome’s app rule can route it and, if the rule has `switch`, switch a display to a hidden workspace. If no rule routes it elsewhere, it joins where it opens and can take a seat there. A seat on the other display is ineligible because its shown workspace already has a Chrome window.
- Chrome’s profile picker can fill a waiting place first. While the picker is open, an extra on-screen window at koko’s launch joins where it opened. A later arrival may follow Chrome’s rule, take an eligible seat, or join where it opens. If the picker disappears during the restore burst, it gives the place back. An eligible restored window can then move into that place. After the picker closes, check the window’s workspace, zone and visibility, and its display if shown.

**Record:** the HUD lines, the `diff` outputs from steps 2–5, the ⌘N window’s workspace and zone and any display switch in step 6, and the restored window’s workspace, zone and visibility after the picker closes, with its display if shown, in the apps-come-back release-gate record.

**Last done:** not recorded.

## 24. The pointer follows a switch to another display

**Why by hand:** the tests stop at a fake window system that records the warp; only a real Mac shows where `CGWarpMouseCursorPosition` puts the pointer with two displays, whether the next mouse move stalls, and where the next click goes, and only a real sketchybar click shows that a pill no longer opens a hidden workspace on the bar clicked, and only a real terminal shows that `koko switch` leaves the pointer alone ([pointer-follows-display Issue 01](../.scratch/archived/pointer-follows-display/issues/01-the-pointer-follows-a-switch-to-another-display.md), [preferred-display-switch Issue 01](../.scratch/archived/preferred-display-switch/issues/01-a-hidden-workspace-opens-on-its-preferred-display.md), [Issue 02](../.scratch/archived/preferred-display-switch/issues/02-koko-switch-without-a-display-follows-the-rule.md)).

**Points here:** [Switching to the workspace another display shows](spec/switching-and-show-all.md#switching-to-the-workspace-another-display-shows); [Showing a hidden workspace with a pill or a numbered hotkey](spec/switching-and-show-all.md#a-pill-or-digit-hotkey-shows-a-hidden-workspace-on-its-own-display); [koko switch](spec/cli.md#koko-switch); ADR-0017.

**Setup:** the AW2724HF as the main display (the one with the menu bar), not arrangement A; profile `home` active (workspaces 1–4 prefer the AW2724HF, 5 the built-in display; `koko state` lists `workspaces[].preferredDisplay`), with `pointerFollowsDisplay` missing or `true` in `settings.json` (`jq '.pointerFollowsDisplay' "$D/settings.json"` prints `null` or `true`). The AW2724HF shows workspace 2 and the built-in display shows workspace 5, with at least one window there; workspaces 1, 3 and 4 are hidden. The pointer is on the AW2724HF.

**Steps:**

1. Click pill 5 on the AW2724HF's bar.
2. Click pill 3 on the built-in display's bar.
3. Click pill 4 on the AW2724HF's bar.
4. Click a window on the built-in display, leave the pointer there and press ⌃⌥⌘2.
5. With the pointer on the built-in display and the keyboard on the AW2724HF (⌘Tab to an app whose window is shown there), press ⌃⌥⌘2.
6. Create an empty workspace with no preference from the built-in display (⌃⌥⌘N, then name it), switch the built-in display back with ⌃⌥⌘B, then click the new workspace's pill on the built-in display's bar.
7. Set `pointerFollowsDisplay` to `false`, with workspace 3 hidden (it has been since step 3), put the pointer on the built-in display and click pill 3 on the built-in display's bar.
8. Set `pointerFollowsDisplay` back to `true`. Show 2 on the AW2724HF and 5 on the built-in display, so 3 is hidden, and put the pointer on the built-in display. From a terminal, run `koko switch 3`.
9. With the built-in display showing 5 and the keyboard on the AW2724HF (⌘Tab to an app whose window is shown there), run `koko switch 5` from a terminal on the AW2724HF.

After steps 1, 2 and 4, move the mouse a little and note whether the pointer follows at once, then click once without moving further and note which window gets the click.

**Expected:** as built, from the two spec sections above:

- Step 1: nothing moves and the built-in display's front window gets the keyboard; the pointer goes to the built-in display, at the centre of that window.
- Step 2: the AW2724HF shows 3 in place of 2, the built-in display keeps 5, and the pointer goes to the AW2724HF.
- Step 3: the AW2724HF shows 4; the pointer stays on the AW2724HF.
- Step 4: the AW2724HF shows 2 and the pointer goes there.
- Step 5: nothing moves, and the pointer goes to the AW2724HF.
- Step 6: the new workspace opens on the main display, the AW2724HF, and the pointer goes there.
- Step 7: the AW2724HF shows 3 and the pointer stays on the built-in display.
- Step 8: the AW2724HF shows 3 and the pointer stays on the built-in display.
- Step 9: nothing moves, the built-in display's front window gets the keyboard, and the pointer stays where it was.
- Each time the pointer moves, it follows the next mouse move without a stall, and the next click goes to the window under it.

**Record:** each step's result, with `koko --version`, in the Comments of preferred-display-switch Issue 01, and steps 8 and 9 in those of Issue 02.

**Last done:** 2026-12-02, koko 0.2.709-0354a05: all nine steps as expected, by Claude driving the owner's Mac; the pointer stall and the next click after steps 1, 2 and 4 as expected, by the owner's hand (see preferred-display-switch Issues 01 and 02's Comments).

## 25. Window identity on a new macOS major version

**Why by hand:** koko reads CoreGraphics window IDs through a private Accessibility symbol. This check exercises the installed app and the Accessibility implementation shipped with the new macOS release.

**Points here:** [ADR-0004’s check for each new macOS major release](adr/0004-private-axuielementgetwindow-for-identity.md#consequences).

**Setup:** grant koko Accessibility access and leave a few identifiable standard windows open throughout the check.

**Steps:** Hold Option while opening koko’s status menu. Under Debug › Tracked windows, record each sample window’s app, title and CoreGraphics window ID. Quit koko from its menu, reopen it and record the IDs again.

**Expected:** Each sample appears in both Debug lists with the same nonzero CoreGraphics window ID across koko’s restart in the same boot session. [Debug submenu: tracked windows](spec/menu-bar-and-login.md#debug-submenu-tracked-windows) · [Relaunching koko in the same boot](spec/persistence-and-recovery.md#relaunching-koko-in-the-same-boot-windows-are-re-matched)

**Record:** Attach the macOS version, koko build and before/after IDs to the issue or release gate requesting the check.

**Last done:** 2026-11-18, macOS 26, build 1d09d63. GitHub Desktop, Chrome and Herdr each kept its nonzero window ID after koko restarted. [Platform check](../.scratch/archived/mvp-01-one-display/issues/07-platform-check-on-this-mac.md)

## 26. Escape in the variant name prompts

**Why by hand:** `EngineHotkeyTests` uses a fake hotkey registry, so it shows only that koko releases its global Esc while a variant prompt is open. That the physical key then reaches the prompt's Cancel is view code no test presses, and the `presets-01` scenario adds a variant through accessibility actions without pressing Escape.

**Points here:** [bug-audit-2026-11-30 Issue 08](../.scratch/bug-audit-2026-11-30/issues/08-variant-prompt-escape.md) (the hands-only criterion); [Esc while a name prompt is open in build mode](spec/build-mode-and-templates.md#esc-while-a-name-prompt-is-open-in-build-mode).

**Setup:** any arrangement. Show a workspace that has at least two variants, and note its variant names and which one is active.

**Steps:**

1. Press ⌃⌥⌘M to enter build mode on that workspace.
2. Click New variant…, keep the name field focused and press Escape.
3. Control-click a variant, choose Rename…, keep the name field focused and press Escape.
4. Press Escape again, with no prompt open.

**Expected:** after steps 2 and 3 the prompt closes, and the build panel stays open on the same display with the same workspace, variant names and active variant. Step 4 leaves build mode. [Esc while a name prompt is open in build mode](spec/build-mode-and-templates.md#esc-while-a-name-prompt-is-open-in-build-mode)

**Record:** what each Escape did, in the Comments of the Issue that sent you here (rule 8).

**Last done:** not recorded.
