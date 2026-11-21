VERDICT: APPROVED

Re-review, round 3, of the fixes after `b841806` (first commit of review-2.md): `1c7e221` (test only) and the Resolution note in review-2.md.

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | nit | resolved | New RescueTests row `a stray waits past the desk re-assert of a display change made while the button was down` (`Tests/KokoCoreTests/RescueTests.swift:126-149`). It observes an unplug with the button down. The next, button-up observation has an untracked stray at the park point. The row expects no `.restore` for that stray and no tracked window. The settled observation after that gives one `.restore` to main's centre. I made my own red check on a `git archive HEAD` copy with `&& !isDeskReassertPending` removed from `WorkspaceState+Handle.swift:26`: `swift test --filter RescueTests` exit 1, with that row failing on 3 issues (lines 137, 138, 143) and the other 7 passing. HEAD: pass. |

No regressions: the fix commit only adds a test row (25 lines in RescueTests.swift) and the Resolution section in review-2.md. No source file changed, and no test was weakened or deleted. No scope creep.

## Acceptance criteria re-checked

- [met] Test first (SW-20): an observation with a new eligible window off every display yields a rescue move and the window joins the active workspace with a free placement; a new window on a non-main display is still ignored; a parked member is untouched. — The earlier RescueTests rows are unchanged. The new row adds coverage of the pending desk re-assert. `scripts/test-file.sh Tests/KokoCoreTests/RescueTests.swift`: 8 tests, exit 0.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0, RescueTests (the only test file the fix touches) exit 0. The full suite is deliver's to run.

## Findings

None open or new.

## Checks I ran

- Typecheck: `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/RescueTests.swift` exit 0 (8 tests).
- Red check on a scratch copy without `!isDeskReassertPending`: exit 1, and only the new row fails.
- Not verified: behaviour on a real Mac with several displays.
