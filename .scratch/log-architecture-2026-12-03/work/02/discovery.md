# 02 discovery: a drop line's outcome and reason come from the core's drop rule

Lines at 80cca3ff. Issue 18 (todo) lands first and changes `DragLines.drop` and `DragLinesTests`: every drop line gets `highlight <zone|none> zones <n>`, and `dividers moved` gets the layouts before and after. The run re-checks every range below against Issue 18's code and keeps its literals. The pattern is `acceptedFreePlacement` (`WorkspaceState+Handle.swift:23-25`): the pointer rule hands the Engine a value through `handle`'s inout overload. `handle(_:) -> [Effect]`, every effect and every state change stay as they are.

## Files that change

- New `Sources/KokoCore/Drag/DropReport.swift`: `drag` (the drag as the up's follow left it) and `outcome` (nil with no move or resize under way). `Outcome` is `stayed(Refusal)`, `snapped(zone:display:)`, `crossed(display:workspace:)` (only when `cross` accepted; `cross` returns a `@discardableResult Bool`, and a refused cross reports `nothing`), `movedDividers(workspace:)`, `free`, `freeNotRecorded(workspace:configuration:)` or `nothing`. `Refusal` is show all, not shown, display not connected, no owner or hidden workspace.
- `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift`: `track` (:11, :38-41) and `drop` (:81-133) return the report. The compound guard (:86-91) becomes one guard per refusal, same order; the `member` lookup (:90) joins the no-owner guard, and the unreachable `guard let owner` after the snap's cross (:101) reports `nothing`. Every `return` names its outcome, so a new branch without one does not compile.
- `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:25, :37, :53, :229`: the inout overload gains `dropped: inout DropReport?`; `handle(_:)` (:18-21) passes a throwaway.
- `Sources/KokoPlatform/Engine/Engine.swift:463-466, :537, :629-642`: the report goes from `handle` to `logChanges` and `DragLines.mouseUp`.
- `Sources/KokoPlatform/Engine/DragLines.swift`: `mouseUp` and `drop` switch over the outcome with no `default` (SW-40). Removed: the second reducer run (:36-37), the guard copy (:65-72), the outcome inference (:74-108), `owner(of:)` and `placement` (:111-121). The states before and after stay only for Issue 18's fields, looked up by the outcome's workspace id.
- New `Tests/KokoCoreTests/DropReportTests.swift`; `Tests/KokoPlatformTests/DragLinesTests.swift`.
- `e2e/src/fixtures/events.ts:198-213`: one fixture, `stayedDisplayNotConnected`. `docs/spec/persistence-and-recovery.md:255`.

## Plan (tests first, each seen failing)

1. `DropReportTests`, each case through `handle(.pointer(.up))` with the report, checking the outcome with the state and effects (SW-23). The invariants hold after the drop wherever the built state holds them before (for `hidden workspace`, set `isDeskReassertPending`); the display not connected (8), no owner (2), not recorded (3) and a refused cross (1) need one broken, and check that the drop leaves `invariantViolations()` as it was:
   - each refusal in the guard's order (untracked and parked are both `not shown`; a window whose display is not connected);
   - a snap on its own display and one that crosses first; a cross by the cursor and one by the centre; `nothing` with the centre off the cursor's display and on no display;
   - a divider move, and the 49 % resize the magnet puts back (`ZoneResizeTests.swift:208-222`), still `movedDividers`;
   - `free` for a ⇧ move, an outer-edge resize and a move back onto its own free frame; `freeNotRecorded` with and without a frame change;
   - a click (`drag` armed, outcome nil) and an armed drag the up turns into a move (`drag` moving).

   They fail: no type. Build it. `DropTests`, `ZoneResizeTests`, `CrossingDisplaysTests` and `RandomSequenceTests` stay green unchanged.
2. `DragLinesTests`: each outcome test passes a hand-built report, same names and literals (the e2e fixtures name them). Add `stayed: display not connected` literally in `a drop the guard refused stayed, for the guard's reason`, the test the new fixture names. Through the core: the 49 % snap-back writes `dividers moved`, a ⇧ move back onto its own free frame writes `free` (without ⇧ the halves cover the visible frame, so it would snap), a free drop at the same frame with no arrangement writes the `.error` line. Drop the two hand-built halves the core never produces for their grab (`:132-135`, `:218-221`; the core gives `free` and the error there). They fail; then switch `DragLines` and the Engine.
3. `EngineDispatchTests` drag tests (`:1093-1155`) stay green unchanged: they cover the armed line made on the up, now without the second run.
4. Add the fixture; `cd e2e && bun test`. Spec bullet: the outcome is the branch the core reports, the new reason, the three cases that change.

## Defaults taken (open questions)

- The report travels through `handle`'s inout overload, as `acceptedFreePlacement` does. Not a field of `WorkspaceState` (D6 dropped that). Not a pure `dropDecision()` query, which would need `moveDividers` split into geometry and application, and would keep the second run.
- The own-display guard (`Pointer.swift:88`) writes `stayed: display not connected`.
- The divider branch writes `dividers moved` even when the magnet left the layout as it was; Issue 18's layouts show it. No `dividers kept` text.
- A free drop that changed nothing writes `free`. One with no arrangement writes the `.error` line whether or not the frame changed.
- `nothing` gives no reason: the centre off the cursor's display (`:107`) and on no display (`:119`) both write it.
- Texts stay in `DragLines`, no raw-value strings in the core. `owner(of:)` and `isHidden` stay internal: the outcome carries the ids the line prints.

## Risks

- Issue 18 rewrites `DragLines.drop` first. A field it reads from the re-run drag (the highlight) moves to `report.drag`; its zone count can read `before`, since `.dragged` changes only `drag`.
- The drop rule is edited for a log: its returns and their order must not change. A `cross` that its own guard refuses (`WorkspaceState+Membership.swift:120-123`, a display showing no workspace, so invariant 1 is broken) reports `nothing`, through `cross`'s new `Bool`.
- `handle` drops every pointer event before launch (`WorkspaceState+Handle.swift:27-31`), so the report is nil then: `DragLines.mouseUp` writes no line for a nil report, as today's re-run gives none. Reset `dropped` to nil at the top of `handle`, as `acceptedFreePlacement` is (`:26`).
- Build the report in `track`'s `.up` case, after `follow` and before the `defer { drag = .idle }` (`Pointer.swift:39-41`) takes effect; in `handle` after `apply`, the drag is already idle.
- `DropReport`, its `Outcome` and `Refusal` need `package` visibility, `Equatable` and an explicit `package init`, so `KokoPlatformTests` can hand-build reports.
- Multi-display outcomes are tested on built states only, never live on two displays. E2E zones scenarios are not run.
