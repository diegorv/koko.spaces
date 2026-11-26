VERDICT: APPROVED

Re-review, round 2, of the fixes in 20a80aa9 (`git diff eb70c296..HEAD`) on branch `issue/39-a-probe-run-merges-into-the-committed-facts`.

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|----------|---------|--------|----------|
| 1 | minor | `finish` rewrites `probed.md` when the body never ran | resolved | `e2e/src/probe/run-probe.ts:181` returns before either write when `runId === ""`. `runId` is set only on the first line of `body`, so the guard trips exactly when the body never ran. New test "a run whose probes never ran leaves the committed files as they are" (`probe.test.ts:290`) passes. With the guard removed (temporary mutation, restored with `git checkout`), the test fails. |
| 2 | minor | catalog null test never passes an explicit `null` | resolved | The test's answer now includes `herdr: { minWidth: null }` (`probe.test.ts:346`) and still asserts `minWidth: 300`. With `render.ts:156` changed to skip only `undefined` (temporary mutation, restored), the test fails. |
| 3 | nit | `mergeFacts` doc comment hard to parse | resolved | `e2e/src/probe/kit.ts:61-63` uses the suggested wording. Comment only. |
| 4 | nit | `review-lint` fails: the Issue has no `- [ ]` checklist | rejection stands | Nothing in the code to fix. The Issue file still has no checklist (`grep -n '\- \['` finds nothing), so deliver notes it. |

## Acceptance criteria re-checked

The Issue file has no `- [ ]` checklist, and the previous review marks no criterion not met, so there are no criterion lines here. The fixes touch the rules "no answer keeps the committed answer" and "catalog key stays". The tests named above, plus the rest of `probe.test.ts`, still pass.

## Checks run (each read from its own exit status)

- `bun test src/probe/probe.test.ts src/probe/probe-bodies.test.ts` (from `e2e/`, `relay timeout 300`): exit 0, 32 pass, 0 fail.
- Mutation of the `runId === ""` guard, then `bun test src/probe/probe.test.ts -t "never ran"`: exit 1 (the new test fails). Restored.
- Mutation of the `v === null` skip in `render.ts`, then `bun test src/probe/probe.test.ts -t "reads null"`: exit 1. Restored. `git status --short` is clean afterwards.
- `bun run typecheck` (from `e2e/`, `relay timeout 300`): exit 0.
- `swift build --build-tests && scripts/lint.sh` (`relay timeout 540`): exit 0.
- `scripts/test-file.sh e2e/src/probe/probe.test.ts` exits 1 with "is not under Tests/". The script only handles Swift files, so I ran the bun tests directly.
- No command hit its bound (no exit 124). I did not run the full suite: deliver runs it. No real `bun run e2e:probe` on the Mac (owner-only).

## Findings

1. nit — `.scratch/real-e2e/issues/39-a-probe-run-merges-into-the-committed-facts.md`. Carried over from round 1: the Issue has no `- [ ]` checklist, so `relay review-lint` and `review-ticks` have no criteria to check. `relay review-lint` on this file prints `relay: no acceptance criteria in .scratch/real-e2e/issues/39-a-probe-run-merges-into-the-committed-facts.md` (exit 1). Fix: none needed in the code; deliver notes it.
