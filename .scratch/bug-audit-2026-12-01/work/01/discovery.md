# 01 discovery: Show All and Quit bring back a window left at its park point

At `b06c2ce9` (Sources unchanged since the audited `8a893529`), a window whose restore failed stays `.shown` at its park point; Show All and Quit restore only `.parked` windows, so they skip it. See [issue 01](../../issues/01-recover-observed-parked-window.md).

## Reproduction

Copy `AuditShownAtParkOnQuitTests.swift` from the main checkout's git-ignored `tmp/audit-2026-12-01/` into `Tests/KokoCoreTests/`, then `swift test --filter AuditShownAtParkOnQuitTests`. The detector check passes; line 24 fails (Quit emits no restore). It drives `WorkspaceState.handle` with a real switch, `parkLanded` and `observed`; the failed restore is simulated by never sending a landing at the destination. Single display. Remove the copy afterwards or turn it into the first test below.

## Path (under `Sources/KokoCore/Workspace/` unless noted)

- `WorkspaceState+Switch.swift:294`: the member is marked shown before its restore runs.
- `Sources/KokoPlatform/Engine/EffectDispatcher.swift:274`: a failed restore is only logged; the reducer never learns it.
- `WorkspaceState+Observed.swift`: `refresh` returns early for windows being moved (`:651`), forgets the pending restore (`:652-653`), adopts a park frame centred on its own display (`:656-659`, out of scope), and at `:683-686` returns `.stays` for a window at its park point without recording it. `isAtParkPoint` (`:752-757`): within 2 pt on both axes of the recorded `parkedTopLeft` or the computed park point on any connected display. `windowsLeftAtParkPoint` (`:777-795`) is a query.
- `Sources/KokoPlatform/Engine/Engine.swift:509`, `:216-219`: the Engine runs the detector on the pre-observation state and logs.
- `WorkspaceState+ShowAll.swift:11-16`, `:34-45` `restoreEveryParkedWindow` (`case .parked` only); `WorkspaceState+Relaunch.swift:271-276` `quit` sets `cleanShutdown = true`, then calls it.
- `WorkspaceState+Handle.swift:47-49`: where every `.restore`/`.park` effect for a key is recorded (`unansweredRestore`); the place to clear the evidence.

## Files that change

- `WorkspaceState.swift` (or a small extension): a map `windowsStuckAtParkPoint: [WindowKey: Frame]` holding the shown frame each stuck window should go back to.
- `WorkspaceState+Observed.swift`, `refresh`: after `:653`, remove the window's entry; at `:683-686`, set it to the recorded shown frame (`previous`). Left-alone windows are not marked.
- `WorkspaceState+Handle.swift` after `:48`: remove the entry on every `.restore` or `.park` sent for that key.
- Removal, re-bind and display change (`WorkspaceState+Membership.swift:125`, the tab-swap rebind at `Observed.swift:332-334`, `WorkspaceState+DisplayChange.swift:131`): remove the entry.
- `WorkspaceState+ShowAll.swift`, `restoreEveryParkedWindow`: also restore a `.shown(frame)` window whose entry equals `frame`, then remove the entry. Show All and Quit both inherit it.
- Quit's termination log (Platform): name the windows restored this way.
- `Tests/KokoPlatformTests/Support/RandomEngineRun.swift` `persisted(_:)`: if the map is not persisted, reset it there like other transient fields (03 needs the same).
- Docs listed in the issue, and a new `docs/manual-checks.md` entry.

Prototype (as a `TrackedWindow` field instead of a map): 22 lines in 4 files; the audit test passed. Full suite: five rows of `ObservedTests` "a shown window centred on another display stays only while at its own park point…" failed at `ObservedTests.swift:511` because they compare `state.windows == before.windows` and the new field changed it (multi-display rows). `LiveCommandSocketTests` "more simultaneous clients than cores" failed once in the full run and passed alone (looks flaky, unrelated). Discarded afterwards.

## Plan (test first, one commit each)

1. New suite `StuckAtParkPointRecoveryTests` (KokoCoreTests, through `handle`, the audit test's setup, one display): failed restore then park-point observation → Show All restores to the last shown frame; same for Quit. Red, then the map, `refresh` and `restoreEveryParkedWindow` changes.
2. Exclusions and clearing, same suite: window in `windowsBeingMoved` → no restore; seen at its destination after the stuck observation → no restore, entry gone; a new switch that parks or restores it clears it; seen on its own display clears it; left-alone (minimized) → no restore; tab swap re-evaluates; a window 3 pt off → no restore; Show All then Show All end re-parks hidden workspaces' windows; at most one restore per window.
3. One two-display row (park point on the neighbour display's edge), added to the `LeftAtParkPointRow` table style.
4. Engine (`EngineDispatchTests`): a fake window system fails one restore, a scan sees the window at its park point, Quit's restore reaches the window system before the clean-shutdown write; with that app hung, termination is still answered within 3 s.
5. Revision key unchanged when only the map changes (`ReadModelTests`).
6. Docs and the manual check.

Focused checks: `scripts/test-file.sh` on the new suite, `ObservedTests`, `ShowAllTests`/`RelaunchTests`, `InvariantTests`, `EngineDispatchTests`, `ReadModelTests`; then the full `swift test`.

## Defaults taken

- **Storage:** a separate map on the state, not a `TrackedWindow` field, so the five existing `ObservedTests` assertions (`state.windows == before.windows`) keep holding unchanged. If the implementer prefers the field, narrowing those assertions needs the owner's approval first.
- **Persistence:** the map is transient (not in `state.json`); a relaunch starts without evidence. Files may be reset, so no migration either way.
- **`cleanShutdown`** stays true after Quit; the report is a log line. Making the dispatcher report failed restores back to the Engine is a larger change, out of scope.
- **An app that stops answering after the failure** keeps its evidence: Quit tries one restore (bounded by the 3 s termination limit), Show All one per press. No loop.
- Rejected alternatives: "don't mark shown until the restore is confirmed" (visibility drives ~60 checks in 24 files; a landing restore would be re-parked as escaped; needs a third visibility state) and "Quit restores every shown window" (snaps back windows the user moved since the last scan, disturbs moves in flight, slow with hung apps).

## Hand check to add to `docs/manual-checks.md` (one display)

1. Park a TextEdit window (switch away) and `kill -STOP <pid>` TextEdit.
2. Switch back; the log shows the restore was not carried out.
3. `kill -CONT <pid>`, focus another app; the log shows the park-point line.
4. Press ⌃⌥⌘0 (Show All): the window comes back. Repeat with Quit from the menu.

Caveat: macOS may deliver the queued move after the app resumes; then the window comes back by itself, the bug does not reproduce and the check is recorded as not run. Unproven.

## Open questions for the owner (none block the build)

1. Confirm that recovery on an explicit Show All or Quit is outside E3 ("automatic repair"). The ticket assumes yes.
2. If the SIGSTOP check cannot reproduce the bug, is a Debug-menu "drop the next restore" switch worth adding?

## Not verified

No live run, no real quit/logout, nothing with two displays. The hung-app latency and the two-display false positive (a window the user puts exactly on a computed park point of another display) are inferred, not reproduced.
