VERDICT: APPROVED

Re-review, round 2, of the fixes in `git diff 5fd92d4..HEAD` (HEAD cea32ac) on branch issue/06-moving-a-window-to-another-display-moves-its-workspace.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | windows-come-and-go.md:97 now reads `corner case` · `tested` · `multi-display`. zones-drag-and-snap.md:109 keeps the tag and says it covers only the Issue 22 mid-drag part (`scripts/smoke.sh zones`), and that the move at the drop has not been checked by hand. That matches the section's own Hand checks text. |
| 2 | minor | resolved (one part partly pinned, see new finding 1) | Three new `CrossingDisplaysTests` cases, each on A and B, all pass. The tab-swap case gives the Terminal window a new id (12) centred on the AW and checks `binding.windowID == 12`, the target owner, the same MemberID, the free placement and the display. Within one observation that only happens through `case .crosses` in the tab-swap loop (`WorkspaceState+Observed.swift:205`). The `lastFocused` case seeds `source.lastFocused = memberID` and checks nil after the crossing. That pins `Membership.swift:39`. The `target == source` case checks owner, member id, current placement and display, but those also come out the same if the branch is removed (see new finding 1). |
| 3 | nit | resolved | zones-drag-and-snap.md:201 now says "a move whose centre stays on the window's own display (the cursor alone on the other one) changes nothing at the drop". |
| 4 | nit | resolved | I recounted the tag lines in displays.md: 20 core / 4 corner case / 1 safety, 5 `untested`, 4 `hand-checked`. That matches README.md:57. windows-come-and-go.md: 7 / 4 / 3, 1 untested, 4 hand-checked, which matches README.md:52. The new gap, "Only the main display switches", is accurate. |

No test was weakened or deleted: the diff only adds lines to `CrossingDisplaysTests.swift`. The four files changed outside `.scratch/` are the ones the findings named, so this is not scope creep.

## Acceptance criteria re-checked

- [met] docs/spec/windows-come-and-go.md, docs/spec/zones-drag-and-snap.md, docs/spec/displays.md and docs/spec/focus-border.md state the crossing rule and its multi-display status; `focus-border.md:171` no longer says a window dropped on another display stops being tracked. — The fixes change only tags and wording: windows-come-and-go.md:97 drops `hand-checked`, zones-drag-and-snap.md:109 and :201 are clearer, and both still state the rule and its status. displays.md and focus-border.md are unchanged since round 1, where they were met. The README counts match the pages.
- [not met] Manual check after install (owner, MacBook plus AW2724HF; recorded in Comments): `scripts/smoke.sh displays` passes in arrangements A and B, as in Notes. A window dragged from the MacBook to the AW stays visible, `command koko state` lists it in the workspace `kk.shown_on(<AW key>)` names, and a switch on the MacBook leaves it in place. — Still not run. It is the owner's check after install and is not in this review's scope. The fixes do not touch `scripts/smoke/displays.py` or `smoke.sh`.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with 0 warnings. `scripts/lint.sh` exit 0. `scripts/test-file.sh Tests/KokoCoreTests/CrossingDisplaysTests.swift` exit 0 (11 tests, all passed). The fixes change no source code, so no other test file is affected. The full suite is deliver's to run.

## Findings

1. nit — Tests/KokoCoreTests/CrossingDisplaysTests.swift:243: the `target == source` test does not pin the branch it was added for. If `cross` dropped the `target == source` condition, `moveMember(member, from: i, to: i, …)` would remove the member and add it back with the same id, the same current placement and the same display, so every assertion here would still pass. Only the member's placements in other configurations and the workspace's `lastFocused` would differ. Fix: seed a placement in a second configuration (as the first crossing test does) and set `lastFocused = memberID`, then expect both to survive.

## Checks run by this review

- Typecheck: `swift build --build-tests` exit 0, no warnings; `scripts/lint.sh` exit 0.
- Tests: `scripts/test-file.sh Tests/KokoCoreTests/CrossingDisplaysTests.swift` exit 0.
- Recount: grep of the tag lines in docs/spec/displays.md and docs/spec/windows-come-and-go.md.
- Not checked: I did not run the new tab-swap and `lastFocused` tests against code without those branches. I traced them instead: the tab-swap case can only cross through the `.crosses` arm of the swap loop, and `lastFocused` is only cleared at `Membership.swift:39`. The full suite and `scripts/smoke.sh displays` were not run.
