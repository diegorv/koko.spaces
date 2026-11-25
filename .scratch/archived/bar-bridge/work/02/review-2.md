VERDICT: APPROVED

## Previous findings

| # | Finding | Status | Evidence |
|---|---------|--------|----------|
| 1 | minor: the `"active": null` encoding while not ready is not tested | resolved | Commit 105be5a changes only `Tests/KokoCoreTests/BarSnapshotTests.swift` (+4/-1). The pre-launch test (BarSnapshotTests.swift:48-60) now decodes `snapshot.encoded()` with `JSONSerialization` and expects `json["active"] is NSNull`. Without the hand-written `encode(to:)` (BarSnapshot.swift:80-87), the synthesized encoder calls `encodeIfPresent` for `Int?` and leaves the key out, so `json["active"]` is nil and `nil is NSNull` is false: the test would fail. No existing assertion was removed or weakened. The only other change adds `throws` to the test so it can use `try #require`. |
| 2 | nit: the `window != nil` filter has no test | rejection stands | MVP 01 invariant 2 forbids a member without a window, so no valid fixture can exercise the filter (BarSnapshot.swift:70). The first review asked for no change now. Deferring the test to MVP 02 is reasonable. |

## Acceptance criteria

- [met] The tests fail first, then pass. — The red/green order holds as before: d28fc30 adds tests only, and 3a80cf1 adds the type. The fix commit 105be5a adds an assertion and changes no source. `scripts/test-file.sh Tests/KokoCoreTests/BarSnapshotTests.swift` on HEAD: exit 0, 5 of 5 tests pass. The full suite is deliver's to run.
- [met] The encoded keys are exactly the Contract's. — The full-string test still pins the Contract's key set when ready. The new assertion pins that a not-ready snapshot still carries `active` as null, so the key set does not change with `ready`.

## Findings

None open or new.

## Other checks

- Typecheck: `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0.
- Tests: `scripts/test-file.sh Tests/KokoCoreTests/BarSnapshotTests.swift` exit 0, 5 of 5 pass. The fix changes no source, so no other test file covers it. The full suite was not run (deliver runs it).
- Scope: since the first review, the fixes touch only the test file and the `## Resolution` section of `work/02/review.md`. Branch total (`git diff main...HEAD`): the Issue's two Swift files plus `work/02/` records.
- Worktree clean before this file was added.
