# 08 discovery: a launch panel takes the seat meant for the document window

## Cause (traced in code)

TextEdit's Open panel passes the eligibility rule (it was placed like a window), joins and is seated: restore to the zone. When ⌘N (or `make new document`) closes the panel and opens the document window, both happen in one scan: exactly one window of the pid gone and exactly one new on a display. `decide` (`WorkspaceState+Observed.swift:146-171`) takes that for a native-tab swap: the document window inherits the panel's window key, member and zone placement, gets no `seatNewcomer` (it is not a newcomer), and `refresh` adopts its own frame. `keepBelowBar` then moves it from y 71 to 87 and, since the placement is a zone, leaves the placement alone: the state says zone, the window stays at TextEdit's frame. The spec already names this gap ("The rule cannot tell a real swap from closing one window and opening another of the same app within one scan", `docs/spec/windows-come-and-go.md:85`). `open -a TextEdit file.txt` has no panel, and a running TextEdit closes nothing, so both seat.

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:158-164` (the on-display swap branch): a swap also needs the new window to have the gone window's size (width and height of its shown frame, or of `lastShown` when parked). Native tabs share one frame; a panel and the document after it do not. Otherwise they are a close and an open, and the document window is a newcomer that `seatNewcomer` snaps. The parked/stray branch (`:165-170`) is unchanged.
- `Eligibility.swift`: no change. Decision: the launch panel stays managed (it reports `AXWindow`/`AXStandardWindow`, layer 0, settable; no field of `WindowCandidate` tells it from a document window). Recorded in `docs/spec/eligibility-and-first-launch.md`.
- Tests: `SeatsTests` (the Issue's test, one scan and two scans), `ObservedTests` (one gone and one new of another size are a close and an open).
- Docs: `docs/spec/windows-come-and-go.md` (seats paragraph, native-tab section, fixed-values row), `docs/spec/eligibility-and-first-launch.md`.

## Plan

1. Red: `SeatsTests` launch-panel test (arguments: in one scan / in two scans), `ObservedTests` size test → `scripts/test-file.sh` fails on the one-scan rows.
2. Green: size check in the swap branch → both files pass, plus `CrossingDisplaysTests`, `RescueTests`, `RandomSequenceTests` (tab-swap counter).
3. Specs.

## Prior art

- `SeatsTests."dropping a window on a zone seats its app there, and the app's next window opening on that display is restored to the zone"` (drag helper, `observe`), `ObservedTests."two window ids gone and two new for one pid count as two closes and two opens"`.

## Risks and defaults

- Every existing swap test (`ObservedTests`, `CrossingDisplaysTests` swap + crossing, `RescueTests`, `RandomEvents.swapTab`) keeps the size, so the rule holds them. A real tab switch in the same scan as a resize becomes a close and an open: the tab window rejoins free in the shown workspace (visible, recoverable).
- Size compared exactly: koko's recorded frame is refreshed from each scan, so a tab group's frame matches.
- Issue 03's AppleScript-launch failure likely has this cause (the document inherited the panel's membership, then crossed back); confirming it needs the hand check.
- The manual check on the owner's Mac is outside this build step.
