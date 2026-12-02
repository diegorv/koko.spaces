# 11 discovery: kh reports an unreadable window list as unavailable

At `b06c2ce9` (e2e/ unchanged since the audited `8a893529`), `kh`'s CoreGraphics reader turns a nil `CGWindowListCopyWindowInfo` answer into `[]` (`e2e/native/kh/Windows.swift:42`), and `kh windows list` reports it as success. The TypeScript side already fails closed when `kh` exits 1, so the fix is native only. See [issue 11](../../issues/11-fail-closed-window-inventory.md).

## Reproduction

Copy `drivers-inventory-repro.ts` and `repro-oracle-inventory.ts` from the main checkout's git-ignored `tmp/audit-2026-12-01/` into the same path in the worktree, `bun install` in `e2e/`, then run each with `bun`. Both are hermetic (fake `proc`/`kh`/no-op `persist`; `setup()` from `run-harness.ts` with `FakeMac.spawner` and a `mkdtemp` home). At `b06c2ce9`:

- `drivers-inventory-repro.ts`: `{"ownerWindow":41,"createdWindow":42,"registered":41,"closeTarget":41,"result":"closed"}`, AssertionError, exit 1.
- `repro-oracle-inventory.ts`: healthy read FAIL/exit 1; empty read `verdict:"PASS"`, exit 0, owner window at x=400.

## Path

- Native: `e2e/native/kh/Windows.swift:40-43` `cgWindows()` (nil → `[]`); `windowsList` at `:235-254` sends `{"windows":[]}` with exit 0.
- Same list, native safety checks: `topWindow` (`Mouse.swift:134`, protected window under a drag's press point), `neighbourInFront` (`Mouse.swift:142`), `clickDock` (`Mouse.swift:99`).
- TS wrapper: `e2e/src/drivers/kh.ts:291-295` `windows()`; `read()` at `:172-194` throws `KhFailed` on exit 1 or timeout, so a crash or timeout is already fail-closed. Only nil is not.
- Consumers (no change needed once `kh` exits 1): ownership/new-window `src/drivers/apps.ts:188`, `:218`, `:222`; close `apps.ts:289`, `isClosed` `:292-303`; relaunch `apps.ts:465`, `:469`; desk oracle `src/run.ts:255` → `src/safety/session.ts:294` → `src/oracles/desk.ts:49`, `:79-87`; `session.ts:296-299` already turns a thrown read into CHECK. Scenario readers `scenarios/fixtures.ts:146`, `:186`, `:919`.
- The app's own reader already does the right thing: `Sources/KokoPlatform/WindowSystem/WindowListReader.swift:16-22`.

## Files that change

- `e2e/native/kh/Windows.swift`: add a pure `cgWindowList(fromAnswer: CFArray?) throws -> [CGWin]` that throws `KhExit.failed("window list unavailable")` on nil and returns `[]` for a present empty array. `windowsList` uses it.
- `e2e/native/kh/Mouse.swift`: `topWindow`, `neighbourInFront` and `clickDock` read the list through the same throwing path and refuse (exit 1 with the same error) instead of treating it as empty. Keep the change to these call sites; do not convert the other ~13 native readers of `cgWindows()`/`cgWindow()` (`readCGFocus` is passed as a closure at `Keys.swift:79`): that broader version was judged out of scope.
- `e2e/native/kh/SelfTest.swift`: rows "nil → failed" and "[] → listed 0".
- `e2e/src/drivers/apps.test.ts`, the harness tests: new regression tests only.

Prototype of the `windowsList` part: 2 files, +16/-1; `kh selftest` 287 cases, 0 failed (reads no window); `kh`, `apps`, `desk`, `build-native` bun tests 64/0. The TS side gave `KhFailed` before the recipe (0 registered, nothing closed) and `verdict:"CHECK"`, exit 1. Discarded afterwards; the Mouse.swift part was not prototyped.

## Plan (test first, one commit each)

1. `kh selftest` rows for the pure function (red: the function does not exist), then the function and `windowsList`.
2. Selftest or fake-driven rows for the three Mouse.swift checks refusing on an unavailable list, then the change.
3. `apps.test.ts`: old Chrome window `koko-e2e-B.tab` (41) plus a new window, baseline read failing → `newWindow` rejects, nothing registered, `close` never called, recipe never run. Healthy empty baseline then new window 42 → 42 registered. `closeWindow` where `listed()` fails → throws, not "already gone".
4. Harness test through `FakeMac` and production `main`: owner window moved while the second `windows list` fails → `desk.owner-windows-still` CHECK, verdict not PASS, non-zero exit.

Tests 3 and 4 pass at HEAD once the fake sends the failure reply; they guard the TS side. Checks: `cd e2e && bun test && bun run typecheck`, `kh selftest` (rebuild `kh` the way `build-native` does).

## Defaults taken

- A fully empty but present list stays valid (the ticket requires it), even though a real Mac always lists the menu bar and Dock.
- `cgWin`'s `compactMap` that drops malformed rows is unchanged (not a nil case).
- After a failed desk sample, the next step compares against older frames; acceptable.

## Not verified

The nil path was not produced on a real Mac (no run outside the GUI session); no live E2E. Mouse.swift changes were not prototyped.
