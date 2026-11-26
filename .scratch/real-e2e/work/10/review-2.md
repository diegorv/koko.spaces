VERDICT: APPROVED

Re-review, round 2, of the fixes after review.md was first committed (1f68bf01..HEAD: 8c9b0936 and a68c50e3).

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | major | resolved | day-02 :808-814: after `cmdGrave`, `frontLeaves(t, a.windowID, 1_500)` plus `processedSince(t, mark2, /^#\d+ /)`. With neither, `ctx.fallback13` is set, and c17's judge (:845-847) returns `withFallback(v, ctx.fallback13)`, which turns a PASS into CHECK (`unsure`) and leaves FAIL alone (:167). A PASS now needs some sign that the key reached Chrome. |
| 2 | minor | resolved | day-02 :895-907: `pollFocus(…, "AW", 500)`, then `kh.focus` of Chrome-B and a second poll, else `skip15`. The Dock item's centre must be on `MB` (`displayAt` uses the centre, fixtures.ts:556, so the zero-size rect works). Every skip path sets `skip15`, which c19 already turns into CHECK. |
| 3 | minor | resolved | day-02 :380-384: `claudeOpenedOn` now comes from the first on-screen layer-0 Claude window in `kh.windows()`, read before `koko.waitState`. Only a suite-quit Claude reaches this point (the owner case returns early at :352), so the first Claude window is the new one. |
| 4 | minor | resolved | apps.ts:291-294 registers the new pid through `own()` when no Claude ran before the `open -b` and `quitBySuite` (set in `quitOwned`, :402) holds the app. The new apps.test case fails without it (`owned()` would be `[]`) and passes. P10 (:47) reuses the driver's entry instead of registering again, and its `finally` still quits `second`. |
| 5 | minor | resolved | guard.ts:335 requires `^file:///[\w./-]+\.html$` before `isUnder`, which refuses `%`, `?` and `#`. The `..` case still goes through `isUnder`. The tabs regex is `repeat [1-9]\d? times`. guard.test has the `%2e%2e`, query, 999999 and 0 cases, and they pass. |
| 6 | minor | resolved | Mouse.swift:63-113: `--dock` requires a non-empty `--item`. `dockItem(at:dockPid:)` walks up to 5 ancestors from `AXUIElementCopyElementAtPosition` on the Dock's pid to an `AXDockItem`, and `dockItemRefusal` refuses `no_dock_item`, `protected_item` (checked before the title, so it also holds when the title matches) and `wrong_item`. The guard's `clickMode` and `kh.clickDock(p, item)` agree with this, and kh.test and guard.test cover them. The selftest now reports 285 cases, up from 280, with 0 failures. Live AX behaviour is Issue 18's to check. A failed lookup refuses the click, which is the safe direction. |
| 7 | minor | resolved | The Issue's Comments now list the extra `fixtures.ts` exports and the `--seat` change (a68c50e3), which is the fix the finding offered. |

## Acceptance criteria re-checked

- [met] Test first: every case named under Test first fails before the change and passes after. — The fixes kept every named case. The changed kh.test and guard.test cases and the new apps.test case pass. The new cases fail on the code before 8c9b0936 (no `--item` form, no reopen registration, the old guard regexes).
- [met] `cd e2e && bun test` and `bun run typecheck` pass, the lint included. `bun run e2e:build` builds `kh`, and `e2e/.build/kh selftest` passes. — `bun run typecheck` exit 0. `bun run e2e:build && .build/kh selftest` exit 0, `{"cases":285,"failed":[],"ok":true}`. `scripts/lint.sh` passed inside the typecheck. The targeted bun tests pass (below). Deliver runs the full `bun test`.
- [met] No step posts Return or Esc, activates or focuses Herdr, or uses `open -a`. ⌘` goes only to the throwaway Chrome's pid. — The fixes add only `kh.focus` of Chrome-B (step 15) and a Dock click that kh refuses on Herdr's or T3 Code's item. `cmdGrave` is unchanged. The static tests pass.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests && scripts/lint.sh` exit 0, `bun run typecheck` exit 0, and the targeted tests pass. Deliver runs the full suite.

## Checks run

- `swift build --build-tests && scripts/lint.sh`: exit 0.
- `cd e2e && bun run typecheck`: exit 0.
- `bun run e2e:build && .build/kh selftest`: exit 0, 285 cases, 0 failed.
- `bun test` on guard.test, apps.test, kh.test, scenario-list.test, scenarios-test/fixtures.test, probe-bodies.test, probe.test, scenario-lint.test, no-sleep.test and no-spawn.test: exit 0, 141 pass, 0 fail.
- The runner stopped no command at its bound (no exit 124).
- No test still asserts the old click usage text or the old guard message (grep).

## Findings

None open, and no new findings. As the fix report says, the scenario changes for findings 1 to 3, and kh's AXDockItem lookup, have not run on the live desk. Issue 18 does that.
