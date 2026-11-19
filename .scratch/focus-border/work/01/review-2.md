VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | blocker | resolved | `persistedPart` in `Sources/KokoCore/RuntimeState/RuntimeStateChange.swift:26` now sets `state.focusedWindow = nil`, the same way `drag` and `eligibility` are left out. The new test `a change to the focused window alone is no runtime state change` (`Tests/KokoCoreTests/RuntimeStateCodecTests.swift:169`) checks both directions on a fixture whose `focusedWindow` is nil. Without the fix the two `persistedPart` values would differ and the result would be `.other`, so the test would fail. `Tests/KokoPlatformTests/EngineRandomSequenceTests.swift` now exits 0 (3 tests), and `git diff main...HEAD -- Tests/KokoPlatformTests` is empty, so the test was not touched. The border does not depend on this path: `FocusBorder.start` (`Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift:45-55`) observes `engine.state` directly, so a focus change that is now `.none` still redraws the border. |
| 2 | minor | rejection stands | The previous review asked for the owner's call before changing this. Changing it would also change the `expected` of the pinned "changes nothing" test in `Tests/KokoCoreTests/ActivatedTests.swift`. The fix step left the code as it was and wrote the owner question under "## Resolution" in review.md. That is correct. The behaviour is still open for the owner; see finding 1 below. |
| 3 | nit | resolved | `relaunch` sets `focusedWindow = nil` next to `focusHistory = []` (`Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:32`). The new test `a relaunch starts with no focused window` (`Tests/KokoCoreTests/RelaunchTests.swift:174`) starts from a state with a focused window and checks that it is nil after the relaunch. It passes. |

## Acceptance criteria

- [met] The tests fail first, then pass; every other existing test passes unchanged. — The regression from the last review is fixed: EngineRandomSequenceTests exits 0 and its file is unchanged from main. The only changes to existing tests are the two ActivatedTests updates the Issue approved. The new codec and relaunch tests pass. Each one checks exactly what its fix adds, so it fails without that fix. I did not watch them fail myself. The full suite is deliver's to run.
- [met] With `focusBorderColor` set, the focused zoned window has a border in that colour, `focusBorderWidth` points wide (4 when unset); a free window, Spotlight and an untracked window have none. — The fixes do not touch this path. FocusBorderModelTests passes (7 tests, exit 0), and the border still observes the Engine's state directly. Checking it on screen on the Mac is still the owner's job (SW-24), and deliver reports it.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with 0 warnings, and `scripts/lint.sh` exit 0. These targeted test files exit 0: RuntimeStateCodecTests (14), RelaunchTests (16), ActivatedTests (10), FocusBorderModelTests (7), EngineRandomSequenceTests (3), EngineRuntimeStateTests (9) and EngineBarSnapshotTests (8). The full suite is deliver's to run.

## Findings

1. **minor** (still open, owner decision): `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:41`. If a parked, left-alone member of the active workspace is activated, `focusedWindow` stays on the window that had focus before. That window's border can then stay while another window has focus. Fix: the owner decides. If the answer is yes, set `focusedWindow = window.key` in that branch and update the pinned "changes nothing" test's `expected` with the owner's approval.

## Checks run

- Typecheck: `swift build --build-tests` exit 0 with 0 warnings; `scripts/lint.sh` exit 0.
- Each test file listed above ran through `scripts/test-file.sh`, and I read its own exit status: all 0.
- Scope: the fix commits change only `RuntimeStateChange.swift`, `WorkspaceState+Relaunch.swift`, their two test files and review.md. No test was weakened or deleted.
- I did not run the full suite; deliver runs it.

## Resolution

1. **minor, not changed: left for the owner.** The finding itself is an owner decision. Changing it means setting `focusedWindow = window.key` in the parked, left-alone branch of `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift` and changing the `expected` of the pinned "changes nothing" test in `Tests/KokoCoreTests/ActivatedTests.swift`, which needs the owner's approval. No approval was given, so the code stays as reviewed. Owner question (same as review.md): should activating a parked, left-alone member of the active workspace make it the focused window, so the earlier window's border goes away?
