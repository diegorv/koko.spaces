# Log architecture 2026-12-03

The logging audit (`.scratch/logging-audit-2026-12-02/`) added many log lines in two days. The owner asked whether that left a bad log architecture, with log code spread across the app. An independent review answered no: the sink is one injected `EventLog`, and most new code sits in pure line builders. It found three real costs: log lines that test the core's rules again and can give a stale reason, log steps mixed into `Engine.process`, and each line's text held in up to four places. Its report (in Portuguese) is [work/evaluation.md](work/evaluation.md). The fact files it was built from were written by smaller models and are not kept.

These Issues clean up the first two costs without changing what koko does. Each has a pre-written discovery in `work/NN/discovery.md`, the options it weighed in `work/NN/notes.md`, and an independent review of the ticket against the code in `work/NN/ticket-review.md`, whose findings are applied. Nothing was built or run to write them.

## Decisions

| # | Question | Answer |
|---|---|---|
| D1 | Where does a reason or outcome that the core decided come from? | From a value or query that the core's own rule uses, never from a log line that tests the rule again. Decided by the owner on 2026-12-03, and applied to `logging-audit-2026-12-02` Issue 11 at 8d6059ad |
| D2 | May a drop line's text change where it disagrees with the core today? | Yes: four cases move to the text of the branch the core really took, and one reason is new (Issue 02). Decided by the owner. A cross that `cross` itself refuses keeps `nothing`, so no fifth text changes; taken at the ticket review |
| D3 | When do these run? | After `logging-audit-2026-12-02` Issues 11 and 18. Relay's `Blocked by` takes numbers from this folder only, so that order is written in Issues 02 and 04 and here: start `/relay-lite:run log-architecture-2026-12-03` only once those two are done. Decided by the owner |

## Filed

| Issue | What | Blocked by |
|---|---|---|
| [01](issues/01-a-quit-writes-the-saved-arrangement-once.md) | A quit that replaces the saved arrangement writes one line for it, the `events` change line | none |
| [02](issues/02-a-drop-line-says-what-the-core-drop-rule-did.md) | A drop line says which branch the core's drop rule took, as the core reports it | none here; after `logging-audit-2026-12-02` 18 |
| [03](issues/03-an-observation-names-why-the-core-ignored-or-deferred-it.md) | An ignored or deferred observation names the reason the core's own gate decided | none |
| [04](issues/04-the-step-log-lines-leave-engine-process.md) | The Engine's step writes its log lines through one `StepLog`, at named points | 01, 02, 03; after `logging-audit-2026-12-02` 11 and 18 |

## Left out

The review's other options stay closed: no global log sink (SW-16), no `DecisionNotes` channel in the reducer (logging audit D6), and no separate category for the change, drag and stacking lines. The cost of keeping each line's text in the builder, the Swift test, the e2e fixture and the spec stays as it is.
