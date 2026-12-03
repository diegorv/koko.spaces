# 03: An ignored or deferred observation names the reason the core's own gate decided

**Status:** ready-for-agent
**Blocked by:** none

**What to build:** The core gets one pure `package` query that says, for an observation and the state before it, whether the observation is ignored (locked, no displays, no main display), whether the displays are unsettled (changed, or a desk re-assert pending), and whether the work waits for the left button. The core's own observation rules branch on that query instead of testing the same conditions themselves. The Engine asks it of the state before the observation and gives it to `EventChangeLines.Transitions`, which writes the same lines as today from it and no longer tests the observation or the states itself. Nothing koko does changes, and no line text changes.

Source: the log architecture review ([work/evaluation.md](../work/evaluation.md), cost C2). Discovery: [work/03/discovery.md](../work/03/discovery.md); the line-to-path map and the options: [work/03/notes.md](../work/03/notes.md).
Decisions, by the owner on 2026-12-03:
- A log line does not test the core's rules again. A reason the core decided comes from a value or query that the core's own rule uses, so a change to the rule cannot leave the line stale.
- The shape is Issue 13's `Eligibility.decision` (logging-audit, 41c9dbec), which `isManaged` itself switches over, and the one `logging-audit-2026-12-02` Issue 11 asks for its switch refusals. Not a value returned beside the effects, which would widen `handle`'s contract.
- No main display keeps today's order: the displays are adopted first, then the observation stops. Returning before adoption for every ignored reason would be simpler; it is left for the owner, since it only skips the display refresh of a state that already has no main display.

## Problem and evidence

- **The transitions copy the core's gate.** `Transitions.lines` (`EventChangeLines.swift:488-522`) tests `observation.isSessionLocked`, `observation.displays.isEmpty` and `after.mainDisplay == nil` for "ignored", and `observation.isLeftMouseDown`, `!before.hasSameDisplays(as:)` and `before.isDeskReassertPending` for "deferred" (`:492-504`). Its doc says "The reasons are the core's own tests"; they are copies of the guards at `WorkspaceState+Observed.swift:58`, `:142`, `:145`, `:368`, `:375` and `WorkspaceState+Handle.swift:71`, `:74`.
- **They match today.** Every condition equals the core's at 80cca3ff, so this Issue changes no text. It removes the chance of a silent mismatch when a guard changes.
- **The core repeats its own gate.** `isSettled` is computed at `WorkspaceState+Handle.swift:71` and again at `WorkspaceState+Observed.swift:145`; the lock is tested at `:58`, `WorkspaceState+ProfileChoice.swift:12` and `WorkspaceState+Handle.swift:74`.
- **"Deferred" covers only part of an observation.** While the button is down, the core still applies `decide` (displays, eligibility, restore bursts, the saved arrangement), tab swaps, settled places, gone windows, the frontmost focus when settled, kept crossings and comebacks. It defers the desk re-assert after a display change (it becomes pending), put-backs, fills, joins, rules, seats, the bar rule, re-parks and rescue (`WorkspaceState+Observed.swift:332-375`, `WorkspaceState+Handle.swift:74`). The spec should say so.
- **One test pairs states the core cannot produce** (`EventChangeLinesTests.swift:786-790`): the state before has a main display and the state after has none.

Multiple displays: the display-change reasons (`displays unsettled`, `reassert pending`, `no main display`) are tested on built states only; the owner has not tested them by hand on two displays.

## Acceptance criteria

- [ ] **The gate, tests first:** a new KokoCore test file, written first and seen failing, checks one row per ignored reason and their order (locked, then no displays, then no main display); no main display only when neither the state nor the observation has one; displays changed, re-assert pending, both at once (`displays unsettled` wins, as `Transitions` orders them today), settled; and the button.
- [ ] **The core follows the gate:** the same tests show that `handle` changes nothing for a locked observation or one with no displays, gives no effect with no main display (in a state with no display profile; with one, the profile line can still come, `WorkspaceState+Handle.swift:72`), and joins no newcomer while the button is down.
- [ ] **One gate, read by the rules:** `observeFilling` (`WorkspaceState+Observed.swift:58`), `decide` (`:142`, `:145`), `apply` (`:368`, `:375`) and the `.observed` case of `handle` (`WorkspaceState+Handle.swift:71`, `:74`) read the query. None of those lines tests `observation.isSessionLocked`, `observation.displays.isEmpty` or `observation.isLeftMouseDown` itself, and `isSettled` is computed only in the gate. The query is asked before `decide` adopts the displays, never after (see the discovery). These stay as they are: the per-window button reads (`:204`, `:666`, `:671`), `chooseProfile`'s guard (`WorkspaceState+ProfileChoice.swift:12`), `windowsSeen` and `windowsLeftAtParkPoint` (`:776`, `:800`, whose no-main test reads the state only), and `WorkspaceState+Relaunch.swift`. Every existing `KokoCoreTests` test passes with no edit.
- [ ] **The line reads the gate:** `Transitions` takes the gate and reads no `WorkspaceState`, and its doc names the query. The existing transition tests keep their names and literals. A new test shows the line follows the gate even when the observation's own fields disagree, and that an ignored gate writes no app line.
- [ ] **Through the real core:** an Engine test writes `deferred: mouse down`, `no longer deferred`, `ignored: locked` and `handled again` for button-down, button-up, locked and unlocked observations.
- [ ] **Spec:** the observations sentence of `docs/spec/persistence-and-recovery.md` keeps its texts, says the reasons are the core's gate, and says what "deferred" covers and that the rest is applied. The new tests are in the evidence.
- [ ] `e2e/src/fixtures/events.ts` and `e2e/src/oracles/events.test.ts` are unchanged, and `bun test` in `e2e` passes (`fixtures.test.ts` checks that each named Swift test still holds its literal).

## Comments

- 2026-12-03: Filed from the log architecture review at 80cca3ff. Line numbers are at that commit. Out of scope, noted in the discovery for later: the Engine's own copy of `isSettled` for re-parks (behavior, not a log line), the guards of `windowsSeen` and `windowsLeftAtParkPoint`, and the launch line's `observation locked` suffix. `logging-audit-2026-12-02` Issue 30 (needs-triage) works in `WorkspaceState+Fill.swift` and shares only `Engine.swift`, the spec bullet and `events.ts`, so either can land first at the cost of a small rebase. No `E2E:` line: nothing changes on the desk.
