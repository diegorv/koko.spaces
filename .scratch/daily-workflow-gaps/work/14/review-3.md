VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | minor | resolved | `docs/spec/displays.md:149` (commit 006348a) now says koko's own observations (the frame macOS answers the restore with, the move below the bar) do not change a free placement centred on another display, and that another app's move or resize on the restoring display does and records a free placement there, linking to `zones-drag-and-snap.md#a-free-window-keeps-the-frame-another-app-gives-it` (the heading exists at `zones-drag-and-snap.md:99`). This matches the code: in `WorkspaceState+Observed.swift` the first observation after a restore clears `unansweredRestore` and is not followed (`isAnswerToKoko`); a later frame that differs from the last one seen, isn't `barMovedFrom` and passes the other guards calls `followMove(of:to:on: window.display)`, which writes `.free(frame:display:)` on the window's own display (the restoring one). The `../../../../docs/spec/...` link in review-2's Resolution resolves from `.scratch/daily-workflow-gaps/work/14/`. |

## Acceptance criteria

- [met] The specs say a free window's placement follows a move or resize by any app, and zoned windows do not. — The stale sentence in `displays.md:149` is fixed (finding 1 above) and now agrees with `zones-drag-and-snap.md:103`, `displays.md:61`, `switching-and-show-all.md:13`, `windows-come-and-go.md:11` and `parking-and-rescue.md:191`. All of them link to the same section, which says a zoned window goes back to its zone.
- [not met] Manual check after install (agent on the owner's Mac, recorded in Comments): a free Chrome window moved by AppleScript bounds, and another moved by Accessibility, each stay at the new frame after a switch away and back and after a ⌃⌥⌘→/← round trip, on the MacBook and on the AW2724HF. A zoned window moved by AppleScript goes back to its zone after a switch. `scripts/smoke.sh displays` passes 3 runs out of 3 (it runs A and B). Never close T3 Code or Herdr. — This runs after install, in deliver. The Issue's Comments have no record of it yet.

## Findings

None open or new. The fix diff (`757a2a2..HEAD`) changes one sentence in `docs/spec/displays.md` and adds a Resolution to `review-2.md`. It changes no source code and no tests, so no test was weakened and nothing is out of scope.

## Checks run for this review

- Typecheck: `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/OtherAppMovesTests.swift` exit 0, 10 tests (the spec sentence describes this behavior). The fixes change no code or test files. The full suite is deliver's to run.
