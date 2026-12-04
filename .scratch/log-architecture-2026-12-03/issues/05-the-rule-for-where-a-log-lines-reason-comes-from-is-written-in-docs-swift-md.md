# 05: The rule for where a log line's reason comes from is written in `docs/swift.md`

**Status:** resolved
**Blocked by:** none

**What to build:** `docs/swift.md` gets one new rule, SW-48, right after SW-28. It says where a log line may take a reason from, so the next log Issue follows the rule that Issues 02 and 03 of this folder apply. No code changes.

Source: the log architecture review ([work/evaluation.md](../work/evaluation.md), option O2, its first recommendation: "registrar uma regra"). The 2026-12-03 audit found that decision D1 of this folder's README was written only in `.scratch`, which relay's `docs` list does not read (`.agent-relay-lite/config.json` reads `docs/swift.md` and `docs/adr/`).
Decisions:
- A new rule id, not a clause of SW-28: `logging-audit-2026-12-02` Issue 20 edits SW-28 itself, and a rule of its own can be cited by id in a review. Added by the 2026-12-03 audit; the owner triaged the Issue on 2026-12-03.
- Not an ADR: ADR-0002 already holds the reducer decision, and the build and review agents are told to follow SW ids.
- No lint. The audit weighed three mechanical guards (no builder takes two states; no copy of a named core helper; every `package` query a builder calls is also called by the reducer) and found that none would have caught the two copies Issues 02 and 03 remove. The guard is the rule plus a KokoCore test that ties each query or report to what its rule does.

## Problem and evidence

- **The rule is not where agents read it.** `git grep -n "SW-28" docs/swift.md` shows the only log rule, which says how to log and what is private. Nothing in `docs/swift.md` or `docs/adr/` says where a reason comes from.
- **The debt grew without it.** `DragLines.drop` and `EventChangeLines.Transitions` both copied core guards in the two days of the logging audit (review cost C2). `logging-audit-2026-12-02` Issue 30 (needs-triage) still names a `DecisionNotes` field as its fallback, which this folder's README closes.

Multiple displays: no behavior changes.

## Acceptance criteria

- [x] `docs/swift.md` has, after SW-28 and its Why line:

  ```markdown
  - **SW-48** A log line never tests a core rule again. What changed is a fact: a pure line builder reads it from the states before and after. Why the core did or refused something, or which branch of a rule ran where the states do not show it, is a decision, and it comes from the core: from a pure `package` query that the rule's own guard reads, asked of the state the rule asked it of, when it depends only on the state before the event and the event (`Eligibility.decision`, `switchTarget(of:)`); or from a value the rule hands out through `handle`'s inout overload, when it exists only while the rule runs. Never from a field of `WorkspaceState`, and never from a line builder that tests a guard again, copies a core helper or runs the reducer a second time. A reason enum with no payload carries its log word as its raw value; the builder formats an outcome that has a payload. A third out-value of `handle` folds the out-values into one struct. A label a builder already infers from the two states (the place-end reasons, the shown lines' ` via …`) stays as it is until its rule changes.
    _Why:_ a copy of a rule keeps giving the old reason after the rule changes, and the log is read after a bug, when no one can check it. A KokoCore test ties each such query or value to what the rule does.
  ```

  The examples name only what exists at the commit this lands on. If Issue 03 landed first, add `observationGate(for:)` to the queries in the first parenthesis; if Issue 02 landed first, add `(`DropReport`)` after "when it exists only while the rule runs".
- [x] No other rule changes, and SW-28 is left as `logging-audit-2026-12-02` Issue 20 wrote it.
- [x] The README of this folder says in its D1 row "Written as SW-48".
- [x] `scripts/lint.sh` passes.

## Comments

- 2026-12-03: Filed by the audit of this folder at b1b32487. No discovery file: the change is the text above. Issue 04 appends one sentence to this rule (the Engine's step writes its lines through `StepLog`), so 04 is blocked by this Issue. `logging-audit-2026-12-02` Issue 20 has landed (bed2862e) and rewrote the line above it. No `E2E:` line: nothing changes on the desk.
- 2026-12-03: Triaged to `ready-for-agent` by the owner.
- 2026-12-03: After a second audit, the rule text gained three clauses of README D1 it had left out (no builder that tests a guard again, copies a core helper or runs the reducer twice; the fold of a third out-value, which Issue 08 relies on) and one sentence for the two inferences the README's ledger accepts (`EventChangeLines`' place-end reasons and the shown lines' ` via …`), so that a review of Issue 09 does not ask for them under SW-48. That last sentence was written by the editing session from the ledger; the owner has not read its wording, and the run builds it as written.

- 2026-12-04, branch `issue/05-the-rule-for-where-a-log-lines-reason-comes-from-is-written-in-docs-swift-md`: docs(scratch): discovery for writing the log reason rule as SW-48; docs: write where a log line's reason comes from as SW-48; docs(scratch): review of writing the log reason rule as SW-48. Deliver: no findings to fix Review round 1: APPROVED (.scratch/log-architecture-2026-12-03/work/05/review.md, by claude), no findings, so nothing was fixed or rejected and there are no nits. Full suite failure: `bun run typecheck` in e2e failed with `error TS2688: Cannot find type definition file for 'bun'`. The cause was the worktree environment, not the change: `e2e/node_modules` was missing because the setup's `bun install --frozen-lockfile` had never run in this worktree. swift test (1756 tests) and bun test (629 pass, 1 skip, 0 fail) passed in that same run. Fix: ran `bun install --frozen-lockfile` in e2e (exit 0), then re-ran `bun run typecheck` (tsc --noEmit, exit 0). No files changed (node_modules is ignored), and `relay after-review` returned []. Checks: e2e install exit 0; e2e typecheck exit 0. Not checked: the Swift typecheck and lint were not re-run, because nothing in the repo changed since the suite run. Tests: exit=0 at ea7b9187 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/log-architecture-2026-12-03/05-deliver-2.log). Reviews: round 1: APPROVED (.scratch/log-architecture-2026-12-03/work/05/review.md, by claude), no findings, so nothing was fixed or rejected and there are no nits..
