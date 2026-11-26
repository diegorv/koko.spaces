# 11: Invalid seat zone numbers return an error instead of crashing

**What to build:** A raw seat request with an invalid zone number receives a controlled no-such-zone reply without terminating Koko, including during dry-run.

**Files:** .scratch/audit-hardening/issues/11-reject-invalid-seat-zone-numbers.md, Sources/KokoCore/Command/CommandResolver.swift, Tests/KokoCoreTests/CommandResolverTests.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, docs/spec/cli.md

**Blocked by:** none

**Status:** ready-for-agent

**Priority:** P2

## Evidence and scope

Production decoding and resolution reproduced an arithmetic trap for the smallest signed integer, in debug and optimized builds, before the range check could reject it. Ordinary CLI parsing already rejects negative numbers; raw same-user command-socket requests reach the resolver. This is local robustness, not a demonstrated remote or cross-user vulnerability.

Archived cli-evolution Issue 05 fixed the analogous zone request. This ticket covers the sibling seat path.

## Scheduling and scope limits

Early low-cost robustness fix. The trigger is an extreme raw same-user socket request; do not characterize it as a remote security vulnerability.

## Acceptance criteria

- [ ] Decode raw requests and resolve them against a normally launched workspace/variant; the smallest signed integer, negative values, zero and out-of-range positives return no-such-zone without a trap.
- [ ] Cover real and dry-run Engine request paths. Invalid requests change no state, write no settings/runtime data and emit no window effects.
- [ ] Preserve successful seating, named inactive-variant validation and existing workspace/variant lookup errors.
- [ ] Keep existing CLI input validation and the safe zone-command boundary; do not alter the same-user socket trust model.
- [ ] Add regression tests using production decoding/resolution, not merely arithmetic duplicated in a test or mocked resolver output.

## Comments

- 2026-11-26: Owner-requested prioritization review; renumbered from audit-hardening 20 to 11. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
- 2026-11-26: Individual planning review by a dedicated reviewer: approved with no blocking findings in priority, scope, dependencies or references. Implementation criteria and any outstanding policy decisions remain open.
