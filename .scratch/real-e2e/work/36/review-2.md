VERDICT: APPROVED

The Issue has no `- [ ]` checklist, so this file has no criterion lines. The previous review marked nothing not met.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `keyEvents(_:)` (`e2e/native/kh/Keys.swift:55-57`) builds the key-down and key-up with `combo.keyFlags`, and `keysPost` posts exactly those (`Keys.swift:96`). The selftest row (`SelfTest.swift:153-154`) now compares `[want, want]` with the `.flags` read back from `keyEvents(c)`, so it checks what gets posted, and a nil combo gives `[]`, which fails against `[nil, nil]`. Built with `bun run e2e:build` (exit 0) and ran `.build/kh selftest`: exit 0, 275 cases, 0 failed. |
| 2 | nit | not fixed, nit stands | `KeyCodes.swift:43-44` still says that, posted without the flag, ⌃⌥⌘F-n "never reached koko". The cause is still unverified. Wording only. |
| 3 | nit | not fixed, nit stands | The Issue still has no checklist, so `review-ticks` will tick nothing. No fix on this branch. |

## What the fix could have broken

- The fix touches only `Keys.swift` and `SelfTest.swift`. The modifier flagsChanged events are unchanged, and `post` still throws on a nil event as before. No test was weakened or deleted: the row still runs once per combo, so the case count stays at 275.
- No scope creep.

## Checks run here

- Typecheck: `swift build --build-tests && scripts/lint.sh`, exit 0.
- `bun run e2e:build`, exit 0 (kh up to date with the branch's sources). `.build/kh selftest`, exit 0, `{"cases":275,"failed":[],"ok":true}`.
- No command reached its bound (no exit 124). The full suite is deliver's to run.

## Findings

1. nit — `e2e/native/kh/KeyCodes.swift:43-44`: the doc comment states as fact that the missing flag is why ⌃⌥⌘F-n never reached koko. Fix: say the cause is not verified (Issue 36).
2. nit — `.scratch/real-e2e/issues/36-zone-hotkeys-with-an-f-key-never-reach-koko.md`: the Issue has no `- [ ]` checklist, so `relay review-lint` on this file exits 1 with `relay: no acceptance criteria in .scratch/real-e2e/issues/36-zone-hotkeys-with-an-f-key-never-reach-koko.md`, and `review-ticks` ticks nothing. Fix: none on this branch. Future Issues should give their criteria as a checklist.
