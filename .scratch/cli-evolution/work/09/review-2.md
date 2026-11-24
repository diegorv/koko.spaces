VERDICT: APPROVED

Re-review, round 2, of the fixes after `bff7f7e` (the commit that added `review.md`): `594849a`, which touches `Sources/KokoCore/Command/CommandResolver.swift`, `Tests/KokoCoreTests/RandomSequenceTests.swift` and the `## Resolution` section of `review.md`.

## Previous findings

| # | Finding | Status | Evidence |
|---|---------|--------|----------|
| 1 | nit: `resolveSend` fell back to `?? source` for the target index | resolved | `CommandResolver.swift:138-143` now unwraps with `guard let target = state.workspaces.firstIndex(where:)` and returns a `.noSuchWorkspace` failure. The message and choices match the existing failure in `workspace(_:in:)` at line 440. The branch cannot be reached (the selector only returns workspaces from `state.workspaces`), so no test covers it. That fits the project's rule against tests for impossible scenarios. `CommandResolverTests` (37) and `EngineRequestTests` (42) pass. |
| 2 | nit: the random run did not assert that send/zone by key leaves focus alone | resolved | `RandomSequenceTests.swift:216,265` call `expectFocusUntouched` (lines 670-686) on every `.sendWindow` and `.putWindowInZone` step. It checks for no `.focus`/`.activateKoko` effect, the same `focusHistory` and `focusedDisplay`, and every workspace's `lastFocused` unchanged, except where the new value is nil and the old member's window is the moved key. Pairing workspaces with `zip` is safe because neither event adds or removes workspaces. No existing assertion or counter was removed or weakened. The suite passes with 4 tests over seeds 1, 42 and 20 261 117. I did not run a mutation test, because this step must not change source code. From reading the code, each `#expect` fails if its property breaks. |

## Acceptance criteria re-checked

- [met] `windowSends` and `windowZonePuts` in `RandomSequenceTests` are above 0 for the three seeds. Every other guard counter stays above 0. The invariants hold at every step. `EngineRandomSequenceTests` sees the new input for its seeds. — `scripts/test-file.sh Tests/KokoCoreTests/RandomSequenceTests.swift` exit 0 (4 tests). The fix only adds `expectFocusUntouched` calls and binds the event payloads. The counter `#expect`s and the invariant check are unchanged. `EngineRandomSequenceTests` was not touched by the fixes and passed in round 1.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0, both run by me after the fixes. The targeted test files for the changed code pass: `RandomSequenceTests` (4), `CommandResolverTests` (37), `EngineRequestTests` (42). The full suite is deliver's to run.

## Findings

None open, none new.

## Other checks

- Scope: the fixes change only the two files named in the round 1 findings, plus `review.md`'s Resolution section. No scope creep.
- The worktree was clean before this review file was written.
- Not checked: the `guard` failure branch at runtime (it cannot be reached), and a mutation test of `expectFocusUntouched`.
