# 03: A seated app's new window on the other display leaves the keyboard alone

**Status:** resolved

**Blocked by:** 02

**What to build:** See `../spec.md`, owner decision 4 (2026-11-25). Today a new window of an app that the other display's workspace seats (and the shown one does not) joins that workspace, goes to the seat's zone and takes the keyboard (daily-workflow-gaps Issue 18; `WorkspaceState+Seats.swift:87-114`, `WorkspaceState+Observed.swift:294-301`). From now on it still goes there, but the keyboard stays where it was, and a HUD says where it went.

Multi-display: only exists with two or more displays; core tests on fixture A. Not hand-checked on two monitors.

- [x] Core: the seated-newcomer path returns the restore into the seat zone and an `.announce("<app> opened in <workspace name> on <display name>")`, and no focus effect; `focusedDisplay` is unchanged (core tests; the Issue 18 tests that expected the focus change because the decision changed: list them in Comments).
- [x] An app rule still wins over a seat (unchanged; one test keeps it pinned).
- [x] Docs: `docs/spec/windows-come-and-go.md` (A seated app's new window goes to its seat on the other display), `docs/spec/build-mode-and-templates.md` (Seating bullet).
- [x] `swift test`, `cd e2e && bun test && bun run typecheck` pass.

## Comments

### Build (2026-11-25): tests changed and why

Shape: the seated-newcomer path no longer goes through `followAppRules` (which made the window the decider and focused it). A new `seatNewcomerAway` (`WorkspaceState+Seats.swift`) joins the window to the seat's workspace as a window of the display that shows it, snaps it into the seat zone (`seatNewcomer`, the restore) and announces "<app> opened in <workspace name> on <display name>"; `apply` adds those effects to the other seat restores.

Changed because the decision changed (the keyboard stays):
- `SeatsTests` "on fixture A a new window of an app seated in the workspace the MacBook shows, opening on the AW2724HF, goes to that seat on the MacBook and takes the keyboard" (both directions) became "… goes to that seat on the MacBook, leaves the keyboard alone and says where it went": effects `[.restore, .announce("Terminal opened in Workspace 1 on Built-in Retina Display")]` (Notes / Workspace 2 / AW2724HF the other way), no `.focus`; `focusedDisplay`, `focusedWindow` and the seat workspace's `lastFocused` unchanged. Displays named as in `MoveWorkspaceTests`.
- `SeatsTests` "on fixture A a seated app's new window opening on the other display while the left button is down waits, then goes to its seat once the button is up" and "two new windows of a seated app opening on the other display in one observation: …" keep their names; each expects the announce (app and display unnamed, so the bundle id and display key) in place of the `.focus`; the first also checks `focusedDisplay` stays on the AW2724HF.
- `EngineEveryDisplayTests` "on arrangement A a seated app's new window opening on the AW2724HF is restored into its seat on the MacBook and focused" became "… and not focused" (no `.focus` call).
- Unchanged and pinning criterion 2: `AppRulesTests` "an app rule wins over a seat in the workspace the other display shows" (rules to 2 and 1). Unchanged: "in one observation a seat-moved new window followed by a ruled one whose hidden workspace replaces the seat's: the ruled one decides and the seated one parks in its zone" (the seated window is now restored, then parked by the ruled one's switch; its announce still names the workspace that ends hidden, a rare case left as is).

Not hand-checked: whether macOS gives the new window the keyboard by itself (the next scan's frontmost window would then move `focusedDisplay`). Multi-display: fixture A core tests, arrangement A Engine test; not hand-checked on two monitors.

### Open question for the owner (review round 1, finding 3)

koko emits no focus for this window and leaves `focusedDisplay` alone in the scan where it opens. When the app is in front (⌘N, a Dock click), macOS normally makes the new window key anyway; koko then moves it to the seat on the other display, and the next scan's `takeFrontmostFocus` (`WorkspaceState+Observed.swift`) makes that display the focused one, so the keyboard follows the window. Decision 4 wanted the keyboard to stay. Two options: (a) koko gives the keyboard back to the window focused before the new one opened; (b) accept that macOS decides. Hand check on two monitors: ⌘N in a seated app on the display that does not seat it, then note which window has the keyboard. Not recorded yet.

### Deliver (2026-11-25, branch `issue/03-a-seated-new-window-on-the-other-display-leaves-the-keyboard`)

Reviews: round 1 CHANGES_REQUESTED (`work/03/review.md`), a fix round ran, round 2 APPROVED (`work/03/review-2.md`). Deliver fixed round 2's one nit: the multi-display Seats bullet in `docs/spec/build-mode-and-templates.md` now says "koko focusing nothing" instead of "leaving the keyboard where it was". Docs only, shipped without a re-review.

Tests: `swift build --build-tests && scripts/lint.sh` exit 0. Full suite at 4f2d9706: `swift test` 1234 tests in 83 suites passed; `bun test` 304 pass, 1 skip (kh selftest, binary not built), 0 fail; `bun run typecheck` exit 0; exit=0 (log `test-logs/explicit-seats/03-deliver.log`). The two-monitor hand check and the owner question above stay open.
