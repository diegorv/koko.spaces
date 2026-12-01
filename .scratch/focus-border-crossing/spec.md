# Focus border crossing other windows

Status: ready-for-agent

## Problem Statement

The owner sometimes sees the focus border drawn on top of windows that should cover it. A Chrome bubble, a free window, a second window of the same app or another app's window sits in front of the focused zoned window, and the coloured outline is painted across it as if the outlined window were in front. No reproduction steps are known, but the cause is certain from the code and from a probe on the owner's Mac.

The border panel sits at AppKit's floating level (CG layer 3) and is ordered with "front regardless" each time its frame or style changes. App windows are at layer 0, and the window server paints a higher layer over a lower one whatever their order. So whenever any window covers an edge of the outlined window, the border crosses it. This happens even when koko's focus state is right. A stale focus (the border staying on a window that no longer has the keyboard for up to one scan) only widens the time in which it shows.

The "sometimes" is the presence of something in front of the outlined window: bubbles and the omnibox popup of Chrome (layer 0 child windows), free windows, windows of apps koko does not track, picture-in-picture.

Layer 3 was chosen on purpose. koko's drag tracker takes the first layer-0 window under the cursor with no owner check, so a layer-0 border would be grabbed as the window under the cursor. That was the owner's old problem with JankyBorders, recorded under "The border never gets in the way" in the focus-border spec.

## Solution

The border lives in the window stack next to the window it outlines instead of above every window. It sits at the normal window level and is ordered directly above the outlined window, using public AppKit ordering relative to that window's CoreGraphics window id. Any window in front of the outlined window is then in front of the border too: a Chrome bubble, a free window, another app's window. The border looks as it does today: same colour, width, corner radius, and stroke centred on the window's edge.

When the outlined window is raised above the border (a click, ⌘Tab, koko's own focus), koko orders the border above it again at the next event it already receives: the mouse-up, the focus change, koko's own focus effect. Until then the inner half of the stroke is hidden by the window: the border looks thinner for a moment, but it never crosses another window.

koko's drag tracker skips the border's own window, so pressing on the focused zoned window still arms a drag or a resize exactly as today. The e2e harness and the smoke scripts find the border by its window id and frame instead of its layer.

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
8. As the owner, I want the border to keep its colour, width, rounded corners and position centred on the window's edge, so that the fix changes nothing about how it looks when nothing covers it.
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

**Chosen design (owner, 2026-12-01).** Option 2 of the independent evaluation (`evaluation.md` in this folder): normal level, public ordering relative to the outlined window's CG window id, ordered above it, stroke centred as today. Fallback: option 3 (ordered below, stroke fully outside the edge). Escalation: option 5 (option 2 plus a cheap order check while a border shows). Rejected: change nothing, a mask at layer 3, and SkyLight ordering. Issue 00 can switch to the fallback or the escalation, or stop the change. If it does, this spec is amended before Issue 03 starts.

**The focus border model carries the outlined window's identity.**
- The model gains the outlined window's CG window id from its live binding (ADR-0004), beside the frame. It is nil when nothing is outlined.
- Two windows at the same frame, and a native-tab swap that re-points the same window key to a new id, give different models, so the border redraws and re-orders.
- The model stays a pure projection of the state, with no effect and nothing persisted. The CG id is used only for ordering; it is never the window's identity (ADR-0004).

**The border panel.**
- The level is the normal window level (CG layer 0) instead of floating.
- Every draw with a new drawing orders the panel directly above the outlined window's id, instead of "front regardless".
- The ordering goes through one small injected seam (order the panel above a window id; remove the panel), so it can be tested without showing windows. Production uses AppKit's relative ordering.
- The panel's configuration (level, collection behaviour, click-through) moves from the service's initializer into the panel type, so a test can check it on a constructed panel.
- The service exposes the panel's window number to the composition root for the drag tracker. A panel that was never shown may have no number yet; Issue 00 (E2) logs it before the first show.
- If Issue 00 (E8) shows that koko activating itself (the Settings or setup window, the "activate koko" effect) brings the panel to the front of the normal level, the border is ordered above its target again right after koko's own activation, or hidden while koko is the frontmost app, as E8 decides.
- Unchanged: click-through, non-activating, no shadow, corner radius 12, the frame (outset by half the width, centred on the edge, kept unconstrained to a screen), restyle on a settings change, hidden on stop.
- Collection behaviour: the flag set chosen by Issue 00 (E3, E4). Starting candidate: join all Spaces, transient, ignores cycle. A normal-level window does not ignore the cycle by default, so it must be set explicitly.
- If Issue 00 (E5) shows that ordering relative to a gone or off-screen id puts the panel at the front of the level, the panel is hidden when its target id is not in the on-screen list. Otherwise no guard is added.

**Re-ordering without a change of state (the restack signal).**
- The Engine keeps an observed restack counter that is not part of the core state and is not persisted. The border's drawing includes it, so a bump redraws and orders the panel above its current target again even when nothing else changed.
- It is bumped:
  - after the effect dispatcher completes a focus effect (G1). The model changes when the state changes, before effects run, so without this every koko focus (switch, send, cycle, the sibling branch, bringing a window into the active workspace, focusing the already-focused window) orders the border before koko's own raise and leaves it thin. The dispatcher counts completed focus effects today but has no completion callback, so it gains one. **This trigger lands with the level change (Issue 03)**, so the nightly never ships a thin border after every koko focus;
  - after every handled activation, whether or not it changed the state (G2), from the Engine's processing of an activation;
  - on every mouse-up (G5: a press and release coalesced into one turn would otherwise leave no redraw). Today a mouse-up reaches the Engine only as a scan request, and a pointer-up event only when a window was grabbed, so the pointer service gains a mouse-up entry point on the Engine.
  - G2 and G5 are Issue 04.
- G3 (an order that lands before the window server finishes a raise): a delayed second order is added only if Issue 00 (E2) shows an immediate order does not stick, using the delay E2 measured.
- G4 (a raise with no notification at all) is accepted: it leaves a thin border until the next event, never a crossing. Option 5 is added only if E2 shows gaps the owner notices.
- G6 (Spaces, Mission Control): handled as Issue 00 (E4) decides. Either the panel stops joining all Spaces, or koko observes the active-Space change and re-orders or hides. Nothing public reports Mission Control exit.

**The drag tracker skips the border's window.**
- The pointer's reading of the on-screen window list skips the border panel's own window id before the window under the cursor and the windows near the cursor are chosen. The core functions take the ids to skip. The pointer service gets the border's window number through a closure the composition root wires from the focus border service; neither knows the other today.
- The filter names the border's window id, not koko's pid. A pid filter would change the documented behaviour of a press over the Settings or setup window: today it arms nothing, and with a pid filter it would grab the tracked window underneath.
- This change is safe while the border is still at layer 3 and lands first.

**The e2e harness and the smoke scripts.**
- **One rule identifies the border, with no target needed.** Most callers (shown borders, the frame sets, the desk oracle, the native helper's top window, the drag planner, the smoke overlays) do not know which window is outlined. And at layer 0 the rule must tell the border from koko's normal-level Settings and setup windows. The rule: a koko-owned on-screen window whose frame equals some other on-screen layer-0 window's frame outset by half the configured border width, ±2 pt. The border check that knows its target keeps checking that exact window. If Issue 00 switches to option 3 (stroke fully outside), the outset in the rule changes with it.
- The layer-0 window sets the harness compares exclude that window: the frames-held and window-frames fixtures and the desk oracles (owner windows still, windows off every display).
- The native helper's top window at a point and its drag planner's neighbour checks skip it.
- The smoke scripts use the same rule: the koko overlays, the bare-point and covers checks (otherwise the smoke would move koko's border by Accessibility to clear a point), and the displays smoke's frames per screen. The zones smoke's "no overlay" check must not turn true because an open Settings window is at layer 0.
- Not changed: the join oracle's unmanaged windows (no consumer outside its tests) and build-01's window list (read while koko is not running). Both are inferred by the review, and the implementer re-checks them.
- These changes are safe at layer 3 and land before the level change.

**No new ADR.** The ordering uses public AppKit, so no private API is added. That an AppKit window number equals the CoreGraphics window id of another process's window is undocumented: Apple's documentation is contradictory, and three open-source projects rely on it. A manual check records it, to re-verify on each macOS major, beside ADR-0004's own "verify on each macOS major" item.

**Docs updated with the level change.**
- The focus-border spec:
  - "The border never gets in the way" says the border sits in the stack directly above its window and is skipped by the drag tracker by its window id;
  - the fixed-values row for the level changes;
  - the Open points on Spaces and on the panel's level are rewritten from Issue 00's results;
  - the multi-display section says what E6 showed, or that it was not run.
- The zone-resize spec's paragraph on overlays above the normal layer: Issue 01 adds that the border is skipped by its window id, and Issue 03 takes the border out of the list of overlays above the normal layer. Its "Not covered" entry on a layer-0 border of another app stays, since that is about JankyBorders.
- The drag-and-snap spec's JankyBorders example stays as written: it is about another app's border.
- The focus-border spec's "Not covered" entry on activating a parked member says the stale border lasts "until the next focus change". The stale-focus re-check found it lasts about one scan (`evaluation.md`, section 6, H7). The sentence is corrected only after the implementer re-reads that path.

**Multiple displays, per behaviour.**
- The ordering: no Swift test uses more than one display for it. It is hand-checked on the second display only if Issue 00 runs E6 (arrangement A). Arrangement B and three displays are not checked.
- The panel frame across a display edge: already tested in the focus-border tests on fixture A, for the frame only. Whether the frame still holds at the normal level is part of E6.
- The drag tracker skipping the border: core and platform tests on one display. The e2e drag scenarios cover two screens only as far as the scenarios named in Issue 02 and 03 do.
- The restack counter: tested on one display. It is hand-checked on the AW2724HF only if E6 ran.
- The display spill (the outer half of the stroke on the adjacent display) is unchanged and stays an open point.

## Testing Decisions

A good test here checks what the owner would see or what koko would do: the model a state projects, whether a press arms a drag, which ordering request the border makes. It does not check how the panel stores things internally. Every seam below needs no real desk. The owner confirmed these four seams on 2026-12-01.

1. **The focus border model** (core). The model carries the outlined window's CG id. It is nil when nothing is outlined. Two windows at the same frame give different models, and a native-tab swap (same window key, new id) changes the model. Prior art: the existing focus-border model tests.
2. **The drag tracker** (core, and platform with fakes). A layer-0 entry with the border's id in front of a tracked window does not stop a press from arming that window. A press in the ring just outside the edge still finds the resize candidate. A press over another koko layer-0 window (Settings) still arms nothing. This is the regression test for the JankyBorders problem, and it can land while the panel is at layer 3. Prior art: the window-under-cursor tests and the Engine pointer tests.
3. **The border service with an injected ordering seam** (platform):
   - a drawing with an id asks to order above that id;
   - a bump of the restack counter with an unchanged model asks again;
   - a nil model asks for removal;
   - a changed id at the same frame asks for the new id;
   - the real panel, constructed but never shown, is at the normal level with the chosen collection behaviour.

   Prior art: the existing focus-border tests construct a bare panel without showing it. They cover only the frame, so the panel's configuration has to move into the panel type to be testable. No test drives the service through its observation loop yet, so these tests need a small new helper that waits for a draw. The Engine itself is built on the existing fakes, as in the Engine observing tests.
4. **The restack counter** (platform, Engine with fakes). It is bumped after a completed focus effect (Issue 03), after an activation that changes nothing, and on mouse-up (Issue 04). Prior art: the Engine observing and Engine pointer tests, and the existing fake scheduler for a delayed second order.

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
