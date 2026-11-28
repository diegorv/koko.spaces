VERDICT: APPROVED

Re-review, round 2, of the fixes after review.md (67c8287..b44d746) on branch issue/08-e2e-tests-park-windows-the-way-macos-does.

## Previous findings

| # | Severity | Outcome | Evidence |
|---|---|---|---|
| 1 | major | resolved | EngineDispatchTests.swift:343-362 adds the in-flight test (the park is held, the switch back is handled, then the park lands). It passes on HEAD. In a throwaway copy of HEAD with the handler changed to record a landing only for `.parked` windows, it fails at EngineDispatchTests.swift:361 (`leftAtParkPoint.windows == [terminal11Key]`). That is exactly the gap finding 1 named. |
| 2 | minor | resolved | WorkspaceState+Handle.swift:26-33 builds the landed frame from the read-back top-left plus the `shown` frame or `lastShown` size, and records it only when its centre is off the main display. This matches `refresh`'s `!isOnMain` (WorkspaceState+Observed.swift:269). The new ObservedTests row "back at its shown frame, where its park landed without moving it, on the main display" passes on HEAD. In the throwaway copy with the guard removed, it fails at ObservedTests.swift:437. The handler comment was updated to match. |
| 3 | minor | resolved | The Issue's Comments now carry an entry for the human check: the live `kAXPositionAttribute` read-back after the park is not verified on a real Mac (SW-24). |
| 4 | nit | rejection stands (no change, allowed) | The review offered either option. Keeping `parkLandsAbove = 40` pins the test against a later change of the default. |
| 5 | nit | rejection stands | In the throwaway copy, dropping `_ =` at AccessibilityWorker+Windows.swift:54 fails `swift build` with "type 'AXUIElement' does not conform to the 'Sendable' protocol" at :53. `restore` (:39-44) has two statements, so its closure is Void. |

## Acceptance criteria

- [met] With `parkLandsAbove` at a macOS-like default, a fast switch-away-and-back whose restore failed is reported at the next scan. — The default is still 40. "a window whose restore failed is reported at the next scan, once" and the new in-flight test both pass (EngineDispatchTests, 20/20). The new test fails when the landing is recorded only for parked windows, so the fastest case is now covered.
- [met] Exact-frame asserts updated to the new default; no test weakened. — The fix commits remove no `#expect`. The only `-` lines under Tests/ are in ObservedTests: two doc-comment lines, the `parkLandAndShow` signature and its `CGPoint(x: 1511, …)` call (now `x`, which defaults to 1511), and the row closure's call, which now passes `x:`. The fixes add one Engine test and one ObservedTests row.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0, both run on HEAD (b44d746). Targeted test files all exit 0 (listed below). The full suite is deliver's to run.

## Findings

None open or new.

## Checks run

- Typecheck: `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0.
- `scripts/test-file.sh`, each exit 0, read directly: ObservedTests (34), RandomSequenceTests (4), InvariantTests (14), EngineDispatchTests (20), EngineObservingTests (9), EngineRandomSequenceTests (3).
- Probes in a throwaway `git archive` copy of HEAD in the scratchpad, since removed. The branch is untouched and the worktree is clean:
  - Main-display guard removed: ObservedTests fails at :437, on the new row only.
  - Landing recorded only for `.parked`: EngineDispatchTests fails at :361, on the new test only.
  - `_ =` dropped at AccessibilityWorker+Windows.swift:54: the build fails (AXUIElement not Sendable).
- Scope: the fixes touch only the `.parkLanded` handler, its tests, the Issue's Comments and review.md's Resolution. No scope creep.
- Not checked: the full suite (deliver's) and anything on a real Mac (SW-24). With no main display (`mainDisplay == nil`), a landing is now dropped. Before, it was recorded. This matches the observation path, which also needs a main display, and has no visible effect.
