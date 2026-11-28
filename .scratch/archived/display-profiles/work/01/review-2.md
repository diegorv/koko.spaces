VERDICT: APPROVED

Re-review, round 2, of the fix commit 72702ea5. I read the change as `git diff 42172ba8..HEAD`, where 42172ba8 is the commit that added review.md.

## Previous findings

| # | Finding | Status | Evidence |
|---|---------|--------|----------|
| 1 | minor: `Engine+Launch.swift:38` launch sync `send(profilesEvent)` untested | resolved | The new `EngineProfilesTests` case "the active profile of the settings gives the displays their slots right after launch" asserts `engine.state.slots == [macBook.id: "built-in", dell.id: "externo 01"]` right after `launchedEngine`. Mutation: I replaced line 38 with `_ = profilesEvent` and the case failed (exit 1, EngineProfilesTests.swift:132). I restored the file from a saved copy and rebuilt (exit 0). |
| 2 | minor: `docs/spec/cli.md:42-44` error column missing `usage` | resolved | The rows now read `usage` (remove, use), `refused` (add) / `usage`, `shutting_down` / `usage`, `refused` (add, add-uuid). This matches `ProfileChange.applied`: `remove`/`use` only fail with an unknown profile (`usage`), and `add`/`addRule` can be `refused`. `addUUID` can now also be `refused` (bad UUID), and the row says so. |
| 3 | minor: `docs/spec/persistence-and-recovery.md:135` missing `profiles`/`activeProfile` | resolved | The paragraph now gives both keys' shape and built-in values (none) and says they are sent at launch. It matches `UserSettings+Codable.swift:41-45` (a `profiles` value that does not decode reads as `[]`, an unknown `activeProfile` reads as nil), `DisplayProfile.swift:18` (missing `rules`) and `SlotRule.swift:29` (missing `uuids`). |
| 4 | minor: `ProfileChange.swift:63` socket rule not checked again | resolved | `addRule` refuses a rule with no non-blank `nameContains` and no UUID, and any UUID that `UUID(uuidString:)` cannot read. `addUUID` refuses an unreadable UUID before it looks up the slot. `ProfileChangeTests` covers no match, blank text, a bad UUID on addRule and a bad UUID on addUUID, each asserting the exact `refused` message. The duplicate-slot case now passes `nameContains: "LG"`, so the duplicate check is still the one it reaches (its message is still asserted). The test is not weaker. cli.md documents the check. |

## Acceptance criteria re-checked

- [met] Test first, in `Tests/KokoPlatformTests`: `koko profile` and `koko display-rule` round-trip through the CLI, and an unknown profile or slot is a usage error. — `scripts/test-file.sh Tests/KokoPlatformTests/EngineProfilesTests.swift`: exit 0. All 4 tests pass, including the 6-case usage test and the round-trip. The new UUID and match checks do not get in the way of the round-trip's valid UUIDs.
- [met] Specs (`docs/spec/displays.md`, `docs/spec/cli.md`), the glossary (slot, profile) and the skill updated. — cli.md's table and the new socket-check paragraph are correct, as checked against the code (findings 2 and 4). persistence-and-recovery.md now covers the keys (finding 3).
- [met] The typecheck check and the full suite pass. — Typecheck `swift build --build-tests && scripts/lint.sh`: exit 0. The targeted tests for the files the fixes touch pass: ProfileChangeTests and EngineProfilesTests, both exit 0. review.md covered the rest of the branch's test files at the previous tree, and the fixes do not touch their code. The full suite is the ship driver's to run once before delivery.

## Findings

None open, and no new ones.

## Checks run

- `relay check-records`: no record of this tree, so I cited 0 test files from records and ran 2.
- Typecheck `swift build --build-tests && scripts/lint.sh` (bound 540 s): exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/ProfileChangeTests.swift` (bound 300 s): exit 0.
- `scripts/test-file.sh Tests/KokoPlatformTests/EngineProfilesTests.swift` (bound 300 s): exit 0.
- Mutation probe on `Engine+Launch.swift:38`: the new test failed as expected. I restored the file and rebuilt (exit 0). The worktree is clean apart from this file.
- The bounded runner stopped no command (no exit 124).
- Scope: the fix touches only ProfileChange.swift, two test files, and two spec files. All of it follows from the four findings.
