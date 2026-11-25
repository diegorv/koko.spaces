# 07: Decide when recovery is complete and how it resumes

**What to build:** An approved recovery contract that keeps unfinished owner-state restoration retryable without replaying completed work over subsequent owner changes.

**Files:** .scratch/audit-hardening/issues/07-decide-recovery-completion-and-resume.md, .scratch/real-e2e/spec.md

**Blocked by:** none

**Status:** needs-info

**Priority:** P1

## Evidence and scope

Failed non-file recovery can retire pending work. Merely preventing retirement is unsafe: the audit reproduced a second attempt resetting already-restored files, defaults and display settings after owner edits. The current phase flag is not a durable completion record. Real-e2e Issue 02 deliberately specified file-only retirement; this ticket resolves the broader policy before changing it.

## Acceptance criteria

- [ ] Classify essential owner-state recovery, optional cleanup and permanently unresolvable leftovers, with explicit examples for files/defaults, display arrangement, settings, app readiness, window re-homing and temporary folders.
- [ ] Define what keeps a run pending and how a permanently unmatched window can be acknowledged without silently declaring successful recovery.
- [ ] Specify durable completion and conflict handling for partial stages, interruption around completion recording, and owner changes after successful recovery work.
- [ ] Define conservative handling of existing recovery records that lack completion evidence; an override must not silently authorize replay of all completed mutations.
- [ ] Define overall result and exit precedence: failed essential recovery cannot yield unconditional PASS/0, scenario results remain visible, and signal outcomes retain their meaning.
- [ ] Record the distinction between experimental input, required release operations and recovery mutations. Do not silently change standalone restore's input-free policy.
- [ ] Obtain owner approval and provide worked examples that Issues 08 and 09 can turn into acceptance tests.
