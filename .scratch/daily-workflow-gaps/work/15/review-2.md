VERDICT: APPROVED

## Previous findings

| # | Finding | Status | Evidence |
|---|---------|--------|----------|
| 1 | `docs/spec/parking-and-rescue.md:93` cites stale `AccessibilityElement.swift:46-67` | resolved | Now cites `:72-84`; line 72 is `static func perform(_ steps: …)` (the every-step-runs loop) and line 84 its closing brace. |
| 2 | `docs/spec/eligibility-and-first-launch.md:21` cites stale `AccessibilityElement.swift:127-132` | resolved | Now cites `:144-149`; line 144 is `private static func attribute(_:_:)`, line 149 its closing brace. No other `AccessibilityElement.swift:` citation in `docs/` points at moved lines (`windows-come-and-go.md:103` cites `:14-17`, above the inserted lines). |
| 3 | Top-level `struct Trip` in a suite file (SW-42) | resolved | `Trip` is now `AccessibilityPlanTests.Trip` in an `extension AccessibilityPlanTests`; its body is unchanged (same displays and frames). `@Test(arguments: Trip.macBookToAW2724HF)` still resolves and runs both rows. The only other top-level type is the pre-existing `private struct RecordedWindow`, which review 1 did not flag. |
| 4 | `docs/spec/displays.md:149` says "as before" | resolved | The sentence now ends "sizes, moves and sizes the window again."; the rest of the paragraph is byte-identical. |
| 5 | No test of a current frame on no display | resolved | New test `a restore from a frame on no display keeps the size, position, size order`: `from` (5000,5000,400,300) lies outside both arrangement A displays, `to` is on the AW2724HF, and the expected plan is size, position, size, which is the `source == nil` branch of `AccessibilityPlan.restore` (lines 25-31). |

## Acceptance criteria

- [met] Test first: a platform test of the plan (or the window system fake) shows that restoring a frame whose right edge lies past the source display's right edge, onto a display that holds it, ends at the full frame. It fails before the change. — The fixes did not change the test body or the `Trip` data, only nested the type; the test `a restore from the MacBook onto the AW2724HF ends at the whole frame, past the MacBook's right edge` still runs both arrangements and passes (9 of 9 in the file). The red run is review 1's, which still holds since neither the test nor the plan changed.
- [met] Restores within one display keep their behaviour (the existing Accessibility plan tests pass). — The two original restore tests are unchanged; `scripts/test-file.sh Tests/KokoPlatformTests/AccessibilityPlanTests.swift` exit 0, 9 of 9, including the new off-display test that pins the old order.
- [met] `docs/spec/displays.md` says a restore onto another display gets the whole frame. — Line 149 still says "A restore onto another display gets the whole frame koko asks for, as far as that display holds it"; only "as before" was dropped.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0, `scripts/test-file.sh Tests/KokoPlatformTests/AccessibilityPlanTests.swift` exit 0 (the only test file the fixes touch; they change no source file). The full suite is deliver's to run.
- [not met] Manual check after install (agent on the owner's Mac, recorded in Comments): a free Chrome window opened by the check on the AW2724HF at (100,-900,1500,800) in A, and at (192,84,1567,803) in B, comes back within 2 pt after ⌃⌥⌘→/←, three times each. `scripts/smoke.sh displays` passes 3 runs out of 3, apart from failures caused only by Issue 16's case (an app resizing itself after a restore). Never close T3 Code or Herdr. — Still not done: the Issue's Comments hold no install check. It is the post-install hand check and only the owner's Mac can run it.

## Findings

None open or new. The fix commit 162795f touches only the review file, `AccessibilityPlanTests.swift` (one added test, `Trip` nested) and three spec lines; no source change, no test removed or weakened, no scope creep.

## Other checks

- Typecheck: `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0.
- Tests: `scripts/test-file.sh Tests/KokoPlatformTests/AccessibilityPlanTests.swift` exit 0, 9 tests in 1 suite passed. Full suite not run (deliver runs it).
- Not checked: anything against real Accessibility or on the owner's Mac.
