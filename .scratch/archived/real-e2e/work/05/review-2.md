VERDICT: APPROVED

Re-review, round 2, of the fixes in ed32688 (`git diff 7ce7082..HEAD`) for the 11 findings in review.md.

## Previous findings

| # | Sev | Status | Evidence |
|---|-----|--------|----------|
| 1 | major | resolved (carried on) | Issue 06 `## Comments` now has the 2026-11-24 entry. It names `registry.guardFacts()` with `runTmp`, Herdr's and T3 Code's pids and CG ids, the lazy per-spawn read, and a test that a wired `apps.closeWindow` passes the real guard. It also lists the new Chrome `open` and `code -n` dependencies on `runTmp` and `ownedPids`. run.ts is outside this Issue's Files. |
| 2 | minor | resolved | guard.ts:113-120: once the text contains `quit`, the `never` check runs first. Then every `application id "…"` in the text must be in `quittableIds`, meaning catalog, not `never`, not protected, or koko's id. A quit with no id is refused. guard.test.ts has refused rows for Safari, Mail and a WhatsApp + Mail script. The only real quit senders, apps.ts:170 (catalog rows) and koko-life.ts:63 (koko), still pass, and the safety tests are green. |
| 3 | minor | resolved, with a remainder (finding 1 below) | guard.ts:253-257: Chrome `--args` needs exactly one `--user-data-dir` equal to `join(runTmp, "chrome-profile")`, the same join app-catalog.ts:98 builds. The bare reopen needs no flags and a non-empty `ownedPids`. Refused rows cover no profile, the owner's profile, two profiles, no runTmp and no owned pid. The allowed-row test at guard.test.ts:82 was given a ctx, not weakened: it still asserts the protected-app refusals. |
| 4 | minor | resolved | apps.ts:285 and :371 refuse `quit === "never"`. New test "finder and iterm2 are never reopened or relaunched…" asserts `AppRefused` for both calls and that no `open` was sent. |
| 5 | minor | resolved | apps.ts:229-236: after `until` finds a candidate, `stable` reads the candidate id set until 2 reads (4 for Electron) agree. On timeout it takes `last`, and anything other than exactly one window fails. The new test adds the second window on the second titled read. Before the fix, `until` returned on the first read with one candidate, so the test discriminates. |
| 6 | minor | resolved | apps.ts:213-216 refuses before `recipeArgs`/`runRecipe` when a bundle pid that the suite does not own runs, for apps that are not `never` and not `quitVia: "term"`. Before the fix, such a step always failed after the window was already open (the `holder === undefined` path), so no scenario loses capability. New VS Code test: `AppRefused`, no `open` and no `code` sent, window count unchanged. |
| 7 | minor | resolved | desktop.ts:91-96 walks all descendants and skips unnamed ones. The new nested fixture gives both rows and no stray workspace rows. |
| 8 | nit | resolved | apps.ts:344-364: `forget()` on both the `already gone` and `quit` returns. The Chrome test asserts `owned()` is empty, then opens a fresh throwaway window `koko-e2e-c4`. |
| 9 | nit | resolved | registry.ts:15 `name` with a doc comment. The only reader (`guardFacts`, registry.ts:151) does not use the field, and no test asserted `comm` on a registry entry. |
| 10 | nit | resolved | apps.ts:295-302 joins with linefeed in AppleScript and splits on `\n`. The guard test row uses the exact three-`-e` form, and the fake in apps.test.ts matches it. The test with "Inbox, 3 unread" stays one title. The AppleScript has not run against a real Chrome (Issue 07's probe). |
| 11 | nit | resolved (carried on) | Issue 06 `## Comments` has the Issue 02 owner-step entry. |

## Acceptance criteria re-checked

- [met] Test first: every case named under Test first fails before the change and passes after. — The fixes delete no named case and weaken none. The one changed allowed row (guard.test.ts:82) gained a ctx and still asserts the same refusals. All named cases pass in the targeted run below.
- [met] Guard: a static test asserts that no non-test source under `e2e/src/drivers/` (`*.test.ts` excluded) contains `open -a`, `pkill`, `killall`, `--headed` or `tell application "` (an app by name). — The new AppleScript in apps.ts uses `application id`, and the static test in apps.test.ts passes.
- [met] Guard: `bun test` never spawns `open`, `osascript`, `agent-desktop` or `kill` for real (every driver test uses a fake `Proc`; a check over the argv the fakes received). — The new tests use the same `desk()` fake Proc. The argv check test passes.
- [met] `cd e2e && bun test && bun run typecheck` passes, and so do the typecheck check and the full suite of `.agent-relay-lite/config.json`. — Typecheck: `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0, `bun run typecheck` exit 0. Targeted tests: `bun test src/drivers src/core src/build-native.test.ts` exit 0 (111 pass, 0 fail, 11 files) and `bun test src/safety src/static src/run.test.ts src/restore-cli.test.ts` exit 0 (82 pass, 0 fail, 17 files). Deliver runs the full suite.

## Findings

1. minor — e2e/src/core/guard.ts:254. The bare `open -b com.google.Chrome` reopen passes while `ctx.ownedPids` holds any pid of the suite's, such as a suite kitty or KokoE2EWindow, not only a Chrome pid. With a suite kitty running and no Chrome, the guard lets the reopen through, and it would start the owner's Chrome profile. apps.ts:288 (`chromeAlone`) still blocks that, so only the second layer is loose. Fix: give `guardFacts().ownedPids` the entry's bundle id (the registry `pid` entry has `app`), allow the bare reopen only when an owned pid is Chrome's, and add a refused row where the owned pid belongs to another app. This can go to Issue 06 with finding 1 of review.md, since that Issue wires the guard facts.

No regressions found. Scope: the fix commit touches only the guard, the app, desktop and registry drivers, their tests, the Issue 06 file (the carry-on comments) and review.md.

## Not verified

- The linefeed-joined AppleScript and the stable-settle cost (one or more polls per `newWindow`) have not run against live apps. Issue 07's probe checks them.
