# Ticket 02 notes: a drop line's outcome and reason come from the core's drop rule

Lines at b1b32487. `logging-audit-2026-12-02` Issue 18 has landed there: it put `highlight <zone|none> zones <n>` on every drop line and the layouts before and after on `dividers moved`. Those fields are facts, so they stay read from the drag and the states; only where the highlight and the cursor come from moves (see Risks in `work/02/discovery.md`).

## The second reducer run (`DragLines.swift:37-38`)

`mouseUp` copies the state before and handles `.dragged(location, frame)` on the copy. That copy is the `before` it passes to `drop`.

The copy exists because the core's `.up` runs `follow` first and only then `drop` (`WorkspaceState+Pointer.swift:38-41`), and it sets the drag to idle afterwards (`:40`). So the drag that the rule dropped is in neither of the Engine's states: `before` is the drag before the follow, and `after` is idle.

The re-run reproduces `follow`, and gives the line three things:
- an armed drag that becomes a move or a resize on the up itself (the armed line);
- the highlight at the up's location (the test `DragLinesTests.swift:238-250`);
- the cursor at the up, which Issue 18's zone count looks under (`DragLines.swift:65`).

It runs the core's own code, so it copies no rule. It is still a second reducer run on every mouse-up. The pick below removes it, because the core hands out the drag it dropped (`report.drag`).

## Outcome-to-branch map (core `WorkspaceState+Pointer.swift`, line `DragLines.swift`)

| Core branch | What the rule does | Line today | Same? |
|---|---|---|---|
| :82-83 idle or armed | returns `[]` | no line (:58) | yes |
| :86 show all | `[]` | `stayed: show all` (:77) | yes |
| :87 untracked or not shown | `[]` | `stayed: not shown` (:78-80) | yes |
| :88 `own`: the window's display is not connected | `[]` | no reason. It writes `stayed: no owner` or `stayed: hidden workspace` when one of those also holds, a false `snapped zone <z>` when the window is already placed in the highlighted zone (:89-93), and `nothing` otherwise | **no** |
| :89 no owner | `[]` | `stayed: no owner` (:81), through a copy of `owner(of:)` (:133-136 vs `WorkspaceState+Membership.swift:143-146`) | yes, by copy |
| :89 hidden workspace | `[]` | `stayed: hidden workspace` (:82), through an inline copy of `isHidden` (`WorkspaceState+DisplayAssignment.swift:104-106`) | yes, by copy |
| :90 no member | unreachable once :89 passes (`owner` is defined by that member) | none | n/a |
| :95-105 snap (crosses first when :98) | placement `.zone`, restore | `snapped zone <z> display <d>` (:89-93), inferred: placement after `.zone(z, d)` and (`z` == highlight, or placement changed) | yes in practice. The "placement changed" arm matches no branch |
| :101 no owner after the cross | `[]` | `nothing` | unreachable: `cross` keeps membership |
| :107 move, centre not on the cursor's display | `[]` | `nothing` (:118) | yes |
| :108-111 cross by the cursor | `cross`, accepted free placement, restore if moved below the bar | `crossed display <d> ws <id>` (:94-98), inferred from the display or owner changing | yes, except when `cross` refuses (`Membership.swift:120-123`, a display showing no workspace). Then the line says `nothing` while a restore may still go out |
| :113-117 resize without ⇧, `moveDividers` non-nil | new layout, restores | `dividers moved layout <before> -> <after>` (:99-103), only if `zoneLayout` changed | **no**. `movingDivider` can return the same rects (the magnet or the minimum-width clamp, `ZoneGeometry+Divider.swift:88-89`). The rule still restores the window to its zone (tested: `ZoneResizeTests.swift:208-222`, "a middle edge dropped at 49 percent snaps back…"), and the line says `nothing`. Owner's answer (D2a, 2026-12-03): the line writes the new text `dividers kept layout <layout>`, the builder choosing it when the two layouts are equal |
| :119 centre on no display | `[]` | `nothing` | yes |
| :120-123 cross by the centre | as the cross by the cursor | `crossed …` | yes, with the same caveat for a refused cross |
| :125-132 free, arrangement exists | records `.free`, sets the shown frame, restore if moved below the bar | `free` (:104-110), only when the placement or the shown frame changed | **no**. A drop back onto its own free frame says `nothing` |
| :126 free, no arrangement for the configuration (optional chain) | sets the frame, does not record the placement | `.error … free placement not recorded …; highlight … zones …` (:111-117), only when the shown frame changed | **no**. At the same frame it says `nothing` |

Lines whose condition is not a branch:
- All of them except `stayed:`. Each one infers the outcome from the states before and after (and the highlight, for `snapped`).
- `nothing` is the catch-all. Today it also stands for:
  - the own-display refusal;
  - the magnet or clamp snap-back (it will write `dividers kept layout <layout>`, README D2a);
  - the free drop that changed nothing;
  - the not-recorded drop at the same frame;
  - the cross that `cross` refused;
  - the unreachable :101.

How reachable each is (all four "no" rows and the refused cross were run on 2026-12-03 at 0adecdf6; the outputs are in the Issue):
- The magnet snap-back is ordinary and tested. It is the only one of the four on an ordinary user path.
- The no-op free needs a drag that ends exactly at its recorded free frame, with no observation recording another frame during the drag.
- The own-display refusal needs invariant 8 broken (the built state breaks 4 too).
- The not-recorded drop at the same frame needs invariant 3 broken: a member of a workspace with no arrangement has no placement.
- The refused cross needs invariant 1 broken. The rule still sets `acceptedFreePlacement` and can return a restore there.
- The Engine skips the invariant check after a pointer event (`Engine.swift:605-606`), so the fault line for a broken invariant is written at the event that broke it, never at the drop.

## Options

| Option | Size | Risk to drop behavior | ADR-0002 (`handle` returns effects) | How tests prove no drift | Fits the owner's rule? |
|---|---|---|---|---|---|
| **A. The rule returns its branch as a value.** `DropReport { drag, outcome }`, handed out through `handle`'s inout overload next to `acceptedFreePlacement` | Core about +40 lines: the type about 35, the Pointer guard split and the outcomes, Handle about 5. Engine about 5. `DragLines` about −60 / +30 | Low. The returns stay where they are; the compound guard becomes five guards in the same order | `handle(_:) -> [Effect]` is unchanged. The inout overload already exists for this same rule (`Handle.swift:23-25`), but there it carries a behavior output; the report is the first log-only value it carries. No field in `WorkspaceState`, unlike D6/`DecisionNotes` | `drop` must give an outcome at every return, which the compiler enforces. `DragLines` switches exhaustively (SW-40), so a new case breaks its build. A core test per branch pins the outcome together with the state and the effects | Yes (D1's second mechanism). Also removes the second run |
| **B. A pure `package` query for the guard only** (`dropRefusal()`, which the rule's guard calls) | About 20 lines | Very low | No change | Per-refusal core tests | Partly. Fixes `stayed:` and the own-display gap. The outcome inference stays, with three divergences (the magnet, the no-op free, the no-op not-recorded). The second run stays |
| **C. Split the rule into a decision and its application.** `dropDecision()` is a pure `package` query that the rule switches over. `moveDividers` is split into its geometry (the new layout, nil when no edge moved) and its application | About 60-90 lines moved in the core | Medium. The snap, cross and divider code is reorganised and the geometry moves | No change to `handle`. Same pattern as `Eligibility.decision` and Issue 11's switch query | The rule switches exhaustively over the query, and the line calls the same query | Yes. The line must ask the query of the state after the follow. That needs no second run: `follow` only assigns `drag` and `highlight` is pure (`Pointer.swift:228-284`), so a pure `package` helper that `follow` itself calls can give the followed drag. A cross refused inside `cross` is still outside the decision |
| **D. Make `owner(of:)` and `isHidden` `package` and delete the copies** | About 4 lines changed, 4 deleted | None | No change | The existing ones | No. The line still re-tests the guard in its order, misses the own-display guard and infers every outcome. This was the review's "cheap part" of O4, from before the owner's rule |

**Pick: A.** Taken by the filing session; confirmed by the 2026-12-03 audit (three independent reviews agreed); owner to confirm (README D5).
- It is the smallest change that gives every outcome and reason from the rule itself. The compiler holds that together: an outcome at every return, and an exhaustive switch in the line.
- It reports what the rule did, not a prediction worked out a second time on a copy, and that removes the second run.
- It uses the inout overload that this rule already has for `acceptedFreePlacement`, a behavior output. `DropReport` is the first log-only value it carries; README D1 caps the out-values (a third folds them into one struct).
- C fits the project's query pattern better, and its second run is avoidable. What rules it out is splitting `moveDividers` and reorganising the snap and cross code, which risks drop behavior. B and D leave the line inferring outcomes.
- The design review proposed folding `acceptedFreePlacement` into the report, so `handle` keeps one out-value. Not taken: it moves the behavior path at `Engine.swift:468` for a log change (added by the 2026-12-03 audit).

## The draft ticket

The draft ticket that stood here (title, behavior, criteria, texts, size) was superseded by `issues/02` after the ticket review and again after the 2026-12-03 audit. The Issue is the contract. The draft is in git at 0adecdf6.

## Size

One fresh context window, tight. The diff is about +90 / −70 in `Sources/` and +200 / −80 in `Tests/`, before the characterization tests, plus one fixture, the spec bullets and one ADR bullet. `logging-audit-2026-12-02` Issue 11 came out about three times its review's estimate, so treat this as a floor.

The files to read at b1b32487: `WorkspaceState+Pointer.swift` (285 lines), `DragLines.swift` (144), `DragLinesTests.swift` (315), the `handle` overload, and `Engine.swift:452-660`. The tests that must pass unchanged are long (`CrossingDisplaysTests` 1445, `ZoneResizeTests` 485, `DropTests` 439); read them by test name. If the window runs short, stop after the core half (see the Issue's Comments).

Not checked: nothing was built for this plan. The four cases and the refused cross were run with throwaway tests at 0adecdf6 (outputs in the Issue); the clamp variant and the hidden-workspace variant of the display-not-connected case were not run.
