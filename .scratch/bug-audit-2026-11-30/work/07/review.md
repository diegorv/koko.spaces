VERDICT: APPROVED

Review of `git diff main...HEAD` (217b0fee, ffb7fb93, 89b0751e) in the worktree, against `.scratch/bug-audit-2026-11-30/issues/07-accordion-batched-newcomers.md` and `work/07/discovery.md`.

## Acceptance criteria

- [met] One observation seats both newcomers in zone 2 of Halves on the MacBook. Vertical and horizontal frames match the numeric expectations in discovery for each key, with one restore per binding in this ordinary-seat case. — `AccordionZoneTests.swift:269-307`, parameterized on both directions, asserts that the effect list is exactly `[restore key1 first, restore key2 second]` with vertical (735,33,735,827)/(735,63,735,827) and horizontal (735,33,705,857)/(765,33,705,857). These match the discovery table. The test also checks that both placements are `.zone(zone2, macBook)`. It passed in my run. With the correction disabled (`if false, !admitted.isEmpty`) both cases failed.
- [met] Window visibility and `unansweredRestore` match each final requested frame. An unchanged follow-up observation at the landed frames emits no further restore. — The same test asserts `.shown(frame:)` and `unansweredRestore` equal to each requested frame. It then sends `observation(of: state)` and asserts `restores(landed).isEmpty` with unchanged visibility. In code, the correction updates `windows[window]?.visibility` (`WorkspaceState+Accordion.swift:110`). `unansweredRestore` follows from the existing post-pass loop (`WorkspaceState+Handle.swift:46-48`), which reads the edited array.
- [met] Two in-place switch-rule arrivals use the completed stack and preserve the last eligible ruled window's focus. An away-seated window hidden by a subsequent rule keeps its original restore, announcement and park sequence. — New `AppRulesTests.swift:491-529` covers this: two Chrome windows go through `followAppRules`'s `inPlace` branch. The test asserts one restore each to (0,33,735,827)/(0,63,735,827), matching visibility and `unansweredRestore`, the zone placement, and `effects.last == .focus(32)`. It failed with the correction disabled. The away-seat case is the unchanged `SeatsTests.swift:1118-1174`, which asserts `["restore", "<announce>", "park"]` and that the window ends parked. The code skips a window whose last restore or park is a park, or whose visibility is not `.shown` (`WorkspaceState+Accordion.swift:96-104`). SeatsTests passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/SeatsTests.swift`.
- [met] Existing behavior for a single arrival, separate observations, unmarked zones, left-alone and grabbed windows, deferred display reassertion, constrained app sizes and Gather remains covered. — The diff adds tests and deletes or edits none. New tests cover a single arrival and separate observations (`AccordionZoneTests.swift:309-324`) and an unmarked zone (`:326-338`). Existing tests cover left-alone (`a minimized window leaves the stack…`, `:379`), grabbed windows (`a sibling closing during a drag…`, `:395`), deferred re-assert (`a hidden accordion stack switched onto the AW2724HF…`, `:450`), constrained sizes (`ZoneGeometryTests` 120-point front window, and `ZoneSizeReportTests`), and Gather (`GatherTests.swift:178`). All pass: I ran AccordionZoneTests, ZoneGeometryTests and ZoneSizeReportTests, and GatherTests passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/GatherTests.swift`. The `isDeskReassertPending` guard still returns first, and a grabbed window is excluded (`window != drag.grab?.window`).
- [not met] The future owner sign-off covers the everyday accordion flow. The deterministic reducer test verifies the single-observation regression. — Owner-only. The owner's sign-off on the everyday accordion flow (E2E `quick, day-01` on a real desktop) needs the owner's machine and has not happened. The deterministic part is met: the single-observation reducer test above fails without the fix and passes with it.

## Findings

None that need a change.

Notes that need no change:

- The switch-rule regression is in `AppRulesTests.swift`, not in `SeatsTests.swift` as the Issue's "Affected files" suggests. Its fixture (`deskSeatingChrome`) lives in AppRulesTests, so the location is reasonable.
- The `.park` arm in the last-positional-effect search (`WorkspaceState+Accordion.swift:98-102`) overlaps with the `case .shown` guard in every path I traced. It is cheap and matches the discovery's rule, so I am not asking for a change.
- The `admitted` range is set only for `.observed`. I checked every mint site: `joinWorkspace` is called from observe, `seatNewcomerAway`, `rescue` (observed path) and `firstLaunch` (launch only, which resets counters). So the comment at `WorkspaceState+Handle.swift:38-39` is accurate.
- The early return now returns `combined`, not `effects` (`WorkspaceState+Accordion.swift:135`). This is required: the two-newcomer case inserts no restores of its own and would otherwise lose the correction.

## Checks run

- Typecheck `swift build --build-tests && scripts/lint.sh` (under `relay timeout 540`): exit 0.
- Ran at HEAD: 5 test files, all exit 0. These were `Tests/KokoCoreTests/AccordionZoneTests.swift` (21 tests), `ZoneGeometryTests.swift`, `ZoneSizeReportTests.swift`, `CrossingDisplaysTests.swift` and `PutInZoneTests.swift`.
- Cited from relay records at this tree: 4 test files, all `exit=0`. These were `scripts/test-file.sh Tests/KokoCoreTests/AppRulesTests.swift`, `…/SeatsTests.swift`, `…/GatherTests.swift` and `…/RandomSequenceTests.swift`.
- Mutation: I saved a copy and disabled the correction. AccordionZoneTests failed (both batched cases and the separate-vs-batched comparison) and AppRulesTests failed (the new switch-rule case). I restored the file from the copy, and the worktree was clean before I wrote this review.
- My test verdict rests on: AccordionZoneTests, AppRulesTests, SeatsTests, GatherTests, RandomSequenceTests, ZoneGeometryTests, ZoneSizeReportTests, CrossingDisplaysTests and PutInZoneTests.
- No command was stopped at its bound.
- Not run: the full suite and the e2e lanes, which belong to the ship driver. I also did not run the KokoPlatformTests engine suites; the typecheck builds them, and the reducer's public `handle` signature is unchanged.
