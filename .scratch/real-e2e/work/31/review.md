VERDICT: APPROVED

Review of `git diff main...HEAD` (c8ca4da5..834b394c) for Issue 31.

## Acceptance criteria

The Issue file has no `- [ ]` checklist, so there are no checklist lines below. It asks for two fixes, each test-first with the fake koko and fake kh. This is how I judged them:

1. **day01.c3: ⌃⌥⌘N went to the MacBook.** Met.
   - `postKey` (`e2e/scenarios/fixtures.ts:565-579`) now calls `kh.ensureArmed()` first. When that arms, it focuses the step's display again (`reassert`) or the step's window (`focusWindow`). The Keys rule's `pollFocus` and the window check then run right before the post. This is the order the Issue proposes ("`postKey` arms first … then polls the focus, then posts").
   - `kh.press` still arms through `armedNow` (`e2e/src/drivers/kh.ts:230-237`, `:304-308`), so the spec's Herdr guard still holds (spec.md:124, "a canary check after each koko relaunch … before any ⌃⌥⌘ key is posted").
   - The test the Issue names, "a global hotkey that arms the hotkeys first still goes to the display the step named" (`e2e/src/scenarios-test/fixtures.test.ts:116`), exists. Its fake moves the focus to the other display when the sink closes (`e2e/src/scenarios-test/fakes.ts:152-159`).
   - I checked that the test can fail. In a throwaway worktree at HEAD, I removed the four lines of the `ensureArmed` block from `postKey` and ran `bun test src/scenarios-test/fixtures.test.ts`. It exited 1 on exactly this test (Expected AW, Received MB). The worktree was removed afterwards.
2. **build01.c8: a 0×0 window counted as a border.** Met.
   - `shownBorders` (`e2e/scenarios/fixtures.ts:618-623`) keeps a layer-3 window only when it is wider than 1 pt, taller than 1 pt and centred on a display (`displayAt`).
   - build01.c8 now uses it (`build-01-koko-starts-with-nothing.scenario.ts:280-283`).
   - The test (`fixtures.test.ts:139`) uses the live window (x 0, y 956, 0 × 0). It also checks that a 1 pt-thin window, an off-display window and a layer-0 window are dropped, and that the real border is kept.

## Checks run (this review)

- `cd e2e && bun run typecheck`: exit 0.
- `swift build --build-tests && scripts/lint.sh`: exit 0. No Swift files changed.
- `bun test src/drivers/kh.test.ts src/scenarios-test/fixtures.test.ts`: exit 0, 23 pass, 1 skip, 0 fail. The skip is "kh selftest passes through the compiled binary": `e2e/.build/kh` is not built.
- `bun test src/drivers/wire.test.ts src/scenarios-test/scenario-list.test.ts src/safety/harness-01.test.ts src/safety/seed.test.ts src/safety/session.test.ts src/probe/probe.test.ts src/probe/probe-bodies.test.ts`: exit 0, 53 pass, 0 fail. These are the other test files that import kh, the fakes or the fixtures.
- Mutation check: `fixtures.test.ts` without the `postKey` fix exits 1 (see criterion 1).
- No command reached its bound (no exit 124).
- My test verdict rests on these 9 test files. The full suite is deliver's to run.

## Findings

1. **minor**, `e2e/scenarios/fixtures.ts:567-569`: after arming, the focus can still move after the re-assert.
   - `ensureArmed` returns as soon as `apps.closeWindow` sees the sink gone. macOS activates the next app after that, asynchronously. In live run 2, koko logged `#20 observed` at 32.241 and `#21 activated` (the MacBook app) at 32.255.
   - If that activation lands after `reassert`'s CLI switch, the following `pollFocus` has already passed. koko then moves `focusedDisplay` back to the MacBook just before the post, which is the same failure this Issue fixes.
   - The fake moves the focus synchronously inside `ensureArmed`, so this ordering cannot be tested.
   - Fix: after arming, wait for the focus to settle before re-asserting. For example, poll `kh.focused()` until the front app is no longer `koko-e2e-window`, or require `focusedDisplay` to hold on the step's display for about 300 ms. Otherwise, keep this as the thing Issue 09's next run must confirm.
2. **nit**, `e2e/src/drivers/kh.ts:306-307`: the comment in `press` says a global post goes out as is because `postKey` arms first. That is true only for `postKey`. Probes P04, P05, P08 and P13, and build-01's step at `build-01-koko-starts-with-nothing.scenario.ts:352`, call `kh.press(..., { global: true })` directly. On a first arm, they still post wherever macOS left the focus. Fix: say that callers outside `postKey` must arm and focus first (`ensureArmed`), or name them.
3. **nit**, `.scratch/real-e2e/issues/31-the-first-hotkey-of-a-run-arms-and-loses-the-focused-display.md`: `relay review-lint` fails with `relay: no acceptance criteria in .scratch/real-e2e/issues/31-the-first-hotkey-of-a-run-arms-and-loses-the-focused-display.md` (exit 1). The Issue has no `## Acceptance criteria` checklist, so this review has no checklist lines either. Fix: give the Issue a checklist for the two fixes and their tests. Until then, deliver's `review-ticks` has nothing to tick.

## Resolution

1. Fixed. After `ensureArmed` arms, `postKey` waits until `focusedDisplay` holds for 300 ms (3 reads 150 ms apart, cap 2 s) before re-asserting or focusing the step's window (`e2e/scenarios/fixtures.ts`). The fake now lands the activation 15 ms after `ensureArmed` returns, applied on the next state read past that time and always before a post; without the wait, "a global hotkey that arms the hotkeys first still goes to the display the step named" fails (Expected AW, Received MB).
2. Fixed. The comment in `press` now says a caller that needs a display focused arms first (`ensureArmed`) and sets its focus, as `postKey` does, and names probes P04, P05, P08, P13 and build-01's direct press as callers that do not.
3. Fixed. The Issue has an `## Acceptance criteria` checklist for the two fixes and their tests.
