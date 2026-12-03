# Review: log-architecture-2026-12-03 Issue 02 (drop line from the core's drop rule)

Read at 80cca3ff: the ticket, `work/02/discovery.md`, `work/02/notes.md`, the folder README, logging-audit Issue 18 and Issue 11, `WorkspaceState+Pointer.swift`, `WorkspaceState+Handle.swift`, `WorkspaceState+Membership.swift`, `WorkspaceState+DisplayAssignment.swift`, `WorkspaceState+Zone.swift` (`snap`), `ZoneGeometry+Divider.swift`, `WorkspaceState+Invariants.swift`, `DragLines.swift`, `Engine.swift:440-660`, `DragLinesTests.swift`, `EngineDispatchTests.swift:1093-1154`, `ZoneResizeTests.swift`, `DropTests.swift` (test list), `e2e/src/fixtures/events.ts`, `e2e/src/fixtures/fixtures.test.ts`, `e2e/src/oracles/events.test.ts:131-132`, `docs/spec/persistence-and-recovery.md:255`, ADR-0002, `docs/swift.md` SW-13/23/40, `docs/agents/issue-tracker.md`, `triage-labels.md`. Nothing built or run.

## Verdict: CHANGES_REQUESTED

Two majors. (1) The design changes one more line than the ticket admits: a cross that `cross` itself refuses goes from `nothing` to `crossed`. That contradicts "Every other drop line keeps its text" and leaves the outcome's workspace field undefined. (2) The core-test criterion asks every branch to check the invariants, but four of the required built states have to break one first.

What holds up:
- Every file:line in the ticket, discovery and notes is right to within a line or two (see the nit below).
- All four "wrong today" cases trace as claimed.
- The inout design builds without changing any effect or state, and it removes the second reducer run.
- The format is right: `# 02:` title, both fields in column 0, `## Comments` last, and no `E2E:` line, with the reason given.
- The size fits one context window.

## Point 2: the four cases, traced

1. **Magnet (holds).** Halves, window 1 in zone 0, right edge dropped at 0.49. In `moveDividers` (`Pointer.swift:148-198`), only the right edge moved (15 pt > `sizeTolerance` 2). `movingDivider` puts the divider back to 0.5 (`magnetDistance` 0.02, `ZoneGeometry+Divider.swift:89`), so `movedAny` is true and the result is non-nil: the layout stays the same and window 1 is restored. `DragLines`:
   - The snapped test needs `kind == "move"`, so it is skipped.
   - Display and owner are unchanged, so no `crossed`.
   - `:89-93`: the layouts are equal, so no `dividers moved`.
   - The placement is `.zone`, so no `free`.
   - The arrangement exists, so no `.error`.
   - Result: `nothing`. Confirmed.
2. **Display not connected (holds, but the description is incomplete; see minor 4).** The core's guard fails at `:88`. The line's guard copy skips that clause, so the result depends on what else holds:
   - `no owner` or `hidden` also holds: the line writes `stayed: no owner` or `stayed: hidden workspace`.
   - The window is already in the highlighted zone (move, no ⇧): `placementAfter == .zone(highlighted)`, so `:79-83` writes a false `snapped`.
   - Otherwise: `nothing`.
3. **Free drop back onto its own free frame (holds).** `:126` writes the same `.free`, and `:130` the same visibility. `DragLines.swift:96-97` needs a changed placement or frame, `:101` a changed frame, so the line writes `nothing`. This needs the `before` visibility to equal the frame, i.e. no observation during the drag recorded another frame.
4. **No arrangement, same frame (holds).** The optional chain at `:126` writes nothing, and `:130` leaves the visibility as it was. `frameChanged` is false, so `:101` does not fire and the line writes `nothing`.

**Missed or misdescribed:**
- The refused cross (major 1).
- The guard-order mismatch in case 2 (minor 4).
- The magnet case's twin, the minimum-width clamp (nit 6).
- No other branch disagrees. The snapped test's "placement changed" arm matches no other branch. The snap's own `cross` cannot be refused, because a display that shows no workspace has no zones (`zones(on:)` returns `[]`) and so gives no highlight.

## Point 3: the design

- **Buildable without changing any effect or state.** `drop` returns `(effects, outcome)`, and `track`'s `.up` case wraps them into the report. `handle(_:acceptedFreePlacement:)` is called only at `Engine.swift:466`; no test calls it. `apply` and `track` are called only from `Handle.swift:37` and `:229`.
- **Removes the second run.** `DragLines.mouseUp` gets `report.drag` instead of re-handling `.dragged`. The armed line becomes `armed(before: before.drag, after: report.drag)`.
- **The traps** are listed in nit 8. Issue 18's highlight is covered by the discovery's Risks: read it from `report.drag`, not `before.drag`, which is the drag before the up's follow. `DragLinesTests:226-237` is the test that tells the two apart.

## Findings

### 1. major: a cross refused inside `cross` changes the line from `nothing` to `crossed`, a fifth change the ticket calls "left as is"

**Where:**
- Ticket line 33, "Multiple displays" paragraph: "still reports `crossed`; that is left as is".
- Ticket line 40, AC "The four corrections": "Every other drop line keeps its text".
- Ticket line 6: "The line changes only where it disagrees with the core today, listed below".
- Discovery Risks, line 41.
- Discovery "Files that change", line 7: `crossed(display:workspace:)`.

**Evidence:**
- `cross` returns early without touching the state when the destination shows no workspace (`WorkspaceState+Membership.swift:120-123`, `let target = workspaces.firstIndex(where: { $0.id == desk.shown[display.id] }) else { return }`).
- Today `DragLines.swift:84` (`window.display != windowAfter?.display || owner.id != ownerAfter?.id`) is then false. The placement and visibility are unchanged, so `:96-107` are false too, and the line writes `nothing`. The notes' own table says so (row `:108-111`: "Then the line says `nothing`").
- Under the design, that return of the rule's cross branch reports `crossed`, so the text changes. This is not one of the four changes the owner approved (README D2), and it breaks the AC above.
- The build agent also has to guess the `workspace:` value: the destination shows none (`desk.shown[destination.id] == nil`), and reading `owner(of:)` after the cross would print the source workspace as if the window had moved.

**Fix.** Replace the second sentence of ticket line 33 with:

> A `cross` that its own guard refuses (`WorkspaceState+Membership.swift:120-123`, a display showing no workspace, so invariant 1 is already broken) is the rule's cross branch, so it reports `crossed`, carrying the workspace the destination shows (`desk.shown[destination.id]`), nil here. Its line changes from `nothing` to `crossed display <d> ws none`. This is a fifth text change beside D2's four; the owner confirms it before the run.

In AC "The four corrections", add after the display-not-connected clause:

> a cross that `cross` refuses writes `crossed display <d> ws none`;

In discovery line 7, write the case as `crossed(display: DisplayID, workspace: WorkspaceID?)`, the workspace being `desk.shown[destination.id]` read at the return. That equals the owner after every cross `cross` accepts, because the drop's guard already refused show all. Add "a cross into a display that shows no workspace" to Plan step 1, and name the case in the spec bullet.

**Alternative**, if the owner wants no fifth change: `cross` returns a `@discardableResult Bool`, and a refused cross reports `nothing`. That is a signature change only, with no effect or state change. A restore below the bar can still go out with it (`Pointer.swift:111`, `:123`).

### 2. major: "checks ... the invariants" cannot hold for four required core tests

**Where:**
- Ticket AC "Tests", first bullet (line 42): "a KokoCore test per branch, through `handle`, that checks the outcome together with the state, the effects and the invariants (SW-23)".
- Discovery Plan step 1 (line 17): "checking the outcome with the state, effects (SW-23) and invariants".

**Evidence.** These built states break an invariant before the drop (`WorkspaceState+Invariants.swift`):
- **Display not connected** breaks invariant 8, `windowsOnAConnectedDisplay` (`:118`).
- **No owner** (a tracked window in no workspace) breaks invariant 2 (`:49-51`).
- **`freeNotRecorded`, both tests** break invariant 3: a member of a workspace with no arrangement for the configuration has no placement (`:58-62`).
- **The refused cross** (finding 1) breaks invariant 1.

So `expectInvariantsHold` (`Tests/KokoCoreTests/Support/Fixtures.swift:149-151`) fails on these whatever the drop does. The build agent would have to guess whether to drop the check, which would weaken a test, or to change the state. No existing core test covers these drops, so there is no precedent to copy.

`hidden workspace` can hold the invariants: set `isDeskReassertPending` (`WorkspaceState.swift:84`, a `package var`) and invariant 4 waits (`Invariants.swift:77`).

**Fix.** Replace the first bullet of AC "Tests" with:

> a KokoCore test per branch, through `handle`'s inout overload, that checks the outcome together with the state and the effects (SW-23). The invariants hold after the drop for every built state that holds them before (for `hidden workspace`, set `isDeskReassertPending` so invariant 4 waits). The branches that need one broken (the display not connected: 8; no owner: 2; not recorded: 3; a refused cross: 1) check that the drop leaves `invariantViolations()` as it was;

Mirror this in discovery Plan step 1.

### 3. minor: "one refusal per clause" contradicts the discovery's five refusals and leaves two returns without a named outcome

**Where:**
- Ticket AC "Every return names its outcome" (line 38): "the guard gives one refusal per clause in its current order".
- Discovery line 8: "one guard per refusal, same order".

**Evidence:**
- The guard at `Pointer.swift:86-91` has more clauses than the discovery has refusals (show all, not shown, display not connected, no owner, hidden workspace): `drag.grab`, show all, the window tracked, shown, `own`, owner, hidden and `member`.
- Read literally, "one refusal per clause" means new `untracked` and `no member` texts, which contradicts "That is the only new text".
- Neither file says which outcome two unreachable returns get: the `member` lookup (`:90`), and the snap's `guard let owner = owner(of:) else { return [] }` after the cross (`:101`). Every return must name one, so the agent must pick.

**Fix.** Replace the AC with:

> **Every return names its outcome:** every return of the core's drop rule names its outcome. The compound guard becomes one guard per refusal, in its current order: show all; not shown (untracked or not shown); display not connected; no owner; hidden workspace. The `member` lookup (`:90`), which cannot fail once `owner(of:)` succeeds, joins the no-owner guard. The unreachable `guard let owner` after the snap's cross (`:101`) reports `nothing`.

### 4. minor: case 2's "today" text misses that the line can write another refusal

**Where:**
- Ticket line 21: "the line has no such reason and writes `nothing`, or a false `snapped zone` …".
- Notes table, row `:88`.

**Evidence.** The core tests `own` (`:88`) before owner and hidden (`:89`). The line's copy tests owner then hidden (`DragLines.swift:71-72`) and has no `own` clause. So when the display is not connected and the window also has no owner, or its workspace is hidden, the line writes `stayed: no owner` or `stayed: hidden workspace` where the core refused for the display. The AC's fourth correction already covers the result. Only the description is short.

**Fix.** Replace "the core refuses; the line has no such reason and writes `nothing`, or a false `snapped zone` when the window is already in the highlighted zone." with:

> the core refuses. The line's copy of the guard skips this clause, so it writes `stayed: no owner` or `stayed: hidden workspace` when one of those also holds, a false `snapped zone` when the window is already in the highlighted zone, and `nothing` otherwise.

### 5. minor: the DragLinesTests criterion disagrees with the discovery, and the new fixture's test is not named

**Where:**
- Ticket AC "Tests", second bullet (line 43): "plus the four corrected cases through the core".
- Discovery Plan step 2 (line 25): three cases through the core, with `stayed: display not connected` added as a hand-built report.
- Ticket AC "Fixture and spec" (line 46).

**Evidence:**
- The two files ask for different tests.
- `e2e/src/fixtures/fixtures.test.ts:20-25` checks that every fixture names a Swift test that still exists and holds the literal. Neither file says which test the `stayedDisplayNotConnected` fixture names.
- In `DragLinesTests.desk()` the halves cover the laptop's whole visible frame (`:26-28`, `:40`). A move back onto the window's own free frame without ⇧ highlights a zone and snaps, so the `free` case through the core needs ⇧.

**Fix.** Replace the second bullet of AC "Tests" with:

> the `DragLinesTests` outcomes on hand-built reports, keeping the names and literals the e2e fixtures copy. `… -> stayed: display not connected` is written literally in `a drop the guard refused stayed, for the guard's reason`, the test the new fixture names (`e2e/src/fixtures/fixtures.test.ts` checks it). Through the core: the 49 % snap-back writes `dividers moved`, a ⇧ move back onto its own free frame writes `free`, and a same-frame drop with no arrangement writes the `.error` line. The two hand-built halves that assert `nothing` (`:132-135`, `:218-221`) go;

### 6. nit: the "magnet" case is also the minimum-width clamp

**Where:**
- Ticket line 20 and AC line 40: "a divider move the magnet puts back".
- The spec bullet the AC asks for.

**Evidence.** `moveDividers` also returns the same layout, non-nil, when the clamp holds the divider where it is: `ZoneGeometry+Divider.swift:88` (`guard lowest <= highest else { return zones }`) and `:89` (`min(max(…, lowest), highest)`, at a divider already at the 10 % minimum). The notes table says so (row `:113-117`: "the magnet or the clamp"). The code change covers both cases. Only the wording names one.

**Fix.** In AC line 40 and the spec bullet, write "a divider move that left the layout as it was (the magnet or the minimum-width clamp) writes `dividers moved`".

### 7. nit: two line ranges are off by one

**Where:**
- Ticket line 18: "`WorkspaceState+Pointer.swift:86-90`".
- Ticket line 33 and discovery line 41: "`WorkspaceState+Membership.swift:119-122`".

**Evidence:**
- The guard ends at `:91` (`else { return [] }`), and the discovery's line 8 already says `:86-91`.
- `cross` is declared at `:119`, and its guard runs from `:120` to `:123`.

**Fix.** Use `:86-91` and `WorkspaceState+Membership.swift:120-123`.

### 8. nit: build traps the discovery does not name

**Where:**
- Discovery "Files that change", lines 7 and 9.
- Ticket AC "The core reports the drop" (line 37): "on every mouse-up".

**Evidence and fix.** Add one line to the discovery's Risks:

> - `handle` drops every pointer event before launch (`WorkspaceState+Handle.swift:27-31`), so the report is nil then: `DragLines.mouseUp` writes no line for a nil report, as today's re-run gives none. Reset `dropped` to nil at the top of `handle`, as `acceptedFreePlacement` is (`:26`).
> - Build the report in `track`'s `.up` case, after `follow` and before the `defer { drag = .idle }` (`Pointer.swift:39-41`) takes effect. In `handle` after `apply`, the drag is already idle.
> - `DropReport`, its `Outcome` and `Refusal` need `package` visibility, `Equatable` and an explicit `package init`, so that `KokoPlatformTests` can hand-build reports.

In the AC, write "on every mouse-up the launched core handles".

## Point 5: consumers

- **Missed:** `e2e/src/fixtures/fixtures.test.ts`, which checks a new fixture's literal in its named test (finding 5).
- **No other consumer of the drop texts:**
  - A grep over `Sources`, `Tests`, `docs`, `skills`, `e2e` (scenarios included), `README.md` and `GLOSSARY.md` finds the texts only in `DragLines.swift`, `Engine.swift`, `DragLinesTests.swift`, `EngineDispatchTests.swift`, `events.ts` and the spec line 255.
  - The zones scenarios' "snapped-back" is a scenario name, not a log read.
- **Every core test passes unchanged**, `DragTrackerTests` included, since `handle(_:)` does not change.

## Point 6: format

Correct: `# 02:` title, `**Status:** ready-for-agent` and `**Blocked by:** none` in column 0, `## Comments` last. Omitting the `E2E:` line is right, because nothing changes on the desk, and the Comments say why. README D3 explains the cross-folder order behind Issue 18.

## Point 7: size

It fits one context window.
- **Reading:** about 285 + 122 + 296 lines plus the Engine range.
- **Code:** about +90/−70 in `Sources`.
- **The largest piece** is about 19 `DropReportTests` cases, many multi-display. They can reuse the `DropTests` and `CrossingDisplaysTests` fixtures.

The split in the Comments is a sound fallback: the core half alone changes no behavior and no text. No change needed.

## Not checked

- Nothing was built or run, and the four cases were traced by reading the code.
- Issue 18 is not built, so its fields (in particular where `zones <n>` comes from) could not be checked against this design.
