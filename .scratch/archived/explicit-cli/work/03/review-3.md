VERDICT: APPROVED

## Previous findings

| # | Severity | Finding (review-2) | Status | Evidence |
|---|----------|--------------------|--------|----------|
| 1 | nit | The `desktopClickDisplay` doc does not list `focusDisplay` among what ends a bare-desktop click | resolved | Commit 19fa33f: Sources/KokoCore/Workspace/WorkspaceState.swift:47 now reads "a switch, a focus-display, `newWorkspace`, ...". The change is to a doc comment only. Leaving out move and swap is a fair call: they were missing before this Issue, so they are outside its scope. |

Full-suite failure fixed in commit a6b1bce (not a review finding): e2e/src/run.test.ts. The branch adds `"focus-display"` to `contractCommands` (e2e/src/drivers/koko.ts:122), and the driver probes `--help` once per key (koko.ts:379), so the session spawns one more process. The list now has 26 keys; I counted lines 96-122. On main the test expects 42 spawns, "25 help probes" and two "41 spawned" lines. The fix sets them to 43, 26 and 42, one more each. That is exactly the probe the branch adds, so the test checks the same thing as before and is not weakened. No other e2e test asserts a spawn total or a probe count (grep for `spawned()).toBe` and `help probe` over e2e/src test files).

## Acceptance criteria re-checked

- [met] Docs: `docs/spec/cli.md` (`koko switch` refusal, new `koko focus-display` section, table, exit codes), `docs/spec/switching-and-show-all.md` (CLI vs hotkey for a workspace shown elsewhere), `skills/koko/SKILL.md` (the `focusOnly` rules and the worked example's step 2), `KokoCommand.help`, e2e driver (`contractCommands`, a `focusDisplay` method; `switch` callers that relied on `focusOnly`). — the fixes leave the driver's `contractCommands` entry and `focusDisplay` method (koko.ts:122, :321) as review-2 checked them, and update only the harness count that the new entry changes. The e2e tests src/run.test.ts and src/drivers/koko.test.ts pass in my run.
- [met] `swift test`, `cd e2e && bun test && bun run typecheck` pass. — the targeted tests for these fixes pass: `bun test src/run.test.ts src/drivers/koko.test.ts` gave 31 pass and 0 fail. `bun run typecheck` passes, and so does `swift build --build-tests && scripts/lint.sh`. The Swift change is a comment only, so no Swift test is affected. The full suite is deliver's to run.

## Findings

None open and none new.

## Other checks

- Typecheck `swift build --build-tests && scripts/lint.sh`: exit 0.
- `cd e2e && bun run typecheck`: exit 0.
- `cd e2e && bun test src/run.test.ts src/drivers/koko.test.ts`: exit 0 (31 pass, 0 fail). `scripts/test-file.sh` accepts only files under Tests/, so I ran the e2e files with bun directly.
- No command hit the runner's bound (no exit 124).
- Scope: since review-2, the fix commits touch only the doc comment, run.test.ts and review-2.md's Resolution. No test was deleted or loosened.
- Not run: the full suite (deliver's), the live E2E lane (E2E_LIVE), and nothing on real displays.
