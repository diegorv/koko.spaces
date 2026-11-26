# 09: Decide how variant mirrors reconcile after an interrupted write

**What to build:** An approved recovery contract that distinguishes an outdated settings mirror from an intentional offline edit without silently discarding successfully persisted arrangements.

**Files:** .scratch/audit-hardening/issues/09-decide-variant-mirror-reconciliation.md, .scratch/audit-hardening/issues/12-preserve-arrangements-after-mirror-write-failure.md, docs/spec/persistence-and-recovery.md

**Blocked by:** none

**Status:** needs-info

**Priority:** P1

## Evidence and scope

The audit reproduced a successful runtime-state rename followed by a failed settings write. Relaunch interpreted the old mirror as an intentional rename and discarded arrangement memory, including a disconnected display configuration. Retrying writes alone cannot cover interruption before retry. Conversely, always preferring runtime state would break supported offline edits.

This is a follow-up to daily-workflow-gaps Issue 01's variant mirroring contract. It does not change the intentional first-variant selection on relaunch.

## Scheduling and scope limits

Highest product data-preservation risk. Keep the decision short and preserve supported offline edits; do not build a historical migration framework.

## Acceptance criteria

- [ ] Record a compact decision distinguishing a confirmed mirror, a pending mirror and a genuine offline edit using durable evidence for future writes.
- [ ] Choose one explicit conflict rule for a pending runtime change versus an offline edit, with a rename example and a general rule covering deletion, zones, accordion marks and seats. Preserve supported offline edits unless the owner explicitly changes that product contract.
- [ ] Define a conservative bootstrap for existing files without reconciliation evidence: preserve recoverable originals before resolving ambiguity, and do not infer an unknowable write history. Historical schema migration is out of scope.
- [ ] Demonstrate a workspace-number exchange and a disconnected display configuration so stale definitions cannot migrate between workspaces or destroy unrelated arrangements.
- [ ] Specify bounded retry and orderly shutdown, including repeated failure; successful shutdown must not depend on indefinite retries.
- [ ] Record owner approval of the actual bootstrap/conflict rule for Issue 12. This short prerequisite does not implement persistence changes.

## Comments

- 2026-11-26: Owner-requested prioritization review; renumbered from audit-hardening 01 to 09. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
- 2026-11-26: Individual planning review by a dedicated reviewer: approved with no blocking findings in priority, scope, dependencies or references. Implementation criteria and any outstanding policy decisions remain open.
