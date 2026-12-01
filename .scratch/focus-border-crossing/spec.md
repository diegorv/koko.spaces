# Focus border crossing other windows

Status: ready-for-agent

## Problem Statement

The owner sometimes sees the focus border drawn on top of windows that should cover it. A Chrome bubble, a free window, a second window of the same app or another app's window sits in front of the focused zoned window, and the coloured outline is painted across it as if the outlined window were in front. No reproduction steps are known, but the cause is certain from the code and from a probe on the owner's Mac.

The border panel sits at AppKit's floating level (CG layer 3) and is ordered with "front regardless" each time its frame or style changes. App windows are at layer 0, and the window server paints a higher layer over a lower one whatever their order. So whenever any window covers an edge of the outlined window, the border crosses it. This happens even when koko's focus state is right. A stale focus (the border staying on a window that no longer has the keyboard for up to one scan) only widens the time in which it shows.

The "sometimes" is the presence of something in front of the outlined window: bubbles and the omnibox popup of Chrome (layer 0 child windows), free windows, windows of apps koko does not track, picture-in-picture.

Layer 3 was chosen on purpose. koko's drag tracker takes the first layer-0 window under the cursor with no owner check, so a layer-0 border would be grabbed as the window under the cursor. That was the owner's old problem with JankyBorders, recorded under "The border never gets in the way" in the focus-border spec.

## Solution

The border lives in the window stack next to the window it outlines instead of above every window. It sits at the normal window level and is ordered directly below the outlined window, using public AppKit ordering relative to that window's CoreGraphics window id. Any window in front of the outlined window is then in front of the border too: a Chrome bubble, a free window, another app's window, and the window's own popups and child windows. The border keeps its colour and width; the stroke now lies fully outside the window's edge instead of centred on it.

When the outlined window is raised (a click, ⌘Tab, koko's own focus), the border stays behind the windows the outlined window jumped over, and koko orders it directly below the window again at the next event it already receives: the mouse-up, the activation (plus one order about 100 ms later), koko's own focus effect. Until then the ring has gaps where those windows overlap it, but it never crosses another window.

koko's drag tracker skips the border's own window, so pressing on the focused zoned window still arms a drag or a resize exactly as today. The e2e harness and the smoke scripts find the border by its owner and frame (a koko window at layer 0 around another window) instead of by layer 3.

Before any of this is built, a set of standalone experiments on the owner's Mac (Issue 00) checks that the window server really keeps the border between the outlined window and the windows in front of it, including Chrome's child windows. They also:
- measure the raise race, for a click, ⌘Tab and a programmatic raise;
- check whether koko activating itself (the Settings window) pulls the border to the front;
- choose the panel's collection behaviour for Mission Control, Spaces and Stage Manager;
- decide what happens when the outlined window's id is gone. Their outcomes can switch the plan to a fallback (below the window with the stroke fully outside), add an escalation (a cheap periodic order check), or stop it.

## User Stories

1. As the owner, I want a window in front of my focused zoned window to cover the focus border, so that the border never looks drawn over another window.
2. As the owner, I want Chrome's permission, download, extension, profile and bookmark bubbles to cover the border where they overlap it, so that a bubble over the edge reads as being in front.
3. As the owner, I want Chrome's omnibox popup to cover the border, so that typing in the address bar of a zoned Chrome window does not show a line through the suggestions.
4. As the owner, I want a free window I dragged over the edge of a zoned window to cover that window's border, so that the stacking I see matches the stacking I made.
5. As the owner, I want windows of apps koko does not manage (dialogs, panels, accessory apps) to cover the border, so that they look like they are in front.
6. As the owner, I want a second window of the same app in front of the focused one to cover the border, so that the border follows the real stack.
7. As the owner, I want picture-in-picture and other floating windows to stay above the border, so that a video overlay is never cut by a line.
8. As the owner, I want the border to keep its colour, width and rounded corners, so that the fix changes as little as possible about how it looks when nothing covers it. Its position changes from centred on the window's edge to fully outside it (Issue 00, E7).
9. As the owner, I want the border still shown on the outlined window's edges that nothing covers, so that I can see where my typing goes even when part of the window is covered.
10. As the owner, I want the border whole again after I click on the outlined window, so that a click never leaves it thinner.
11. As the owner, I want the border whole again after ⌘Tab or a Dock click back to the outlined window, so that switching apps leaves it whole.
12. As the owner, I want the border to stay behind windows in front of its window while koko's Settings window is open or comes to the front, so that opening Settings never makes the border cross other windows.
13. As the owner, I want the border whole after koko focuses a window for me (a switch, a send, cycling a zone, `koko focus`, an activation of a sibling window), so that koko's own raises do not leave it thinner.
14. As the owner, I want the border whole after an app reports that the window already focused became focused again, so that coming back from a window koko never noticed restores it.
15. As the owner, I want a momentary thin border, never a crossing, when an app raises its own window without telling anyone, so that the worst case of a missed re-order is mild.
16. As the owner, I want to drag the focused zoned window by its title bar to another zone exactly as before, so that the border never blocks a drag (the JankyBorders problem).
17. As the owner, I want to resize the focused zoned window from its edge, including just outside the edge where the border lies, exactly as before, so that the border never blocks a resize.
18. As the owner, I want a press on the focused window to keep hiding the border while the drag is armed and to bring it back at mouse-up, so that drags look as they do today.
19. As the owner, I want a press over koko's own Settings or setup window to keep arming nothing, so that the tracker change does not make it grab the window underneath.
20. As the owner, I want clicks, scrolls and drags inside and at the edge of the outlined window to reach the window, so that the border stays click-through.
21. As the owner, I want the border never to take focus or the keyboard, so that the outlined window keeps it.
22. As the owner, I want the border never to appear as a window of its own in ⌘`, the Dock's window list, Mission Control or the window screenshot picker, so that it does not get in the way of macOS features. (Which of these hold is decided by Issue 00.)
23. As the owner, I want the border not to float on a macOS Space where the outlined window is not, so that another Space shows no stray outline. (How is decided by Issue 00.)
24. As the owner, I want the border to come back correctly after Mission Control, so that opening and closing it leaves no stray or misplaced outline. (Decided by Issue 00.)
25. As the owner, I want the border to disappear, not to jump in front of other windows, when the outlined window closes, minimizes or hides before koko notices, so that a vanished window never leaves a crossing border behind.
26. As the owner, I want the border to move when focus moves between two windows at the same frame, so that a tab swap or two stacked windows are told apart.
27. As the owner, I want the border to follow a native tab swap that replaces the window's id, so that the new tab's window is the one outlined.
28. As the owner, I want the border on a window on the AW2724HF to behave the same as on the MacBook, so that the second display shows no crossing either. (Hand-checked only if Issue 00 runs E6.)
29. As the owner, I want the border not to flicker from repeated ordering, so that it stays calm while I work.
30. As the owner, I want the fix to use no new private macOS API, so that it does not add a second private-API ADR and its maintenance risk.
31. As the owner, I want a manual check to re-verify, on each macOS major, that ordering relative to another app's window still works, so that an undocumented behaviour breaking is caught.
32. As the owner, I want experiments on my Mac before any code changes, so that a plan that the window server does not honour is dropped early.
33. As the owner, I want those experiments to use only their own helper windows and never touch Herdr or T3 Code, so that my real desk is safe.
34. As the owner, I want each experiment to say whether it needs the second display, so that I know which ones I can run on the laptop alone.
35. As the owner, I want the drag tracker and harness changes to land before the border changes level, so that no step leaves the desk or the e2e suite broken.
36. As the owner running the e2e suite, I want the border found by koko's pid and its frame instead of its layer, so that border checks keep working after the level change.
37. As the owner running the e2e suite, I want the border left out of the layer-0 window sets the oracles compare, so that a moving border is not reported as a moved or unmanaged owner window.
38. As the owner running the e2e suite, I want the native helper's top-window and drag-planning checks to skip the border, so that grab points and edge drags on the focused window are not refused.
39. As the owner running the smoke scripts, I want the border found without relying on a non-zero layer, so that the zones smoke check still sees it.
40. As a future agent, I want the focus-border spec to describe the border as part of the window stack, so that nobody re-introduces "front regardless".
41. As a future agent, I want the zone-resize and drag-and-snap specs to say that the border is skipped by its window id, so that the JankyBorders limitation is described accurately.
42. As a future agent, I want the stale-focus follow-ups recorded with their evidence, so that they can be picked up as their own specs.

## Implementation Decisions

**Chosen design (owner, 2026-12-01, after Issue 00).** Option 3 of the independent evaluation (`evaluation.md` in this folder): normal level, public ordering relative to the outlined window's CG window id, ordered directly **below** it, with the stroke fully outside the window's edge. Option 2 (ordered above, stroke centred) was the first choice; Issue 00 (E1) showed that a panel ordered above a window lands above that window's whole group, so it is drawn across the window's own child windows and Chrome's bubbles and omnibox popup. E7 showed option 3 clean: same colour, clean corners, no visible shadow dulling. Rejected: change nothing, a mask at layer 3, SkyLight ordering, and a periodic order check (option 5) in the final build.

**What is on `main` (e908484b, the Issue 05 draft, merged 2026-12-01).** The model carries the window id; the panel is at the normal level, ordered directly below the window, outset by the whole width, with `{transient, ignoresCycle}`; it hides while the window id is not on screen; the drag tracker skips the panel's window id. Two shortcuts stay until Issues 03 and 04: a 250 ms timer stands in for the restack signal below, and the ordering is not behind a seam yet. Live e2e and the smoke scripts fail until Issue 02 lands.

**The focus border model carries the outlined window's identity.**
- The model gains the outlined window's CG window id from its live binding (ADR-0004), beside the frame. It is nil when nothing is outlined.
- Two windows at the same frame, and a native-tab swap that re-points the same window key to a new id, give different models, so the border redraws and re-orders.
- The model stays a pure projection of the state, with no effect and nothing persisted. The CG id is used only for ordering; it is never the window's identity (ADR-0004).

**The border panel.**
- The level is the normal window level (CG layer 0) instead of floating.
- Every draw with a new drawing orders the panel directly below the outlined window's id, instead of "front regardless". Windows in front of the outlined window, and its own child windows and popups, are then in front of the border.
- The ordering goes through one small injected seam (order the panel below a window id; remove the panel; read the on-screen order), so it can be tested without showing windows. Production uses AppKit's relative ordering.
- The panel's configuration (level, collection behaviour, click-through) moves from the service's initializer into the panel type, so a test can check it on a constructed panel.
- The service exposes the panel's window number to the composition root for the drag tracker. The panel is created with `defer: false`, so it has its number from creation: Issue 00 (E2) logged the same number before and after the first show.
- Right after koko activates itself (the Settings or setup window, the "activate koko" effect), the border is ordered below its target again (owner, 2026-12-01). Issue 00 (E8) could not confirm whether koko's own activation moves the panel, because the probe app never became active; the re-order is cheap and harmless if it does not.
- The frame is outset by the whole border width, so the stroke lies fully outside the window's edge, and kept unconstrained to a screen. The stroke's inner corner radius is 12 (outer radius 12 plus the width). Not under the window's corners: on a translucent window that part shows through (E7).
- Unchanged: click-through, non-activating, no shadow, restyle on a settings change, hidden on stop.
- Collection behaviour: transient and ignores cycle, not join all Spaces. E3 found no side effect of the panel with either flag set (clicks, resizing from outside the edge, the ⌘⇧4 space picker, ⌘`, the Dock menu). E4 found that with join all Spaces an orphan ring floats on other Desktops and on a native-fullscreen Space. A normal-level window does not ignore the cycle by default, so it is set explicitly.
- The panel is hidden while its target id is not in the on-screen list: ordered relative to a closed, minimized, hidden or other-Space window it lands at the front of the level (E5).

**Re-ordering without a change of state (the restack signal).**
- The Engine keeps an observed restack counter that is not part of the core state and is not persisted. The border's drawing includes it, so a bump redraws and orders the panel below its current target again even when nothing else changed.
- It is bumped:
  - after the effect dispatcher completes a focus effect (G1). The model changes when the state changes, before effects run, so without this every koko focus (switch, send, cycle, the sibling branch, bringing a window into the active workspace, focusing the already-focused window) orders the border before koko's own raise and leaves it thin. The dispatcher counts completed focus effects today but has no completion callback, so it gains one. **This trigger lands with the level change (Issue 03)**, so the nightly never ships a thin border after every koko focus;
  - after every handled activation, whether or not it changed the state (G2), from the Engine's processing of an activation;
  - on every mouse-up (G5: a press and release coalesced into one turn would otherwise leave no redraw). Today a mouse-up reaches the Engine only as a scan request, and a pointer-up event only when a window was grabbed, so the pointer service gains a mouse-up entry point on the Engine.
  - G2 and G5 are Issue 04.
- G3 (an order that lands before the window server finishes a raise): after an activation, one delayed second order about 100 ms later. E2 measured ⌘Tab: at the activation notice T is not raised yet, it rises about 50 ms later and leaves the panel behind, and an order then holds by 100 ms. After koko's own focus effect no delay is needed: the order right after the raise returns held within 50 ms.
- G4 (a raise with no notification at all) is accepted: with option 3 it leaves gaps in the ring where windows overlap it until the next event, never a crossing.
- G6 (Spaces, Mission Control): the panel does not join all Spaces, and the gone-target guard hides it while its window is on another Space. Mission Control showed no ring and left the panel in place (E4).
- The 250 ms timer on `main` goes when these triggers land (Issue 04).

**The drag tracker skips the border's window.**
- The pointer's reading of the on-screen window list skips the border panel's own window id before the window under the cursor and the windows near the cursor are chosen. The core functions take the ids to skip. The pointer service gets the border's window number through a closure the composition root wires from the focus border service; neither knows the other today.
- The filter names the border's window id, not koko's pid. A pid filter would change the documented behaviour of a press over the Settings or setup window: today it arms nothing, and with a pid filter it would grab the tracked window underneath.
- Merged with the level change (e908484b), with its core tests. Issue 01 adds the Engine-level test and the zone-resize spec paragraph.

**The e2e harness and the smoke scripts.**
- **One rule identifies the border, with no target needed.** Most callers (shown borders, the frame sets, the desk oracle, the native helper's top window, the drag planner, the smoke overlays) do not know which window is outlined. And at layer 0 the rule must tell the border from koko's normal-level Settings and setup windows. The rule: a koko-owned on-screen window at layer 0 whose frame equals some other on-screen layer-0 window's frame outset by the configured border width, ±2 pt. The border check that knows its target keeps checking that exact window.
- The layer-0 window sets the harness compares exclude that window: the frames-held and window-frames fixtures and the desk oracles (owner windows still, windows off every display).
- The native helper's top window at a point and its drag planner's neighbour checks skip it.
- The smoke scripts use the same rule: the koko overlays, the bare-point and covers checks (otherwise the smoke would move koko's border by Accessibility to clear a point), and the displays smoke's frames per screen. The zones smoke's "no overlay" check must not fail because an open Settings window is at layer 0.
- Not changed: the join oracle's unmanaged windows (no consumer outside its tests) and build-01's window list (read while koko is not running). Both are inferred by the review, and the implementer re-checks them.
- The level change is already on `main`, so live e2e and the smoke scripts fail until these land (Issue 02 runs first).

**No new ADR.** The ordering uses public AppKit, so no private API is added. That an AppKit window number equals the CoreGraphics window id of another process's window is undocumented: Apple's documentation is contradictory, and three open-source projects rely on it. A manual check (Issue 03) records it, to re-verify on each macOS major. ADR-0004 says its own "verify on each macOS major" item stays in the manual checklist, but `docs/manual-checks.md` has no such item, so this check stands alone.

**Docs updated with the level change.**
- The focus-border spec (Issue 03; Issue 04 adds when the border re-orders):
  - "The border never gets in the way" says the border sits in the stack directly below its window, fully outside its edge, and is skipped by the drag tracker by its window id;
  - "Look of the border" says the stroke lies fully outside the window's edge, so it covers the neighbouring zone's edge by the full width, and a side touching a display edge does not show;
  - the fixed-values row for the level changes;
  - the Open points on Spaces and on the panel's level are rewritten from Issue 00's results;
  - the multi-display section says what E6 showed (arrangement B of `docs/manual-checks.md`, the AW2724HF main with the MacBook below: ordering and frame hold; ⌘Tab and a click inside the target not measured there).
- The zone-resize spec's paragraph on overlays above the normal layer (Issue 01): the border leaves the list of overlays above the normal layer and is skipped by its window id. Its "Not covered" entry on a layer-0 border of another app stays, since that is about JankyBorders.
- The drag-and-snap spec's JankyBorders example stays as written: it is about another app's border.
- The focus-border spec's "Not covered" entry on activating a parked member says the stale border lasts "until the next focus change". The stale-focus re-check found it lasts about one scan (`evaluation.md`, section 6, H7). Issue 03 corrects the sentence, after its implementer re-reads that path.

**Multiple displays, per behaviour.**
- The ordering: no Swift test uses more than one display for it. Every Issue 00 run was on the AW2724HF: E1 to E5, E7 and E8 with the AW2724HF main and the MacBook to its left (neither arrangement of `docs/manual-checks.md`), and E6 in arrangement B (the AW2724HF main, the MacBook directly below), except ⌘Tab and a click inside the target. Not hand-checked on the MacBook's screen, in arrangement A or with three displays.
- The panel frame across a display edge: tested in the focus-border tests on fixture A, and hand-checked at the normal level in E6 (arrangement B): the frame holds, and the outer part on the MacBook lies under its menu bar.
- The drag tracker skipping the border: core and platform tests on one display. The e2e drag scenarios cover two screens only as far as the scenarios named in Issue 02 and 03 do.
- The restack counter: tested on one display. Not hand-checked on the second display.
- The display spill is now the whole stroke width on the adjacent display, and stays an open point.

## Testing Decisions

A good test here checks what the owner would see or what koko would do: the model a state projects, whether a press arms a drag, which ordering request the border makes. It does not check how the panel stores things internally. Every seam below needs no real desk. The owner confirmed these four seams on 2026-12-01.

1. **The focus border model** (core). The model carries the outlined window's CG id. It is nil when nothing is outlined. Two windows at the same frame give different models, and a native-tab swap (same window key, new id) changes the model. Prior art: the existing focus-border model tests.
2. **The drag tracker** (core, and platform with fakes). A layer-0 entry with the border's id in front of a tracked window does not stop a press from arming that window. A press in the ring just outside the edge still finds the resize candidate. A press over another koko layer-0 window (Settings) still arms nothing. This is the regression test for the JankyBorders problem; the skip itself is already on `main` (e908484b). Prior art: the window-under-cursor tests and the Engine pointer tests.
3. **The border service with an injected ordering seam** (platform):
   - a drawing with an id asks to order below that id;
   - a drawing whose id is not in the on-screen order asks for removal, and the next draw after the id is back asks to order below it again;
   - a bump of the restack counter with an unchanged model asks again;
   - a nil model asks for removal;
   - a changed id at the same frame asks for the new id;
   - the real panel, constructed but never shown, is at the normal level with `{transient, ignoresCycle}`.

   Prior art: the existing focus-border tests construct a bare panel without showing it. They cover only the frame, so the panel's configuration has to move into the panel type to be testable. No test drives the service through its observation loop yet, so these tests need a small new helper that waits for a draw. The Engine itself is built on the existing fakes, as in the Engine observing tests.
4. **The restack counter** (platform, Engine with fakes). It is bumped after a completed focus effect and after koko's own activation (Issue 03), after an activation that changes nothing, with a second bump about 100 ms later, and on mouse-up (Issue 04). Prior art: the Engine observing and Engine pointer tests, and the existing fake scheduler for the delayed bump.

Only a live check can show:
- the real stacking and occlusion: a covering window, a Chrome bubble, picture-in-picture, the Settings window brought to the front;
- the raise race, and whether a thin border is noticeable;
- that repeated ordering causes no flicker;
- Mission Control, Spaces, native fullscreen and Stage Manager;
- that clicks and drags pass through;
- anything on the second display.

Those are Issue 00's experiments, then hand checks in the manual checks document, plus the e2e scenarios that use the border (displays-01, build-01) and the scenarios that drag a focused zoned window (zones-01, zones-02).

The exploratory tests from the two investigations are not merged:
- the core test that expects a plain scan to remove the border for an untracked frontmost window contradicts the behaviour the crossing-displays tests pin for keyboard bookkeeping;
- the Engine case that expects the border to go as soon as an app activates forces a hide-on-activate policy that would flicker on every ⌘Tab, and the spec says an activation is applied after the scan;
- the Engine case for a background app's late focus notification is rewritten in the H3 follow-up, asserting on the focus and the most recently focused member, not on the border.

## Out of Scope

- **H3, a background app's focus notification trusted at once.** It moves the border and also rewrites the most recently focused member and the focus history. It can raise a sibling or switch workspaces. This is a focus-policy bug, not a border bug. It needs evidence of which apps send such notifications, and gets its own spec. The exploratory Engine test for it stays in the `codex/focus-border-debug` worktree until then.
- **H5, a failed restore that leaves the window at its park point.** The state says shown at the zone frame, so the border outlines an empty zone with no time limit. It is a restore problem that the border only makes visible, and gets its own spec.
- **H8, AX observer registration that is never retried.** Low priority. Scans still correct the focus.
- **Left as they are:**
  - H1, an app activation applied only after the scan;
  - H2, a plain scan not clearing the focus for an untracked frontmost window;
  - a clamped size or a queued restore;
  - H6, an activation refused after a raise;
  - H7, the documented Issue 02 wontfix;
  - the display spill.

  After the ordering fix none of these can cross a window. At worst the border stays for about one scan on the uncovered edges of a window that lost the keyboard.
- SkyLight ordering and reorder notifications (option 4), and a second private-API ADR.
- A border around a free window, and any other change to the look of the border (colour, width, radius, fades).
- Clipping the border at a display edge.

## Further Notes

- **Material in this folder:**
  - `findings.md`: the Claude exploration;
  - `probes/`: two read-only probes run on the owner's Mac on macOS 26; `order-relative.swift` showed relative ordering across processes works at the normal level and is meaningless across levels;
  - `evaluation.md`: the independent evaluation, with the options, the gaps G1 to G6, the stale-focus table and the Issue 00 experiment table.
- **Elsewhere:**
  - the Codex exploration: `FOCUS_BORDER_INVESTIGATION.md` in the `codex/focus-border-debug` worktree (`../koko-spaces-focus-border-debug`);
  - its three diagnostic tests were re-run on 2026-12-01 and still fail at their stale-border assertions.
- **The crossing was never reproduced on screen.** That this fixes what the owner saw is inferred from the mechanism. Every window-server claim rests on one probe with an invisible 8×8 panel against two targets. Issue 00 exists to close that gap.
- **The owner's usage is unknown** for Spaces, Stage Manager, the window screenshot picker and padding 0. Several judgements depend on it, so Issue 00 asks.
- **Evidence for the JankyBorders comparison:** the local copy at `../references/felixkratz-jankyborders`. It copies the target's level and orders relative to it with SkyLight, below the target by default. Its open issues on Mission Control, Stage Manager and flicker are recorded in the evaluation.
