# 01: Decide how variant mirrors reconcile after an interrupted write

**What to build:** An approved recovery contract that distinguishes an outdated settings mirror from an intentional offline edit without silently discarding successfully persisted arrangements.

**Files:** .scratch/audit-hardening/issues/01-decide-variant-mirror-reconciliation.md, .scratch/audit-hardening/issues/02-preserve-arrangements-after-mirror-write-failure.md, docs/spec/persistence-and-recovery.md

**Blocked by:** none

**Status:** needs-info

**Priority:** P1

## Evidence and scope

The audit reproduced a successful runtime-state rename followed by a failed settings write. Relaunch interpreted the old mirror as an intentional rename and discarded arrangement memory, including a disconnected display configuration. Retrying writes alone cannot cover interruption before retry. Conversely, always preferring runtime state would break supported offline edits.

This is a follow-up to daily-workflow-gaps Issue 01's variant mirroring contract. It does not change the intentional first-variant selection on relaunch.

## Acceptance criteria

- [ ] Record how recovery distinguishes a confirmed mirror, a pending mirror, and a genuine offline edit, including which durable evidence is required.
- [ ] Decide the outcome when a pending runtime change and a genuine offline edit conflict; demonstrate rename, deletion, zone, accordion-mark and seat examples.
- [ ] Decide how existing files without reconciliation evidence are handled. Do not claim their write history can be inferred unambiguously; preserve recoverable originals before any potentially destructive resolution.
- [ ] Cover workspace-number exchanges and distinct display configurations so a stale mirror cannot attach another workspace's definitions or overwrite unrelated arrangements.
- [ ] Specify bounded retry and orderly-shutdown behavior, including repeated write failure, without making successful shutdown depend on indefinite retries.
- [ ] Obtain owner approval for the compatibility/conflict policy and record the decision for Issue 02. This ticket does not implement persistence changes.
