# 05: Decide when recovery is complete and how it resumes

**What to build:** An approved recovery contract that keeps unfinished owner-state restoration retryable without replaying completed work over subsequent owner changes.

**Files:** .scratch/audit-hardening/issues/05-decide-recovery-completion-and-resume.md, .scratch/real-e2e/spec.md

**Blocked by:** none

**Status:** needs-info

**Priority:** P1

## Evidence and scope

Failed non-file recovery can retire pending work. Merely preventing retirement is unsafe: the audit reproduced a second attempt resetting already-restored files, defaults and display settings after owner edits. The current phase flag is not a durable completion record. Real-e2e Issue 02 deliberately specified file-only retirement; this ticket resolves the broader policy before changing it.

## Scheduling and scope limits

Keep this decision short. Set essential outcomes and exit precedence first so report correctness can ship before recovery retry implementation.

## Acceptance criteria

- [ ] Record a short essential-recovery table for files/defaults, display arrangement, modified settings, app readiness and window re-homing; distinguish optional cleanup and unresolved work requiring manual intervention. An unmatched essential target cannot be silently counted as restored.
- [ ] Define overall result and exit precedence first: failed essential recovery cannot yield unconditional PASS/0, scenario results stay visible and signal outcomes retain their meaning. This decision is sufficient to unblock Issue 06 without implementing Issue 07.
- [ ] Define durable completion for destructive work and retirement-only retries. A stage entered before mutation is not evidence that it completed.
- [ ] When a partial stage, interrupted completion record or legacy record leaves replay safety ambiguous, refuse automatic replay and provide actionable manual recovery guidance. A generic override cannot authorize replay of completed mutations.
- [ ] Keep unfinished essential recovery pending and describe how manual resolution is recorded without claiming the harness automatically recovered it. Fine-grained automatic app/window resumption and historical inference are out of scope.
- [ ] Preserve the distinction between experimental input, required release and recovery; keep standalone restore input-free.
- [ ] Record owner approval and three worked outcomes for Issues 06 and 07: scenarios pass but essential recovery fails; only retirement fails; partial recovery is ambiguous after an owner edit.

## Comments

- 2026-11-26: Owner-requested prioritization review; renumbered from audit-hardening 07 to 05. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
- 2026-11-26: Individual planning review by a dedicated reviewer: approved with no blocking findings in priority, scope, dependencies or references. Implementation criteria and any outstanding policy decisions remain open.
