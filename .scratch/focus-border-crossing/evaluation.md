# F5: independent evaluation of the focus-border crossing fix

Evaluator: fresh agent, no part in either exploration. Repo read at `main` `a1682097`. Nothing built, run or edited; no window touched.

Labels: **read** = I read it in the code or a document myself. **claim** = taken from a report, not re-checked. **inferred** = my reasoning, not read or measured. **unknown** = only a live check on the Mac can tell.

## 1. What I checked myself

| Fact | Where | Status |
|---|---|---|
| Panel is `.floating`, `[.canJoinAllSpaces, .transient]`, click-through, `orderFrontRegardless()` on each draw | `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift:38-42`, `:86` | read |
| A draw is skipped when the drawing equals the last one, so ordering runs only on a frame or style change | `FocusBorder.swift:71` | read |
| `Drawing` holds only the frame and the style; the model drops the window it had in hand | `FocusBorder.swift:14-17`, `Sources/KokoCore/Drag/FocusBorderModel.swift:16-26` | read |
| `windowUnderCursor` / `windowsNearCursor` take layer-0 entries with no owner filter | `Sources/KokoCore/Drag/WindowUnderCursor.swift:13-24` | read |
| A mouse-down over an entry with no tracked binding arms nothing (`drag = .idle`) | `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:13-19`, `:213-222` | read |
| The pointer service reads the on-screen list on down, on each drag step and on up | `Sources/KokoPlatform/Pointer/PointerService.swift:170-205` | read |
| An AX focus change sends `.activated` at once with no frontmost check; an app activation only requests a scan | `Sources/KokoPlatform/Observing/LiveObservationTriggers.swift:109-117` | read |
| No `activeSpaceDidChangeNotification` observer | `LiveObservationTriggers.swift:47-68` | read |
| Each scan request cancels the one in flight; the post-scan activation uses the scan's frontmost pid and window | `Sources/KokoPlatform/Engine/Engine+Observing.swift:68-99` | read |
| `takeFrontmostFocus` changes nothing for an untracked, parked or missing frontmost window | `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:781-789` | read |
| `activate` branches, including the sibling branch that sets `focusedWindow` before the `.focus` effect runs | `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:29-58` | read |
| The probe ordered a `.normal` panel with `[.canJoinAllSpaces, .transient]` above and below a foreign window id, checked by its neighbours in the CG list | `probes/order-relative.swift` in the claude worktree | read (the script); its result is a claim |
| e2e finds the border by `layer === 3`; `windowFrames` takes every on-screen layer-0 window; smoke takes koko windows with `layer != 0`; `kh topWindow(at:)` takes the first layer-0 window with alpha > 0 | `e2e/scenarios/fixtures.ts:917-919`, `:1064-1080`, `scripts/smoke/kk.py:551-553`, `e2e/native/kh/Windows.swift:53-55` | read |
| The spec says a press over koko's own setup window "arms nothing" because koko never tracks its own windows | `docs/spec/zone-resize.md:136` | read |
| Both exploratory tests, as written | codex worktree | read; the 3 failures are a claim from the brief |

Not re-checked, used as claims: scan timeouts (3 s + 1 s), `LiveWindowSystem.swift:29` (only `.regular` apps are scanned), `EffectDispatcher` focus ordering, every H5 code path, every JankyBorders line reference, all of F4's web sources.

## 2. The defect, restated

One mechanism (read): the panel is in CG layer 3 and app windows are in layer 0, so the border is painted over any layer-0 window that overlaps the outlined window's edge. No state fix removes this, because it also happens when koko's state is right (a Chrome bubble, a free window, a second window of the same app, an untracked app's window in front of the focused zoned window).

The stale-focus cases (H1 to H8) only widen the time window in which the wrong window is outlined. They do not create the crossing.

One thing neither exploration states plainly (inferred): once the panel sits at the target's own position in the stack, a missed re-order can no longer cause a crossing. Other windows move to the front of the level, never into the middle, so a panel left behind is always under whatever covers its target. The failure of a missed re-order is a thinner or partly hidden border.

## 3. The options

### Option 0: change nothing, document it

- Removes: nothing.
- New failures: none.
- Size: one spec paragraph.
- Unknown: none.
- Judgement: the owner reported it as a defect and the cause is certain. Rejected, but it is the fallback if Issue 00 shows that relative ordering does not hold visually.

### Option 1: stay at layer 3, hide or cut the border when something covers the target

- Removes: the crossing for windows koko can list above the target, after a delay.
- How: `CGWindowListCopyWindowInfo(.optionOnScreenAboveWindow, target)`, intersect with the ring, then hide the panel or mask out rectangles.
- New failures:
  - There is no public "window reordered" event (F4 section 5, claim, from the SDK headers). So this needs a poll. Between two polls the crossing is still visible on every raise. The defect gets shorter, not removed.
  - The list above the target contains every layer above 0 and any invisible full-screen helper window other tools keep (inferred; common with screenshot and cursor tools). Each needs a rule (layer, alpha, size), or the border disappears for good.
  - A rectangular cut-out against a rounded, shadowed window looks wrong; hiding the whole border whenever anything overlaps removes it in accordion zones, where overlap is by design.
- Not affected: drag tracker, e2e and smoke harnesses, Mission Control, Spaces. This is its one real advantage.
- Size: largest of the public options (poll loop, filter rules, mask drawing, tests for each rule).
- Unknown: which helper windows sit above the target on the owner's Mac. If wrong: a border that never shows.
- Judgement: most code for a partial fix. Rejected.

### Option 2: panel at the target's level, `order(.above, relativeTo: targetCGWindowID)`, stroke centred as today

- Removes: every crossing case in section 2 and in H1 to H8, by construction, as long as the window server honours the call. Windows in front of the target are in front of the border.
- New failures:
  1. **Drag tracker (certain, read).** The panel's bounds cover the whole target. Without a filter, every press on the focused zoned window grabs the panel, finds no tracked binding and arms nothing: the focused window can no longer be dragged to a zone, a click no longer hides the border, and the mouse-up no longer re-orders. This is the JankyBorders problem, made worse. The filter must name the border's own window id, not koko's pid. Exploration 1 proposes skipping koko's pid; that would change the documented behaviour of a press over the setup or Settings window (`zone-resize.md:136`): the press would grab the tracked window underneath. Exploration 2 is right on this point.
  2. **Harnesses (certain, read).** `borderProblems` and `shownBorders` find no border (they filter `layer === 3`); `windowFrames` / `framesHeld` start reporting the border as a window that moved or is gone; `kh topWindow(at:)` returns the panel for any point over the focused window, so grab points and "hits a window" checks change (claim for the callers, F1); smoke `koko_overlays` no longer returns the border. All must change before or with the level change.
  3. **Raise race (inferred from F4 section 2).** A raise moves the target to the front of its level and leaves the panel where it was. Until the next re-order the inner half of the stroke is hidden: a border of half the width. No crossing.
  4. **Target id gone or swapped (unknown).** Ordering relative to an id that just closed, or that a native tab swap replaced, may put the panel at the front of the level, which is a crossing again for a moment. The drawing must carry the id so a swap redraws, and the code may need to hide the panel when the id is not on screen.
  5. **System features that list layer-0 windows (unknown).** A normal-level window defaults to `.managed` (F4, documented), so it would be a Mission Control thumbnail; `.transient` is documented to hide it there, and the probe kept `.transient`, but what the panel does after Mission Control closes is unknown. `.ignoresCycle` is the default only for non-normal levels, so it must be set. The ⌘⇧4-space window picker and screen-sharing pickers may select the panel instead of the window under it. Stage Manager is unknown.
  6. **Spaces (unknown).** With `.canJoinAllSpaces` at layer 0 the panel appears on a Space where the target is not, at an unknown stack position. Today that case is "a border over everything"; after the change it is "a ring somewhere in the stack", or nothing.
  7. **Child windows of the target (unknown).** The point of ordering above is that Chrome bubbles and sheets, which AppKit keeps above their parent, stay above the panel. Whether the window server puts a foreign window between a parent and its children, and keeps it there, was not probed (the probe targets were Spotify and a KokoBrain window).
- Size: medium. Core: the model carries the target's CG id (ADR-0004 binding). Platform: level, ordering call behind a small seam, a restack signal that bypasses the `drawn` dedup, the border's id removed from the pointer's window list. Harness: four or five filters. Docs: `focus-border.md` ("never gets in the way", fixed values, open points), `zone-resize.md:136`, `zones-drag-and-snap.md:222` (claim).
- Private API: none. But the behaviour is undocumented: Apple's `windowNumber` page says it is not the window server's number, while other headers imply one shared number space (F4 section 1, claim). Three open-source projects depend on it. It needs a line in the "verify on each macOS major" checklist next to ADR-0004's.
- Cost if the unknowns go wrong: 4 and 6 cost a guard each. 5 costs a flag choice, or the owner accepts a picker quirk. 7 going wrong means the border still crosses the focused app's own bubbles, which removes the main reason to prefer above over below. 3 going badly (visible half-width flicker on every ⌘Tab) costs a delayed second order call or a check loop (option 5 below).

### Option 3: same, ordered below the target, stroke fully outside the edge

- Removes: the same crossings as option 2, and child windows are no longer a question, because everything that belongs to the target is above the panel.
- Advantages over 2:
  - Inside the window the target is still the first layer-0 window under the cursor. If the tracker filter were ever wrong, only the ring is affected. The same holds for the screenshot window picker and any other tool that hit-tests the CG list.
  - The ring can run under the window's corners, so it fits any corner radius (JankyBorders' approach; claim).
- New failures:
  1. Tracker and harness changes as in option 2. The ring still takes presses just outside the edge, which is exactly the documented JankyBorders case (`zone-resize.md:152`), so the id filter is still required.
  2. **Look change (certain).** The spec says half the width lies over the window. Fully outside doubles the spill onto neighbouring zones and onto the adjacent display (an open point today), and a window whose edge touches a display edge shows no border on that edge. With the default padding the owner would not see this; with padding 0 a tiled window loses its outer sides (inferred from the geometry).
  3. **Shadow (unknown).** The target's shadow is drawn over anything below it, so the ring may be darkened next to the edge (inferred; JankyBorders users describe this look, from memory, not checked).
  4. **Translucent targets (inferred).** Whatever lies under a see-through terminal window shows; the ring must stay outside the window rect, which gives up the corner trick for those windows.
  5. **Raise race is worse than in 2 (inferred).** After a raise the panel stays under every window the target jumped over. Where those windows overlap the ring, the border is missing there until the re-order. With tiled zones and gaps this shows rarely; with overlapping free windows it shows as gaps in the border.
- Size: as option 2 plus the geometry change, its tests (`FocusBorderTests` frames) and the spec's "Look of the border".
- Cost if unknowns go wrong: a dull border (3) is a visible quality loss with no fix other than going back to above.

### Option 4: SkyLight ordering and reorder notifications (JankyBorders' way)

- Removes: the crossings, and the raise race, because event 808 arrives when the target is reordered.
- New failures and costs:
  - A second private-API ADR. ADR-0004 accepts one exported symbol in one C target; this adds a connection id, transactions, per-window notification requests and a notify proc.
  - JankyBorders' sub-level read is a raw mach message whose ids changed on macOS 26 (claim, both explorations). yabai removed borders in v6 citing this whole class of problems (claim, F4).
  - Mission Control, Stage Manager, flicker with `order=above` in Firefox, borders tiled by Sequoia's tiling are all open issues in JankyBorders (claim, F4). Private ordering does not solve them.
  - Tracker and harness changes are the same as in option 2.
- Size: largest. New C target, event plumbing, version checks.
- Unknown: whether SkyLight calls work on an AppKit panel's window number on macOS 26 and 27. If wrong after a macOS update: no border, or a misplaced one, until a release.
- Judgement: only its event 808 is worth having, and only if Issue 00 shows the public triggers leave a visible gap. Even then the smaller step is option 5.

### Option 5 (added): option 2 plus a cheap order check while the border is shown

- `NSWindow.windowNumbers(options: [.allApplications])` returns all on-screen ids front to back, public, median 0.15 ms on this Mac (F4, measured there, one sample). A check a few times per second, only while a border is drawn, can see "panel is not directly above its target" and re-order.
- Removes: the gaps the event sources leave (section 4), without private API.
- Cost: a timer in a service that today has none; a wake-up a few times per second while a border shows; latency equal to the period.
- Judgement: not in the first cut. Add it only if Issue 00 experiment E2 shows gaps the owner notices. It is the escalation step before option 4.

### Options I looked for and discarded

- Parent/child attachment: same process only (documented, F4). Not possible.
- Hiding the border whenever the focused app is not frontmost: does not help the correct-state cases (bubble, free window of the same app).

## 4. Re-order opportunities koko already has, and the gaps

For options 2, 3 and 5. "Re-order" means calling `order(_:relativeTo:)` again with no change in the drawing.

Already there (read, traced in code, not observed live):

| Event | What happens today | Use for re-order |
|---|---|---|
| Any change of the model (focus moved, frame changed, drag, view) | `draw` runs and orders the panel | Yes, as soon as the drawing carries the window id, so that two windows at the same frame differ |
| Mouse-down over any shown tracked member (always-on listen-only tap) | drag is armed, model is nil, panel ordered out | n/a |
| Mouse-up | drag idle, model back, panel ordered in again, then a scan | Yes: this covers the click that raises the target or another member. It works only if the tracker filter is right (option 2, failure 1) |
| Post-scan `.activated` after ⌘Tab or a Dock click | model changes from nil or another window to the target | Yes, and late enough that the raise is done (inferred) |

Gaps, each needing an explicit restack signal because the state does not change:

| Gap | When | Visible result if missed (option 2) | Hook |
|---|---|---|---|
| G1 | koko's own `.focus` effect when `focusedWindow` was set before the raise (sibling branch `Activated.swift:46-51`, `bringIntoActiveWorkspace`), or a focus of the window that is already focused | Half-width border until the next event; the feedback `.activated` changes no state, so nothing redraws | After the dispatcher completes a focus effect (`EffectDispatcher` counts them, `completedFocusCount`) |
| G2 | An AX focus or main-window notification, or a post-scan activation, that names the window already focused (back from a window koko never noticed) | Half-width border | Re-order on every handled `.activated`, changed or not |
| G3 | AX-first path: the order call lands before the window server finishes the raise | Half-width border, no later event | One delayed second order, or option 5. Delay unknown |
| G4 | A raise with no notification at all (an app raising its own window from code; ⌘` in an app that posts nothing) | Half-width border until the next click or focus change | Only option 5 or 4 |
| G5 | Mouse press and release coalesced into one observation turn (F2, inferred) | No re-order after the click | Do not rely on hide/show; send the restack signal on mouse-up |
| G6 | Mission Control exit, Space change | Unknown | `activeSpaceDidChangeNotification` for Spaces; nothing public for Mission Control |

G1, G2 and G5 are cheap and belong in the first cut. G3 and G6 are decided by Issue 00. G4 is accepted unless the owner sees it.

## 5. Verdict

**Option 2**, gated by Issue 00, with **option 3 as the named fallback** and **option 5 as the named escalation**. Option 4 stays out.

Reasons:

1. It is the only public option that removes the crossing by construction instead of chasing it. After it, a wrong focus state or a missed re-order cannot cross a window.
2. Its worst known failure is mild (a half-width border for a moment), and milder than option 3's (missing sides).
3. It keeps the look the spec describes, so no visual decision is forced on the owner.
4. Its two certain costs, the tracker filter and the harness filters, are small, testable without a desk, and can land before the level changes, so no step leaves the desk broken.
5. Everything that could sink it is cheap to learn first: a script with its own windows, an hour of the owner's time.

What flips the verdict:

- E1 shows the panel is not kept between a parent and its child windows: option 3, if E7 shows the shadow does not dull the ring; otherwise option 2 with the bubble case documented as known.
- E3 shows the screenshot picker or Mission Control treats the panel as the window and no flag set avoids it: option 3.
- E1 shows the order is not honoured visually, or not with real apps: option 0 with the spec's open point rewritten; option 4 becomes the only real fix and needs the owner's decision on a private-API ADR.

Honest limits of this verdict: the crossing has never been reproduced, so "this fixes what the owner saw" is inferred from the mechanism. And every claim that the window server honours the order rests on one probe with an invisible 8 × 8 panel for 0.6 s against two targets.

## 6. The stale-focus cases after the ordering fix

Judged by what the owner would see once the panel is at its target's stack position.

| Case | Seen after the fix | Decision |
|---|---|---|
| Target identity in the model (not an H case) | Needed for the fix | **Same fix.** |
| H6, the part where koko sets the focus before its own raise | Half-width border after a cycle or sibling focus | **Same fix** (gap G1). |
| H4 Space change | Unknown: ring on a Space without its window, at layer 0 | **Same fix decides it**, because the level change alters this behaviour. E4 picks between dropping `.canJoinAllSpaces` and observing the Space change. No scan-on-Space-change unless E4 shows a need. |
| H1 activation waits for the scan | For about one scan, the old window keeps a border on its uncovered edges. Reads as "highlight is late", not crossing | **Leave as is.** The spec already documents the scan-then-activate order. Hiding on `didActivate` would flicker on every ⌘Tab between zoned windows. Revisit only if the owner complains about lag. |
| H2 a plain scan never clears focus | Rare (F3: an activation normally follows and clears it), and no longer a crossing | **Leave as is.** The behaviour is pinned by `CrossingDisplaysTests` for keyboard bookkeeping (claim, F3). |
| H3 background AX focus notification is trusted | Border jumps to a background window for one scan; also rewrites `lastFocused` and `focusHistory`, and can raise a sibling or switch workspaces (claim, F3) | **Independent follow-up, and the only one that matters beyond the border.** It is a focus-policy bug, not a border bug. Needs evidence of which apps send such notifications before a fix is chosen. |
| H5 failed restore leaves the window at its park point | Ring around an empty zone with no time limit | **Independent follow-up.** It is a restore problem (the Engine only logs `windowsLeftAtParkPoint`, claim). The border only makes it visible. |
| H5 clamped size, queued restore | Ring larger than the window until the next scan | **Leave as is**; documented in the spec ("follows the recorded frame"). |
| H6 activation refused after the raise | Old window keeps border and keyboard but is not in front | **Leave as is**; unverified macOS behaviour, no event to act on. |
| H7 early return for a parked member of a shown workspace | Stale border for about one scan (claim, F3) | **Leave as is** (Issue 02 wontfix). The spec's "until the next focus change" may be too strong; correct the sentence when the spec is touched, after checking F3's claim. |
| H8 AX observer registration not retried | No AX focus events for one app; scans still correct it | **Independent, low.** |
| H8 hide or minimise ghost, display spill | One scan late; 1.5 pt line on the next display | **Leave as is.** Note that option 3 would double the spill. |

### The two exploratory tests

Neither should be merged as it is. Both assert on the border model, and the chosen fix does not change the model in those scenarios. The project rule is never to weaken a test to make it pass, so a test that encodes the wrong requirement must not enter `main` first.

- `FocusBorderObservationTests` (core, H2): **drop.** It requires a plain scan to remove the border for an untracked frontmost window. That contradicts the behaviour `CrossingDisplaysTests` pins unless a presentation-only flag is added, and after the ordering fix the scenario is an invisible race. Exploration 2 itself says the assertion should move to the renderer seam.
- `staleFocusBorderWhileScanning(lateBackgroundAX: false)` (Engine, H1): **drop.** It requires the border to go as soon as `didActivate` arrives, which is a policy nobody chose and which the spec contradicts ("An app activation is applied only after the scan").
- `staleFocusBorderWhileScanning(lateBackgroundAX: true)` (Engine, H3): **rewrite, in the H3 follow-up Issue.** The fixture is faithful to `LiveObservationTriggers.handle` (read). The assertion should be on the real damage, `focusedWindow` and the workspace's last-focused member after a background app's notification, not on the border. It stays in the codex worktree until that Issue exists.

Keep the codex worktree's document as the record of the H1 to H3 reproductions.

## 7. Test seams

Highest seams that need no desk:

1. **Core, `FocusBorderModelTests`:** the model carries the outlined window's CG id; nil when nothing is outlined; a native-tab swap (same key, new id) and two windows at the same frame give different models.
2. **Platform with fakes, `EnginePointerTests` (exists) and `WindowUnderCursorTests`:** a layer-0 entry with the border's id in front of a tracked window does not stop the press from arming that window; a press in the ring outside the edge still finds the resize candidate; a press over another koko layer-0 window (Settings) still arms nothing. This is the regression test for the JankyBorders problem and can land while the panel is still at layer 3.
3. **Platform, `FocusBorder` with an injected ordering seam** (one small protocol: place above a window id, remove): a drawing with an id asks for "above that id"; an unchanged drawing plus a restack signal asks again; a nil model asks for removal; a changed id at the same frame asks for the new id. The service can be driven by an Engine built on the existing fakes, as `EngineObservingTests` does (read: those fixtures exist). `FocusBorderTests` already constructs a real `FocusBorderPanel` without showing it, so `panel.level == .normal` and the collection behaviour can be asserted there too.
4. **Engine with fakes:** the restack signal fires after a completed focus effect and after an `.activated` that changes nothing (gaps G1, G2).
5. **e2e harness self-tests** (if the fixtures have them; not checked): the border is found by koko pid plus frame, not by layer, and is left out of `windowFrames`.

Only a live check can prove:

- that the window server puts and keeps the panel directly above a foreign target, and what the user sees (occlusion by a covering window, a Chrome bubble, picture-in-picture);
- the raise race and whether a half-width border is noticeable;
- no flicker from repeated order calls;
- Mission Control, Spaces, native fullscreen, Stage Manager;
- that a click and a drag still pass through and that dragging the focused window still snaps (the e2e drag scenarios cover this after the harness change);
- anything on a second display.

For the Issue's `E2E:` line: the scenarios that use `borderProblems` / `shownBorders` (displays-01, build-01, claim from F1) plus one drag scenario on a focused zoned window. The occlusion checks are hand checks and belong in `docs/manual-checks.md`.

## 8. Issue 00: experiments on the real Mac before any implementation

Common rules for every experiment:

- A standalone Swift script in the feature's `.scratch` folder, in the style of `probes/order-relative.swift`. Not koko, no koko build.
- It creates only its own windows. The border stand-in is a click-through, non-activating panel that never becomes key. Targets and covers are windows of helper processes the script starts itself, so no real window is moved, resized, raised or closed by the script.
- It makes no Accessibility calls on other apps and sends no events.
- Never Herdr or T3 Code as a target, and never quit them. Chrome may be a target where a step says so (the owner's Chrome is a test app). Steps that need a click, ⌘Tab or Mission Control are done by the owner's hand.
- Helpers should be `.accessory` apps so the installed koko does not start managing their windows (claim: koko scans only `.regular` apps, `LiveWindowSystem.swift:29`, not re-read). Otherwise the owner quits koko for the session. While a layer-0 stand-in panel is over a tracked window, the installed koko will not arm a drag on that window; do not drag during the experiment.
- Each run logs the CG on-screen order (ids, owners, layers) at each step, and the owner notes what is seen. Screenshots only if Screen Recording is already granted to the terminal.

| # | Question | Procedure | Second display | Outcome and decision |
|---|---|---|---|---|
| E1 | Does the window server show a full-size panel directly above a foreign target, under a covering window, and between a target and its child windows? | Helper T opens a normal window and, on a key press in the terminal, a child window (`addChildWindow`, above) that reaches past T's edge, then a sheet. Helper C opens a window overlapping T's right edge, in front. The script draws a 6 pt ring panel at `.normal` with `[.canJoinAllSpaces, .transient, .ignoresCycle]` and orders it above T. Log the order and look. Repeat with Chrome as target: open a permission or download bubble and the omnibox popup by hand. | No | Ring under C and under the child and bubble: option 2 stands. Ring over the child or bubble: go to E7 and compare with option 3. Ring over C, or not next to T: relative ordering fails; stop, option 0 or the private-API question goes to the owner. |
| E2 | After the target is raised, where is the panel, and does an immediate re-order stick? | With C in front of T, the owner clicks T, then repeats with ⌘Tab. The script listens for `didActivateApplication` and re-orders at 0, 50, 100 and 200 ms, logging the order before and after each. Then it re-orders at 10 Hz for 10 s while the owner watches for flicker, and types in T. | No | Immediate order sticks: event hooks only. Only a later one sticks: one delayed second order with that delay. Still unreliable or visibly late: add option 5. Flicker from redundant calls: order only after a check that the panel is misplaced. |
| E3 | Does a layer-0 click-through panel above a window get in the way of the system? | Panel above T. The owner clicks, scrolls and drags inside T and at its edge (resize from just outside), uses ⌘⇧4 then space over T, ⌘` in the stand-in's app, and checks the Dock's window list. Repeat with the flag sets `[.transient, .ignoresCycle]` and `[.stationary, .ignoresCycle]`. | No | Pick the flag set with no side effect. If the window picker always selects the panel: owner decides between accepting it and option 3. |
| E4 | What does the panel do in Mission Control, on a Space change and next to a native-fullscreen Space? | Panel above T. Open and close Mission Control; log the order before and after and note whether the ring shows as a thumbnail or stays on screen. Switch to a second Space and back, with and without `.canJoinAllSpaces`. Put a helper window in native fullscreen and switch to it. | No (repeat on the second display only if E6 runs) | Ring visible on a Space without T: drop `.canJoinAllSpaces`, or hide on `activeSpaceDidChange`. Panel misplaced after Mission Control: re-order on the next event is enough if it is not a crossing; if it lands in front of the level, add a guard or option 5. |
| E5 | Where does the panel go when the target id is gone or not on screen? | Order above T, close T, order again with the old id. Repeat with T minimised, T's app hidden, and T on another Space. Log the order each time. | No | Panel jumps to the front of the level: the code must hide the panel when the id is not in the on-screen list. Panel unchanged or not shown: no guard. |
| E6 | Do E1 and E2 hold on the second display, and does the panel keep its frame across the display edge at `.normal`? | Run E1's helper part and E2's click part with T on the AW2724HF, its edge on the border with the MacBook, so the panel's outer 3 pt reach the other display. Log the panel's frame after `setFrame`. | **Yes** | Same result: the multi-display line in the spec can say "hand-checked in arrangement A". Different: the Issue states multi-display as not supported until fixed. Arrangement B and three displays stay unchecked. |
| E7 | Is option 3 a usable fallback? | Same helpers as E1, panel ordered below T, ring fully outside the edge and, as a second variant, running under the corners. Look at the colour next to the edge against the same ring above T, at the corners, and with T at 80% window alpha. Raise T from behind C and note the missing segments. | No | Colour unchanged and corners clean: option 3 is a valid fallback. Dull ring: option 3 is off the table, and option 2's weak points have to be accepted or documented. |

Run order: E1 first; a failed E1 ends the session. E7 only if E1 or E3 puts option 2 in doubt, but it is cheap enough to run anyway.

Not an experiment: the drag-tracker regression. The code path is certain from reading; it is covered by seam 2 and by the e2e drag scenarios after the change.

## 9. Suggested Issue order (for whoever writes them)

- 00: the experiments above. Blocks 03.
- 01: the drag tracker ignores the border's own window id (seam 2). Safe at layer 3; lands first.
- 02: e2e and smoke find the border by koko pid and frame, and leave it out of the layer-0 frame sets. Safe at layer 3; lands first.
- 03: the model carries the target id; the panel goes to the target's level and is ordered above it; restack signal for G1, G2, G5; flags and Space handling as E3 and E4 decided; spec, manual checks, macOS-major checklist line.
- Follow-ups, separate: H3 (focus policy, with the rewritten Engine test), H5 failed restore, H8 observer registration.

## 10. What I did not check

- No live behaviour of any kind; every window-server statement is from the probe result, F4 or inference.
- The three test failures were not re-run by me.
- The H5 and H7 code paths, the e2e callers of `topWindow`, and all JankyBorders and web references are taken from the reports.
- Whether the owner uses Spaces, Stage Manager or the window screenshot picker, and what padding he runs with; several judgements above depend on that.
