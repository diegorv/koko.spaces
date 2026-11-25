VERDICT: APPROVED

## Acceptance criteria

The Issue file has no `- [ ]` checklist, so this list is empty. What I checked against the Issue's own text (the 2026-11-25 comment) is below.

## Checked against the Issue text

- **X3 and P05 "Doesn't fit"**: the 2026-11-25 comment says both held in probe run 1c, and the diff leaves them alone (no change to `x3-focus-latency.ts`). The only change on the Doesn't fit path is the extra `kind` regex passed to `watch`. This is not scope creep.
- **P06 "do not require the item's bounds to fall on the MacBook; try the AXPress on the item agent-desktop lists, record bounds and display as read"**: holds. `p06-status-item-per-display.ts:54-57` presses the main display's item, or else `items[0]`. `placed` keeps the bounds and `display: "none"` as read. agent-desktop's headless `click @ref` is an AXPress with no cursor (spec.md:97), so an off-screen x of -4190 does not stop it. Test `P06 presses the item the snapshot lists even off every display…` drives `p06.run` with run 1c's x -4190 snapshot and checks `agent-desktop click @s:e1` and the Cancel press. The old code would fail it, because it skipped the rename.
- **P06 "if really hidden, record that and say how Issue 08 reaches Rename…"**: holds. `facts.hidden` names `koko rename`, and that command exists (`Sources/KokoCore/Command/CommandParser.swift`, `e2e/src/drivers/koko.test.ts:88`). The second case of the same test covers it. See finding 1 for a mislabel.
- **P05 "check in koko's source what ⌃⌥⌘F5 does and whether it announces No zone 5"**: done in `work/24/discovery.md`. I checked the logging chain myself. `HotkeyService.swift:136-137` logs `hotkey <kind>` at info level to the `events` category. `Engine.swift:377-381` logs the processed line. `LiveHUD.swift:36-37` logs `announce on`. `EventLogLine.swift` writes `putFrontWindowInZone 5` and `putWindowInZone <key> zone 2`, which are the strings the regexes at `p05-hud-text-by-ax.ts:105,111` match.
- **P05 "check that the key reached koko and that the events log is read over the right window"**: holds. The events oracle streams `--level info` on the `events` category (`oracles/events.ts:113`), so a live run captures the hotkey and processed lines. `watch` now records them as `logged` and `reachedKoko`. The time window (`mark` before the watch, then `linesSince`) is unchanged, and it is the same window that caught the Doesn't fit `announce on` line.
- **P05 "fix the probe (test first, with a fake that reproduces this run's empty result)"**: holds. Test `P05's watch tells an act that never reached koko…` starts from run 1c's empty result (`{seenByAx:false, seen:[], announced:[]}` plus `reachedKoko:false, logged:[]`). It also covers the case where koko took the key without announcing, and an announce line. The old `watch` would fail the `toEqual`. The test and the fix are in the same commit, so I cannot tell from git whether the test was red first.
- **"Then run P05 and P06 again in a probe run on the owner's Mac"**: not done. This is owner-only: it needs `E2E_LIVE=1` on the owner's desk (finding 3).

## Checks run (this review, at HEAD c2a263c5)

- `bun test src/probe/probe-bodies.test.ts src/probe/probe.test.ts src/static` (in `e2e/`, bound 300 s): exit 0, 19 pass, 0 fail. My test verdict rests on these files. `probe-bodies.test.ts` is the only test file that imports the changed probes. `src/static` includes the no-sleep scan.
- `bun run typecheck` (in `e2e/`, bound 300 s): exit 0.
- `swift build --build-tests && scripts/lint.sh` (bound 540 s): exit 0.
- No command was stopped at its bound. I did not run the full suite: deliver runs it.
- `e2e/probed.md` still shows the old P05/P06 records and answers. The probe run regenerates that file, so the stale lines are not a finding.

## Findings

1. **minor**, `e2e/src/probe/probes/p06-status-item-per-display.ts:58`: `hidden` is set whenever `facts.renameReached !== true`. That also covers `rename()` throwing (`facts.rename = "no answer: …"`) and an item with no `ref_id`, where `renameReached` is undefined. In those cases a failed agent-desktop call is recorded as "the item is off every display, likely hidden in the menu bar", and the summary repeats it. Fix: test `facts.renameReached === false`, and add a case where `proc.run` throws on `click`, expecting no `hidden` fact.
2. **minor**, `e2e/src/probe/probes/p05-hud-text-by-ax.ts:49`: `hudAnswer` checks `reachedKoko === false` before it looks at `announced`. A watch with an `announce on` line but no matching hotkey or processed line (for example, if koko's kind text drifts from the `kind` regex) prints "koko logged no line for it, so it never reached koko" while its facts show koko announced. Fix: check `announced` first, or only say "never reached koko" when `announced` is empty too, and add that case to the watch test.
3. **minor** (owner-only), Issue 24, last bullet of the 2026-11-25 comment: P05 and P06 have not been run again in a probe run on the owner's Mac, so the live `reachedKoko`/`logged` and Rename… answers are still unknown. Fix: the owner runs `bun run e2e:probe` for P05 and P06 and records the answers in the Issue.
4. **nit**, `.scratch/real-e2e/work/24/review.md`: `relay review-lint` fails with `relay: no acceptance criteria in .scratch/real-e2e/issues/24-probe-bodies-p05-p06-and-x3-misread-the-desk.md` (exit 1). The Issue has no `- [ ]` checklist, so the review has no criterion lines to match. Fix: none in the review; a later Issue could carry a checklist.

## Resolution

1. Fixed: `p06-status-item-per-display.ts` records `hidden` only when `renameReached === false`. The P06 test adds a case where agent-desktop's `click` throws, expecting `rename: "no answer: …"`, no `hidden` fact and a summary without "off every display".
2. Fixed: `hudAnswer` reads `announced` first and says "never reached koko" only when nothing was announced either. The P05 watch test adds an `announce on` line with no matching hotkey or processed line, expecting the screenshot-fallback answer.
3. Not fixed here (owner-only): running P05 and P06 again needs `E2E_LIVE=1` on the owner's Mac. The owner runs `bun run e2e:probe` for P05 and P06 and records the answers in the Issue.
- not fixed (nit): `.scratch/real-e2e/work/24/review.md`: `relay review-lint` fails (exit 1) with 'relay: no acceptance criteria in .scratch/real-e2e/issues/24-probe-bodies-p05-p06-and-x3-misread-the-desk.md' because the Issue has no '- [ ]' checklist. Fix: none in the review; a later Issue could carry a checklist.
