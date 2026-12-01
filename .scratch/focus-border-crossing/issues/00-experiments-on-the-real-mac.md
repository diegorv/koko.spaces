# 00: Experiments on the real Mac before the border moves into the window stack

**What to build:** A set of standalone Swift probe scripts, plus one session on the owner's Mac that answers whether a click-through panel at the normal level, ordered directly above another app's window, behaves as the spec needs. The answers decide the panel's collection behaviour, the Space handling, the guard for a gone target and whether a delayed second order is needed. They also decide whether the plan stays on option 2, falls back to option 3, adds option 5 or stops (see `../spec.md`, "Chosen design", and `../evaluation.md`, section 8). No koko code changes in this Issue.

**Blocked by:** none

**Status:** resolved

## Rules for every experiment

- **The scripts.** Each experiment is a standalone script in `../probes/`, in the style of `order-relative.swift`. It is not koko and needs no koko build.
- **Quit koko first.** The owner quits the installed koko for the session and opens it again at the end. Helpers must be `.regular` apps, because ⌘Tab, ⌘` and the Dock's window list ignore accessory apps, and a running koko would manage `.regular` helpers. Its drag tracker would also refuse drags under a layer-0 stand-in (Issue 01's bug).
- **Only its own windows.**
  - The script creates only its own windows. The border stand-in is a click-through, non-activating panel that never becomes key, with a visible ring (6 pt, a bright colour).
  - Targets and covers are windows of helper processes the script starts itself.
  - No real window is moved, resized, raised or closed by a script. No Accessibility call is made on another app. No event is sent, except a helper raising or activating its own window when a step asks for it.
- **Apps that are never touched.** Never use Herdr or T3 Code as a target, and never quit them. Chrome may be a target where a step says so: the owner's Chrome is a test app and is not quit beforehand.
- **Done by hand.** Steps that need a click, ⌘Tab, Mission Control, Stage Manager or a Space change are done by the owner's hand.
- **What each run records.** Each run logs the CG on-screen order (ids, owners, layers) at each step, and the owner notes what is seen. Screenshots are taken only if the terminal already has Screen Recording.

## Experiments

Run E1 first. If E1 fails, the session ends.

| # | Question | Procedure | Second display |
|---|---|---|---|
| E1 | Does the window server show the panel directly above a foreign target, under a covering window, and between a target and its child windows? | Helper T opens a normal window. On a key press in the terminal, T adds a child window ordered above it that reaches past T's edge, then a sheet. Helper C opens a window that overlaps T's right edge, in front. The script draws the ring panel at the normal level with join all Spaces, transient and ignores cycle, and orders it above T. Log the order and look. Repeat with Chrome as the target: open a permission or download bubble and the omnibox popup by hand. | No |
| E2 | After the target is raised, where is the panel, and does an immediate re-order stick? | Log the panel's window number before its first show and after it. With C in front of T, the owner clicks T, then repeats with ⌘Tab. Then a programmatic raise, which stands in for koko's own focus effect: on a key press in the terminal, T raises and activates its own window and reports when the calls return. After each raise the script re-orders at 0, 50, 100 and 200 ms (after the activation notice for the hand cases, after T's report for the programmatic one), logging the order before and after each. Then it re-orders at 10 Hz for 10 s while the owner watches for flicker and types in T. | No |
| E3 | Does a layer-0 click-through panel above a window get in the way of the system? | Panel above T. The owner clicks, scrolls and drags inside T and at its edge (resize from just outside), uses ⌘⇧4 then space over T, ⌘` in the helper app, and checks the Dock's window list. Repeat with the flag sets {transient, ignores cycle} and {stationary, ignores cycle}, each with and without join all Spaces. | No |
| E4 | What does the panel do in Mission Control, Stage Manager, on a Space change and next to a native-fullscreen Space? | Panel above T. Open and close Mission Control. Log the order before and after, and note whether the ring shows as a thumbnail or stays on screen. Switch to a second Space and back, with and without join all Spaces. Put a helper window in native fullscreen and switch to it. If the owner uses Stage Manager, turn it on, switch stages away from T and back, and note where the ring is. | No |
| E5 | Where does the panel go when the target id is gone or not on screen? | Order above T, close T, then order again with the old id. Repeat with T minimized, T's app hidden, and T on another Space. Log the order each time. | No |
| E6 | Do E1 and E2 hold on the second display, and does the panel keep its frame across the display edge at the normal level? | Run E1's helper part and E2's click part with T on the AW2724HF, with T's edge on the border with the MacBook, so the panel's outer 3 pt reach the other display. Log the panel's frame after it is set. | **Yes** (arrangement A) |
| E8 | Does the stand-in's own app activating itself bring the panel to the front of the normal level? This is koko opening its Settings or setup window, or the "activate koko" effect. | The script's own process (the one that owns the panel) also opens a normal window S, kept away from T. With C in front of T and the panel above T, the script activates its own app and brings S front, as koko's Settings does. Log the panel's position before and after. Then the owner clicks back into C. | No |
| E7 | Is option 3 a usable fallback? | Same helpers as E1. Order the panel below T, with the ring fully outside the edge and, as a second variant, running under the corners. Compare the colour next to the edge with the same ring above T, at the corners, and with T at 80% window alpha. Raise T from behind C and note the missing segments. | No |

E7 runs if E1 or E3 puts option 2 in doubt. It is cheap enough to run anyway.

## Decisions each outcome leads to

- **E1:**
  - Ring under C, under the child window and under Chrome's bubbles: option 2 stands.
  - Ring over the child window or the bubbles: compare with E7. Option 3 if E7 is clean; otherwise option 2 with the bubble case documented as known.
  - Ring over C, or not next to T: relative ordering fails. Stop. The choice between option 0 and a private-API ADR goes to the owner.
- **E2:**
  - The immediate order sticks: event hooks only (Issues 03 and 04 as written).
  - Only a later order sticks: Issue 04 adds one delayed second order with the measured delay. If the programmatic raise is the case that needs it, Issue 03's focus-effect hook gets the delay too.
  - The panel has no window number before its first show: Issue 01 says so, and the tracker passes no id until then.
  - Still unreliable or visibly late: add option 5 (an order check while a border shows) as a new Issue.
  - Flicker from repeated calls: order only after a check that the panel is misplaced.
- **E3:** pick the flag set with no side effect. If the window screenshot picker always selects the panel, the owner decides between accepting it and option 3.
- **E4:**
  - Ring visible on a Space without T: drop join all Spaces, or hide or re-order on the active-Space change. Issue 03 implements the choice.
  - Panel misplaced after Mission Control: re-ordering on the next event is enough if the panel is not in front. If it lands in front of the level, add a guard or option 5.
- **E5:**
  - The panel jumps to the front of the level: Issue 03 hides the panel when its target id is not in the on-screen list.
  - The panel stays where it was, or is not shown: no guard.
- **E6:**
  - Same result: the spec's multi-display line can say "hand-checked in arrangement A".
  - Different result: Issue 03 states multi-display as not supported until fixed.
  - Arrangement B and three displays stay unchecked either way.
- **E7:** colour unchanged and corners clean means option 3 is a valid fallback. A dull ring takes option 3 off the table.
- **E8:**
  - The panel stays above T and under C: nothing to do.
  - The panel jumps to the front of the normal level: that is a crossing whenever koko's Settings or setup window comes to the front. Issue 03 re-orders the border above its target right after koko's own activation, or hides it while koko is the frontmost app; the owner picks which.

## Acceptance criteria

- [x] The probe scripts for E1 to E8 are in `../probes/`, each with a header comment that says what it creates and that it touches no other window.
- [ ] E1 to E5 and E8 were run on the owner's Mac, with koko quit for the session and opened again at the end. Their logs (CG order at each step) and the owner's notes are appended under `## Comments`.
- [ ] E6 was run on the AW2724HF in arrangement A, or this Issue says plainly that it was not run.
- [ ] E7 was run, or this Issue says why not.
- [ ] Each experiment's outcome names the decision it leads to, from the table above.
- [ ] The owner's usage is recorded: whether they use macOS Spaces, Stage Manager, the window screenshot picker, and zone padding 0.
- [ ] If any outcome changes the plan (option 3, option 5, a delayed order, a flag set, a Space rule, a gone-target guard, a rule for koko's own activation, or stopping), `../spec.md` and Issues 03 and 04 are amended before Issue 03 starts.
- [ ] No real window was moved, resized, raised or closed by a script, and Herdr and T3 Code were not touched.

## Comments

- 2026-12-01, relay build: the probes for E1 to E8 are in `../probes/`, with a shared `kit.swift`. Run one with `../probes/run.sh e1` (up to `e8`): it compiles the experiment with the kit outside the repo and starts it, and it refuses to start while koko runs. Each step waits for Enter; a line typed before Enter is logged as a note. Logs go to `../probes/logs/`. The steps that need a Space switch log on the Space change, so nothing needs Enter on another Space. Only compiled and checked headless here: no probe has been run on screen, and the session itself (E1 to E8, the notes, the owner's usage, and any amendment to the spec and Issues 03 and 04) is still to do.

- 2026-12-01, branch `issue/00-experiments-on-the-real-mac`: docs(focus-border-crossing): discovery for the experiments on the real Mac; docs(focus-border-crossing): probe kit, runner and E1; docs(focus-border-crossing): probes for E2 to E8; fix(focus-border-crossing): helper answers reach a step that waits for them; docs(focus-border-crossing): how to run the Issue 00 probes; docs(focus-border-crossing): review of the Issue 00 probes; docs(focus-border-crossing): ignore the probe logs, fix a discovery line reference; fix(focus-border-crossing): E1 and E7 probe kit logs windows of a labelled owner at any layer; fix(focus-border-crossing): E1 waits up to 20 s for the Chrome bubble instead of one fixed delay; fix(focus-border-crossing): E7 compares the ring below T with the same ring above T; fix(focus-border-crossing): E8 opens S from a menu-bar item and logs NSApp.isActive; docs(focus-border-crossing): resolution of the Issue 00 review, round 1; docs(focus-border-crossing): re-review of the Issue 00 probe fixes. Deliver: no findings to fix Review rounds: round 1 CHANGES_REQUESTED (work/00/review.md, by claude), then a fix round ran; round 2 APPROVED with no findings (work/00/review-2.md, by claude). Full suite failure: one test in KokoPlatformTests failed, LiveCommandSocketTests "more simultaneous clients than cores all get the reply" (26 of 30 clients answered within the 2 s client timeout while the whole suite ran in parallel). This branch did not cause it. It changes only .scratch/focus-border-crossing/ (probes, docs) and .gitignore, and touches no Swift source or test. Run on its own, Tests/KokoPlatformTests/LiveCommandSocketTests.swift passed (16 tests, exit 0). Left unchanged as a load-timing flake that already exists on main. Checks: scripts/test-file.sh Tests/KokoPlatformTests/LiveCommandSocketTests.swift passed; relay after-review returned []. Tests: exit=0 at 62d6d678 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/focus-border-crossing/00-deliver-2.log). Reviews: round 1: CHANGES_REQUESTED (.scratch/focus-border-crossing/work/00/review.md, by claude); round 2: APPROVED (.scratch/focus-border-crossing/work/00/review-2.md, by claude).

- 2026-12-01, session on the owner's Mac, driven by the agent (agent-desktop clicks and keys, `screencapture` screenshots read by the agent, the probe's Enter fed from a file). koko was quit for the session and opened again at the end. macOS 26.7.3, the AW2724HF as the main display with the MacBook to its left. Logs (local, ignored by git): `../probes/logs/e1-20261201-180612.log`, `e7-20261201-180851.log`, `e5-20261201-181051.log`, `e2-20261201-181900.log` (click, programmatic raise), `e2-20261201-182001.log` (⌘Tab), `e8-20261201-182047.log`, `e3-20261201-182150.log`, `e4-20261201-182706.log`. No script moved, resized, raised or closed a window other than its own helpers; Herdr and T3 Code were not touched. Chrome was clicked and typed into only for E1's bubble and omnibox steps (the profile menu, then Esc).

  - **E1: option 2 fails on child windows.** The ring stays under windows of other apps: under C, and under Herdr when it is ordered above Chrome (Herdr's rounded corner covers the ring). But ordered "above T" it lands above T's whole window group: it is drawn across T's child window (screenshot), and the log puts it above Chrome's profile bubble and above the omnibox popup (`#0 RING`, `#1 Chrome new`) after the re-order. When T opened its sheet, T's group went behind Herdr while the ring stayed in front of Herdr for about 200 ms, until the re-order. **Decision:** "ring over the child window or the bubbles: compare with E7".
  - **E7: option 3 is clean.** Below T, fully outside and running under the corners, the ring has the same colour as the same ring above T, with clean rounded corners and no visible shadow dulling (dark background). At 80% window alpha, fully outside stays clean, but the under-the-corners variant shows through T as a darker band inside the edge. After a click raises T from behind C, the ring segment along T's right edge where C lies is missing until a re-order. **Decision: option 3**, with the ring fully outside the edge (not under the corners, because of translucent windows).
  - **E5: a gone target needs a guard.** Ordered with T's id after T closes, after T minimizes and after T's app hides, the ring goes to the front of its layer each time. **Decision:** Issue 03 hides the panel when its target id is not in the on-screen list.
  - **E2: a delayed second order is needed.** Click on T: the order at the activation notice was in place at +50 ms. ⌘Tab to T: at +0 ms T is not raised yet; T rises at about +50 ms and leaves the ring behind; the order at +50 ms puts it back, and from +100 ms the ring is directly above T. Programmatic raise (T raises and activates itself, as koko's focus effect does): at T's report the ring is already behind T, and the order at +0 ms holds by +50 ms. 10 Hz re-orders for 10 s while clicking and typing in T: the ring was misplaced before 0 of 100 orders. **Decision:** Issue 04 adds one delayed second order about 100 ms after an activation; Issue 03's focus-effect hook orders right after the effect completes, no delay needed. Flicker was not judged by eye.
  - **E3: no side effect from the panel in any of the four flag sets.** Clicks and drag-select inside T pass through; T was resized from just outside its left edge, through the ring, in every set (560 and 580 pt wide alternately); the ⌘⇧4 then space picker highlights T, not the ring; ⌘` in T and in S never brings up the ring; the Dock menu of probe-T lists no ring. Scrolling was not tried. **Decision:** keep `{transient, ignoresCycle}`; the Space choice below decides `joinAllSpaces`.
  - **E4: drop `joinAllSpaces`.** Mission Control shows no ring and no ring thumbnail, and afterwards the ring is still directly above T. With `joinAllSpaces`, switching to Desktop 2 leaves an orphan ring floating on the empty desktop at the front of its layer (screenshot), and C's native-fullscreen Space shows the ring at the front of its layer too. Without it the ring is not on Desktop 2, and is back above T on return. **Decision:** the panel does not join all Spaces; the gone-target guard (E5) also covers a target on another Space. Stage Manager was not tried.
  - **E8: partly run.** "Open S" was chosen by an accessibility press on the E8 menu item (the item is hidden by the menu bar manager), so the probe app never became active; S came to the front and the ring stayed directly above T, under C. The real case, koko's own activation from a menu click, is still unverified.
  - **E6: run in arrangement A** (the owner moved the MacBook below the AW2724HF; logs `e6-20261201-183000.log` and `e6-20261201-183100.log`). The ring keeps its frame across the display edge at the normal level: AppKit (325, -3, 566, 406), and the CG list gives the same bounds, so its outer 3 pt reach the MacBook, where they lie under the MacBook's menu bar and do not show. The child window and the sheet behave as in E1 (the ring lands above T's group). probe-T activated from the Dock: as in E2, the order at +50 ms holds by +100 ms. The click inside T could not be done (after the sheet step T sat behind Herdr), and ⌘Tab did not reach probe-T in two tries, so those two are not measured on the second display. **Decision:** same result as on one display; the spec's multi-display line can say "hand-checked in arrangement A" for the ordering and the frame, not for ⌘Tab.
  - **Owner's usage:** three Desktops exist (macOS Spaces), and ⌃→ does not switch them on this Mac. Stage Manager, the window screenshot picker and zone padding 0: not recorded.
  - **Plan change, still to do before Issue 03 starts:** amend `../spec.md` and Issues 02, 03 and 04 for option 3 (order below the window, ring fully outside, so the e2e rule's outset becomes the full border width), no `joinAllSpaces`, the gone-target guard and the delayed second order. Issue 05's draft uses option 2 and needs the same switch before the owner tries it.

- Closed after the session: the outcomes above chose option 3, no `joinAllSpaces`, the gone-target guard and a delayed second order after an activation; `../spec.md` and Issues 01 to 04 were amended for them, starting from the merged draft (Issue 05, e908484b). Left open and carried into the Issues: E8 with koko's real activation (Issue 03 re-orders after it regardless), Stage Manager, scrolling inside the target, and flicker judged by eye.
