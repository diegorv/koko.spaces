# Ticket 02 notes: a drop line's outcome and reason come from the core's drop rule

Read at 80cca3ff. Issue 18 (todo, `.scratch/logging-audit-2026-12-02/issues/18-…`) lands first. It adds `highlight <zone|none> zones <n>` to every drop line and the layouts before and after to `dividers moved`, all read from the states (D6 dropped). Those fields are facts, not decisions, so they stay read from the states. Only where they come from moves (see Risks in `work/02/discovery.md`).

## The second reducer run (`DragLines.swift:36-37`)

`mouseUp` copies the state before and handles `.dragged(location, frame)` on the copy. That copy is the `before` it passes to `drop`.

The copy exists because the core's `.up` runs `follow` first and only then `drop` (`WorkspaceState+Pointer.swift:38-41`), and it sets the drag to idle afterwards (:40). So the drag that the rule dropped is in neither of the Engine's states: `before` is the drag before the follow, and `after` is idle.

The re-run reproduces `follow`, and gives the line two things:
- an armed drag that becomes a move or a resize on the up itself (the armed line);
- the highlight at the up's location (the `snapped` test, `DragLinesTests.swift:226-237`).

It runs the core's own code, so it copies no rule. It is still a second reducer run on every mouse-up. The pick below removes it, because the core hands out the drag it dropped (`report.drag`).

## Outcome-to-branch map (core `WorkspaceState+Pointer.swift`, line `DragLines.swift`)

| Core branch | What the rule does | Line today | Same? |
|---|---|---|---|
| :82-83 idle or armed | returns `[]` | no line (:54) | yes |
| :86 show all | `[]` | `stayed: show all` (:67) | yes |
| :87 untracked or not shown | `[]` | `stayed: not shown` (:68-69) | yes |
| :88 `own`: the window's display is not connected | `[]` | no reason. It falls through to `nothing`, or to `snapped zone <z>` when the window is already placed in the highlighted zone (:79-83) | **no** |
| :89 no owner | `[]` | `stayed: no owner` (:71), through a copy of `owner(of:)` (:111-114 vs `WorkspaceState+Membership.swift:144-146`) | yes, by copy |
| :89 hidden workspace | `[]` | `stayed: hidden workspace` (:72), through a copy of `isHidden` (`WorkspaceState+DisplayAssignment.swift:104-106`) | yes, by copy |
| :90 no member | unreachable once :89 passes (`owner` is defined by that member) | none | n/a |
| :95-105 snap (crosses first when :98) | placement `.zone`, restore | `snapped zone <z> display <d>` (:79-83), inferred: placement after `.zone(z, d)` and (`z` == highlight, or placement changed) | yes in practice. The "placement changed" arm matches no branch |
| :101 no owner after the cross | `[]` | `nothing` | unreachable: `cross` keeps membership |
| :107 move, centre not on the cursor's display | `[]` | `nothing` (:108) | yes |
| :108-111 cross by the cursor | `cross`, accepted free placement, restore if moved below the bar | `crossed display <d> ws <id>` (:84-88), inferred from the display or owner changing | yes, except when `cross` refuses (`Membership.swift:119-122`, a display showing no workspace). Then the line says `nothing` while a restore may still go out |
| :113-117 resize without ⇧, `moveDividers` non-nil | new layout, restores | `dividers moved` (:89-93), only if `zoneLayout` changed | **no**. `movingDivider` can return the same rects (the magnet or the clamp, `ZoneGeometry+Divider.swift:84-89`). The rule still restores the window to its zone (tested: `ZoneResizeTests.swift:208-222`, "a middle edge dropped at 49 percent snaps back…"), and the line says `nothing` |
| :119 centre on no display | `[]` | `nothing` | yes |
| :120-123 cross by the centre | as the cross by the cursor | `crossed …` | yes, with the same caveat for a refused cross |
| :125-132 free, arrangement exists | records `.free`, sets the shown frame, restore if moved below the bar | `free` (:95-100), only when the placement or the shown frame changed | **no**. A drop back onto its own free frame says `nothing` |
| :126 free, no arrangement for the configuration (optional chain) | sets the frame, does not record the placement | `.error … free placement not recorded …` (:101-107), only when the shown frame changed | **no**. At the same frame it says `nothing` |

Lines whose condition is not a branch:
- All of them except `stayed:`. Each one infers the outcome from the states before and after (and the highlight, for `snapped`).
- `nothing` is the catch-all. Today it also stands for:
  - the own-display refusal;
  - the magnet snap-back;
  - the free drop that changed nothing;
  - the not-recorded drop at the same frame;
  - the cross that `cross` refused;
  - the unreachable :101.

How reachable each is:
- The magnet snap-back is ordinary and tested.
- The no-op free needs a drag that ends exactly at its start frame.
- The own-display refusal needs invariant 8 broken, and the refused cross needs invariant 1 broken. The Engine's invariant check writes a fault for either.

## Options

| Option | Size | Risk to drop behavior | ADR-0002 (`handle` returns effects) | How tests prove no drift | Fits the owner's rule? |
|---|---|---|---|---|---|
| **A. The rule returns its branch as a value.** `DropReport { drag, outcome }`, handed out through `handle`'s inout overload next to `acceptedFreePlacement` | Core about +40 lines: the type about 35, the Pointer guard split and the outcomes, Handle about 5. Engine about 5. `DragLines` about −60 / +30 | Low. The returns stay where they are; the compound guard becomes five guards in the same order | `handle(_:) -> [Effect]` is unchanged. The inout overload already exists for this same rule (`Handle.swift:23-25`). No field in `WorkspaceState`, unlike D6/`DecisionNotes` | `drop` must give an outcome at every return, which the compiler enforces. `DragLines` switches exhaustively (SW-40), so a new case breaks its build. A core test per branch pins the outcome together with the state and the effects | Yes. Also removes the second run |
| **B. A pure `package` query for the guard only** (`dropRefusal()`, which the rule's guard calls) | About 20 lines | Very low | No change | Per-refusal core tests | Partly. Fixes `stayed:` and the own-display gap. The outcome inference stays, with three divergences (the magnet, the no-op free, the no-op not-recorded). The second run stays |
| **C. Split the rule into a decision and its application.** `dropDecision()` is a pure `package` query that the rule switches over. `moveDividers` is split into its geometry (the new layout, nil when no edge moved) and its application | About 60-90 lines moved in the core | Medium. The snap, cross and divider code is reorganised and the geometry moves | No change to `handle`. Same pattern as `Eligibility.decision` and Issue 11's switch query | The rule switches exhaustively over the query, and the line calls the same query | Yes. But the line must evaluate the query on the state after the follow, so the second run stays (or `follow` becomes `package`). A cross refused inside `cross` is still outside the decision |
| **D. Make `owner(of:)` and `isHidden` `package` and delete the copies** | About 4 lines changed, 4 deleted | None | No change | The existing ones | No. The line still re-tests the guard in its order, misses the own-display guard and infers every outcome. This was the review's "cheap part" of O4, from before the owner's rule |

**Pick: A.**
- It is the smallest change that gives every outcome and reason from the rule itself. The compiler holds that together: an outcome at every return, and an exhaustive switch in the line.
- It reports what the rule did, not a prediction worked out a second time on a copy, and that removes the second run.
- It follows a channel this very rule already uses (`acceptedFreePlacement`), so the reducer's contract does not widen in kind.
- C fits the project's query pattern better, but it costs a restructure of `moveDividers` and keeps the re-run. B and D leave the line inferring outcomes.

## Proposed ticket title

A drop line says which branch the core's drop rule took, as the core reports it

## Behavior to build

With each mouse-up, the core's pointer drop rule reports the drag it dropped and the branch it took. The branch is one of: refused for a guard's reason, snapped, crossed, moved dividers, free, free but not recorded, or nothing. The Engine passes that report to `DragLines`, which writes the drop line from it. `DragLines` no longer re-tests the guard, keeps copies of `owner(of:)` and `isHidden`, infers the outcome from the states, or runs the reducer again. What koko does on a drop does not change. The line changes only where it disagreed with the core, as listed under "Texts, spec and fixtures" below.

## Acceptance criteria

- [ ] `handle`'s inout overload hands out a `DropReport` on every mouse-up: the drag as the up's follow left it, and the branch the drop rule took (nil without a move or resize). `handle(_:)`, the effects and the state are unchanged.
- [ ] Every return of the core's `drop` names its outcome, and the guard gives one refusal per clause, in its current order, including the window's display not being connected (`WorkspaceState+Pointer.swift:88`).
- [ ] `DragLines` writes the outcome and reason from the report, with an exhaustive switch.
  - [ ] It no longer re-tests the guard (`DragLines.swift:65-72`).
  - [ ] It no longer infers outcomes (`:74-108`).
  - [ ] Its copies of `owner(of:)` and `placement` (`:111-121`) are gone.
  - [ ] It no longer re-handles `.dragged` (`:36-37`).
- [ ] A divider move that the magnet puts back writes `dividers moved`.
- [ ] A free drop that changed nothing writes `free`.
- [ ] A free drop into a workspace with no arrangement writes the `.error` line even at the same frame.
- [ ] A drop refused because the window's own display is not connected writes `stayed: display not connected`.
- [ ] Every other line's text is unchanged, with Issue 18's fields kept.
- [ ] Tests, written first and seen failing:
  - [ ] a KokoCore test per branch, through `handle`, that checks the outcome together with the state, the effects and the invariants;
  - [ ] the `DragLinesTests` outcomes on hand-built reports, and the cases that change through the core;
  - [ ] the `EngineDispatchTests` drag tests, which stay green without changes;
  - [ ] the e2e fixture, which parses as `other`.
- [ ] `DropTests`, `ZoneResizeTests`, `CrossingDisplaysTests` and `RandomSequenceTests` pass without changes.

## Texts, spec and fixtures

- **New text:** `stayed: display not connected`, for the real guard clause at `Pointer.swift:88`. It is the only new string.
- **Same strings, cases that move to them.** Each move follows a real branch of the core:
  - `nothing` → `dividers moved` (:113-117);
  - `nothing` → `free` (:125-132);
  - `nothing` → the `.error` not-recorded line (:126);
  - `nothing` or a false `snapped` → `stayed: display not connected` (:88).
- **Spec:** `docs/spec/persistence-and-recovery.md:255`.
  - "the outcome the first that holds" becomes the branch the core's drop rule reports.
  - The new reason is added.
  - "the drop rule's guard read from the state before" goes.
  - The three moved cases are named.
- **e2e:**
  - `e2e/src/fixtures/events.ts:198-213` gets `stayedDisplayNotConnected`. `events.test.ts:131-132` already runs every `dragged` fixture through the parser.
  - The other drag fixtures keep their texts, which are Issue 18's texts once it has landed.
- **`DragLinesTests`:**
  - The two hand-built halves at `:132-135` and `:218-221` go. They assert `nothing` for a state that the core never produces from their grab; for those grabs the core gives `free` and the error line.
  - Every test that a fixture names keeps its name and its literal.

## Size

One fresh context window. The diff is about +90 / −70 in `Sources/` and +200 / −80 in `Tests/`, plus 2 lines of fixture and 1 spec bullet.

The files to read are small: `WorkspaceState+Pointer.swift` (285 lines), `DragLines.swift` (122), `DragLinesTests.swift` (296), the `handle` overload, and Engine `:455-645`. If the window runs short, split it in two:
1. The core reports the drop, with core tests only.
2. `DragLines`, the Engine, the fixture and the spec use it.

Not checked: nothing was built or run. The 49 % case and the no-op free were traced by reading the code, not by running `DragLines` on them.
