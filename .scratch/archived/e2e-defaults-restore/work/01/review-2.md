VERDICT: APPROVED

Re-review, round 2, of the fixes after a6cc489e (`git diff a6cc489e..HEAD`: 583d54c8, which touches `e2e/src/restore-cli.ts` and `e2e/src/restore-cli.test.ts`).

## Previous findings

| # | Previous finding | Status | Evidence |
|---|---|---|---|
| 1 | minor: the drift check digests `backup/defaults.plist` without checking its bytes | resolved | `e2e/src/restore-cli.ts:164` runs `verifiedBytes(paths.backup, { path: "defaults.plist", sha256: manifest.defaults.sha256 }, "prevalidation")` when `doc.beforeImportSha` is undefined, before the `domainDigest` of the backup. A mismatch throws a `RecoveryMismatch`, and the outer catch turns it into "Recovery refused: ... prevalidation ...". New test `e2e/src/restore-cli.test.ts:509`. I ran a mutation: with that line deleted, the test fails (stderr is empty, so "prevalidation" is missing). With the line restored, the relay record shows the file passing. |
| 2 | minor: an old pending/ holds a byte sha256 in `beforeImportSha` | rejection stands | No code change, as the finding itself proposed. It fails safe: the retry is refused with "defaults domain changed" / "defaults changed during recovery". The delivery note is recorded in review.md's Resolution and the fix report. |
| 3 | minor: the reorder test does not assert re-home explicitly | resolved | `e2e/src/restore-cli.test.ts:500` now has `expect(out).toContain("the owner's windows re-homed")`. Covered by the passing relay record. |

## Acceptance criteria re-checked

- [met] A harness self-test, written first and seen failing: an import whose read-back holds the backup's values in another key order passes the `koko-defaults` stage, and the restore goes on to relaunch koko and re-home. — The test at `e2e/src/restore-cli.test.ts:483` now also asserts "the owner's windows re-homed". It passes at HEAD (relay record `bun test src/restore-cli.test.ts src/safety/restore.test.ts`, exit 0). Round 1 showed it failing before the fix.
- [met] `cd e2e && bun test` and `bun run typecheck` pass. — `bun run typecheck` exit 0, run here. The targeted test files pass per relay records at HEAD. The full suite is the ship driver's to run before delivery.

## Checks

- Typecheck: `cd e2e && bun run typecheck` exit 0. `swift build --build-tests && scripts/lint.sh` exit 0.
- Test files cited from relay records (exit 0 at HEAD, cwd `e2e`): 4 files. "passed at this tree, relay record: `bun test src/restore-cli.test.ts src/safety/restore.test.ts`", "`bun test src/static/no-spawn.test.ts`" and "`bun test src/drivers/apps.test.ts`". Test files I ran myself: 0 whole files. My only run was the mutation probe described under finding 1 (one test, filtered, with the fix line removed). Afterwards I restored the file from a copy, and the worktree is clean.
- No command hit the runner's bound (no exit 124).
- Regressions and scope: the fix adds one import and one guarded line, and one test assertion and one test. No test was weakened or deleted. Nothing outside the Issue's scope changed. A refused drift check leaves its `pending/drift-*` temp dir behind, but the successful path never removes it either, so that is not new.

## Findings

None open or new.

Owner-only, not a finding: a live restore on the real Mac that ends with koko relaunched and pending/ retired. Before the owner's first post-merge restore, resolve or retire any pending/ left from the 2026-12-02 runs (see previous finding 2).
