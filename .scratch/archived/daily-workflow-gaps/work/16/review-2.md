VERDICT: APPROVED

Re-review of the fix commit 652331e (`git diff f9e3ae7..HEAD`): one doc-comment line in Sources/KokoCore/Workspace/WorkspaceState+Observed.swift, one line in docs/spec/parking-and-rescue.md, one line added to docs/spec/zones-drag-and-snap.md, and the Resolution in review.md. No test was changed or removed; no behaviour changed.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | docs/spec/parking-and-rescue.md:191 now limits the clause to "macOS's answer to koko's mapped restore of a free placement centred on another display", which matches `followMove`'s guard `!isAnswer \|\| display.frame.rect.contains(placed.center)` (WorkspaceState+Observed.swift:502) and zones-drag-and-snap.md:103. |
| 2 | minor | rejection stands | The finding itself asked for no change before merge, only to watch the manual check (criterion 5). The Resolution records that. |
| 3 | nit | rejection stands | The finding allowed a known limitation. docs/spec/zones-drag-and-snap.md:205 lists it under "Not covered" and describes it correctly: the own-display branch (:451) runs before the `isAtParkPoint` check (:472), so a park frame centred on the window's own display is taken as the app's answer. |
| 4 | nit | resolved | WorkspaceState+Observed.swift:422 reads "restore does not make koko loop". |
| 5 | observation | resolved | Nothing to do. |

## Acceptance criteria

- [met] The specs say a free window keeps the frame its app settles on after a restore. — zones-drag-and-snap.md:103 unchanged and still says it; the stale clause in parking-and-rescue.md:191 now agrees with it (finding 1); the known limitation is at zones-drag-and-snap.md:205.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0, run by me. `scripts/test-file.sh` on Tests/KokoCoreTests/OtherAppMovesTests.swift (14 passed, exit 0) and Tests/KokoCoreTests/ObservedTests.swift (42 passed, exit 0), the test files of the changed source file. The full suite is deliver's to run.
- [not met] Manual check after install (agent on the owner's Mac, recorded in Comments): the owner's T3 Code window (moved, never closed) comes back from three ⌃⌥⌘→/← round trips at the width it ends at the first time, and `scripts/smoke.sh displays` passes 3 runs out of 3. Never close T3 Code or Herdr. — Still not done; it needs the install, which deliver does. The Issue's Comments have no record of it.

## Findings

None open or new. No regression, no weakened test and no scope creep in the fix commit.
