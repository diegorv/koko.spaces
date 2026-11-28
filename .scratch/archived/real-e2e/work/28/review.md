VERDICT: CHANGES_REQUESTED

## Acceptance criteria

The Issue file has no `- [ ]` checklist, so there is no line to mark here (see finding 3). Its numbered items and the test rule are checked one by one in the next section.

## The Issue's items, checked

1. P14 "→ 0": met. `p14-drag-pacing-near-divider.ts:73` takes `z1.width` rounded to 3 places (koko's `KZone.width` is a fraction, `e2e/src/oracles/state.ts:31`). The summary at line 100 is built from `kokoFraction`. The new P14 test feeds run 1d's 0.401. On the old code it gives 0.401 / 1920 → 0, so the test fails there.
2. P14 at `--step-ms 8`, `no_resize`: met in code, the live result is the owner's to see. `edgeCheckStep` (`DragPlan.swift:121`) checks an edge drag at the first step from `followAfter` whose grid end is at least `followAfter × 16` ms after the first dragged step. With `--down-ms` 150 that is about 198 ms from `start`, the "~200 ms" the Issue asks for. Step 3 stays the check at 16 ms a step, and step 6 becomes it at 8 ms. `Mouse.swift:115-118` uses it only for `.edge`. The `no_resize` refusal is unchanged (`Mouse.swift:153`), so a drag that grabbed nothing is still refused. Six selftest rows. `.build/kh selftest` gives `{"cases":231,"failed":[],"ok":true}`.
3. P10 reads the wrong window: the stale-id part is met, the wrong-window part has no test. `mainWindow` (`kit.ts:110`) is used before the move and after the reopen. The Claude replaced-window case fails on the old code. The ChatGPT/Todoist 1920×30 strip case is not reproduced (finding 1).
4. P09 drops Chrome and ChatGPT: met for Chrome. It always gets `newWindow`, `closeWindow` runs after, and Chrome is quit only when `owned()` holds its pid (the same pattern as P11). Both P09 tests fail on the old code. For ChatGPT it is met for the stale id and untested for the strip (finding 1).
5. P07 found 3 of 10: met. Chrome gets a suite `newWindow`. VS Code is grabbed on `mainWindow`. An owner window on a display (by its centre, `displayAt`) is picked before one off screen. An app whose windows are all off screen is recorded as "off screen: …", which is the Issue's second option. Claude is recorded as is. The P07 test fails on the old code (it reads Chrome's owner window at x 1677 and WhatsApp's off-screen window first).
6. "Each fix gets a test … that fails first, built from this run's facts": not met for item 3's wrong-window read (finding 1). Met for the rest.
7. Live `E2E_LIVE=1 bun run e2e:probe` and the commit of the regenerated `probed.md` / `app-catalog.probed.ts`: owner-only, not done (`run-probe.ts` keeps it off relay builds). It does not hold back APPROVED.

## Checks run in this review (each read from its own exit status)

- `swift build --build-tests && scripts/lint.sh` (bound 540 s): exit 0
- `bun run e2e:build` (bound 540 s): exit 0 ("kh up to date")
- `.build/kh selftest` (bound 300 s): exit 0, 231 cases, none failed
- `bun test src/drivers/kh.test.ts` (bound 300 s): exit 0, 14 pass
- `bun test src/probe/probe-bodies.test.ts src/probe/probe.test.ts` (bound 300 s): exit 0, 20 pass
- `bun run typecheck` (bound 300 s): exit 0
- Mutation check, on a copy of `e2e/src` in the session scratchpad (the worktree was not touched): I replaced `mainWindow`'s "largest titled" pick with `.find((w) => w.layer === 0) ?? null`, which is the old P10 rule. `bun test src/probe/probe-bodies.test.ts` still exits 0 with 12 pass.

The test verdict rests on `e2e/src/probe/probe-bodies.test.ts`, `e2e/src/probe/probe.test.ts`, `e2e/src/drivers/kh.test.ts` and `kh selftest`. The runner stopped no command at its bound. The full suite was not run: deliver runs it.

## Findings

1. major, `e2e/src/probe/probe-bodies.test.ts:109` (`run1dDesk`'s `open`, the ChatGPT strip `add(…, t, t + 200)`): nothing tests item 3's wrong-window misread. In the fake, the 1920×30 strip disappears 200 ms after a launch or reopen. `launch` advances the clock 250 ms and `koko.waitState` advances it 300 ms, so the strip is already gone at `mainWindow`'s first read. In run 1d the strip outlived `settledFrame`: P10's answer was "ChatGPT at AW2724HF -242,-1080 1920×30; … Todoist at AW2724HF -242,-1080 1920×30". So the fake does not reproduce this run's facts. As the mutation above shows, a `mainWindow` that takes the first layer-0 window passes every test. Fix: in the fake, keep ChatGPT's (and Todoist's) strip alive next to the main window, listed before it, so that P10 and P09 fail when `mainWindow` drops the largest-titled rule. Also add a direct `mainWindow` test with a persistent strip listed first, an untitled larger window, and a replaced id.
2. minor, `e2e/src/probe/kit.ts:110`: whether ChatGPT's and Todoist's strip has an AX title, and whether it is smaller than the main window once the reads settle, needs the owner's live run (the build report says so too). Fix: none in code. The owner reads P09/P10 in the live probe run before Issue 08 starts.
3. nit, `.scratch/real-e2e/issues/28-probes-p07-p09-p10-and-p14-misread-the-desk-after-the-owners-chrome.md:18`: the Issue has no `- [ ]` acceptance checklist, so this review has no criterion lines and `relay review-ticks` will tick nothing. `relay review-lint` on this file prints `relay: no acceptance criteria in .scratch/real-e2e/issues/28-probes-p07-p09-p10-and-p14-misread-the-desk-after-the-owners-chrome.md` (exit 1). Fix: none needed for delivery. Later Issues should list their criteria as `- [ ]` lines.

## Resolution

1. Fixed, commit b1832692 (plus a type fix right after it). The fake desk in `e2e/src/probe/probe-bodies.test.ts` now keeps ChatGPT's titled 1920×30 strip alive for the life of the app, listed before its main window, and AX does not resize it (as run 1d's P10 read it). A direct `mainWindow` test lists the strip first, adds a larger untitled window and replaces the main window's id between reads. Mutation check on a scratch copy of `e2e/src`, with `mainWindow` taking the first layer-0 window: 3 tests fail (P10, P09 ChatGPT, the `mainWindow` test); before, all 12 passed.
2. Not a code change, as the review says: whether the real strip has an AX title and is smaller than the main window once reads settle is for the owner's live P09/P10 run before Issue 08.
3. Not a code change, as the review says: later Issues should list their criteria as `- [ ]` lines.
