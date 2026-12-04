# Log architecture 2026-12-03

The logging audit (`.scratch/logging-audit-2026-12-02/`) added many log lines in two days. The owner asked whether that left a bad log architecture, with log code spread across the app. An independent review answered no: the sink is one injected `EventLog`, and most new code sits in pure line builders. It found three real costs: log lines that test the core's rules again and can give a stale reason (C2), log steps mixed into `Engine.process` (C1), and each line's text held in up to four places (C3). Its report (in Portuguese) is [work/evaluation.md](work/evaluation.md), with an errata section from the audit below. The fact files it was built from were written by smaller models and are not kept.

Issues 02 and 03 remove the two known copies of core rules, and Issue 04 moves the step's log lines out of `Engine.process`. Issues 08, 09 and 10 do the same for three more lines the audit found. Issue 05 writes the rule down where agents read it, Issue 01 gives the quit's two saved-arrangement lines a test, and Issues 06 and 07 cut the cost of testing a log line. No desk behavior changes. What koko writes to its log changes in three places: Issue 02 corrects four drop-line cases with two new texts (D2, D2a), Issue 09 writes a display change line for a change of frames alone and stops a false one when three displays are read in another order (D8), and Issue 10 drops the words ` not connected` from the processed line (D8). The other Issues change no text on a state that holds the invariants; Issue 08 names the one unreachable case where a word differs.

Each of 01-04 and 08-10 has a discovery in `work/NN/discovery.md`, and 01-04 also have the options they weighed in `work/NN/notes.md` and the first review of the ticket in `work/NN/ticket-review.md`. Two of those files are superseded and say so at their top: `work/01/ticket-review.md` (it reviews the filing D4 replaced) and the second half of `work/10/discovery.md` (it plans the query the owner did not take). Lines are at b1b32487; main has moved since only in docs and `.scratch` (Issue 20 at bed2862e).

## Audit of 2026-12-03

After the Issues were filed, 44 agents audited this folder against the code: readers checked every reference, criterion and cross-reference of each Issue; a sweep read every log line of the app for other copies of core rules; verifiers tried to refute each finding; four design reviews and three independent architecture verdicts judged the plan; and one agent built and ran throwaway tests for the claims that had only been read. While it ran, `logging-audit-2026-12-02` Issues 11 (f069ca3b) and 18 (b1b32487) landed, and the Issues were re-based on that code.

What it found, in short:

- **The plan's facts hold.** The run confirmed the quit's duplicate line and all four drop lines that Issue 02 calls wrong today (at 0adecdf6; outputs in Issues 01 and 02).
- **The rule was not written where agents read it** (every reviewer said so). Issue 05 files it as SW-48.
- **D1 named two mechanisms and no rule for choosing.** Issues 02 and 03 justified opposite ones. D1 below now says when each applies.
- **There are more sites than the two the review named.** The ledger below lists each one with what happens to it.
- **Decisions were presented as settled that no owner decision covered.** The owner answered D2a, D4 and D8 on 2026-12-03, and later the same day D5, the text of Issue 09's new line and Issue 10 (drop the marker). D6 and the smaller defaults are not confirmed and are built as written.
- **Costs C4 and C5 were left with no ticket.** Issues 06 and 07 file them.

## Second audit of 2026-12-03

Before the run, 20 agents read the ten Issues against main at 3f0656a8 and ran throwaway tests for the claims that could stall a build. The plan's facts held again: of about 230 line references none was wrong, and the project's checks were green twice. The Issues were then edited for what the audit found:

- **Issue 03** asked for a characterization test that fails on the unchanged core (run and seen: an observation with no main display, of a state that has one, restores the windows). The bullet is gone; the next one covers the case.
- **Issue 09** asked an Engine test to read a `.debug` line, which the day file drops. The criterion now checks absence.
- **Issues 06 and 07** had criteria that could not all be met at once. They are reworded.
- **Issue 04**'s saving quit needs a save first (run and seen), and its dropped re-park step can be built as asked (run and seen).
- **Issue 02** no longer calls a half-built Issue a valid stopping point: relay sends a half to review and ends it blocked.
- **Issue 05**'s rule text now holds all of D1.
- **Issue 10** is rewritten for the owner's choice to drop the marker.

Not checked by this audit either: anything on two real displays, and the relay-lite plugin's own source.

## Hand check of 2026-12-04

After Issues 01, 02, 03, 05, 06, 09 and 10 landed, an agent drove the owner's Mac with two real displays (koko 0.4.0-11b7bdc) and read the log for Issues 02, 03, 08, 09 and 10: a resolution change, the lid closed and opened, drops on a zone, across displays and on a divider, switches, and a switch URL naming a gone display. Every line matched what koko did. `dividers kept` and `stayed: display not connected` were not reached. It found four things outside these Issues. The record is [work/hand-check-2026-12-04.md](work/hand-check-2026-12-04.md).

## Decisions

| # | Question | Answer |
|---|---|---|
| D1 | Where does a log line take a reason from? | **What changed is a fact:** a pure line builder reads it from the states before and after. **Why the core did or refused something, or which branch of a rule ran where the states do not show it, is a decision, and it comes from the core:** from a pure `package` query that the rule's own guard reads, asked of the state the rule asked it of, when it depends only on the state before the event and the event (Issue 03; `logging-audit-2026-12-02` Issue 11's refusals; `Eligibility.decision`); or from a value the rule hands out through `handle`'s inout overload, when it exists only while the rule runs (Issue 02: the drop decides on the drag after the up's follow, and on what `cross` and `moveDividers` return). Never from a field of `WorkspaceState`, and never from a line builder that tests a guard again, copies a core helper or runs the reducer a second time. A reason enum with no payload carries its log word as its raw value; the builder formats an outcome that has a payload. A third out-value of `handle` folds the out-values into one struct. Decided by the owner on 2026-12-03 as "a value or query that the core's own rule uses, never a log line that tests the rule again"; the audit added when each mechanism applies. Applied to `logging-audit-2026-12-02` Issue 11's refusal reasons at 8d6059ad; its outcomes are in the ledger. Written as SW-48 (Issue 05) |
| D2 | May a drop line's text change where it disagrees with the core today? | Yes: the cases below move to the text of the branch the core really took (Issue 02). Decided by the owner. A cross that `cross` itself refuses keeps `nothing`: the ticket review's first proposal was another text, `crossed display <d> ws none`, and the filing session took its alternative; not confirmed by the owner; built as written |
| D2a | What does a divider drop that left the layout as it was write? | A second new text, `dividers kept`, not `dividers moved layout X -> X`: the divider branch ran and no divider moved. Decided by the owner on 2026-12-03. So Issue 02 has two new texts (`stayed: display not connected`, `dividers kept layout <layout>`) and two cases that move to existing ones. The kept line's exact format, with one layout after it, was taken by the audit; not confirmed by the owner; built as written |
| D3 | When do these run? | Both waits are over: `logging-audit-2026-12-02` Issue 11 landed at f069ca3b and Issue 18 at b1b32487. Order with other folders is under "Other folders" below. Decided by the owner |
| D4 | Which line stays for a quit's saved-arrangement replacement? | Both: the `events` change line and the `termination` line `quit saved the arrangement`. Decided by the owner on 2026-12-03, against the filing session's pick of dropping the `termination` line. Issue 01 gives the pair a test, and review cost C6 is accepted |
| D5 | Does the drop report travel through `handle`'s inout overload? | Yes (Issue 02). The drop's decision exists only while the rule runs, which is D1's second mechanism. Downside: `handle` hands out a second value, and this one only the log reads. Alternative with no core change: make `owner(of:)` and `isHidden` `package` and delete the copies, which leaves the line inferring every outcome and running the reducer twice. Taken by the filing session; three independent reviews agreed; decided by the owner on 2026-12-03 |
| D6 | Does `process` ask Issue 03's gate once and also use it for the re-parks? | Yes: the Engine's own copy of `isSettled` (behavior, not a log line) reads the gate, which gives the same value by construction, so the last copy of the gate outside the core goes. Added by the audit; not confirmed by the owner; built as written, though it touches a behavior path. Without it, Issue 03's "computed only in the gate" is not true |
| D8 | Do the three other lines the sweep found get fixed? | Yes, each as its own Issue: the switch line's outcome (08), the display change lines (09), the processed line's ` not connected` (10). Decided by the owner on 2026-12-03. Issue 09 writes a line the log does not write today, for a change of frames alone; the owner took the text the Issue proposed (the existing format, the same values on both sides of the arrow) on 2026-12-03. For Issue 10 the owner chose, the same day, to drop the marker and build no core query |
| D7 | Do Issue 04's pinning tests stay after the move? | Yes, as the step's order test, with full texts. Two reviewers proposed pinning only the order and a line kind; the coordinator of the audit kept full texts for the move, because the move's main risk is a builder handed the wrong state, which changes the text and not the kind. Cost: one more place holds each step line's text. Reducing them later to order and kind is the owner's to choose |

## Filed

| Issue | What | Status | Blocked by |
|---|---|---|---|
| [01](issues/01-a-quit-s-two-saved-arrangement-lines-have-a-test.md) | A quit's two saved-arrangement lines have a test | ready-for-agent | none |
| [02](issues/02-a-drop-line-says-what-the-core-drop-rule-did.md) | A drop line says which branch the core's drop rule took, as the core reports it | ready-for-agent | none |
| [03](issues/03-an-observation-names-why-the-core-ignored-or-deferred-it.md) | An ignored or deferred observation names the reason the core's own gate decided | ready-for-agent | none |
| [04](issues/04-the-step-log-lines-leave-engine-process.md) | The Engine's step writes its log lines through one `StepLog`, at named points | ready-for-agent | 01, 02, 03, 05, 08, 09, 10 |
| [05](issues/05-the-rule-for-where-a-log-lines-reason-comes-from-is-written-in-docs-swift-md.md) | D1 is written in `docs/swift.md` as SW-48 | ready-for-agent | none |
| [06](issues/06-the-e2e-fixtures-hold-only-the-lines-the-oracle-reads.md) | The e2e fixtures hold only the lines the oracle reads (C4) | ready-for-agent | none |
| [07](issues/07-log-tests-record-lines-in-memory.md) | Log tests record lines in memory (C5) | ready-for-agent | 04 |
| [08](issues/08-a-switch-line-names-the-branch-the-core-s-switch-took.md) | A switch line names the branch the core's switch took | ready-for-agent | none |
| [09](issues/09-the-display-change-lines-follow-the-core-s-own-test-of-a-display-change.md) | The display change lines follow the core's own test of a display change | ready-for-agent | 03 |
| [10](issues/10-the-processed-line-drops-its-not-connected-marker.md) | The processed line drops its ` not connected` marker | ready-for-agent | none |

The owner triaged 05, 06 and 07 to `ready-for-agent` on 2026-12-03 and chose to file 08, 09 and 10. Issue numbers do not change: `.scratch/change-cost-refactor` names 02, 03 and 04 of this folder.

## How to run it

Relay takes the lowest number that is not blocked, so a run of the folder builds 01, 02, 03, 05, 06, 08, 09, 10, then 04, then 07. Issue 04 comes after every Issue that changes a line of the step, so its pinning tests are written once. Run in this order:

1. `/relay-lite:run change-cost-refactor 09`: a test only, the net for Issue 04 here. Relay cannot order it across folders.
2. `/relay-lite:run log-architecture-2026-12-03 06`: Issue 06 first, so Issue 02 adds no fixture to a group that 06 deletes.
3. `/relay-lite:run log-architecture-2026-12-03 --all`: the rest. The ledger of an earlier folder says `--all` runs every available Issue in sequence; whether a run with no flag goes past one Issue was not confirmed.

An Issue that ends blocked holds the Issues blocked by it: a blocked 02 holds 04 and 07, and a blocked 03 also holds 09. Issue 02 is the largest and is delivered whole (the owner chose not to split it).

The owner has not confirmed these, and a run builds them as written with no approval needed: D6, the refused cross in D2, the format of `dividers kept` (D2a), Issue 09's state-fact condition, its edit of `decide` and the processed word of an ignored observation, Issue 08's two defaults, Issue 03's spec clause for the launch line, and Issue 04's sentence in SW-48. Each Issue says so where it names them, because relay's agents read the Issue and not this file.

Do not run this folder and `change-cost-refactor` at the same time (that folder's README says the same): its Issue 05 edits lines next to the log calls Issue 04 moves.

## Other folders

Relay's `Blocked by` takes numbers from this folder only, so these orders are prose. Check them before a run.

| Other Issue | Touches | Order |
|---|---|---|
| `bug-audit-2026-12-01` 03 (ready-for-agent) | the same `isSettled`, `decide` and `apply` lines as Issue 03 | Issue 03's Order paragraph says what to do in each landing order |
| `bug-audit-2026-12-01` 10 (ready-for-agent) and `change-cost-refactor` 05 (ready-for-agent, can start now) | the renumber switch of `process`, between Issue 04's `handled` and `changed` points | whichever lands second re-reads `process`; Issue 04 says so |
| `change-cost-refactor` 09 (ready-for-agent, builds now) | a test that pins the order of settings writes, state writes and dispatch in the step | a net for Issues 01-04 here; run it before this folder ("How to run it") |
| `change-cost-refactor` 12 | waits for Issues 02 and 03 of this folder to merge | carries its own gate sentence |
| `change-cost-refactor` 11 | waits for Issue 04 of this folder to merge | carries its own gate sentence |
| `change-cost-refactor` 03 and 04 | they pinned and moved `namedDisplay`, the list behind the processed line's ` not connected`; 04's gate sits just below the part of `handle` Issue 02 extends | both were edited on 2026-12-03 to leave the named display out (four lists, four traits), so either landing order works with Issue 10 |
| `logging-audit-2026-12-02` 20 (landed at bed2862e) | rewrote SW-28, the rule above the new SW-48 | Issue 05 adds SW-48 after it and leaves it as it is |
| `logging-audit-2026-12-02` 30 (needs-triage) | names a `DecisionNotes` field as its fallback | closed by D1; at its triage, take the fill reasons from a query or a report under SW-48 |

## Ledger: every line that names a core decision

The sweep read every log line of the app at 0adecdf6, and Issue 11's lines on main. A line that reads a plain fact is not listed. "Equal today" means the copy gives the same answer as the core on every path the reader traced.

| Site | What it does | Status |
|---|---|---|
| `DragLines.drop` | tests the drop guard again, copies `owner(of:)` and `isHidden`, infers every outcome, runs the reducer twice | fixed by Issue 02 |
| `EventChangeLines.Transitions` | tests the observation gate again | fixed by Issue 03 |
| the Engine's `isSettled` for re-parks | a behavior copy of the same gate | fixed by Issue 03 (D6) |
| the quit's `termination` line | a second writer of a fact the change line already writes, under the same state comparison | kept by the owner (D4); Issue 01 tests the pair |
| the launch line's ` observation locked` / ` no displays` suffix | a fact of the launch observation; its doc wrongly says the core ignores that observation | doc corrected in Issue 03 |
| `ActionLines.switchLine` outcomes `switched`, `re-assert`, `focus only`, and ` via preferred` / ` via other` | names the branch of the switch rule from `desk.shown` before and after. Equal today | fixed by Issue 08 (D8) |
| `EventChangeLines.lines`, the display-change lines | decides "displays changed" from the ordered ids, narrower than the core's `hasSameDisplays`. Not equal today: a resolution or Arrange change writes `displays changed` on the processed line and no `display change:` line | fixed by Issue 09 (D8) |
| the processed line's ` not connected` (`namedDisplay`) | tests the connected-display guard from a hand-kept list of events that omits `createWorkspace` | removed by Issue 10 (D8): the marker and the list go, and no query is built; `switch refused: display gone` stays as the core's word for a refused switch |
| `EventChangeLines` place-end reasons (`workspace gone`, `window closed`, `expired`) | by elimination. Equal today | accepted: a diff with one cause per removal site; revisit if a removal site is added |
| `EventChangeLines` shown lines, ` via returning/previous/held/new/hidden` | infers the display-assignment branch; `hidden` already covers three cases, and a saved-arrangement restore can read `via hidden` | accepted as a coarse label; the spec says what `hidden` covers |
| `chooseProfile`'s guard, and the guards of `windowsSeen` and `windowsLeftAtParkPoint` | core-side copies of the gate's ignored test; the last two feed log lines. Equal today | accepted; Issue 03 leaves them, and says so |
| the drop line's `zones <n>` (`logging-audit-2026-12-02` Issue 18) | counts the zones under the cursor with its own lookup, beside the core's internal `zones(on:)`. A fact, equal today | accepted; Issue 02 keeps it reading the state before. Making `zones(on:)` `package` would remove the copy |
| the gone-window fate and the launch counts | read from the state after. Equal today | accepted: facts of the state |
| `EventLogLine.unmanaged` on an ignored observation | asks `Eligibility.decision` although `isManaged` did not run in that observation; same text, timing only | accepted |
| the activation line's tracked-window lookup, `EventChangeLines.memberships` | small copies of core lookups. Equal today | accepted; Issue 04 moves the first as it is |
| the dropped-effects line (`logIfDropped`) | reads the dispatcher's `isRunning` again instead of taking the dispatcher's own verdict | accepted; Issue 04 pins the read after `persist`. Returning the verdict from `dispatch` was weighed and left out of a pure move |
| `CommandLogLine` | its own switch of the 41 wire names and of read versus mutation | accepted; outside the Engine's step |

## Review costs, closed

| Cost | Outcome |
|---|---|
| C1, log steps mixed into `Engine.process` | Issue 04 |
| C2, lines that test the core's rules again | Issues 02, 03, 08, 09 and 10, the rule in Issue 05, the rest accepted in the ledger |
| C3, each line's text in the builder, the Swift test, the e2e fixture and the spec | The Swift tests and the spec stay: they are the builders' tests and the log's catalogue. The e2e copy is Issue 06. Issue 04's pinning tests add one place (D7) |
| C4, e2e fixtures that only prove the oracle ignores a line | Issue 06 |
| C5, test weight, no in-memory log | Issue 07 |
| C6, the quit's duplicate line | Accepted: the owner keeps both lines (D4); Issue 01 tests them |
| C7, log work on the serial loop | Left out, below |

## Left out

- No global log sink (SW-16; `logging-audit-2026-12-02` Issues 05 and 22).
- No `DecisionNotes` field in the reducer (`logging-audit-2026-12-02` Issues 10 and 11). Issue 02's report through the inout overload that already exists is D1's second mechanism, not a notes channel: one typed value from one rule.
- No separate category for the change, drag and stacking lines (review option O7). Issue 06 gets the same gain in the tests alone.
- C7: the invariant check after every non-pointer event (`logging-audit-2026-12-02` Issue 09) and the stacking read awaited in the step (Issue 26) stay. Neither was ever timed. Reopen only on a measured stall, in a release build.
- The 11 initializer parameters defaulted to `= EventLog(.x)`: if the composition root forgot one, a category would leave the day file with no build error. The audit checked the root and found every one passed. Reopen if a category is found missing from a day file.
- The five `Logger(subsystem:)` uses outside `EventLog` are on purpose (`logging-audit-2026-12-02` Issue 05).
- No unit tests of `StepLog` on its own: the step's order lives in `process`, and only Engine tests see it.
- The builders' three return shapes (`String`, `EventChangeLines.Line`, a level and a text) stay; unifying them touches every builder test for no behavior.
- No lint for D1: none of the guards weighed would have caught the two copies that existed (Issue 05).
