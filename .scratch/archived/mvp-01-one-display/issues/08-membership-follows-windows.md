# 08: Membership follows windows as they open, close and move

**What to build:** while koko runs, its workspaces keep up with the desk, and the menu's window counts change as the user opens and closes windows. A window that opens on the main display joins the active workspace where macOS put it, a window that closes (or whose app quits) leaves its workspace, and a window moved to another display leaves too. Locking the Mac, a wake glitch, a slow or hung app, a native-tab switch or a change of main display never empties a workspace.

**Blocked by:** 05

**Status:** resolved

**Notes:**

- **`observed` rule** (core), as in the spec's "Core rules" table:
  - Diff the observation against the state.
  - A new managed main-display window joins the active workspace with a free placement where it opened.
  - A tracked window is gone only when its CoreGraphics window id is missing from the CoreGraphics window list, or when its app has terminated (its pid is no longer running). A gone window leaves every workspace and is no longer tracked (MVP 01 always forgets).
  - The windows of an app reported as `notAnswering` keep their state; an app that answered without listing a window whose id is still in the CoreGraphics window list keeps that window too.
  - With an unchanged display configuration, a window now centred on another display leaves every workspace. When the configuration changed (plug, unplug, lid closed, another display made main), no window leaves for that reason; re-asserting the desk and remapping frames onto the new main display come in Issue 21.
  - Tab swap: exactly one window id gone and exactly one new for the same pid in one observation re-binds the same window key (AeroSpace's idea, ADR-0004).
  - Titles refresh the fingerprint only when non-empty.
  - Left-alone state is refreshed on every observation, and a window first seen minimized registers once it is restored.
  - While the session is locked, or when no display is reported, nothing joins or leaves.

  Re-parking a parked window that escaped comes with Issue 12; a left-alone member of another workspace coming back comes with Issue 18.
- **`activated(pid, focusedWindow)` event**, first branch only: when the window is a shown member, it becomes its workspace's most recently focused member. The other ⌘Tab branches come in Issue 18.
- **Engine triggers**. They are services, so they run only while trusted:
  - per-app Accessibility observers (window created, destroyed, focused, main changed, moved, resized, minimized, restored), registered on that app's worker thread (SW-5);
  - workspace notifications: app launch, terminate, activate, hide, unhide, wake;
  - display reconfiguration;
  - a cheap check of the CoreGraphics window-id set about every 2 s that asks for a scan only when the set changed.

  Callbacks feed the one ordered event stream (SW-7). A new scan cancels and replaces one in flight. Activation and focus changes produce `activated` events. The mouse-up trigger comes with dragging, in Issue 15.

**User stories:** 16 (counts change), 64, 65, 66, 67, 69, 84, 85 (observation part), 86 (memberships kept).
**Glossary:** member, managed window, tracked window, left alone, window key, live binding, fingerprint, observation, display configuration, most recently focused member, active workspace.
**Rules:** SW-4, SW-5, SW-7, SW-11, SW-12, SW-22, SW-23, SW-37, SW-40; ADR-0004.

- [x] Reducer tests: a new managed main-display window joins the active workspace with a free placement at its frame and no effects; a window whose id is gone from the CoreGraphics window list leaves its workspace and is no longer tracked; so does a window whose app terminated; a window now centred on another display, with the display configuration unchanged, leaves its workspace.
- [x] Reducer tests: every window of an app reported as `notAnswering` keeps its membership and placement; a window missing from an app's answer but still in the CoreGraphics window list keeps them too.
- [x] A reducer test: an observation in which the lid closed and the external display became the main display removes no window from any workspace.
- [x] Reducer tests: one window id gone and one new for the same pid in one observation keep the same window key, membership and placement, with the new binding; two gone and two new for one pid count as two closes and two opens.
- [x] Reducer tests: while the session is locked, and in an observation with zero displays, a window missing from the observation keeps its membership and a new window does not join.
- [x] Reducer tests: an empty title leaves the fingerprint's title unchanged and a non-empty one replaces it; minimizing marks the window left alone and restoring clears it, membership unchanged; a window first seen minimized joins once it is observed restored.
- [x] A reducer test: `activated` for a shown member makes it its workspace's most recently focused member.
- [x] Engine tests with `FakeWindowSystem` and a controllable scan: a second scan request while one is in flight cancels the first, and only the newer observation reaches the core; the window-id set check asks for a scan only when the set changed.
- [x] The random-sequence generator includes opens, closes, apps that stop answering, tab swaps, display moves, display configuration changes, locks and activations, and the invariants hold.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-17, from Issue 04's review: `Eligibility` (`Sources/KokoCore/Eligibility/Eligibility.swift`) keeps `managed` and `firstSeen` for every window ever sighted and never prunes them. The `observed` rule here should drop the entries of gone windows (window id missing from the CoreGraphics window list, or app terminated).
- 2026-11-18, branch `issue/08-membership-follows-windows`: the `observed` rule makes windows join and leave the active workspace as they open, close and move (renumbering kept, gone windows pruned from `Eligibility`, frames-only display changes keep memberships); `activated` focuses a shown member; the Engine runs AX, NSWorkspace, display and window-id-set triggers with cancel-and-replace scans, leaves a scan in flight alone on the id-set check, and sends activations after the scan that tracks the window. Full suite passed (114 tests in 16 suites plus 59 in 14, exit 0). Reviews: round 1 CHANGES_REQUESTED, fixed; round 2 APPROVED with two nits deferred (see `work/08/review-2.md`).
