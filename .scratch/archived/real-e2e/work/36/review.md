VERDICT: APPROVED

The Issue file has no `- [ ]` checklist, so there are no criterion lines to mark. Its "Change (test first)" items 1–3 are checked one by one under "The Issue's changes" below.

## The Issue's changes

1. **`kh keys post` sets `.maskSecondaryFn` on the F1–F9 key-down and key-up, the modifier events keep following `KEY_MODIFIER_EVENTS`, plus the selftest row.** Done.
   - `Combo.keyFlags` (`e2e/native/kh/KeyCodes.swift:45-47`) adds `.maskSecondaryFn` only when the key is in `functionKeys` (f1–f9, `KeyCodes.swift:79`).
   - The key-down and key-up use it (`Keys.swift:91-92`). The flagsChanged events still build `flags` from the modifiers alone (`Keys.swift:83-97`), and they still depend on `o.modifierEvents`.
   - `Release.swift`'s `keyEvent` already sets whatever flags it is given (`Release.swift:52-54`), so it needed no change.
   - The selftest row text matches the Issue word for word (`SelfTest.swift:46`). It covers f1–f9, two digits, the letters f and c, cmd+n and right (`SelfTest.swift:149-153`).
   - I ran `kh selftest`: exit 0, `{"cases":275,"failed":[],"ok":true}`.
   - See finding 1: the row checks the property, not the events that get posted.
   - Whether the flag is what Carbon needs is still unverified. Only the next Issue 09 live run and the P05 probe can show it, which makes it owner-only.
2. **A window-target press of a hotkey waits for koko's `hotkey <name>` line and stops the step with "koko logged no hotkey line for ctrl+alt+cmd+f2 within 2 s".** Done.
   - In `kh.ts:325-330`, a window target whose combo carries ctrl, alt (or opt) and cmd waits up to `lineCapMs` (2 000 ms) for `/^hotkey \S+/`. The wait counts from the `mark` taken just before the post.
   - If no line comes, it disarms and throws `hotkeys_not_armed`, the same way the global `expectLine` path does.
   - The message prints as "… within 2 s", as the Issue asks.
   - koko writes `hotkey <kind>` for every registered binding that fires (`HotkeyService.swift:135-137`, `EventLogLine.swift:28-30`), so the regex matches the real line.
   - The production `waitLine` is the same `events.waitFor` that the global path uses (`wire.ts:53`).
   - Every caller that sends a ⌃⌥⌘ press to a window is a real koko hotkey: in `day-01`, F2, F1 and C at lines 444, 515, 702, 872 and 1005, all through `fixtures.ts:580`. None of them expects koko to stay silent.
   - The new test in `kh.test.ts:409-423` checks the regex, the mark, the 2 s cap, that cmd+n waits for nothing, the error code and message, and the disarm. It would fail if the wait were removed.
   - The Issue names `kh.test.ts` or `fixtures.test.ts` for the test, and `kh.test.ts` uses the fake arming's `waitLine`, so that is satisfied.
3. **The Chrome close gets a `stable` wait or a longer cap, and Leftovers still names the window when it stays.** Done, with a longer cap.
   - `closeCapMs(row)` gives Chrome 10 s and every other app 3 s (`apps.ts:39-40`). The message prints the cap that was used (`apps.ts:243`).
   - `restore.ts:415` still turns that message into the Leftovers line.
   - `apps.test.ts:521-538` covers three cases: a Chrome window that is gone after 5 s counts as `closed`; a Chrome window that never goes fails after at least 10 s, and the message says 10 s; a Finder window with the same 5 s lag still fails at 3 s.
   - The live run only says the window was gone "a few minutes later", so nothing here shows whether 10 s is long enough. Only a live run can check that.

## Checks run here

- Typecheck: `swift build --build-tests && scripts/lint.sh`, exit 0. e2e `bun run typecheck`, exit 0.
- `bun run e2e:build`, exit 0. Both helpers were "up to date", meaning the stamp matches the branch's sources. `.build/kh selftest`, exit 0, 275 cases, 0 failed.
- `bun test src/drivers/kh.test.ts src/drivers/apps.test.ts`: exit 0, 40 pass, 0 fail.
- `bun test src/drivers/wire.test.ts src/safety/session.test.ts src/probe/probe-bodies.test.ts src/scenarios-test/fixtures.test.ts`: exit 0, 46 pass, 0 fail. These are the other test files that build the real kh or apps driver, plus fixtures.test.ts, which the Issue names.
- My test verdict rests on these test files and on `kh selftest`. No command reached its bound (no exit 124). The full suite is deliver's to run.
- Scope: the diff touches only the files the Issue lists, `apps.test.ts` (the test for `apps.ts`) and this Issue's work folder.

## Findings

1. minor — `e2e/native/kh/SelfTest.swift:149-153`: the row says "an F-key combo **posts** with the secondary-fn flag", but it only compares `Combo.keyFlags` with an expected value. Nothing checks that `keysPost` (`Keys.swift:91-92`) posts with `keyFlags`. If those two lines went back to `o.combo.flags`, every selftest case would still pass, which is the exact bug this Issue fixes. Fix: build the key-down and key-up in one small function that `keysPost` posts (for example `keyEvents(_ combo: Combo) -> [CGEvent?]` wrapping `keyEvent(..., flags: combo.keyFlags)`), and have the row read `.flags` from those events. Creating a CGEvent posts nothing, so the selftest stays safe to run.
2. nit — `e2e/native/kh/KeyCodes.swift:43-44`: the doc comment says the missing flag is why ⌃⌥⌘F-n "never reached koko". The Issue and the discovery note both say that cause is not verified. Reword it so it doesn't claim the cause as fact, for example: "a hardware F key's events carry it; without it, koko logged no ⌃⌥⌘F-n hotkey (cause not verified, Issue 36)".
3. nit — `.scratch/real-e2e/issues/36-zone-hotkeys-with-an-f-key-never-reach-koko.md`: `relay review-lint` exits 1 with `relay: no acceptance criteria in .scratch/real-e2e/issues/36-zone-hotkeys-with-an-f-key-never-reach-koko.md`, because the Issue has no `- [ ]` checklist and lists its changes as numbered items. That means deliver's `review-ticks` will tick nothing. Fix: none on this branch. Future Issues should give their criteria as a checklist.

## Resolution

- Finding 1 (minor): fixed. `keyEvents(_ combo:)` in `e2e/native/kh/Keys.swift` builds the key-down and key-up with `combo.keyFlags`, and `keysPost` posts exactly those events. The selftest row reads `.flags` from `keyEvents(c)`. Checked: with `keyEvents` set back to `combo.flags`, `kh selftest` exits 1 with the nine F-key rows failing; restored, it exits 0 (275 cases, 0 failed).
- not fixed (nit): `e2e/native/kh/KeyCodes.swift:43-44`: the doc comment says the missing flag is why ⌃⌥⌘F-n "never reached koko". The Issue and the discovery note both say that cause is not verified. Reword it so it doesn't claim the cause as fact, for example: "a hardware F key's events carry it; without it, koko logged no ⌃⌥⌘F-n hotkey (cause not verified, Issue 36)".
- not fixed (nit): `.scratch/real-e2e/issues/36-zone-hotkeys-with-an-f-key-never-reach-koko.md`: `relay review-lint` exits 1 with `relay: no acceptance criteria in .scratch/real-e2e/issues/36-zone-hotkeys-with-an-f-key-never-reach-koko.md`, because the Issue has no `- [ ]` checklist and lists its changes as numbered items. That means deliver's `review-ticks` will tick nothing. Fix: none on this branch. Future Issues should give their criteria as a checklist.
