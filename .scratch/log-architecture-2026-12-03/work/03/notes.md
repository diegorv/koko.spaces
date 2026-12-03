# Ticket 03 notes: why an observation was ignored or deferred comes from the core

**Superseded:** the ticket (`issues/03-*.md`) and `discovery.md` carry the applied ticket review and the 2026-12-03 audit. Where this file's "Behavior to build", "Acceptance criteria", "What changes" or "Size" differ, they win.

Written against main at 80cca3ff by reading the code only. Lines re-taken at b1b32487: `logging-audit-2026-12-02` Issues 11 and 18 changed none of the core lines cited here, nor `EventChangeLines.swift` (11 edited `WorkspaceState+Handle.swift` from `:95` on, which moved `firstLaunch` by one line); the `Engine.swift` lines moved by about seven. Nothing was built or run.

## Where the lines come from today

The Engine keeps one `EventChangeLines.Transitions` (`Engine.swift:187`). It calls it after every `observed` event on a launched desk (`Engine.swift:654-655`, the guard is `state.isLaunched`), with the observation, the state before (`:463`) and the state after. `Transitions.lines` (`EventChangeLines.swift:488-522`) computes its own reasons:

- ignored: `observation.isSessionLocked`, then `observation.displays.isEmpty`, then `after.mainDisplay == nil` (`:492-495`);
- deferred, only when not ignored: `observation.isLeftMouseDown`, then `!before.hasSameDisplays(as:)`, then `before.isDeskReassertPending` (`:501-504`);
- apps, only when not ignored: each `app.answer` (`:510-519`).

Its doc says "The reasons are the core's own tests (`WorkspaceState.observeFilling`, `handle`)" (`:485-486`). They are copies of those tests, not the tests themselves.

## Line-to-path map

| Line (each prefixed `<n> `) | Condition in `Transitions` | Core path | Match? |
|---|---|---|---|
| `observation ignored: locked` | `observation.isSessionLocked` | `observeFilling` returns `([], [])` (`Observed.swift:58`). `chooseProfile` is skipped (`ProfileChoice.swift:12`), and so is rescue (`Handle.swift:74`). | Same condition. Nothing is applied. |
| `observation ignored: no displays` | `observation.displays.isEmpty` | `Observed.swift:58`, `ProfileChoice.swift:12`. `rescue` returns nothing (`Relaunch.swift:219`). | Same condition. Nothing is applied. |
| `observation ignored: no main display` | `after.mainDisplay == nil` | `decide` returns nil after adoption (`Observed.swift:142`). | The condition is equivalent today: `adoptDisplays` refuses displays with no main (`DisplayChange.swift:50-52`), and nothing after `:142` changes `displays`. The line reads the value the guard itself reads (the 2026-12-03 audit: no copy, so the ticket keeps it out of the query). The observation is partly applied: `chooseProfile` ran first (`Handle.swift:72`, it can change the profile), and on the same-configuration path `displays` took the observed ones (`Observed.swift:137`). This is reachable only from a state that already has no main display. |
| `observation handled again` | the ignored reason went back to nil | — | Log bookkeeping. |
| `observation deferred: mouse down` | `observation.isLeftMouseDown` | `apply` returns at `Observed.swift:375`, before put-backs, fills, joins, rules, seats, the bar rule and re-parks (`:376-439`). Rescue is skipped (`Handle.swift:74`). Frame follows and size misfits are skipped (`:666`, `:671`). On a display change the re-assert becomes pending (`:368`). | Same condition. Only the second half of the observation is deferred. Still applied: `decide` (displays, eligibility, restore bursts `:264`, the saved arrangement and its HUD line `:272`, `:65`), tab swaps (`:332-342`), `settlePlaces` (`:344`), gone windows leaving their places (`:345-347`), the frontmost focus when settled (`:348-351`), kept crossings (`:353-360`), and comebacks with their moves and focus (`:364`, `:375`). The review's suspicion is confirmed as a scope issue. The reason is right. |
| `observation deferred: displays unsettled` | `!before.hasSameDisplays(as:)` | `isSettled` is false (`Observed.swift:145`, `Handle.swift:71`). That skips park-point records, escapes, frame follows, misfits and crossings (`:644-647`, `:665`, `:670`, `:691`), the frontmost focus (`:348`), rules and seats away (`:398`, `:406`), the bar rule (`:421`) and rescue (`Handle.swift:74`). | Same condition. With the button up, this same observation runs the desk re-assert (`:369`) and lets newcomers fill and join, but the line still says "deferred". |
| `observation deferred: reassert pending` | `before.isDeskReassertPending` | Same `isSettled` false as above. | Same condition. With the button up, this is the observation that runs the re-assert, and the same event writes `desk reassert done` (`EventChangeLines.swift:57-58`). |
| `observation no longer deferred` | the deferral went back to nil | — | Log bookkeeping. |
| `app pid <p> not answering` / `answering again` (bundle id private) | `app.answer` is `.answered` or not | `decide` skips a silent app's candidates (`:160-163`, `:190-191`). A silent app's windows are never read as destroyed (`:166-167` needs an answer), but they are still gone when CoreGraphics no longer lists them or their process is not running (`:165`). | A fact read from the observation. Its only link to a rule is that it is written only on an observation that was not ignored. |

### Mismatches

- No condition differs from the core's today. When several hold, the order (locked > no displays > no main, then mouse down > unsettled > reassert pending) is a choice of the log, and it is consistent with the core.
- Scope: "deferred" summarizes partial paths. Mouse down defers only the work after `Observed.swift:375`. "displays unsettled" and "reassert pending" are written for the button-up observation that runs the re-assert. "ignored: no main display" can still choose a profile. None of these needs a new text. The spec sentence should say what "deferred" covers.
- Test: `EventChangeLinesTests.swift:786-790` builds a before/after pair the core cannot produce. Before has a main display, and after has none for an observation with no main display; the real core would keep the main display and write "deferred: displays unsettled".
- Core paths with no line: an unlaunched state (by design, `Engine.swift:654`); the per-window button reads (`:204`, `:666`, `:671`, covered by "mouse down"); `chooseProfile` under "ignored: no main display". There is no other whole-observation branch.
- The core repeats its own gate. `isSettled` is computed both at `Handle.swift:71` and at `Observed.swift:145`. The lock is tested at `:58`, `ProfileChoice.swift:12` and `Handle.swift:74`. The ignore guards are copied again at `Observed.swift:776` and `:800` (`windowsSeen`, `windowsLeftAtParkPoint`, with `mainDisplay != nil` on the state before; that differs from the core's no-main rule when only the observation has a main display). The Engine copies `isSettled` for re-parks (`Engine.swift:567`, which is behavior, not a log line; the audit brings it into the ticket, README D6).
- Adjacent, out of scope: the launch line's suffix ` observation locked` / ` observation no displays` (`EventChangeLines.swift:117-120`) is another copy. Its doc (`:89-90`) says "An observation the core ignores", but `firstLaunch` never tests the lock (`Handle.swift:286-319`). The audit keeps the suffix as a fact of the launch observation and has the ticket correct the doc.

## Decisions of the core vs facts

- Decisions (ignore, defer): locked, no displays and no main display ignore the observation; mouse down, displays changed and reassert pending defer part of it. Each one is a guard of `observeFilling`, `decide`, `apply` or `handle`. These must come from the core.
- Facts: an app answered or did not (`AppAnswer`), and the observation's raw flags. The app lines stay facts. They depend on the gate only through "written when not ignored", which reads `gate.ignored` after the change.

## Issue 30 overlap

There is little overlap. Issue 30 adds reason queries to `fillPlaces` and `moveIntoReturnedPlaces` (`WorkspaceState+Fill.swift:113`, `:242`), which run only after the button guard (`Observed.swift:375`) on an observation that was not ignored. Neither Issue depends on the other. They share `Engine.swift` `logChanges`, the spec bullet at `:251` and `events.ts`, so either can be built first, at the cost of a small rebase. Issue 30 could reuse the query if it ever wants "deferred" as a reason, but it does not need it. Its preferred form asks its queries of the state after the event, and its fallback is a `DecisionNotes` field; README D1 closes the fallback and asks for the state the rule asked, and the audit left a comment there for its triage. Issue 11 (landed at f069ca3b) built this ticket's shape for its switch refusals: `switchTarget(of:)` (`WorkspaceState+SwitchCheck.swift:49`), read from the checks `handle` and the switch rules run (`switchRoute(of:)`, `:85`).

## Options

| Option | Size | Risk to observation behavior | ADR-0002 | How tests prove no drift |
|---|---|---|---|---|
| **1. Pure `package` query `observationGate(for:)`, which the rule itself switches over** (pick) | New `ObservationGate` type, about 30 lines with docs. Query, about 15 lines. Seven branch points rewritten (`Observed.swift:58`, `:142`, `:145`, `:368`, `:375`, `Handle.swift:71`, `:74`). `Transitions` loses about 12 lines. One Engine line. | Medium-low. It edits the hot path, but each edit gives the same value as before (the no-main equivalence and the rescue guard are argued in the discovery). The core suite must pass with no test edited. | No change: `handle` is untouched, and a new read-only `package` query sits beside `hasSameDisplays`, `isResumable` and `Eligibility.decision`. | Core tests: one gate row per reason, and `handle` doing what the gate says. `Transitions` tests feed gate values that contradict the observation's own fields, so the line can only come from the gate. The builder no longer receives the states. |
| 2. A value returned beside the effects (an `inout` like `acceptedFreePlacement`, set where each branch returns) | About the same core lines, plus plumbing through `apply(_:acceptedFreePlacement:)`, `handle` and `Engine.swift:467` | Low: only an extra value is returned, and no guard changes. | Widens `handle` with a second out channel. It is halfway to `DecisionNotes`, a reason channel beside the reducer, which D6 rejected as a state field. | The value is set at the branch, so it cannot drift there. A branch that forgets to set it is silent. Tests must run the whole reducer to see it. |
| 3. Only fix the mismatches: fix the doc and the spec wording, and add an Engine test through the real core | About 20 lines plus one test | None | None | Weak. The line still copies the rule, and only a test that happens to hit a changed path catches drift. It does not meet the owner's rule. |
| 4. The query exists, but only the Engine uses it, with a core test of equivalence | Option 1 without the seven branch edits | None | None | The copy moves into the core, but it is still a copy. A rule change passes until the equivalence table misses it. |

Pick: **option 1**. It is the shape the owner liked in Issue 13 (`isManaged` switches over `decision`), and the shape Issue 11 already uses. The core's guard and the line read one value, so a change to the rule changes both. It also removes the core's own duplicate `isSettled` (`Handle.swift:71` and `Observed.swift:145`). Option 2 binds just as tightly. All the query's inputs are known before the event (the state before, which the Engine already holds at `Engine.swift:463`, and the observation). The only exception is no main display, which the query got as `observation main ?? state main`.

Audit note (2026-12-03): two choices above changed. Under README D1 a query is picked because every input is known before the event; the reason given for option 2 in the table (widening `handle`) is not the rule, since Issue 02 hands out its drop report through `handle`'s inout overload because that decision exists only while the rule runs. And `no main display` left the query: the formula above predicts adoption, a copy of the rule in the core, while the state after holds the value `decide`'s guard reads (`:142`). The branch points are six (`Observed.swift:58`, `:145`, `:368`, `:375`; `Handle.swift:71`, `:74`); `:142` is not edited.

## Proposed ticket title

An ignored or deferred observation names the reason the core's own gate decided

## Behavior to build

The core gets one pure query, `WorkspaceState.observationGate(for:)`. It says whether an observation is ignored (locked, no displays, no main display), whether the displays are unsettled (changed, or a re-assert pending), and whether the work waits for the left button. `observeFilling`, `decide`, `apply` and `handle` branch on it. The Engine asks it of the state before the observation and gives it to `EventChangeLines.Transitions`, which writes the same lines as today from the gate and no longer tests the observation or the states itself. Nothing koko does changes, and no line text changes.

## Acceptance criteria

- [ ] `ObservationGateTests` (new), written first and seen failing:
  - one row per ignored reason and their order;
  - no main display only when neither the state nor the observation has one;
  - displays changed, reassert pending, settled, and the button;
  - `handle` follows the gate: nothing changes for a locked observation or one with no displays, no effect with no main display, and no join while the button is down.
- [ ] `observeFilling` (`:58`), `decide` (`:142`, `:145`), `apply` (`:368`, `:375`) and the `.observed` case of `handle` (`:71`, `:74`) read the gate. No other core line moves.
- [ ] Every existing `KokoCoreTests` test passes with no edit.
- [ ] `Transitions.lines(for:gate:index:)` reads no `WorkspaceState`, and its doc names `observationGate`. The tests at `EventChangeLinesTests.swift:747-816` keep their names and literals. A new test shows that the line follows the gate even when the observation's own fields disagree, and that an ignored gate writes no app line.
- [ ] An Engine test through the real core writes `deferred: mouse down`, `no longer deferred`, `ignored: locked` and `handled again` for button-down, button-up, locked and unlocked observations.
- [ ] `persistence-and-recovery.md:251`: the observations sentence keeps its texts, says the reasons are the core's (`WorkspaceState.observationGate`), and says what "deferred" covers and that the rest is applied. The new tests are in the evidence at `:269`.
- [ ] `e2e/src/fixtures/events.ts` and `e2e/src/oracles/events.test.ts` are unchanged, and `bun test` in `e2e` passes.

## What changes

- Line texts: none. Every condition matches a real core path today; only the meaning of "deferred" needs words.
- Spec: one sentence at `:251` and the evidence at `:269`.
- e2e fixtures: none (`changed.notAnswering` … `deferredUnsettled`, `events.ts:150-157`, keep their test names and literals).

## Size

This fits one fresh context window. It is one new core file and one new test file, about seven edits in `WorkspaceState+Observed.swift` and `WorkspaceState+Handle.swift`, the `Transitions` struct, one Engine line, the rewritten `Transitions` tests and one Engine test. Suggested commits: (1) the core gate and its tests, (2) `Transitions` and the Engine reading it, (3) the spec. There is no need to split it into two tickets.

## Not checked, and risks

- Nothing was compiled or run. The equivalences (no main display, the rescue guard, `chooseProfile` changing only `activeProfile` between `Handle.swift:71` and `observeFilling`) come from reading the code.
- Closed by the 2026-12-03 audit: returning before `decide` for every ignored reason no longer comes up, because `no main display` is not in the query and `:142` keeps today's order.
- The display-change reasons are tested on states built by hand only, never live on two displays (the owner has not hand-tested multiple monitors).
