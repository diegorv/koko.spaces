VERDICT: APPROVED

## Acceptance criteria

- [met] Test first, in `EngineRequestTests`: "a change undone before the request keeps an if-revision that saw the same desk". Hide the app and show it again, then a mutation with the first revision succeeds (today it gets `revision_conflict`). — `Tests/KokoPlatformTests/EngineRequestTests.swift` adds the test of that name. `hideAndShowTerminal` sends two observations, one with Terminal's windows `isAppHidden: true` and one with them shown, so the revision goes 1 → 3. Then `.newWorkspace` with `--if-rev 68444:1` replies `changed(true, revision: "68444:4")`. Mutation probe: I put back the old compare (`guard token != revision else { return nil }` in `Engine+Revision.swift`) and this test failed. With the branch code restored it passes (relay record: `scripts/test-file.sh Tests/KokoPlatformTests/EngineRequestTests.swift`, exit 0).
- [met] Test first: a token whose desk differs is still refused, with `conflict.changed` naming the part that changed. — "an if-revision whose desk differs is refused, naming the part that changed" expects `.revisionConflict(current: "68444:2", changed: ["workspace:id:1.windows"])`, and no event is handled. The two stale-revision tests now expect `["displays", "workspaces", "workspace:id:1.windows", "workspace:id:1.zones"]`. The prefer test expects `Conflict(changed: ["workspace:id:1"])` on the wire reply. `CommandReplyTests."a revision conflict says what changed, or null when koko cannot tell"` checks the exact JSON (`"conflict":{"changed":[...]}` and `{"changed":null}`) and the round trip. I ran it and it passed.
- [met] Test first: a token from another pid, and a token older than the table, are refused. — "an if-revision from another run, or older than the last 32 revisions, is refused naming nothing" makes 32 hide/show changes, so the desk ends where revision 1 saw it. It checks four tokens. `68444:1` (dropped from the table, though its desk is the current one) gets `changed: nil`. `501:33` (another pid) gets `changed: nil`. `68444:+33` (malformed) gets `changed: nil`. A dry run with `68444:3`, still in the table, is accepted. Mutation probe: I removed the eviction line (`recentRevisionKeys[revisionCounter - Self.keptRevisions] = nil`) and this test failed. The rule-set test with `"0:0"` expects `Conflict(changed: nil)`.
- [met] Test first, in `ReadModelTests`: the revision key of A equals the key of A after B. — `ReadModelTests."the revision key of a desk equals its key once a change is undone"` switches the side display from Empty to Overflow and back to Empty. It asserts the changed key differs and the undone key equals the first. A `changedParts` test is also added. I ran it: 18 tests passed.
- [met] Glossary, `cli.md` and the skill updated. — The GLOSSARY Revision entry now says an accepted `--if-rev` means "the same desk" and states the 32-entry limit. `docs/spec/cli.md` "--dry-run and --if-rev" gives the new meaning, the `conflict.changed` labels, `null` and an example reply, and the reply section points to it. `skills/koko/SKILL.md` covers step 6 (read `conflict.changed`, retry when it names nothing the plan uses, re-plan on `null`), the mid-plan paragraph and the exit-5 row, which is the Issue's skill sentence. The `koko help protocol` page is updated too, and `KokoCommandHelpTests` checks for `conflict.changed`.
- [met] The typecheck check and the full suite pass. — I ran `swift build --build-tests && scripts/lint.sh` under the bounded runner: exit 0. Targeted tests: I ran ReadModelTests (18/18), CommandReplyTests (18/18) and LiveCommandSocketTests (15/15) myself. Relay records at this HEAD cover EngineRequestTests, KokoCommandHelpTests, KokoCommandTests, CommandLogLineTests and EngineRandomSequenceTests, each exit 0. The full suite is the ship driver's to run, once before delivery.

## Verification

- Typecheck: `swift build --build-tests && scripts/lint.sh`, exit 0.
- Test files cited from relay records (5): each passed at this tree, relay record:
  - `scripts/test-file.sh Tests/KokoPlatformTests/EngineRequestTests.swift`
  - `scripts/test-file.sh Tests/KokoCoreTests/KokoCommandHelpTests.swift`
  - `scripts/test-file.sh Tests/KokoCoreTests/KokoCommandTests.swift`
  - `scripts/test-file.sh Tests/KokoPlatformTests/CommandLogLineTests.swift`
  - `scripts/test-file.sh Tests/KokoPlatformTests/EngineRandomSequenceTests.swift`
- Test files I ran (3), all exit 0:
  - `Tests/KokoCoreTests/ReadModelTests.swift`
  - `Tests/KokoCoreTests/CommandReplyTests.swift`
  - `Tests/KokoPlatformTests/LiveCommandSocketTests.swift`, which exercises `CommandTransportResult`, whose pattern match the branch changed.
- Mutation probes: EngineRequestTests ran twice against temporarily mutated `Engine+Revision.swift`.
  - The plain compare put back: the "change undone" and "older than 32" tests failed.
  - The eviction removed: the "older than 32" test failed.
  - The file was restored from a copy each time, and the worktree is clean.
- The test verdict rests on these 8 files.
- The runner stopped no command at its bound (no exit 124).

## Code read

- `revisionConflict(for:)` compares the given token against tokens it builds itself (`"\(pid):\(counter)"`) and never parses it, so `+33` or `033` cannot match.
- The table holds counters c-31…c: the seed `0` is dropped at counter 32. That agrees with "the last 32" in the docs and with the test (3 kept and 1 dropped at 33).
- `changedParts(since:)` covers every field of the revision key. The constant and live-only fields are the same in every key. The display list, `showingAll`, `ready`, the workspace id order, and per workspace the number, name and preferredDisplay, windows, zones and variants are each compared. So two keys that differ always give a non-empty list.
- The labels hold no titles or names.
- `conflict` is attached only for `.revisionConflict` (`Engine+Command.swift`) and is encoded only when present.
- No other path in `Sources` compares `ifRevision`.
- The e2e driver ignores the new key: its retry reads only `error.code` and `revision`.
- No scope creep. The help page edit is covered by the docs criterion. The `CommandLogLine`, `CommandTransportResult` and `KokoCommand` edits only add the third field to existing pattern matches.

## Findings

1. minor — `Sources/KokoCore/ReadModel/KokoCommandHelp.swift:590-593`: the printed `koko help protocol` page's `conflict.changed` text leaves out two things that `cli.md` includes. Its label list lacks `"ready"`, which `changedParts` can return. Its null case ("another run's revision, or one older than the last 32") lacks the malformed token. Fix: add `"ready"` to the label list and "a malformed one" to the parenthesis, as `cli.md` has them.

## Resolution

- Finding 1 (minor) fixed: the `koko help protocol` text for `conflict.changed` now lists "ready" and names a malformed token in the null case, as `docs/spec/cli.md` does.
