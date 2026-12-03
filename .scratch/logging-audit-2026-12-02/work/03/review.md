VERDICT: APPROVED

Reviewed `git diff main...HEAD` at db4f9ccc (base 62afe04b) in the worktree.

## Acceptance criteria

- [met] **The oracle** streams with `subsystem == "dev.diegorv.koko-spaces" AND category == "events" AND process == "KokoSpaces"`, and nothing else in its `log stream` arguments changes. — `e2e/src/oracles/events.ts:120`: the diff touches only the `--predicate` value (plus a one-line comment at :119); `log`, `stream`, `--level debug`, `--style ndjson` are unchanged. `bun test src/oracles/events.test.ts` (run by me from `e2e/`) passes 10/0, and its `toEqual` pins the whole argv.
- [met] **The skill:** the `log show` step at `skills/koko/SKILL.md:124` carries `AND process == "KokoSpaces"`, and the sentence at `:127` that adds `AND category == "events"` still reads correctly with it. — `skills/koko/SKILL.md:124` is `'subsystem == "dev.diegorv.koko-spaces" AND process == "KokoSpaces"'`; :127 still says to add `AND category == "events"` inside the predicate, which gives a valid three-term AND. Probe: `/usr/bin/log show --last 30m --info --predicate 'subsystem == "dev.diegorv.koko-spaces" AND process == "KokoSpaces"'` exited 0 and returned 25 lines, all `KokoSpaces: [dev.diegorv.koko-spaces:…]`, none from `swiftpm-testing-helper`.
- [met] **The smoke script:** `scripts/smoke/unplug.py:109` carries the same term, and `python3 -m py_compile scripts/smoke/unplug.py` passes. — `scripts/smoke/unplug.py:109` has `'subsystem == "dev.diegorv.koko-spaces" AND process == "KokoSpaces"'`; `py_compile.compile("scripts/smoke/unplug.py", cfile=<scratchpad>, doraise=True)` exited 0 (bytecode written outside the repo).
- [met] **Tests, written first and seen failing:** the oracle unit test in `e2e/src/oracles/events.test.ts` (the `toEqual` at `:121`) expects the process term. It pins the predicate, which is what leaves another process's lines out; only a live run proves that `log stream` applies it. — `events.test.ts:121` expects the new predicate. Commit order: be1b60ab carries test and code together, so "first" rests on the build report; I reproduced the red state with a mutation instead: removing ` AND process == "KokoSpaces"` from `events.ts` gives 9 pass / 1 fail on that test; restored from a saved copy, green 10/0.
- [not met] **Live, after the merge:** a zones-01 run while a `swift test` of this repo runs does not FAIL on the test's events. — Owner-only: it needs a live zones-01 run on the owner's Mac after the merge; not run here. Does not hold back APPROVED.

## Findings

1. nit — `skills/koko/SKILL.md:127`: the added sentence "The `process` term leaves out the lines koko's own tests log under the same subsystem." was not asked by the Issue. It is accurate and helps an agent understand the predicate, so keep it; noted only as a small doc addition beyond the criteria.
2. nit — `.scratch/logging-audit-2026-12-02/work/03/discovery.md` (Plan, step 1) names `scripts/test-file.sh e2e/src/oracles/events.test.ts`, but that script only runs Swift files under `Tests/` (it exits 1 with "is not under Tests/"); the e2e file runs with `cd e2e && bun test src/oracles/events.test.ts`. Workflow record only; fix the wording if discovery is revisited.

No blocker, major or minor findings. No Swift change, as the Issue requires. No scope creep in source: the four non-record files are exactly the ones the Issue names. Other docs that still use the bare subsystem predicate (`docs/swift.md:81`, `docs/manual-checks.md`, `docs/spec/persistence-and-recovery.md:242`) are cut from this Issue to Issue 20, per the Issue's Comments. The `koko` CLI (`Sources/KokoCLI`) logs nothing under the subsystem, so the process term drops no koko lines; the bundle executable is `KokoSpaces` (`scripts/bundle.sh:45`, `e2e/src/safety/paths.test.ts:8`). The fake `log stream` in `e2e/src/safety/fake-mac.ts:303` matches on `args[0] === "stream"` only, so no e2e scenario test depends on the predicate text.

## Checks run

- `relay check-records`: "no record of this tree"; 0 test files cited from records, 1 test file run by me.
- `bun test src/oracles/events.test.ts` (cwd `e2e/`): exit 0, 10 pass / 0 fail. The test verdict rests on this file.
- Mutation (process term removed from `events.ts`): exit 1, 9 pass / 1 fail; file restored, worktree clean.
- Typecheck `swift build --build-tests && scripts/lint.sh`: exit 0.
- `bun run typecheck` (cwd `e2e/`): exit 0.
- `python3` `py_compile` of `scripts/smoke/unplug.py`: exit 0.
- Live probe of the skill's predicate with `/usr/bin/log show`: exit 0, only KokoSpaces lines.
- No command was stopped by the runner at its bound.
- Not run: the full suite (the ship driver's), and the live zones-01 criterion (after the merge, owner-only).

## Resolution

- not fixed (nit): `skills/koko/SKILL.md:127`: the added sentence "The `process` term leaves out the lines koko's own tests log under the same subsystem." was not asked by the Issue. It is accurate and helps an agent understand the predicate, so keep it; noted only as a small doc addition beyond the criteria.
- not fixed (nit): `.scratch/logging-audit-2026-12-02/work/03/discovery.md` (Plan, step 1) names `scripts/test-file.sh e2e/src/oracles/events.test.ts`, but that script only runs Swift files under `Tests/` (it exits 1 with "is not under Tests/"); the e2e file runs with `cd e2e && bun test src/oracles/events.test.ts`. Workflow record only; fix the wording if discovery is revisited.
