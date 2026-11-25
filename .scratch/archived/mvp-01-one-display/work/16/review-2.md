VERDICT: APPROVED

Re-review, round 2, of the fix commit d71b275 (`git diff 99de8d8..HEAD`) on `issue/16-build-mode-with-templates`, against the findings and "## Resolution" in `.scratch/mvp-01-one-display/work/16/review.md`.

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|----------|---------|--------|----------|
| 1 | minor | Tie-break test was not an exact tie | resolved | `Tests/KokoCoreTests/BuildModeTests.swift:169-185` now snaps the window to the right half, chooses Full (asserts zone 5, Full's single zone), then Halves, and expects zone 6. Full's rect overlaps each half by exactly 0.5 × 1 = 0.5 (exact in IEEE-754), so only the first-wins rule of `max(by:)` (`WorkspaceState+BuildMode.swift:40-42`, replaces only on a strict `<`) picks the left half. The test now pins the rule; it passes. The fix step's mutation check was not repeated here (no source edits in this step), but the arithmetic makes it hold. |
| 2 | minor | Name field committed only on Return; refused blank stayed in the field | resolved | `Sources/KokoSpaces/BuildModePanelView.swift:29-30,52-54,60-67`: commit on Return, on focus loss (`@FocusState` + `onChange`), and on `onDisappear` of the content (the `if let model` branch goes away when build mode ends). `commitName` trims, and for a blank or unchanged name resets `name = model.name` instead of sending. `rename` is not gated by build mode (`WorkspaceState+Handle.swift:30-31`), so the late rename from `onDisappear` still applies to the captured workspace, which is the right one after a switch. Not testable here (SwiftUI view, SW-24); the release gate now covers it (see finding 4). |
| 3 | minor | Missing invariant checks after some steps (SW-23) | resolved | `expectInvariantsHold(state)` added after each `handle` in `BuildModeTests.swift:173,216,218,240`, `BuildModePanelModelTests.swift:32`, `HotkeyBindingTests.swift:27,30`. No assertion was removed or weakened. |
| 4 | nit | Non-activating panel / key-window behaviour untested | resolved | `.scratch/mvp-01-one-display/spec.md` `## Release gate` item 3 now covers ⌃⌥⌘M in and out of build mode, typing in the name field (keys reach the field), and Done without Return keeping the name. |

## Acceptance criteria re-checked

- [met] Reducer tests for `chooseTemplate`: going from Halves to Thirds moves a window in the right half to the zone with the largest overlap (the right third) and returns one restore to that zone's frame; a free-placed window does not move; another workspace's zone layout and the built-in template are unchanged. — the Halves→Thirds test is untouched by the fix; `BuildModeTests.swift` passes (14 tests, exit 0), including the reworked tie test and the refused template/display test with the added invariant checks.
- [met] Reducer tests for `rename`: the number is kept, surrounding whitespace is trimmed, and an empty or blank name is refused. — `BuildModeTests.swift` refused-name test (`""`, `"   "`, `"\n\t "`) still asserts `state == before`, now with `expectInvariantsHold`; passes.
- [met] Build-mode panel model tests: it shows the name, the number and the seven templates in order, and marks the current one only when the zone layout equals that template. — `BuildModePanelModelTests.swift` passes (4 tests, exit 0); only an invariant check was added.
- [met] A bindings-table test: ⌃⌥⌘M toggles build mode. An Engine test with a fake hotkey service: Esc is registered on entering build mode and unregistered on leaving it, pressing it leaves build mode, and Return is never registered. — `HotkeyBindingTests.swift` passes (5 tests, exit 0) with invariant checks after both toggles; `EngineHotkeyTests` is unchanged by the fix and its code (`Engine`, hotkey service) was not touched.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0, run by this review; the targeted test files above pass. The full suite is deliver's to run.

## Checks run by this review

- Typecheck: `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0.
- `scripts/test-file.sh`: `Tests/KokoCoreTests/BuildModeTests.swift` (14 passed), `Tests/KokoCoreTests/BuildModePanelModelTests.swift` (4 passed), `Tests/KokoCoreTests/HotkeyBindingTests.swift` (5 passed), each exit 0.
- The only source change, `Sources/KokoSpaces/BuildModePanelView.swift`, lives in the app target, which has no test target (SW-24).
- Full suite not run (deliver's).
- Scope: the fix touches only the four finding sites, the spec's release gate and review.md's Resolution. No scope creep, no deleted or weakened tests.

## Findings

1. **nit** — `Sources/KokoSpaces/BuildModePanelView.swift:7` — the doc comment still says "Every control sends its event at once; there is nothing to save", but the name field now holds the typed name and sends it on Return, focus loss or close. Fix: say that the name field sends its rename on Return, on leaving the field or when the panel closes.
