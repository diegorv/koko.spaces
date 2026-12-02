VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | blocker | resolved | `SendTests.swift:393-395` clears `unansweredRestore` in the expected state only; the `effects == []` and `workspaces` checks are unchanged. `scripts/test-file.sh Tests/KokoCoreTests/SendTests.swift` exit 0, 17 tests. |
| 2 | major | resolved | `docs/spec/parking-and-rescue.md:191` now says a free window's placement follows another app's move, lists where shown frame and placement still differ (zoned, show all, relaunch, button down, macOS's answer), and cites `ObservedTests."a free window moved on the main display stays a member, shown at its new frame, which its placement follows"`, which exists and passes. |
| 3 | minor | resolved | `docs/decisions/open-questions.md:45` has the `_Revised (owner, 2026-11-23, daily-workflow-gaps Issue 14):_` line; it matches the code (`refresh`/`followMove`). |
| 4 | minor | resolved | `OtherAppMovesTests.swift:150-175` adds the two guard tests. My own probes: removing `!observation.isLeftMouseDown` (`WorkspaceState+Observed.swift:455`) fails "a frame seen with the left mouse button down does not become the placement" at `:158`; replacing `drag.grab?.window != key` with `true` fails "a frame seen while koko's drag holds the window does not become the placement" at `:172`. Sources restored with `git checkout` after each; worktree clean. |
| 5 | minor | resolved | `docs/spec/zones-drag-and-snap.md:204` now says the race lasts until an observation has seen the window since the restore landed, and that a restore leaving the window in place posts no Accessibility notification. The optional Engine mitigation was declined with a reason (Engine behavior beyond the Issue, not reproduced); the review asked "at least reword", so the wording fix is enough. |
| 6 | nit | resolved | `docs/spec/zones-drag-and-snap.md:103` lists "whose workspace is shown". |

## Acceptance criteria

- [met] A core test: the frames koko gives a window itself (a switch's restore, parking, the move below the bar, a ⌃⌥⌘→ move) never become its free placement, and a frame seen while koko's own restore of that window is pending does not either. — `OtherAppMovesTests` 10 of 10 pass (exit 0), now with the button-down and drag-hold guards covered as well; each new test fails under its guard mutation.
- [met] The specs say a free window's placement follows a move or resize by any app, and zoned windows do not. — `parking-and-rescue.md:191` is fixed and cites the renamed test; `zones-drag-and-snap.md`, OQ-12 and the other specs the branch touched agree. One older sentence in `displays.md:149` reads stale (finding 1 below, minor).
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0; `scripts/test-file.sh` exit 0 for SendTests (17), OtherAppMovesTests (10), ObservedTests (42), the files the fixes change and those of the code the branch changes. The full suite is deliver's to run.
- [not met] Manual check after install (agent on the owner's Mac, recorded in Comments): a free Chrome window moved by AppleScript bounds, and another moved by Accessibility, each stay at the new frame after a switch away and back and after a ⌃⌥⌘→/← round trip, on the MacBook and on the AW2724HF. A zoned window moved by AppleScript goes back to its zone after a switch. `scripts/smoke.sh displays` passes 3 runs out of 3 (it runs A and B). Never close T3 Code or Herdr. — Runs after install, in deliver; nothing recorded in the Issue's Comments yet. The hand check should also watch for the race in `zones-drag-and-snap.md:204`.

## Findings

1. **minor** — `docs/spec/displays.md:149`. "On the display that restores it, an observation of the window, the move below the bar included, does not change a free placement centred on another display" is no longer true for another app's move: after the mapped restore is answered, a move by Raycast or a script on the target display now replaces that placement with a free frame on the target display (`followMove` at `WorkspaceState+Observed.swift:487-494`). Not introduced by the fixes and not raised in round 1. Fix: say that koko's own observations (its restore's answer, the move below the bar) do not change it, and that another app's move does (link to `[A free window keeps the frame another app gives it](zones-drag-and-snap.md#a-free-window-keeps-the-frame-another-app-gives-it)`).

## Checks run for this review

- Typecheck: `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0.
- `scripts/test-file.sh`: SendTests exit 0 (17), OtherAppMovesTests exit 0 (10), ObservedTests exit 0 (42).
- Mutation probes on the two guards (finding 4 of round 1): each fails its new test; sources restored, `git status` clean.
- Fix diff (`86c45d1..HEAD`): only tests, docs and the review file changed; no source changes, no test weakened or deleted (the SendTests change narrows the expected state by the one field the observation is meant to clear). No scope creep.

## Resolution

1. Fixed. `docs/spec/displays.md` now says koko's own observations (the frame macOS answers the restore with, the move below the bar) do not change a free placement centred on another display, and another app's move or resize on the restoring display does, linking to [A free window keeps the frame another app gives it](../../../../../docs/spec/zones-drag-and-snap.md#a-free-window-keeps-the-frame-another-app-gives-it).
