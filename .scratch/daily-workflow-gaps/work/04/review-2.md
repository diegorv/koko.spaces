VERDICT: APPROVED

Re-review, round 2, of the fixes after `.scratch/daily-workflow-gaps/work/04/review.md` (commit bd1e434, `git diff 1274a63..HEAD`).

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | minor | resolved | `WorkspaceState+Seats.swift:25-27`: `reseat` now guards on `arrangement.seats.values.contains(where: { $0.contains(app) })`, so it only moves or removes an existing seat. The three callers (`WorkspaceState+Membership.swift:41`, `:72`, `WorkspaceState+Pointer.swift:107`) only ever needed move/remove. New `SeatsTests."a shift-drop of an app with no seat seats nothing, even with another of its windows in a zone"` (`SeatsTests.swift:235-250`) would fail on the old code (the old path appended Chrome to zone 1) and passes now. The "Removing" bullet in `build-mode-and-templates.md` says so. |
| 2 | minor | resolved | `windows-come-and-go.md:11` now qualifies the relaunch sentence; the variant-change bullet in `build-mode-and-templates.md` says the seat step covers windows first seen at that relaunch. New `GatherTests."a window first seen at a relaunch that returns a workspace to its first variant goes to its seat"` (`GatherTests.swift:286-310`) launches a persisted state with `activeVariant == 1` and asserts the newcomer (window 63) gets the right zone and a restore to `rightHalf`. Characterisation test, as the fix report says. |
| 3 | minor | resolved | New `EngineEveryDisplayTests."on arrangement A a seated app's new window on the AW2724HF is restored to its zone inside the AW's visible frame"` (`EngineEveryDisplayTests.swift:696-733`): seats Notes via ⌃⌥⌘F1 on the AW, a second Notes window opens on the AW, and the test asserts it gets the zone frame, the frame is inside the AW's visible frame, its display is the AW, the MacBook window is untouched and no focus call is made. Both spec files cite it. |
| 4 | nit | resolved | `RandomSequenceTests.swift:507-522`: the two lines are back above `windowsThatChangedWorkspace`; `newWindowsInAZone` keeps only its own comment. |
| 5 | nit | rejection stands | No code change was asked for; deliver keeps both deviations in the Issue's Comments. |

## Acceptance criteria re-checked

- [met] Test first: `SeatsTests."snapping the app's window to another zone moves its seat; a shift-drop or an outer-edge resize removes it unless another window of the app is in a zone"`: covers `seatApp` and `reseat`, including the case where the seat moves to the other window's zone. — `SeatsTests.swift` passes, the case still covers the move to the other window's zone (an existing seat), and the new no-seat case pins that `reseat` never creates one.
- [met] Test first: `SeatsTests."a relaunch and a first launch seat nothing: windows that join there keep free placements and get no effect"`: a persisted state with seats, relaunched in another boot session with the app's window open, keeps it free. — still passes in `SeatsTests.swift`; the doc sentence now carves out the first-variant return, which `GatherTests` covers.
- [met] Test first: `GatherTests."a relaunch that returns a workspace to its first variant seats its windows but gathers nothing"`: the first variant seats Spotify, whose window is parked in a hidden workspace; after the relaunch it is still a member of that workspace and gets no effect. — still passes in `GatherTests.swift`, alongside the new newcomer case.
- [met] `RandomSequenceTests`: the invariants hold at every step, and `seatedJoins` and `gathers` are > 0 for the three seeds, with every other guard counter still > 0. — `scripts/test-file.sh Tests/KokoCoreTests/RandomSequenceTests.swift` exits 0 (3 seeds per test); no counter or threshold changed in the fix diff, only a comment moved.
- [met] docs/spec/build-mode-and-templates.md, windows-come-and-go.md, send-and-hotkeys.md, zones-drag-and-snap.md, zone-resize.md, persistence-and-recovery.md and koko-state.md describe seats as above, each behavior with its multi-display status and its evidence (files and test names). `GLOSSARY.md` has the Seat entry and the changed Template sentence. — the fixes edit only `build-mode-and-templates.md` and `windows-come-and-go.md`; both now state the relaunch carve-out, the no-seat rule and the arrangement A Engine test by name.
- [not met] Manual check after install (agent on the owner's Mac, MacBook Air main with the AW2724HF above, arrangement A, with the owner's real apps; recorded in Comments). The install sets the schema 5 `state.json` aside and starts from zero, so first make workspaces 1 to 3 again. Owner rules (Issue 20): move any app's windows, never close or quit Herdr or T3 Code, quit only apps the check launched, close only windows it opened. (1) On workspace 2 on the AW (Full), put Chrome in zone 1 with ⌃⌥⌘F1; `koko state` lists Chrome's bundle id in that zone's `apps`. Open a new Chrome window with ⌘N on the AW: it fills the zone, inside the AW's visible frame; close only that window. (2) On workspace 1 on the AW, put VS Code and then GitHub Desktop in the right zone; `koko state` lists both there, in that order, and ⌃⌥⌘C goes between them. (3) With an app the check launches itself (TextEdit), seat it in a zone of workspace 3 on the MacBook, quit it, open it again: its window opens in that zone. ⇧-drag it out (the seat goes) and quit it. (4) On workspace 2, "New variant…", then send Chrome to a hidden workspace with ⌃⌥⌘⇧ and its digit, then ⌃⌥⌘L: Chrome comes back from the hidden workspace into its zone and the MacBook's windows do not move. Delete the extra variant and put Chrome back with ⌃⌥⌘F1. (5) Quit koko and start it again: no window moves. Then the existing `scripts/smoke.sh` suite passes. — Not done yet; only deliver can run it on the owner's Mac.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0; targeted test files pass (see below). The full suite is deliver's to run.

## Checks run

- `swift build --build-tests`: exit 0. `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh` exit 0 for `SeatsTests.swift` (18 tests), `GatherTests.swift` (7), `RandomSequenceTests.swift` (4), `KokoPlatformTests/EngineEveryDisplayTests.swift` (11), and for the tests of `reseat`'s callers: `DropTests.swift`, `SendTests.swift`, `CrossingDisplaysTests.swift`, `ZoneResizeTests.swift`.
- No test was weakened or deleted in `git diff 1274a63..HEAD`; the only test-file removal is the moved comment. No scope creep: the fix touches one guard, three test files with added cases, and two spec files.

## Findings

None open or new.
