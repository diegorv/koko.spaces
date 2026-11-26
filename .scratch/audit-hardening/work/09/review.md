VERDICT: APPROVED

Independently reviewed the decision at `98faf345` against the owner's approval and the existing persistence behavior.

## Acceptance criteria

- [met] Record a compact decision distinguishing a confirmed mirror, a pending mirror and a genuine offline edit using durable evidence for future writes. — The recovery table in `docs/spec/persistence-and-recovery.md` compares decoded entries with confirmed and intended definitions tied to workspace identity. The A/B/C example orders persistence of intent ahead of the settings write and settles B before replacing its durable evidence. A crash after B lands but before confirmation can therefore be recognized by comparing the saved intent with disk.
- [met] Choose one explicit conflict rule for a pending runtime change versus an offline edit, with a rename example and a general rule covering deletion, zones, accordion marks and seats. Preserve supported offline edits unless the owner explicitly changes that product contract. — A stale Dev entry keeps the saved Code arrangement. An independent Design entry on the same workspace is adopted after archiving both originals. Applying the whole edited entry preserves the documented offline semantics of variant removal, layout, accordion and seat edits.
- [met] Define a conservative bootstrap for existing files without reconciliation evidence: preserve recoverable originals before resolving ambiguity, and do not infer an unknowable write history. Historical schema migration is out of scope. — Matching definitions establish the baseline. Disagreement requires byte-for-byte copies of both originals before reconciliation. Archive failure preserves both files through delayed saves and quit. Settings-only first launch and first-variant selection are covered.
- [met] Demonstrate a workspace-number exchange and a disconnected display configuration so stale definitions cannot migrate between workspaces or destroy unrelated arrangements. — In the exchange of numbers 1 and 2, stale copies follow the new number mapping while arrangements follow stable workspace identity. An independent edit with an ambiguous owner is archived and reported for manual reapplication. The Dev/Code example retains the disconnected ultrawide arrangement.
- [met] Specify bounded retry and orderly shutdown, including repeated failure; successful shutdown must not depend on indefinite retries. — The contract permits one coalesced delayed retry and names later opportunities on settings save, launch and one final attempt within the existing quit deadline. Repeated failure leaves durable intent and a diagnostic. Every settings writer must observe the same ordering.
- [met] Record owner approval of the actual bootstrap/conflict rule for Issue 12. This short prerequisite does not implement persistence changes. — The Issue 09 comment links the proposed decision and records the owner's exact selection, “Aprovar a proposta (recomendado)”. Its four cases match the approved prompt. The branch contains documentation and discovery records only.

## Findings

None.

## Verification

Compared the decision to the existing variant-definition adoption path, the settings writer, the termination deadline and ADR-0005. Traced the two rename outcomes, the number exchange, archive failure and the intermediate B-write interruption against the ordered rules. `git diff --check main...HEAD` passed. Sources, tests, scripts, the package manifest and E2E code are identical to main. This policy review required no runtime test.
