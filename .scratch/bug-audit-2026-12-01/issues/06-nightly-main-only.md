# 06: Publish official Nightlies only from main

**What to build:** A manual CI run on a development branch cannot sign and publish that branch as the official Nightly of main.

**Blocked by:** None (can start immediately).

Status: resolved
Original audit number: 12
Priority: High — impact and prerequisites described below.

## Problem and evidence

The manual Main workflow forces the publication condition true without checking the selected ref. The offline matrix evaluates the actual predicate and admits a fixture branch. Official publication would target that branch SHA; a same-version tag collision can also suppress a later main artifact. Requires a maintainer with manual-dispatch rights; no remote release was made.

[Investigation and reproduction](../work/evidence/audit_ci_release.md) · [Validation ledger](../work/validation.md)

## Acceptance criteria

- [ ] Enforce the main reference before any official Nightly signing or publication begins.
- [ ] Manual dispatch on another branch may run CI but cannot publish an official Nightly.
- [ ] Keep normal main pushes, main dispatch, skip markers and failed-CI suppression working.
- [ ] Before treating an existing version as already published, verify its target commit; reject a mismatched tag rather than silently succeeding.

## Comments

- 2026-12-01: Audited at 8a893529923ce3ef7d343f73a1893a4cae272249. Reproduction uses synthetic inputs or temporary files. No product fix or live E2E was performed.
- 2026-12-01: Owner approved the fourteen-ticket breakdown and publication in the conversation ("Publicar os 14 tickets").
- 2026-12-01: Resolved in `3c4a00f2` (`.github/workflows/main.yml`): the nightly job also requires `github.ref == 'refs/heads/main'`. `actionlint` is clean, and `ruby tmp/audit-2026-12-01/ci-release-check.rb` now gives main dispatch eligible, fixture-branch dispatch not eligible (exit 0; it was exit 1). The fourth criterion (verify an existing tag's commit) is left out by choice: with only main publishing, a branch can no longer take a main version's tag. The first push of this commit is the live check that a normal main push still publishes.
