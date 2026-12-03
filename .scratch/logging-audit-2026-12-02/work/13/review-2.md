VERDICT: APPROVED

Re-review, round 2, of the fixes a7b78d36..571376e4 (one commit: 571376e4, tests and docs/spec/persistence-and-recovery.md; no source change).

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | docs/spec/persistence-and-recovery.md:251 now says a re-matched window writes on a resumed launch when it changed workspace or CoreGraphics id (`cg <old> -> <new>`, so every re-matched window after a reboot or an app relaunch). The new EventChangeLinesTests case `a resumed launch writes a re-matched window whose CoreGraphics id changed` builds the after-state from `savedDesk()` with window 7's id 306 -> 307 and expects exactly `["12 window 7 cg 306 -> 307"]` after the launch line; window 7 is cg 306 in `savedDesk()` (EventChangeLinesTests.swift:27-29). Keeping the line is a reasonable choice: the line reports exactly that re-match. |
| 2 | minor | resolved | EventLogLineTests.swift:633-640: `refusedState` is built from sightings at 10 s and 15 s, and 4711 is answered but unlisted in `gone`; both asserts (`reported: [4711]` and `reported: []`) expect `([], [])`. Mutation run here: with `where listed.contains(candidate.windowID)` removed from EventLogLine.swift:176, the test fails at :639 and :640 (exit 1); the file was restored from a saved copy and the tree is clean. |
| 3 | nit | not fixed, accepted | Doc comment wrap in Engine.swift:619-620 and the `process` doc not naming the unmanaged line. Wording only; carried below as a nit. |

## Acceptance criteria re-checked

- [met] **Unmanaged:** — the `listed` condition is now tested and the mutation that drops it fails EventLogLineTests (:639, :640); the rest is unchanged since round 1 (EventLogLine.swift:168-192 and the Engine wiring).
- [met] **The id change:** a window that keeps its key while its `cg` changes writes `window <k> cg <old> -> <new>`. — unchanged code (EventChangeLines.swift:259-261); now also tested on a resumed launch, and the spec names that case.
- [met] **Tests, written first and seen failing:** — the two added tests can fail: the listed-filter mutation fails the EventLogLineTests case; the resumed-launch case expects a line the compare at EventChangeLines.swift:259 alone produces.

## Checks run in this review

- Typecheck `swift build --build-tests && scripts/lint.sh` (relay timeout 540): exit 0.
- Cited from relay records: 2 test files. Tests/KokoPlatformTests/EventChangeLinesTests.swift passed at this tree, relay record: `scripts/test-file.sh Tests/KokoPlatformTests/EventChangeLinesTests.swift`. Tests/KokoPlatformTests/EventLogLineTests.swift passed at this tree, relay record: `scripts/test-file.sh Tests/KokoPlatformTests/EventLogLineTests.swift`.
- Run here: 0 test files on the unchanged tree; 1 mutation run of Tests/KokoPlatformTests/EventLogLineTests.swift (relay timeout 300, exit 1 as expected, 2 issues in the targeted case).
- No command was stopped at its bound. The full suite was not run (the ship driver runs it).
- No regression found: the fixes touch only two test files and one spec sentence; no test was weakened or deleted (the old `gone` assert is replaced by two stricter ones).

## Findings

1. **nit**, Sources/KokoPlatform/Engine/Engine.swift:619-620: the `logChanges` doc comment has one line much longer than its neighbours, and the `process` doc (Engine.swift:428-438), which lists the lines each event writes, does not mention the unmanaged line. Fix: re-wrap the comment and add the unmanaged line to the `process` doc.
