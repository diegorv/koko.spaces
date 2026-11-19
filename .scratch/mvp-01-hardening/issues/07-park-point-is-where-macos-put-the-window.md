# 07: A window's park point is where macOS put it

**What to build:** Issue 05 measured parked windows on a real Mac (see its Comments). macOS keeps x at the requested park point but refuses the requested y: parked windows sat 27 to 51 points above it, a different amount per window, and the position held. So `isAtParkPoint` (WorkspaceState+Observed.swift:290-294), with its 2-point tolerance around the computed point, never matches a real parked window, and the fixes of Issues 01 and 03 do nothing on this Mac. Record, per tracked window, the top-left macOS reports for it while it is parked, and compare an observed top-left against that recorded position when there is one. With no recorded position (the window has not been observed parked yet), keep comparing against the computed park point, as today.

**Files:** Sources/KokoCore/Workspace/TrackedWindow.swift, Sources/KokoCore/Workspace/WorkspaceState+Observed.swift, Tests/KokoCoreTests/ObservedTests.swift, .scratch/mvp-01-one-display/spec.md

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- Issue 05's measurement, main display only (1920x1080, visible frame y 30-967 in top-left coordinates, requested park point (1919, 966)): GitHub Desktop (1919, 935), Claude (1919, 935), Chrome (1919, 926), WhatsApp (1919, 915), Herdr (1919, 939). Read again 3 s later with the same values.
- Where to record it: in `refresh`, the branch for a window that is not `.shown` (WorkspaceState+Observed.swift:257-260). Record the candidate's top-left only when the window is not left alone, its centre is not on the main display (an escaped window is not at its park position), and it is not in `observation.windowsBeingMoved`, so a position read before koko's park move landed is never recorded. Recording changes no visibility and returns what the branch returns today.
- The recorded position must survive the switch that restores the window: a switch sets visibility to `.shown` before its effects run (WorkspaceState+Switch.swift:127), and a failed or in-flight restore leaves the window at the recorded position. So it lives on `TrackedWindow`, not inside `Visibility.parked`. Clear it when the window is observed shown with its centre on the main display (the window is out of the park position for good), so a stale value never matches a later frame.
- `TrackedWindow` is `Codable` and persisted: an optional property decodes as nil from state saved before this change. Check that an existing saved state still loads (there may be a test for decoding; if so, add the old shape to it).
- `isAtParkPoint` keeps one tolerance (2 points) for both the recorded and the computed position; `windowsLeftAtParkPoint` (Issue 03) and `refresh` (Issue 01) both go through it unchanged.
- A display or Dock change moves the park point; koko's re-assert then moves the window, and the next settled observation records the new position. A position recorded on the old arrangement may match until then; that is acceptable, since it only keeps a window in its workspace.
- **Test first** (SW-20): in ObservedTests.swift, extend the park-point table with rows where the window was observed parked at (park x, park y − 40) and is then shown and observed there: it stays (Issue 01's case), and `windowsLeftAtParkPoint` reports it (Issue 03's case). A row where the parked observation was taken while the window was being moved records nothing, so the same observation then leaves as today. Run them and see them fail before the fix.

**Rules:** SW-20, SW-23, SW-24.

- [ ] Failing tests show a window parked 40 points above the computed park point treated as having left, and not reported by `windowsLeftAtParkPoint`.
- [ ] With the fix they pass; a window never observed parked behaves as today; every existing test passes unchanged.
- [ ] State saved before the change still loads.
- [ ] The spec's `observed` row says the park point is the position macOS reported for the parked window, or the computed one before any was seen.
- [ ] The typecheck check and the full suite pass.

## Comments
