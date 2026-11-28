VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | rejection stands | The Issue chose the computed-point fallback on purpose ("With no recorded position ..., keep comparing against the computed park point, as today"), so a fix in code would go beyond it. The fix step added a fast switch-away-and-back (switch to 1 and back to 2 within 2 s, and to 1 again) to release-gate item 4 in .scratch/mvp-01-one-display/spec.md:399, which is the SW-24 hand check that would show it on a real Mac. The follow-up exists only as a promise in review.md's Resolution: no follow-up Issue yet, and the Issue's Comments are still empty. See finding 1 below. |
| 2 | minor | resolved | GLOSSARY.md:122 now says macOS may refuse a park's y and that the top-left macOS reported stands in as the window's park point until it is seen shown on the main display again. That matches the code: it records in the not-shown branch (WorkspaceState+Observed.swift:269-271) and clears in the shown branch when the centre is on the main display (:279-282). The spec row (spec.md:264) and the glossary now say the same thing. GLOSSARY.md is outside the Issue's Files list; the change is one sentence on the term this Issue changes, so the main session should confirm it, but it is not scope creep in substance. |
| 3 | nit | resolved | New test "a parked window observed while minimized records no park point" (ObservedTests.swift:407-428). Mutation probe on a scratch copy (`git archive HEAD`): with `!window.isLeftAlone` removed from the recording condition at WorkspaceState+Observed.swift:269, `scripts/test-file.sh Tests/KokoCoreTests/ObservedTests.swift` exits 1, failing at ObservedTests.swift:427 (`parkedTopLeft == nil` for window 2). At HEAD it passes. |
| 4 | nit | resolved | `expectInvariantsHold(state)` now runs after `.newWorkspace` (ObservedTests.swift:219) and after the parked observation (:232) in `parkObserveAndShow`, and after the first observation of the clearing test (:445). Both helpers are new on this branch (absent from main), so no existing test changed. |
| 5 | nit | resolved | The `refresh` doc comment (WorkspaceState+Observed.swift:241-245) now names the three recording conditions (not left alone, centre not on the main display, not being moved) and the clearing on a shown observation on the main display. Each matches the code at :269 and :279-282. |

## Acceptance criteria re-checked

- [met] With the fix they pass; a window never observed parked behaves as today; every existing test passes unchanged. — `scripts/test-file.sh Tests/KokoCoreTests/ObservedTests.swift` exits 0 at HEAD (34 tests). The fixes change only a doc comment in source; in tests they add one new test and `expectInvariantsHold` calls inside this branch's own helpers. `git diff main...HEAD -- Tests/KokoCoreTests/ObservedTests.swift` removes no assertion from an existing test (the three removed lines are the ones round 1 reviewed).
- [met] The spec's `observed` row says the park point is the position macOS reported for the parked window, or the computed one before any was seen. — spec.md:264 is unchanged by the fixes. The only spec edit in the fix round is release-gate item 4 (:399), and the glossary now agrees with the row.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0, each read from its own exit status. The targeted test file ObservedTests exits 0. Deliver runs the full suite.

## Findings

1. **minor**, .scratch/mvp-01-hardening/work/07/review.md (Resolution 1): the follow-up for round 1's finding 1 is recorded nowhere durable yet. It lives only in this branch's Resolution text. The relayed owner request asks that the end-to-end tests exercise the way macOS really parks and that koko work that way. With `FakeWindowSystem.parkLandsAbove` at its default of 0, only one Engine test parks the way macOS does. Round 1's probe showed that a macOS-like default makes "a window whose restore failed is reported at the next scan, once" fail: a fast switch-away-and-back still goes unreported on a real Mac. Fix: at delivery, write the Issue's Comment as the Resolution promises, and file a follow-up Issue in .scratch/mvp-01-hardening/issues/. It should read a window's position back once the park effect lands, so the park point is known before any observation, then default `parkLandsAbove` to a macOS-like offset (for example 40) and fix the exact-frame asserts that change breaks. This is outside Issue 07's stated scope, so it does not block this branch.

## Other checks

- Typecheck: `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0.
- Tests: `scripts/test-file.sh Tests/KokoCoreTests/ObservedTests.swift` exit 0 (34 tests). The only source change in the fix round is a doc comment in WorkspaceState+Observed.swift, so no other test file depends on the fixes.
- Mutation probe for finding 3: confirmed in a scratch copy. The new test fails without `!window.isLeftAlone` and passes with it.
- Fix diff (`git diff 42481f6..HEAD`) touches spec.md, GLOSSARY.md, the doc comment, ObservedTests.swift and review.md. No test was weakened or deleted.
- The review step changed no source code. The worktree was clean before this file.
- Not verified: behaviour on a real Mac (SW-24), including the new fast switch-away-and-back hand check.
