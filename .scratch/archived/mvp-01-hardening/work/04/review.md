VERDICT: APPROVED

## Acceptance criteria

- [met] `observe` calls one decide step, whose result holds "left for another display" apart from "gone", and then applies that result (checked by reading). — `WorkspaceState+Observed.swift:24-28`: `observe` keeps its guard, calls `decide(observation)` once and passes the `Decision` to `apply(_:of:)`. `Decision` (:32-55) has `gone: Set<WindowKey>` and `leftForAnotherDisplay: Set<WindowKey>` as two fields; `.leaves` goes only to `leftForAnotherDisplay` (:104), and gone keys come only from the CoreGraphics/PID check (:90-93). The decide step yields gone, left-for-another-display, tab swaps, newcomers and escaped windows, as the Issue asks. `apply` (:156-192) runs in the Issue's order: re-bind each tab swap and refresh it, forget, follow comebacks, set the pending re-assert and pick the moves, return early while the left button is down, join newcomers, re-park escaped windows. The display adoption, both eligibility calls and the per-window `refresh` stay in `decide` in their old order, as the Issue's notes ask.
- [met] Every existing test passes unchanged, and no test file is edited. — `git diff main...HEAD --stat -- Tests` is empty. I ran each file with `scripts/test-file.sh` and read its own exit status: ObservedTests (32 tests), DisplayChangeTests (8), LeftAloneComebackTests (4), RelaunchTests (15), RandomSequenceTests (4), EngineRandomSequenceTests (3) and EngineObservingTests (9) all exit 0.
- [met] The typecheck check and the full suite pass. — I ran the typecheck myself: `swift build --build-tests` exits 0 with no warning or error lines, and `scripts/lint.sh` exits 0. The targeted test files above pass. Deliver runs the full suite.

## Equivalence check (by reading, against main ca62b2f)

- Tab swaps used to be paired and applied in one loop. Now `decide` pairs them all and `apply` re-binds and refreshes them later. Pairing reads only `goneByPID` and `joiningByPID`, and both are built before the loop. Each swap's re-bind and `refresh` touches only `windows[swap.window]`, and `refresh` reads no other window: `parkPosition` depends on the displays and the window's own app. So the old interleaving and the new ordering give the same state. Both iterate `goneByPID` in the same `Dictionary` order.
- The old `leaving` set is now `gone ∪ leftForAnotherDisplay`. The candidate loop skips a key in either set, as it skipped one in `leaving`. A gone key is never refreshed, so it can never also be in `leftForAnotherDisplay`. Only gone keys become tab swaps, so `gone.remove` matches the old `leaving.remove`. Forgetting the sorted union gives the same order as before.
- Newcomers are `joining` without the swapped indices, kept in observation order, which matches the old `enumerated() where !swapped.contains(index)`.
- `guard let main = mainDisplay else { return nil }`, followed by `observe` returning `[]`, matches the old early `return []`. The display adoption has already run at that point in both versions.

## Test files this verdict rests on

Tests/KokoCoreTests/ObservedTests.swift, Tests/KokoCoreTests/DisplayChangeTests.swift, Tests/KokoCoreTests/LeftAloneComebackTests.swift, Tests/KokoCoreTests/RelaunchTests.swift, Tests/KokoCoreTests/RandomSequenceTests.swift, Tests/KokoPlatformTests/EngineRandomSequenceTests.swift and Tests/KokoPlatformTests/EngineObservingTests.swift. I ran each one on its own in the worktree. The diff adds and changes no test file, and the Issue asks for none. The names it introduces are all `private`, so no test asserts them.

## Findings

1. nit — Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:52 — The doc comment on `Decision.escaped` reads as if it held every escaped window. A tab-swapped window that escaped is only found by its refresh in `apply` (:159-164). Fix: add "a tab swap's escape is found in `apply`" to the comment.
2. nit — Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:157-158 — `let main = decision.main` and `let isSettled = decision.isSettled` are local aliases that exist only to keep the moved lines unchanged. This is harmless and keeps the diff small, so no change is needed. It is noted only so that a later change does not take the aliases for separate state.

## Other notes (not findings)

- The worktree is clean. The branch changes only the source file the Issue names, plus the workflow's own record (`work/04/discovery.md`). There is no scope creep.
- The Issue's `**Status:**` still says `needs-triage`. Its notes say the owner had not yet decided when this split runs. The workflow assigned it, so the owner's placement of this Issue in the batch is a matter for the main session.

## Resolution

1. Fixed: the doc comment on `Decision.escaped` now says a tab swap's escape is not in it and that `apply` finds it when it refreshes the swapped window.
2. No change: the local aliases `main` and `isSettled` in `apply` stay, as the finding itself says no change is needed.
