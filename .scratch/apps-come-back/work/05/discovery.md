# Issue 05 discovery: strays fill their places and a torn-off tab never fills

Pre-written against 4c3bf683 before the run; re-check every file:line in the Issue's worktree. Line numbers are main's, before Issues 01, 03, 04, 06 and 10, which move them: find code by name. Builds on 03 (`WorkspaceState+Fill.swift`: the greedy match, the reused-id `joinWorkspace`, the HUD entries, the launch gate and burst) and 04 (the same fill called from `apply` while running, the burst start in every observation, the merged announcement). Symbols marked "(from Issue NN)" do not exist on main. This Issue adds one candidate kind (strays) and one gate condition (first seen with the button up) to that fill; it adds no second match.

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift`
  - `decide` (`:119-229`): the loop at `:164-181` sends a window centred on a display to `joining` and one with `liesOnNoDisplay` (`:177`) to `strays`; `strays` is read only by the tab-swap step (`:184-220`) and is not in `Decision` (`:58-90`). Add the strays to `Decision`, minus the one a tab swap took (`:213-219`, match by `candidate.windowID`). Keep the tab-swap list as is.
  - Launch only (`!allowsCrossings`, the flag `relaunch`'s call at `Relaunch:82` passes): the fill's stray list is windows whose centre is on no display (rescue's test, `Relaunch:176`), which includes ones that still overlap a display. Today those are in neither list, so build it apart from the `liesOnNoDisplay` list.
  - The first-sighting record: in the same loop, for every untracked candidate listed, before `isManaged` (`:174`) so unmanaged torn tabs are recorded. Store `isLeftMouseDown` only the first time. Drop entries not listed, next to `eligibility.forgetWindows` (`:128`). Key: the private `Sighting` (`:506`), which must become visible to `WorkspaceState.swift`, or declare the record's key type in `WorkspaceState.swift`.
  - `apply`: where 03/04 call the match (first in the newcomer loop, `:324`, after `guard !observation.isLeftMouseDown` `:314`), pass newcomers and strays together, drop candidates the record marks as first seen with the button down, and join a stray with its placement's frame and display. Strays that fill nothing go on untouched to `handle`'s rescue.
- `Sources/KokoCore/Workspace/WorkspaceState+Fill.swift` (from Issue 03/04): the candidate type gains a stray flag or a frame override; one helper `placementFrame(for member:in workspace:)` reading `workspaces[owner].arrangements[currentConfiguration]?.remembered[member]` before `recall` (`Workspace.swift:85`): `.free(frame, display)` as is; `.zone(id, display)` through `zoneFrame(of:in:of:on:)` (`WorkspaceState+Accordion.swift:42`) in the named display's `visibleFrame`, else main's; none, or a zone the layout lacks (`zoneLayout?.zones`, as `recall` tests it): the centred frame. The match keeps comparing the observed frame; the override is for the join only.
- `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift`: pull the centred-frame computation of `rescue` (`:180-185`) into a helper both call; `rescue` itself stays, and skips tracked windows (`:177`). `relaunch` appends the stray fills to its HUD line and passes them to `assertDesk(restoringShown:)` (`:105-110`) as for any filled window. A filled stray of a hidden workspace also gets an explicit `.park` here, after `takeVisibilities` (in `relaunch`, before the moves are assembled), since `assertDesk` parks no already-parked window without `afterDisplayChange`.
- `Sources/KokoCore/Workspace/WorkspaceState.swift` (transient field next to `eligibility` `:24`; not in `CodingKeys`; the field, its type and its init are `package`, since tests import KokoCore without `@testable`) and `Sources/KokoCore/RuntimeState/RuntimeStateChange.swift` (`persistedPart` `:23-33`: zero it).
- Tests: `FillStrayTests`, `TornOffTabTests` (new); `RelaunchTests` `:412` (see Plan).
- Docs: `parking-and-rescue.md` (`:141-155` two sections, `:175`), `persistence-and-recovery.md` (`:89-93`, `:266`), `windows-come-and-go.md` (`:73` is the heading "New windows wait for the mouse button"; its body is the paragraph to extend; the Open point `:207`). Keep headings word for word. Docs say what holds now; evidence lines name the new tests.

## Plan

1. `TornOffTabTests` first: button-down first sighting as newcomer and as stray, later observation with the button up, still no fill; the same process's second window first seen up fills; entry dropped when unlisted; `runtimeStateChange(to:)` `.none`. Run, see them fail. Add the record, zero it in `persistedPart`, gate the candidates. Commit.
2. `FillStrayTests` first, one per checklist item (launch: free, zone on the side display, zone with the display gone, no placement; shown owner restored, hidden owner parked, HUD; overlapping-display stray; running, settled and not settled; newcomer plus stray, two places). Run, see them fail. Add strays to `Decision` and the candidate list, `placementFrame`, the shared centred-frame helper. Commit.
3. Rename and update `RelaunchTests` `:412` (no weakened assertion); run `RescueTests`, `FirstLaunchTests` unchanged. Commit.
4. Docs, then typecheck and the full suite (`swift build --build-tests && scripts/lint.sh`, `swift test`, per `.agent-relay-lite/config.json`). Commit.

## Prior-art tests

- `RelaunchTests.swift:23-32` (`persisted()`: window 11 key 1 right-half zone, 12 key 2), `:34-45` (`relaunch(_:apps:bootSession:)`), `:204-227` (`onWorkspace2()`, workspace 1 hidden), `:198-201` (`atParkPoint`), `:381-383` (`centred`), `:385` and `:412` (the two rescue tests). `FillAtLaunchTests` (from Issue 03) for the reboot fixture.
- `RescueTests.swift:20` (`centred`), `:74`, `:89` (partly on a display: not rescued today), `:209` (parked member at its park point), `:232-260` (`Hold`: sets `isLeftMouseDown` on the built observation; copy for torn-tab tests).
- `FillWhileRunningTests` (from Issue 04) for the burst fixture. `Fixtures.swift:7-19` (`mainDisplay`, `sideDisplay`), `:89` (`observation`, no `isLeftMouseDown` argument: set it after, as `RescueTests:238` (no change to `Fixtures.swift`)), `:149` `expectInvariantsHold`.
- `RuntimeStateCodecTests.swift:166-181` for the `.none` change test of a transient field.

## Risks

- `takeVisibilities` (`Relaunch:124-145`) runs after `observe` and turns a window whose centre is on no display into `.parked(lastShown:)`. A filled stray in a hidden place then gets no park effect from `assertDesk` (`(nil, .parked)` needs `afterDisplayChange`, `Switch:277-281`). `:412` passes because window 11 already sits at the park point; a stray centred off every display elsewhere (the overlapping case) would stay on screen. Test that case too and give the filled stray an explicit park (an acceptance criterion of the Issue): in `relaunch`, for each filled stray of a hidden workspace, emit `.park` with `parkPosition(of:on:)` after `takeVisibilities`. A shown owner is fine: `(member, .parked)` always restores.
- A parked member's native tab at its park point stays a swap: the swap runs first, so exclude its stray from the candidates (`RescueTests:163`, `:185`).
- A stray seen again, unsettled, is not a candidate again: needs 04's "already arrived" knowledge, else the first-sighting record. A stray can arrive while the button is down at launch: `apply` returns at `:314`, so none fills, and `rescue` still takes them.
- Invariant 6: the join takes the placement's display and frame, never the observed ones. Invariant 13 (from Issue 01) after each step.
- `rescue` in `handle` (`Handle:70-74`) runs after `observe`, so a filled stray is tracked and skipped; no change there.

## Defaults taken

- The record keeps only untracked windows, as `eligibility` does; entries leave when the window is unlisted or its process is gone.
- A zone placement whose display is connected but whose layout lost the zone takes the centred frame on main.
- The stray's fill line is the same entry format as any fill.
