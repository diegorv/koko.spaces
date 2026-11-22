# Issue 06 discovery: moving a window to another display moves its workspace

Base: main at 0d13023 (Issue 05 merged). Same work pattern as `work/04` and `work/05`; only what differs is listed. Core, core and Engine tests, smoke scripts and four spec files.

## Files that change (core)

- `Workspace/WorkspaceState+Membership.swift`: new `moveMember(_:from:to:placement:display:)`, extracted from `+Send.swift:40-48` (also `+Activated.swift:91-101`): keeps the MemberID, drops the source placements in every configuration, clears the source `lastFocused` when it named the member, adds the member and the placement in the target's current configuration, sets `TrackedWindow.display` to the passed display. Send and bring-in call it. New `cross(_:to:at:)`: adopts the frame, clears `parkedTopLeft`, sets `display`; moves the member to the workspace shown on the destination with a free placement there, except (show all, owner hidden) or (owner already shown there), which keep the workspace and replace only the current configuration's placement.
- `+Observed.swift:257-264` `Refresh.leaves` becomes `.crosses(to: Display, frame:)`; `:331-334` returns it; `Decision.leftForAnotherDisplay` becomes `crossings`; `apply` (`:199-202`) forgets only gone windows, then crosses in key order; a tab swap that crosses is crossed too. Gates unchanged (`isSettled`, `windowsBeingMoved`, `isAtParkPoint`, drag hold). `observe` gains `allowsCrossings: Bool = true`, false from relaunch.
- `+Relaunch.swift:54,62,96-107`: observe without crossings; `forgetShownMembersOnAnotherDisplay` removed: `takeVisibilities` sets the observed display and `reassertEveryDisplay` restores the member onto the display showing its workspace at its placement (its last shown frame there).
- `Drag/WorkspaceState+Pointer.swift:64-67`: `.moving` only; cursor's display ≠ own: cross when the dropped frame's centre is on the cursor's display, else nothing. `.resizing` falls through to `moveDividers`/free-drop.
- Doc comments of `observe`, `refresh`, `drop`, `relaunch`, `sendFrontWindow`.

## Tests

- New `CrossingDisplaysTests.swift` (fixtures A and B), one test per criterion: observation crossing (same MemberID, free placement, `parkedTopLeft` nil, source placements gone in every configuration), the four gates (unsettled: display change and pending re-assert; being moved; park point on `besideBothSides`; drag hold), drops (MacBook→AW, AW→MacBook, tall window, resize), show all (hidden owner keeps and parks on new display at show-all end; shown owner crosses), relaunch (AW member found on MacBook restored on AW).
- Replace per Notes: `ObservedTests` :188 and :307 (`stays: false` rows become a move), `DropTests` :125, :185, :197, :214; `MembersOnEveryDisplayTests` :197 (crossing), :478 relaunch forget, :611 minimized interim; `RandomSequenceTests` `dropsOnAnotherDisplay` → `crossingsByObservation` and `crossingsByDrop`. Unchanged: `DropTests` :170, :251, `leaves`.
- Engine: `EngineEveryDisplayTests` gains a crossing test on A and B (FakeWindowSystem.move, then an observation).
- Prior art: `MembersOnEveryDisplayTests.desk()`, `ObservedTests.besideBothSides`/`parkObserveAndShow`, `DropTests.dragAndDrop`.

## Defaults taken

- Left-alone windows cross as they left before (the Issue keeps the gate list unchanged).
- A crossing does not set the target's `lastFocused` nor the focused display (the Issue does not ask).
- RandomEvents: a new draw on `escapes` moves a shown window onto another display (`crossOneShownWindow`); drops already reach the other display.

## Risks

- Seeds draw different events; guard counters must stay > 0.
- `displays.py` and the install check need the real Mac; only syntax-checked here.
