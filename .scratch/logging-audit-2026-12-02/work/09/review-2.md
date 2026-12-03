VERDICT: APPROVED

Re-review, round 2, of the fix commit a31f87c4 (`git diff 7317d2b3..HEAD`) on branch issue/09-invariant-check-in-production.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | Every id interpolated in a detail of Sources/KokoCore/Workspace/WorkspaceState+Invariants.swift now goes through `.rawValue` (:16, :34, :45, :51, :62, :79, :83, :86, :96, :102, :118, :140, :143, :150, :161, :171, :191, :195, :205). A grep of every `\(` in the file found no id left in Swift's default form; the other interpolations are display keys, configuration and zone `rawValue`s, counts and `[Int]` arrays. New InvariantTests case `the details print an id as its number` asserts four literal details (`previous 99 on … is missing`, `1 is in 0 workspaces`, `1 variant 0 places 1`, `1 is shown`), which the old code could not produce, and `a bad variant name says why without the name` now expects the literal `1 variant 2 name …` instead of interpolating the id the same way the code does. The spec bullet (docs/spec/persistence-and-recovery.md:249) and the e2e fixtures (e2e/src/fixtures/events.ts:89, :93) already used the numeric form and still match. |
| 2 | minor | rejection stands | The guard (Engine.swift:597) cannot be told apart by an Engine test without a pointer event that changes the set of open violations: with a violation open from the launch, a checked and a skipped pointer event both write nothing, and `Engine.state` is `private(set)`. The Issue's test list does not ask for a pointer test, and D7 takes the pointer exclusion as a cost choice. The fix step's reasoning holds; I did not try to build a drop that breaks or clears an invariant. |
| 3 | minor | resolved | EngineDispatchTests.swift:862-864: `try #require(texts.firstIndex { processed($0)?.index == launch })` then `#expect(launched < position)`, with no `if let`; the order assertion now always runs and fails the test if the launch line is missing. |

## Acceptance criteria re-checked

- [met] **Public:** no detail of `invariantViolations()` holds a variant name or a bundle id. A variant is named by its index in its workspace. — The fix only replaced id interpolations with `.rawValue`; rule 11 to 13 details still print `variant <index>`, zone and configuration keys, never `variant.name` or a `BundleID` (WorkspaceState+Invariants.swift:150-205). InvariantTests (passed at this tree, relay record) covers it.
- [met] **Written once:** after an event, a state that breaks an invariant writes one `invariant broken <invariant> at #<n> <kind>: <detail>` line at `.fault`, with that event's index and kind. The next event with the same violation writes nothing. A violation that clears and later comes back is written again. — Unchanged by the fix except the wiring test's ordering assertion, which is now unconditional (EngineDispatchTests.swift:862-864); EngineDispatchTests passed at this tree, relay record.
- [met] **Tests, written first and seen failing:** — The fix changed the wiring test (stronger, no assertion removed) and two InvariantTests cases (one new, one with a literal expectation); no test was deleted or weakened in `git diff 7317d2b3..HEAD`.

## Checks run

- Typecheck, `swift build --build-tests && scripts/lint.sh` (relay timeout 540): exit 0.
- Passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/InvariantTests.swift`.
- Passed at this tree, relay record: `scripts/test-file.sh Tests/KokoPlatformTests/EngineDispatchTests.swift`.
- Test files cited from records: 2. Test files run myself: 0. No command was stopped at its bound. The full suite was not run (the ship driver runs it).
- Scope: the fix touches only the invariants file, InvariantTests, EngineDispatchTests and review.md.

## Findings

None open or new.
