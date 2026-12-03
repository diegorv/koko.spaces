VERDICT: APPROVED

Re-review, round 2, of the fixes in `git diff f0d7743b..HEAD` (commit 7fec9d37) on branch `issue/15-accessibility-and-window-system-failure-lines`.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `LiveWindowSystem` (`@MainActor`) keeps `reports: [Int32: AppAccessibilityReports]` (`Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:24`). `makeWorker` reuses the pid's entry or makes one (`:155-158`), so a worker made again after an activation-policy change shares the app's state. `observe` drops entries of pids no longer running (`:43-45`), so a reused pid starts fresh. Both paths into `makeWorker` (`observe` and `worker(forPID:)`) go through it. `AppAccessibilityReports` wraps the state in a `Mutex` (`AccessibilityReports.swift:50-57`), because the old and new workers' threads may overlap. The watcher closure now captures `reports` strongly instead of `[weak watching]`. That makes no cycle: `reports` holds no reference back to the watcher or the slot. The new test `AccessibilityWorkerTests."a worker made again for an app keeps the app's lines, so a later refusal writes none"` proves that two workers sharing one object share its state. It does not cover the `LiveWindowSystem` wiring (see finding 1 below). |
| 2 | nit | rejection stands | `AccessibilityWatcher` takes a closure, and the worker holds the log and the state. This deviates from the Issue's plumbing note, but no written line changes, and now the state outlives both the watcher and the worker. Deliver can note it. |

## Acceptance criteria re-checked

- [met] **Registration:** — `AccessibilityReports.registrationFailed` is unchanged: it writes the first failure, nothing for `.notificationAlreadyRegistered`, and nothing for a later failure. Now the state is per running pid across workers (`LiveWindowSystem.swift:155-158`), so "in the same run" also holds when an app's worker is made again. The worker writes at `.error` with the bundle id private (`AccessibilityWorker.swift:60-66`). `AccessibilityReportsTests` and `AccessibilityWorkerTests` passed at this tree (relay records, below).
- [met] **Dropped windows:** the per-pid counts are written when they change, not on every scan. — `AccessibilityWorker+Windows.swift:13-17` now calls `reports.update { $0.scanned(...) }` on the shared per-pid state. A new worker no longer resets the baseline to 0/0, so an unchanged count after a worker is made again writes nothing. The `AccessibilityReportsTests` on-change test passed at this tree.
- [met] **Tests, written first and seen failing.** There is no AX seam, so the tests cover the pure parts: — The once-per-app rule across workers has a new test in `Tests/KokoPlatformTests/AccessibilityWorkerTests.swift:78-91`. It needs the new `reports:` init parameter, so it could not compile before the fix, which matches the fix report's red step. The other pure-part tests are unchanged from round 1. No test was weakened or deleted: the fix diff only adds lines to tests.

## Findings

1. minor: `Tests/KokoPlatformTests/AccessibilityWorkerTests.swift:78-91`. The new test hands one `AppAccessibilityReports` to two workers by hand. It would still pass if `LiveWindowSystem.makeWorker` (`Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:155-158`) made a fresh `AppAccessibilityReports` for each worker, or stopped pruning ended pids, and those are the actual fix. The fix report says so ("the shared state in LiveWindowSystem ... has no test of its own"). This is acceptable as it stands: `LiveWindowSystem` reads `NSWorkspace` directly and has no seam. Fix, if wanted: move the keep-or-prune rule into a small pure type (pids in, the per-pid `AppAccessibilityReports` out) and test it there.

## Checks run

- Typecheck `swift build --build-tests && scripts/lint.sh`, run by me under `relay timeout 540`: exit 0.
- Test files cited from relay records (2), each passed at this tree. Relay records: `scripts/test-file.sh Tests/KokoPlatformTests/AccessibilityReportsTests.swift` and `scripts/test-file.sh Tests/KokoPlatformTests/AccessibilityWorkerTests.swift`.
- Test files run by me: 0. The fixes change `AccessibilityReports.swift`, `AccessibilityWorker.swift`, `AccessibilityWorker+Windows.swift` and `LiveWindowSystem.swift`. The first three are covered by the two files above. `LiveWindowSystem` has no test file.
- No command hit its bound.
- The full suite was not run here: the ship driver runs it.
- Scope: the fix touches only the per-app state plumbing and one test. It changes no line text, level or category.
