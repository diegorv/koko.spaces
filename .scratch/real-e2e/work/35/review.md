VERDICT: APPROVED

## Acceptance criteria

The Issue file has no `- [ ]` checklist, so this block holds no lines (see finding 1). I checked the Issue's numbered "Change" items one by one in the next section.

## The Issue's Change items, checked against `git diff main...HEAD`

1. Set `AXManualAccessibility` on the target's app once per kh call, before a second focus read, and report it in the post's JSON. Met. `e2e/native/kh/Keys.swift:57-77`: the target pid is the `--pid` value or the CG owner of `--expect-window` (`cgWindow(id)?.pid`). `manualAccessibilityPid` (`Guard.swift:82-85`) returns it only when the first `readFocused()` was nil and the bundle is not protected. The write happens at most once (it is a plain `if`, not a loop), and `readFocused()` runs again after it. `manualAccessibilitySet` is in the success JSON (`Keys.swift:106-109`) and in the refusal detail (`Keys.swift:88`). The selftest covers four cases: unreadable focus, readable focus, a global key, and the three protected bundles, so T3 Code (an Electron app) is never written to.
2. The CG front window stands in for the focus when the expected window is the front app's front window by CG order and pid, and Herdr and T3 Code are still refused by bundle. Met. `cgFocus` (`Guard.swift:90-96`) takes the front pid's first on-screen, alpha > 0, layer-0 window and accepts it only when it is the expected window. `readCGFocus` (`Windows.swift:155-158`) feeds it the NSWorkspace front app and `cgWindows(onScreenOnly: true)`. The stand-in carries the front app's bundle, so `postVerdict`'s `protected_focus` check still applies. The selftest row "Herdr standing in still refuses" checks this. Ten more rows cover a window of the same app in front, another app in front, a transparent window, an off-screen window, no expected window and no front app.
3. Keep `focus_unreadable` for a window that is not front by any read. Met. When both AX reads are nil and `cgFocus` is nil, `focused` stays nil and `postVerdict` refuses at `Guard.swift:66`. The selftest row "not front by any read stays unreadable" checks this, and a `--pid` post with no window gets no stand-in.
- "Then Issue 09 runs again": owner-only. It needs the live desk, so no agent here can run it. The build report says the same.

## Checks run in this review

- `bun run e2e:build`: exit 0. The kh binary is keyed by a source hash (`e2e/src/build-native.ts:23-25`), so "kh up to date" means it was built from this branch's Swift.
- `bun test src/drivers/kh.test.ts src/drivers/wire.test.ts`: exit 0, 21 pass, 0 fail, none skipped. This includes "kh selftest passes through the compiled binary", which runs every `Guard.swift` row the branch adds.
- `bun test src/scenarios-test/fixtures.test.ts` (the user of the changed `fakes.ts`): exit 0, 12 pass.
- `bun run typecheck` in `e2e/`: exit 0.
- `swift build --build-tests && scripts/lint.sh`: exit 0. `scripts/lint.sh` lints `Sources` and `Tests` only, not `e2e/native`.
- My test verdict rests on `e2e/src/drivers/kh.test.ts` (with the compiled `kh selftest`), `e2e/src/drivers/wire.test.ts` and `e2e/src/scenarios-test/fixtures.test.ts`. The bounded runner stopped no command (no exit 124). The full suite is deliver's to run.

## Findings

1. minor — `.scratch/real-e2e/issues/35-kh-cannot-read-the-focus-of-an-electron-window-so-a-key-to-vs-code-is-refused.md:9-14`: the Issue's criteria are numbered "Change" steps, not `- [ ]` lines. So `relay review-ticks` / `deliver ship` will tick nothing and leave `**Status:** ready-for-agent`. Fix: the main session resolves the Issue by hand after delivery, or adds a checklist before deliver runs.
2. minor — `e2e/native/kh/Keys.swift:73-76`: the `AXManualAccessibility` write runs before `postVerdict` (`Keys.swift:84`). A post refused for a reason that has nothing to do with focus still writes to the app first. For example, `keys post return --expect-window <VS Code>` is refused `hid_return_esc`, and `--pid <VS Code> ctrl+alt+cmd+x` is a usage error. That write lasts until the app quits (R3 S2-8). Fix: make the write depend on `postVerdict(..., focused: nil)` returning `.refuse("focus_unreadable")`, so the write happens only when an unreadable focus is the only thing stopping the post, and add a selftest row for it.
3. minor — `e2e/native/kh/Keys.swift:74` and `e2e/scenarios/fixtures.ts:580`: the comment says the write is one "which the report must list (R3 S2-8)". But `postKey` drops the `KhPost` that `kh.press` returns, so no run report records that kh turned on VS Code's AX tree. That VS Code may be the owner's, since VS Code runs as one app for every window. The Issue asked only for the field in the post's JSON, which is there. Fix: record posts with `manualAccessibilitySet: true` in the run report (or the leftovers list), or change the comment so it no longer claims the report lists them.
4. minor — `e2e/native/kh/Keys.swift:69-83`: no test covers the order of the reads in `keysPost`: AX read, then the write only on nil, then the AX re-read, then the CG stand-in only when still nil and a window is expected, plus the `focusRead` labels "ax", "cg" and null. The selftest covers only the two pure choices. The new `kh.test.ts` test feeds the driver a fake JSON and checks that it is passed through unchanged, so it cannot catch a Swift regression. For example, running `readCGFocus` before the re-read, or labelling a CG stand-in as "ax", passes every test. Fix: move the sequence into a pure function in `Guard.swift` that takes the reads as closures (for example `postFocus(first:write:reread:cg:)` returning focus, written and read), and add selftest rows for each branch.
5. nit — `.scratch/real-e2e/work/35/review.md`: `relay review-lint` fails (exit 1) with `relay: no acceptance criteria in .scratch/real-e2e/issues/35-kh-cannot-read-the-focus-of-an-electron-window-so-a-key-to-vs-code-is-refused.md`, because the Issue has no checklist (finding 1). Fix: none in this file. It goes away once the Issue has `- [ ]` criteria.

## Notes (not findings)

- `focusRead` goes beyond the Issue's `manualAccessibilitySet`. The build report says so. I do not count it as scope creep: Issue 09's live run needs it to tell whether the AX re-read worked or only the CG stand-in did, which is the Issue's "Likely cause, not verified".
- `kh.ts` is in the Issue's Files list but did not change. `press` returns kh's parsed JSON unchanged (`e2e/src/drivers/kh.ts:302-317`), so only `KhPost` in `kh-types.ts` needed the fields. The `fakes.ts` and `wire.test.ts` literals were updated so they still typecheck against the new type.
- Not verified here: whether VS Code's AX focus reads after the write with no wait. The CG stand-in covers a Chromium tree that builds late, but only Issue 09's live run shows which read lets the post through. Multi-display: the stand-in picks by pid in CG z-order, which spans every display. The selftest uses an AW frame, but it has not been checked on real displays.

## Resolution

1. Not fixed here (rejected for this step). The finding's own fix is for the main session: a checklist added now would not be ticked either, since this review marks no criteria, so `review-ticks` still ticks nothing. The main session must resolve Issue 35 by hand after delivery.
2. Fixed. `postFocus` (`e2e/native/kh/Guard.swift`) makes the `AXManualAccessibility` write only when the first AX read is nil and `postVerdict(..., focused: nil)` is `.refuse("focus_unreadable")`. Selftest rows: `return` to a window, a pid-posted ctrl+alt+cmd combo and a protected pid all write nothing.
3. Fixed by changing the comment (`e2e/native/kh/Keys.swift`): it now says the write shows only as `manualAccessibilitySet` in the post's JSON, and no longer claims the run report lists it.
4. Fixed. The read sequence moved into the pure `postFocus(combo:target:pidBundle:targetPid:targetBundle:readAX:setManualAccessibility:cgStandIn:)` in `Guard.swift`, returning `PostFocus` (focus, `manualAccessibilitySet`, read label). `keysPost` calls it with the live reads. Eleven selftest rows (`postFocusRule`) script the reads and check the call order and the "ax" / "cg" / null labels for each branch.
- not fixed (nit): `relay review-lint` fails (exit 1) with `relay: no acceptance criteria in .scratch/real-e2e/issues/35-kh-cannot-read-the-focus-of-an-electron-window-so-a-key-to-vs-code-is-refused.md`, because the Issue has no checklist (finding 1). Fix: none in this file. It goes away once the Issue has `- [ ]` criteria.
