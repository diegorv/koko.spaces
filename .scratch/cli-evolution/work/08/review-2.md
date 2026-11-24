VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | EngineRequestTests.swift:456 "templates answers untrusted and before launch, and shutting_down after finish" uses `FakeTrustSource(initial: false)` and `start()` with no launch. It expects `.templates(BuiltInTemplates.all…)`, and after `finish()` it expects `.shuttingDown(app:)`. Both sides of the Notes rule are covered. The file passes (40 tests, exit 0). |
| 2 | nit | resolved | CommandResolver.swift:241 now uses `caseInsensitiveCompare(selector) == .orderedSame`. CommandResolverTests.swift:465 also asserts `refusal(forVariantName: "STRASSE") != nil`, which ties the test to the uniqueness rule. Probe: when I put back `lowercased() ==`, this test fails at :471. |
| 3 | nit | resolved | CommandResolver.swift:216 now has `"No template \(trimmed)"`. The " Nope " expectation at CommandResolverTests.swift:455 fails in a probe that puts back `\(name)`, and it passes with the fix. |
| 4 | nit | rejection stands | The test pins the exact printed JSON. One built-in plus one user template already covers every field of the print shape: built-in flag, zone numbers, a null accordion and an accordion mark. More built-ins would only make the expected output longer. |

## Acceptance criteria re-checked

- [met] Test first: every case named in Notes fails before the change and passes after. — The fixes add cases outside Notes and change none of the named ones. I probed the two new resolver assertions by putting back the old code: each failed (CommandResolverTests.swift:455 and :471) and passed after I restored the source.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0, both run by me. `scripts/test-file.sh` on CommandResolverTests (31 tests) and EngineRequestTests (40 tests) each exit 0. The full suite is deliver's to run.

## Findings

None open or new.

## Checks run by the reviewer

- Fix commit 46f0439 touches only CommandResolver.swift (2 lines), CommandResolverTests.swift, EngineRequestTests.swift and review.md. No test was removed or weakened (the diff only adds lines to the tests), and nothing is out of scope: all three files are in the Issue's Files list.
- Typecheck: `swift build --build-tests` exit 0. `scripts/lint.sh` exit 0.
- Tests: Tests/KokoCoreTests/CommandResolverTests.swift exit 0. Tests/KokoPlatformTests/EngineRequestTests.swift exit 0.
- Probe: I put back both pre-fix lines in CommandResolver.swift. CommandResolverTests failed with exactly the 2 new expectations, and I restored the source with `git checkout -- Sources` (worktree clean).
- Not verified: the full `swift test` suite (deliver runs it). No hand check on real displays.
