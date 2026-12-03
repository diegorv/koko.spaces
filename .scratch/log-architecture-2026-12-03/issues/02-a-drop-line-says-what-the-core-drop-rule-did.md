# 02: A drop line says which branch the core's drop rule took, as the core reports it

**Status:** ready-for-agent
**Blocked by:** none

**What to build:** On each mouse-up, the core's pointer drop rule reports the drag it dropped and the branch it took: refused for one of its guard's reasons, snapped, crossed, moved dividers, free, free but not recorded, or nothing. The Engine hands that report to `DragLines`, which writes the drop line from it. `DragLines` no longer tests the guard again, keeps copies of `owner(of:)` and `isHidden`, infers the outcome from the states before and after, or runs the reducer a second time. What koko does on a drop does not change. The line changes only where it disagrees with the core today, listed below.

**Order:** lands after `logging-audit-2026-12-02` Issue 18, which adds `highlight <zone|none> zones <n>` to every drop line and the layouts before and after to `dividers moved`. The run re-checks every range below against Issue 18's code and keeps its fields, which stay read from the states (they are facts, not decisions).

Source: the log architecture review ([work/evaluation.md](../work/evaluation.md), cost C2). Discovery: [work/02/discovery.md](../work/02/discovery.md); the outcome-to-branch map and the options: [work/02/notes.md](../work/02/notes.md).
Decisions, by the owner on 2026-12-03:
- A log line does not test the core's rules again. A reason or outcome the core decided comes from a value or query that the core's own rule uses, so a change to the rule cannot leave the line stale.
- The four text corrections and the new reason below are approved.
- The report travels through `handle`'s inout overload, beside `acceptedFreePlacement` (`WorkspaceState+Handle.swift:23-25`). `handle(_:) -> [Effect]`, every effect and every state change stay the same. Not a field of `WorkspaceState` (D6 of the logging audit dropped that), and not a pure `dropDecision()` query, which would need `moveDividers` split into geometry and application and would keep the second reducer run.

## Problem and evidence

- **The line copies the rule.** `DragLines.drop` tests the core's guard again, "in its order" (`DragLines.swift:65-72`, against `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:86-90`), with its own copy of `owner(of:)` (`DragLines.swift:111-114`, against `WorkspaceState+Membership.swift:144-146`) and of `isHidden`. Every other outcome is inferred from the states before and after (`DragLines.swift:74-108`). `mouseUp` handles `.dragged` again on a copy of the state (`:36-37`), because the core's `.up` runs `follow`, then `drop`, then sets the drag to idle, so neither state the Engine holds has the drag that was dropped.
- **Where the line is wrong today** (lines at 80cca3ff, read from the code, not run):
  - **The magnet puts a divider back.** A resize dropped near a divider (49 % of a half split) takes the divider branch: the core restores the window to its zone (`WorkspaceState+Pointer.swift:113-117`; tested at `ZoneResizeTests.swift:208-222`). The line writes `dividers moved` only when the layout changed (`DragLines.swift:89-92`), so it writes `nothing`. Checked against the code by the session that filed this Issue.
  - **The window's display is not connected** (`WorkspaceState+Pointer.swift:88`, the `own` clause of the guard): the core refuses; the line has no such reason and writes `nothing`, or a false `snapped zone` when the window is already in the highlighted zone.
  - **A free drop back onto its own free frame** (`:125-132`): the core records `.free`; the line writes `nothing`.
  - **A free drop into a workspace with no arrangement for the configuration, at the same frame** (`:126`): the line writes `nothing` instead of the `.error` "free placement not recorded" line.

Lines (category `events`; texts after Issue 18 keep its fields):

```
<n> drop window <k> <move|resize> shift <y|n> -> stayed: display not connected
```

That is the only new text. The four cases above move to existing texts: `dividers moved`, `stayed: display not connected`, `free` and the `.error` line.

Multiple displays: the cross outcomes and the display-not-connected refusal are multi-display behaviors. They are tested on built states only; the owner has not tested them by hand on two displays. A `cross` that its own guard refuses (`WorkspaceState+Membership.swift:119-122`, a display showing no workspace, so invariant 1 is already broken) still reports `crossed`; that is left as is.

## Acceptance criteria

- [ ] **The core reports the drop:** `handle`'s inout overload hands out the report on every mouse-up: the drag as the up's follow left it, and the branch the drop rule took (none without a move or resize under way). `handle(_:)`, the effects and the state are unchanged.
- [ ] **Every return names its outcome:** every return of the core's drop rule names its outcome, and the guard gives one refusal per clause in its current order, the window's display not being connected among them.
- [ ] **The line reads the report:** `DragLines` writes the outcome and reason from the report with an exhaustive switch (SW-40). It no longer tests the guard, infers outcomes, keeps copies of `owner(of:)` or `placement`, or handles `.dragged` again.
- [ ] **The four corrections:** a divider move the magnet puts back writes `dividers moved`; a free drop that changed nothing writes `free`; a free drop into a workspace with no arrangement writes the `.error` line even at the same frame; a drop refused because the window's display is not connected writes `stayed: display not connected`. Every other drop line keeps its text, Issue 18's fields included.
- [ ] **Tests, written first and seen failing:**
  - a KokoCore test per branch, through `handle`, that checks the outcome together with the state, the effects and the invariants (SW-23);
  - the `DragLinesTests` outcomes on hand-built reports, keeping the names and literals the e2e fixtures copy, plus the four corrected cases through the core; the two hand-built test halves that assert `nothing` for a state the core never produces from their grab go;
  - the `EngineDispatchTests` drag tests pass unchanged;
  - `DropTests`, `ZoneResizeTests`, `CrossingDisplaysTests` and `RandomSequenceTests` pass unchanged.
- [ ] **Fixture and spec:** `e2e/src/fixtures/events.ts` gets the new reason, parsed as `other` by `e2e/src/oracles/events.test.ts`. The drop bullet of `docs/spec/persistence-and-recovery.md` says the outcome is the branch the core's drop rule reports, names the new reason and the three cases that changed, and no longer says the guard is read from the state before.

## Comments

- 2026-12-03: Filed from the log architecture review at 80cca3ff. Line numbers are at that commit. The discovery suggests a split if the run's context runs short: first the core reports the drop (core tests only), then `DragLines`, the Engine, the fixture and the spec use it. No `E2E:` line: nothing changes on the desk.
