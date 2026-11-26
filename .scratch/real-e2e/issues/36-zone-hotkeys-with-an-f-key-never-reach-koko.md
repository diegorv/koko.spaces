# 36: Zone hotkeys with an F key (⌃⌥⌘F1–F9) never reach koko

**What to build:** Kind: harness bug. Found by live run 2, run 6 (Issue 09): `~/Library/Application Support/koko-spaces-e2e/runs/20261126-010203-9d20b3f/report.md`, git 9d20b3f (Issues 32–35 merged). Verdict FAIL in 136.2 s. day-01 ran through all of its steps for the first time and failed 18 checks, most of them downstream of this bug.

Evidence:
- `logs/harness.ndjson` has two F-key posts:
  - line 365, `kh keys post ctrl+alt+cmd+f2 --expect-window 430597 --mod-events flags-changed` at 04:02:40.132Z, exit 0;
  - line 755, `kh keys post ctrl+alt+cmd+f1 --expect-window 428584 …` at 04:03:38.236Z, exit 0.
- `logs/day-01.events.ndjson` logs a `hotkey …` line for every other key of the run (`switchToNumber 2`, `newWorkspace`, `cycleZone` ×2, `toggleBuildMode` ×2), but nothing for either F-key post. Nothing at all happened between 01:02:34.503 and 01:02:44.454 local.
- P05's "No zone 5" (⌃⌥⌘F5) answered "koko logged no line for it, so it never reached koko" in every probe run (1c–1f, Issue 30). Same cause.
- `e2e/native/kh/KeyCodes.swift:68` maps F1–F9 to the right virtual key codes (122, 120, 99, …), and koko registers `kVK_F1`…`kVK_F9` (`Sources/KokoPlatform/Hotkeys/Hotkey.swift`). But kh never sets `CGEventFlags.maskSecondaryFn`. A hardware F key carries that flag, so koko's Carbon hotkey match likely does not see a bare one as the F key (not verified).

What failed downstream, to recheck once this is fixed:
- c7: ⌃⌥⌘F2 never seated VS Code, so c9, c13, c14, c15 and c16 failed (VS Code free, zone 2 seats only GitHub Desktop).
- c18 and c19: ⌃⌥⌘F1 never seated Claude (Claude free in Ai, no seat).
- c11: the HUD texts read were the panel's, with no "doesn't fit", because VS Code was not in the stack.
- c26 and c23/c24's borders: Claude free.
- c21, c22, c27 and c28: Chrome dragged into Ai's right half but not seated; 2 overlay windows 300 ms after mouse-up. Recheck after the fix; file separately if they stay.
- c8: GitHub Desktop "free in workspace 1" instead of joining Dev after `apps.activate`. Recheck.

Change (test first):
1. `kh keys post` sets `.maskSecondaryFn` on the key-down and key-up of F1–F9 (and keeps the modifier events as `KEY_MODIFIER_EVENTS` says). `kh selftest` row: "an F-key combo posts with the secondary-fn flag; a letter or digit combo does not".
2. A `press` to a window target with a hotkey also waits for koko's `hotkey <name>` line, as a `global` press does, and stops the step when it never comes ("koko logged no hotkey line for ctrl+alt+cmd+f2 within 2 s"). A lost key then fails at its step, not as a seat missing four steps later. Test with the fake events log in `kh.test.ts` / `fixtures.test.ts`.
3. Leftovers: "Chrome window 430636 the suite opened stays open: … did not close within 3 s". The window was gone a few minutes later. Give the Chrome close the same `stable` wait as other closes, or a longer cap, and keep naming it when it stays.

Then Issue 09 runs again, and the next probe run answers P05 "No zone 5".

**Files:** e2e/native/kh/Keys.swift, e2e/native/kh/KeyCodes.swift, e2e/native/kh/Release.swift, e2e/native/kh/SelfTest.swift, e2e/src/drivers/kh.ts, e2e/src/drivers/kh.test.ts, e2e/scenarios/fixtures.ts, e2e/src/scenarios-test/fixtures.test.ts, e2e/src/drivers/apps.ts

**Blocked by:** none

**Status:** ready-for-agent

## Comments
