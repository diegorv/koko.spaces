# 05: Decide when recovery is complete and how it resumes

**What to build:** An approved recovery contract that keeps unfinished owner-state restoration retryable without replaying completed work over subsequent owner changes.

**Files:** .scratch/audit-hardening/issues/05-decide-recovery-completion-and-resume.md, .scratch/real-e2e/spec.md

**Blocked by:** none

**Status:** resolved

**Priority:** P1

## Evidence and scope

Failed non-file recovery can retire pending work. Merely preventing retirement is unsafe: the audit reproduced a second attempt resetting already-restored files, defaults and display settings after owner edits. The current phase flag is not a durable completion record. Real-e2e Issue 02 deliberately specified file-only retirement; this ticket resolves the broader policy before changing it.

## Scheduling and scope limits

Keep this decision short. Set essential outcomes and exit precedence first so report correctness can ship before recovery retry implementation.

## Acceptance criteria

- [x] Record a short essential-recovery table for files/defaults, display arrangement, modified settings, app readiness and window re-homing; distinguish optional cleanup and unresolved work requiring manual intervention. An unmatched essential target cannot be silently counted as restored.
- [x] Define overall result and exit precedence first: failed essential recovery cannot yield unconditional PASS/0, scenario results stay visible and signal outcomes retain their meaning. This decision is sufficient to unblock Issue 06 without implementing Issue 07.
- [x] Define durable completion for destructive work and retirement-only retries. A stage entered before mutation is not evidence that it completed.
- [x] When a partial stage, interrupted completion record or legacy record leaves replay safety ambiguous, refuse automatic replay and provide actionable manual recovery guidance. A generic override cannot authorize replay of completed mutations.
- [x] Keep unfinished essential recovery pending and describe how manual resolution is recorded without claiming the harness automatically recovered it. Fine-grained automatic app/window resumption and historical inference are out of scope.
- [x] Preserve the distinction between experimental input, required release and recovery; keep standalone restore input-free.
- [x] Record owner approval and three worked outcomes for Issues 06 and 07: scenarios pass but essential recovery fails; only retirement fails; partial recovery is ambiguous after an owner edit.

## Comments

- 2026-11-26: Owner-requested prioritization review; renumbered from audit-hardening 07 to 05. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
- 2026-11-26: Individual planning review by a dedicated reviewer: approved with no blocking findings in priority, scope, dependencies or references. Implementation criteria and any outstanding policy decisions remain open.

- 2026-11-26: The owner approved all three survey decisions. Files/defaults, changed displays/settings, readiness of previously running Koko and suite-stopped owner apps, re-homing owner windows and input release are essential. Only suite-created resource cleanup, caffeinate and temporary files are optional. Essential failure gives FAIL/1, retirement-only failure gives CHECK/1, and optional leftovers retain the baseline verdict with warnings. First-abort and signal precedence stand. Manual repair or explicit acceptance of the current state is recorded per run and stage with the owner’s reason or evidence. The [approved recovery contract and worked outcomes](../../real-e2e/spec.md#recovery-completion-and-retry) govern Issues 06 and 07.
- 2026-11-26, local delivery. Independent review approved all seven criteria at `04e6b556`. The review checked the three owner-approved decisions against the worked outcomes, signal precedence, retry rules and existing restore safety checks. Review lint and diff checks passed. Issue 06 owns the runner implementation and Issue 07 owns durable completion and retry.
