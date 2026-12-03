VERDICT: APPROVED

Re-review, round 2, of the fixes in `git diff 86f6b399..HEAD` (commit 62a9ecb0) in the Issue 22 worktree.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `Engine.swift:515-519` now clears a window's mark only for windows in `before.windowsSeen(in:)` minus `atParkPoint`, and drops windows koko no longer tracks (`filter { state.windows[$0] != nil }`). `WorkspaceState+Observed.swift:775-791` `windowsSeen(in:)` has the same session-locked, no-display, answered-only and being-moved guards as `windowsLeftAtParkPoint`. The new test `EngineDispatchTests."a scan in which the window's app does not answer does not report the window again"` runs answered, unanswered and answered scans and expects one report. Mutation: I put back `windowsReportedAtParkPoint = Set(atParkPoint)`, and EngineDispatchTests exited 1 with 1 issue (the new test). The existing test "...again only after a scan that did not see it there" still passes: a parked window seen at its park point is in `windowsSeen` but not in `atParkPoint`, so its mark clears. I restored Engine.swift from a saved copy, and the tree was clean afterwards. |
| 2 | minor | resolved | `Engine+VariantRecovery.swift:62-66`: `Variant recovery copies:` + private `<path>.`, then, only when there are conflicts, a public `Reapply independent edits for workspace numbers <n>.` line. `VariantMirrorRecoveryTests` (the number-exchange test) reads a temp day file. It checks that a `variant-recovery` record's `text` starts with the numbers line and that no record's `text` holds the folder path. One side effect: the unified log now has two lines here (see new finding 2). |
| 3 | minor | resolved | `EffectDispatcher.swift:238-239` formats the line with `String(format: "pointer moved to %f, %f", …)`. On main it was `\(point.x, privacy: .public)`. `%f` matching OSLog's default `.fixed` float format is from memory, mine and the fix step's, and was not checked against the OSLog source. It is a `.debug` line, it never reaches the file, and no test reads it. |
| 4 | nit | resolved | `docs/spec/persistence-and-recovery.md:256` now names `EventLogLineTests` once, with the launch line first. |

## Acceptance criteria re-checked

- [met] **Routing:** — The fixes touch two routed sites. variant-recovery keeps its category and level (`.default` notice, through `eventLog.with(.variantRecovery)`), and its records reach the day file (VariantMirrorRecoveryTests reads them). The public text is now split across two unified-log lines (new finding 2). The `.debug` pointer line is not in the table. Typecheck and lint exit 0.
- [met] **Once per window:** the re-park cap notice and the park-point notice are each written once per window until their cause changes, however many observations follow. — Previous finding 1 is resolved: a scan that does not see the window keeps the mark, and the new test fails under the mutation. The re-park cap (`cappedWindows`) is unchanged since round 1.
- [met] **Privacy:** no routed line has a path, URL, error description, or workspace, profile or slot name in its public part. The failure line keeps its prefix `effect not carried out: ` and its public summary, bundle id included. — The variant-recovery path is private. The new public line holds only workspace numbers (`reconciliation.ambiguousNumbers`, which are ints), and the test checks that no `text` holds the folder path.
- [met] **Docs** describe what the file now holds: — The merged Evidence entry is correct. The five places the criterion lists still match the code. The stale sentence in `parking-and-rescue.md` is outside that list (new finding 1).
- [met] **Tests, written first and seen failing,** reading a temp-folder `EventLogFile` as `Tests/KokoPlatformTests/EventLogTests.swift:8-20` does: — The new once-per-window test fails under my mutation. The VariantMirrorRecoveryTests change reads a temp-folder `EventLogFile`. No test was weakened or deleted: the fix diff only adds a test, adds a `logFile` parameter to `launch`, and adds assertions.

## Checks run

- `relay check-records` listed exit-0 records at this HEAD for `scripts/test-file.sh` on `Tests/KokoPlatformTests/EngineDispatchTests.swift`, `Tests/KokoPlatformTests/VariantMirrorRecoveryTests.swift`, `Tests/KokoCoreTests/ObservedTests.swift` and `Tests/KokoPlatformTests/EnginePointerTests.swift`. These are the test files of every file the fixes changed. Each passed at this tree, relay record: `scripts/test-file.sh <that file>`. I cited 4 test files from records and ran 0 test files at HEAD myself.
- Typecheck `swift build --build-tests && scripts/lint.sh` under the relay runner (540 s bound): exit 0.
- Mutation probe: I put back the round-1 park-point assignment in `Engine.swift` and ran `scripts/test-file.sh Tests/KokoPlatformTests/EngineDispatchTests.swift` (540 s bound). It exited 1 with 1 failing issue. I restored the file from a saved copy, and `git status` was clean.
- The runner stopped no command at its bound (no exit 124). I did not run the full suite: the ship driver runs it.

## Findings

1. minor — `docs/spec/parking-and-rescue.md:129` and `:160`. These lines still say a window left at its park point "is reported on every scan" ("a log line only, on every scan"). That stopped being true with this branch's once-per-window rule, which the round-1 review also missed. Fix: say that the line is written once per window until an observation sees the window elsewhere or koko stops tracking it, and add the once-per-window EngineDispatchTests to that section's Evidence.
2. minor — `Sources/KokoPlatform/Engine/Engine+VariantRecovery.swift:62-66`. When there are conflicts, the variant-recovery notice is now two unified-log lines. On main it was one line, with the path private and the numbers public in the same message. The Routing criterion asks for each site's unified-log text to be kept, and this is a small departure from that. The round-1 fix suggestion allowed it. Fix: accept it as is, or give `EventLog.log` a public suffix after the private part so that the unified log keeps one line.
