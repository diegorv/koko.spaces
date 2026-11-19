# 04: The observed rule decides, then applies

**What to build:** no change in behaviour. `observe` (WorkspaceState+Observed.swift:18-128 at eaf4e93; CCN 34 and 78 NLOC as Lizard counted them in the health snapshot at that commit) decides what each window's sighting means and applies it, interleaved. Split it in two steps:
1. Decide. The step yields gone windows, windows left for another display (a list of its own, apart from gone ones), tab swaps, newcomers and escaped windows.
2. Apply, in today's order: re-bind tab swaps, refresh the swapped window, forget, follow comebacks, re-assert after a display change, return early while the left button is down, join newcomers, re-park escaped windows.

**Files:** Sources/KokoCore/Workspace/WorkspaceState+Observed.swift

**Blocked by:** 01, 02, 03

**Status:** resolved

**Notes:**

- Why needs-triage: the owner chose to make this split its own Issue, but not when it runs. Placing it in this batch, rather than as MVP 02's first Issue, is a proposal. The owner sets it to ready-for-agent, or moves it.
- What stays in the decide step: the display adoption (:26-36 at eaf4e93), the eligibility calls (:44, :75) and the per-window `refresh` in the candidate loop (:65-81). They change the state today, and the decide step keeps them in the same order, so it is not pure. `followComebacks` (:109) reads the left-alone states that `refresh` sets, so `refresh` stays before it. Apply starts at the re-bind of tab swaps (:94). The line numbers are at eaf4e93; Issues 01-03 move them.
- Why a list of its own: in MVP 02, a window moved or dropped onto another display is to become a missing member, while a gone window keeps its own handling (the owner's decision for MVP 02). Today one `leaving` set holds both (:51, :61, :103-105 at eaf4e93). Nothing in this batch reads the two lists apart: this is the one deliberate piece of structure for a later change.
- No new tests. The split adds no behaviour, so there is nothing new to test. The order of effects is pinned by the exact-effect tests (SW-23), and those unchanged tests are the real check.
- Every existing test passes unchanged, the random sequences included: ObservedTests, DisplayChangeTests, LeftAloneComebackTests, RelaunchTests, RandomSequenceTests and EngineRandomSequenceTests. If any test must be edited, stop and report: then the split is not behaviour-preserving.

**Rules:** SW-23, SW-29, SW-40.

- [x] `observe` calls one decide step, whose result holds "left for another display" apart from "gone", and then applies that result (checked by reading).
- [x] Every existing test passes unchanged, and no test file is edited.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-19, branch `issue/04-observe-decides-then-applies`: `observe` now calls one decide step whose `Decision` keeps "left for another display" apart from "gone", then applies it. Fix round: the `Decision.escaped` doc comment now says a tab swap's escape is found by `apply` on refresh. Tests: `swift build --build-tests`, `scripts/lint.sh`, `scripts/test-file.sh Tests/KokoCoreTests/ObservedTests.swift` passed; full suite at 533f30e: 288 tests in 34 suites passed (exit=0). Reviews: round 1 APPROVED, round 2 APPROVED.
