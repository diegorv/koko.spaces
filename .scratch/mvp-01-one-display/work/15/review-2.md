VERDICT: APPROVED

Re-review, round 2, of the fixes after `cf14f42` (`git diff cf14f42..HEAD`, one commit `ca81f6c`). It touches only `Tests/KokoPlatformTests/EnginePointerTests.swift`, `Tests/KokoPlatformTests/Support/FakeWindowSystem.swift` and the review's own "## Resolution". No source file changed.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | rejection stands | The finding offered "record this as a known limit" and asked to ask before adding code. It is recorded under "## Resolution" with the fix to use later (a pointer event from `PointerService.stop()` that returns the drag to idle). `PointerService.stop()` (`PointerService.swift:80-87`) still resets only the service's own state, so the limit is real and documented as such. |
| 2 | minor | resolved | `EnginePointerTests.swift:194-230`: `dragTerminalAndPressShift` builds an Engine through `makeEngine()` (services, trust, `connect(to:)`), arms and moves Terminal, then sets `shiftKey.isDown` and advances `scheduler` by `PointerService.flagsInterval` with no mouse event after the drag. The press test expects `grab.isShiftDown` and `ZoneOverlayModel(engine.state).zones.isEmpty`; the release test expects the reverse. If ⇧ readings never reached the core, the press test fails; if the release were dropped, `isShiftDown` stays true and the release test fails. Both pass. |
| 3 | minor | resolved | `FakeWindowSystem.swift:98-106`: `onScreenWindowListOverride` replaces only `onScreenWindowList()`; `observe()` and `windowIDs()` still read the table. The drag test (`EnginePointerTests.swift:111-130`) sets the override after the mouse-down is handled, moves only Terminal's CG entry to x 90, and leaves the AX frame at x 40, then expects `grab.frame.x == 90`, so a read through Accessibility would fail it. A hung-app drag test is not written yet; the override makes it possible, which is what the fix asked for. |
| 4 | nit | rejection stands | `PointerService.swift:92-106`: `received(_:)` runs in the tap callback, while `grabbed` is set in `handle(_:in:)` only after the awaited `onScreenWindowList()` (`:145-149`). Gating the timer on `grabbed` would delay the first ⇧ reading, against `⇧ already held at the first drag arrives at once`. |
| 5 | nit | rejection stands | Visual only, within 0.09 s, no lasting state; the finding was optional. |
| 6 | nit | rejection stands | The finding itself called the read acceptable and the fix optional. |

## Acceptance criteria re-checked

- [met] An Engine test with a fake mouse tap, a fake flags source and an injected clock: while a drag is moving, the flags are read every 1/30 s and a ⇧ change becomes exactly one pointer event; nothing is read before the drag moves or after mouse-up. — the service-level tests at `EnginePointerTests.swift:144,180` are unchanged and pass; the two new Engine-driven tests at `:211,222` show a ⇧ change reaching the core through the 1/30 s timer with no mouse movement. All 9 tests in the file pass.
- [met] An Engine test: a mouse-down resolves the grabbed window through `windowUnderCursor` over the fake CoreGraphics window list, and a mouse-up requests exactly one observation. — the mouse-down and mouse-up tests (`:85,102,132`) are unchanged and pass; the drag-frames test now isolates the CoreGraphics list from Accessibility and passes.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with no warnings and `scripts/lint.sh` exit 0; `scripts/test-file.sh Tests/KokoPlatformTests/EnginePointerTests.swift` exit 0 (9 tests); `swift test --filter '^KokoPlatformTests\.'` exit 0 (116 tests in 25 suites), which covers every test file that uses the changed `FakeWindowSystem`. The full suite is deliver's to run.

## Findings

None open or new. No test was weakened or deleted: the drag-frames test keeps both of its assertions and only swaps an Accessibility move for a CoreGraphics-only move, which makes it stricter. No scope creep.

## Checks run

- Typecheck: `swift build --build-tests` exit 0, 0 warnings in the log; `scripts/lint.sh` exit 0.
- `scripts/test-file.sh Tests/KokoPlatformTests/EnginePointerTests.swift`: exit 0, 9 tests pass.
- `swift test --filter '^KokoPlatformTests\.'`: exit 0, 116 tests in 25 suites pass. No `KokoCore` file changed, so `KokoCoreTests` were not run.
- Not checked: no mutation run of the new ⇧ tests against a broken `PointerService`; their sensitivity is argued from the code above. Finding 1's stale zones remain a known limit in the code.
