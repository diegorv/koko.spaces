# Issue 36 discovery

Kind: harness bug. kh posts ⌃⌥⌘F1–F9 with the right key codes (`e2e/native/kh/KeyCodes.swift:67-71`) but its
key events carry only ⌃⌥⌘ (`Keys.swift:91-92`, `flags: o.combo.flags`); a hardware F key also carries
`.maskSecondaryFn`. A lost F key then surfaced only as a missing seat steps later, because a window-target press
waits for nothing (`e2e/src/drivers/kh.ts:313`, only `global` with `expectLine` waits).

## Files that change

- `e2e/native/kh/KeyCodes.swift:32-49` `Combo`: `keyFlags`, the modifier flags plus `.maskSecondaryFn` for f1–f9.
- `e2e/native/kh/Keys.swift:91-92`: key-down and key-up use `o.combo.keyFlags`; flagsChanged events unchanged
  (mode from `--mod-events`, `KEY_MODIFIER_EVENTS` in kh.ts). `Release.swift` needs no change (`keyEvent` takes flags).
- `e2e/native/kh/SelfTest.swift:145-147`: row "an F-key combo posts with the secondary-fn flag; a letter or digit
  combo does not" over f1–f9, digits, the letter f and `cmd+n`.
- `e2e/src/drivers/kh.ts:302-319` `press`: a window target whose combo carries ⌃⌥⌘ waits `lineCapMs` for
  `/^hotkey \S+/` from the mark before the post; none disarms and throws `hotkeys_not_armed` with
  "koko logged no hotkey line for <combo> within 2 s", as the global path does.
- `e2e/src/drivers/kh.test.ts`: the wait, its mark, the throw, and no wait for `cmd+n` to a window.
- `e2e/src/drivers/apps.ts:39,238-242`: Chrome's close cap 10 s (others stay 3 s); the message names the cap.
  `apps.test.ts` fake gets a close lag so a Chrome window gone after 5 s is "closed", one never gone throws.

## Plan

1. Selftest row (red), `keyFlags` + Keys.swift (green); `bun run e2e:build`, `kh selftest`. Commit.
2. kh.test.ts window-press wait (red), kh.ts (green). Commit.
3. apps.test.ts lagging Chrome close (red), apps.ts cap (green). Commit. Targeted checks.

Prior art: the global `expectLine` test (`kh.test.ts:397`), `closeBlocks` in the apps fake (`apps.test.ts:78`).

## Defaults taken

- The line waited for is any `hotkey <name>` line, not a per-combo name: kh.ts keeps no table of koko's hotkey
  names, and the mark is taken just before the post, so only a line from this key can match in practice.
- "A hotkey" means a combo with ctrl, alt and cmd (koko's global hotkeys); `cmd+n` or `a` to a window waits for nothing.
- A missing line disarms (the next press runs the canary), like the global path: the key may have reached the app.
- Item 3: a longer cap (10 s) for Chrome rather than a `stable` wait; the leftover line is unchanged when it stays.
- `fixtures.test.ts` gets no new test: FakeRun's kh is a fake that does not run kh.ts's `press`.

## Risks

- Not checkable here: that `.maskSecondaryFn` is what Carbon needed (the Issue says "not verified"). Issue 09's
  run tells; with the new wait, a still-lost F key now fails at its own step.
- ⌃⌥⌘C to a window (`cycleZone`) now also waits for its line; koko logs every hotkey binding it handles.
