VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift:21` declares `private let panel: FocusBorderPanel`, and `init` (`:32-33`) builds a `FocusBorderPanel(...)`. `FocusBorderPanel` is `final` (`FocusBorderPanel.swift:9`), so a plain `NSPanel(...)` there no longer compiles and the override that `FocusBorderTests` pins is the one the border uses. |
| 2 | nit | rejection stands | The review itself asked for no change. The constraint test still needs a real first screen shorter than 1954 pt; that holds on every display koko runs on today. |
| 3 | nit | resolved | `docs/spec/focus-border.md:29` now cites `FocusBorder.swift:70-87`, which is exactly `draw(_:)` (line 70 `private func draw`, line 87 its closing brace). |

## Acceptance criteria

- [met] Test first: a test that fails today pins the border panel's frame for a window on a display above the main one (fixture A's AW2724HF), through whatever seam places the panel, and passes after the fix. — The fix touches only the stored property's type; `Tests/KokoPlatformTests/FocusBorderTests.swift` is unchanged since round 1 and `scripts/test-file.sh Tests/KokoPlatformTests/FocusBorderTests.swift` passes 3 of 3 (exit 0). The type now ties `FocusBorder`'s panel to the tested `FocusBorderPanel`.
- [met] The border outlines a focused window on the AW2724HF in arrangement A, and the MacBook's border is unchanged. — No behavior change in this round: the panel was already constructed as `FocusBorderPanel`; only its declared type narrowed. `panelFrame` and `draw` are untouched (diff 6e0a0be..HEAD). The installed-app check stays with the last criterion.
- [met] `docs/spec/displays.md` and the focus-border spec say where the border is drawn on each display, with the multi-display status per arrangement. — The only doc change this round is the evidence range at `docs/spec/focus-border.md:29`; the multi-display sections the round-1 review cited are unchanged.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with 0 warnings, `scripts/lint.sh` exit 0, `FocusBorderTests` exit 0 (3/3). The full suite is deliver's to run.
- [not met] Manual check after install (agent on the owner's Mac, recorded in Comments): in arrangement A, focus a window on the AW2724HF and one on the MacBook and record each border window's frame (the smoke probe lists koko's layer-3 window); in arrangement B the same. No green line crosses the other display. — Still not done: it runs after install, and arrangement B needs the owner to change the display arrangement. No Comment is in the Issue. It does not hold back the review.

## Findings

None open or new. The fix commit 076f864 changes one line of source and one line of docs; no test was weakened or removed, and nothing outside the Issue's scope changed.

## Checks this review ran

- Typecheck: `swift build --build-tests` (exit 0, 0 warnings) and `scripts/lint.sh` (exit 0).
- `scripts/test-file.sh Tests/KokoPlatformTests/FocusBorderTests.swift` (exit 0, 3/3).
- Read the fix diff `git diff 6e0a0be..HEAD` and the current `FocusBorder.swift` and `FocusBorderPanel.swift`.
- Not checked: the installed app and arrangement B (the manual check).
