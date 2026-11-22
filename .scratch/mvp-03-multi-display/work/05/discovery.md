# Issue 05 discovery: hidden windows park at their own display's corner

Base: main at 1de69e7 (Issue 04 merged). Same work pattern as `work/04`; only what differs is listed. Core, tests, `parking.py` and two spec files; the Engine is untouched.

## Files that change (core)

- `Workspace/WorkspaceState+Switch.swift:183` `assertDesk(on:)` parks at `display`'s corner (the guard already requires `window.display == display.id`); new `parkingDisplay(of:main:)` next to `parkPosition` (`:200`): the window's own display, else main.
- `+Send.swift:51`, `+DisplayChange.swift:165`, `+Observed.swift:221` (escape re-park) park on `parkingDisplay`. Send and the display-change re-assert are equivalent today (the window is on main), kept uniform.
- `+Observed.swift:299-309` parked branch of `refresh`: new `isParkPoint(_:frame:main:)`: centre on no display, or x within `parkPointTolerance` of the computed park point's x on the window's own display. A park point records `parkedTopLeft` (not left alone, not being moved, settled); any other sighting is an escape (settled, not left alone). `:345` `isAtParkPoint` computes on the window's own display; `:358` `windowsLeftAtParkPoint` passes main as fallback.
- `+Handle.swift:30-43` `parkLanded` records only a landing that `isParkPoint` accepts.
- `+DisplayChange.swift:71-78` `adoptDisplays` clears `parkedTopLeft` on every window.
- `+Delete.swift:46`, `+Activated.swift:95-100` placement `.free(frame: lastShown, display: window.display)`; bring-in restores at `frame(_:mappedOnto: main)` and sets `display` to main.
- Doc comments: `TrackedWindow.swift:16-22`, the refresh/observe/Decision comments.

## Tests

- `ParkingGeometryTests` CornerRow: AW as the parking display in A and B.
- `MembersOnEveryDisplayTests` (fixture A, AW corner (1677, -1)): escape on the AW / on the MacBook re-parked at the AW corner; y clamped to -32 stays and records; A→B clears every `parkedTopLeft`; relaunch and show-all-end tests now expect the AW corner; delete and bring-in rows expect the placement on the AW and the restore mapped onto the MacBook.
- `ObservedTests`: replace "a parked window observed at the park point, or showing on another display, is left where it is" with its per-display version; add the besideBothSides frame-change test and a refused-y on a neighbour display test. Two tests whose "parked" coordinates are no park point under the new rule get real park points (minimized-records-nothing) or `besideBothSides` (seen-shown-forgets).
- `RandomEvents` escape picks any display (new third `SplitMix64`, `escapes`); `RandomSequenceTests` and `EngineRandomSequenceTests` gain a guard counter "a parked window seen centred on a display other than main stayed in its workspace". RandomEngineRun's `moveWindow` already moves parked windows onto any display.
- Prior art: `MembersOnEveryDisplayTests.hiddenOnTheExternalDisplay`, `ObservedTests.parkObserveAndShow`.

## Defaults taken

- `isAtParkPoint` (shown windows) keeps its x-and-y check against `parkedTopLeft ?? computed point`: the stays-false rows of the park-point table ("just below the tolerance") must keep failing.
- A sighting records `parkedTopLeft` only in a settled observation, so the observation of a display change cannot re-record the old point after `adoptDisplays` cleared it.
- The guard counter counts a non-main display only, which is the case this Issue adds.

## Risks

- Seeds may draw different events; guard counters must stay > 0.
- Relaunch `takeVisibilities` still takes a parked window centred on a neighbour display as shown (only with three displays or every corner reached; out of MVP 03 scope).
- Real Mac (`smoke.sh parking`, `desk_check`) is owner-run.
