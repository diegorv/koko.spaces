# 11: Invalid seat zone numbers return an error instead of crashing

**What to build:** A raw seat request with an invalid zone number receives a controlled no-such-zone reply without terminating Koko, including during dry-run.

**Files:** .scratch/audit-hardening/issues/11-reject-invalid-seat-zone-numbers.md, Sources/KokoCore/Command/CommandResolver.swift, Tests/KokoCoreTests/CommandResolverTests.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, docs/spec/cli.md, Sources/KokoCore/Workspace/WorkspaceState+Seats.swift

**Blocked by:** none

**Status:** resolved

**Priority:** P2

## Evidence and scope

Production decoding and resolution reproduced an arithmetic trap for the smallest signed integer, in debug and optimized builds, before the range check could reject it. Ordinary CLI parsing already rejects negative numbers; raw same-user command-socket requests reach the resolver. This is local robustness, not a demonstrated remote or cross-user vulnerability.

Archived cli-evolution Issue 05 fixed the analogous zone request. This ticket covers the sibling seat path.

## Scheduling and scope limits

Early low-cost robustness fix. The trigger is an extreme raw same-user socket request; do not characterize it as a remote security vulnerability.

## Acceptance criteria

- [x] Decode raw requests and resolve them against a normally launched workspace/variant; the smallest signed integer, negative values, zero and out-of-range positives return no-such-zone without a trap.
- [x] Cover real and dry-run Engine request paths. Invalid requests change no state, write no settings/runtime data and emit no window effects.
- [x] Preserve successful seating, named inactive-variant validation and existing workspace/variant lookup errors.
- [x] Keep existing CLI input validation and the safe zone-command boundary; do not alter the same-user socket trust model.
- [x] Add regression tests using production decoding/resolution, not merely arithmetic duplicated in a test or mocked resolver output.

## Comments

- 2026-11-26: Owner-requested prioritization review; renumbered from audit-hardening 20 to 11. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
- 2026-11-26: Individual planning review by a dedicated reviewer: approved with no blocking findings in priority, scope, dependencies or references. Implementation criteria and any outstanding policy decisions remain open.
- 2026-11-26, regression and review. The coordinator checked the in-memory Engine regression against the previous arithmetic in a disposable copy after implementing the fix. The old implementation failed and the corrected Engine request suite passed all 94 tests. All three independent review rounds approved the range and dry-run checks.
- 2026-11-26, local delivery. The first batch suite stopped on the Issue 12 template receipt checks. After the receipt fix, the complete suite passed at `4042f459` with 1,775 Swift tests and 541 Bun tests. Bun skipped the compiled native selftest. TypeScript, the configured Swift build and repository lint passed. [Full suite log](/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/audit-hardening/10-14-deliver-2.log).
