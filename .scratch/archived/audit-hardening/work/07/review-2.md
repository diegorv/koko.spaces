VERDICT: APPROVED

## Previous findings

| Previous finding | Status | Evidence |
|---|---|---|
| Incomplete release was journaled as verified | Resolved | The original probe kept the pending record with possible held input. The partial native receipt produced FAIL/1. |
| A retry overwrote an intervening owner display change | Resolved | Interrupting after durable release and before display recovery, then installing a third layout, yielded exit 1 and zero display mutations. The layout remained intact. The aligned control verifies completion without a write. |
| A retained scenario writer could add an essential obligation after the plan froze | Resolved | The write during normal replay was refused and absent from both archive entries and stages. The committed control also checks aborted replay and reuse of the path by a subsequent run. |

## Acceptance criteria

- [met] Implement the approved completion model for destructive recovery work; record actual successful completion durably, not just entry into a phase. — Durable intent precedes mutation. The input driver now verifies each required release before the session can record completion. Files and defaults retain separate records.
- [met] Retain unfinished essential recovery. Retry work only when known safe; when only retirement failed, retry retirement without reinstalling files, importing defaults, changing displays/settings or re-homing completed targets. — The retirement-only control skips all settled effects. The new standalone path verifies aligned external state and requires manual evidence when ownership of a differing target is unknown.
- [met] Preserve owner changes after completed work. Refuse ambiguous partial-stage replay with actionable diagnostics and preserved evidence; a generic force/yes flag cannot authorize it. — Retries skip completed work and guard against ambiguous imports, re-homing and later external edits. Named repair and acceptance remain recorded separately with reasons.
- [met] Cover separate file/defaults outcomes and a partially completed window re-homing stage. That stage may stop for manual recovery instead of maintaining automatic per-window progress, but it must not replay completed mutations or silently retire unresolved essential work. — The combined runner/CLI regression leaves a partially re-homed desk pending and preserves the later owner state. Import interruptions do not reinstall completed files.
- [met] Inject interruption before and after completion recording, a transient failure and a later owner edit. Exercise the actual restore CLI against the same temporary home, asserting both safe retry and conservative refusal. — Production CLI tests use the same temporary home before and after interruption. They cover both sides of a durable completion write and a safe repaired-payload retry.
- [met] Apply drift checks to work still eligible to run, preserve archives and refuse unsafe replay of legacy records without reliable completion evidence. — The standalone CLI checks only eligible file/defaults work, preserves legacy ambiguity, observes current display/settings/app/window targets, and verifies the suite Koko PID and start time before quitting it.
- [met] Retire only when the approved essential-work conditions hold, including explicitly recorded manual resolution where the contract permits it. Optional leftovers remain visible. Automatic granular app/window resumption is deferred. — Replayed manual settlements still gate dependent steps. Optional leftovers follow the archive. The independent successful first-recovery control imported defaults, reopened Koko and retired with exit 0.

## Findings

None open.

## Verification

On `ec1de512`, relay check-records confirmed a passing targeted command covering all 16 files: `src/run.test.ts`, `src/restore-cli.test.ts`, `src/abort-admission.test.ts`, `src/core/guard.test.ts`, `src/report/report.test.ts`, `src/safety/{backup,session,restore,koko-life,rehome,fs,signals}.test.ts`, `src/drivers/{apps,kh,wire}.test.ts` and `src/probe/p14-run.test.ts`. I cited those 16 files and reran zero covered files. I separately ran TypeScript, Swift build with tests, lint and the independent fake-boundary probes. All passed. The full suite belongs to delivery.

Run `bun /tmp/koko-0607-rereview-probe.ts` from `e2e/` to exercise all three prior failure paths and an authorized first-recovery control. The transcript is in `/tmp/koko-0607-rereview-probe.log`. The build and lint log is in `/tmp/koko-0607-rereview-build-lint.log`.
