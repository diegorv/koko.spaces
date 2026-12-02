# 02: Preserve the active display profile during startup

**Status:** ready-for-human
Priority: high
**Blocked by:** none

## Problem

With `casa` saved and only the built-in display connected, a notification scan can finish before the trusted launch task enqueues its initial events. The reducer ignores this observation. The Engine still copies the core’s initial nil profile into settings and queues it for disk. Launch then receives nil as the saved choice. The owner can lose the selection across restarts, although the profiles themselves survive.

## Expected behavior

A completed scan before launch preserves the owner’s selected profile. Once the core has launched, exactly one external monitor match can select and persist a different profile. Otherwise the prior choice persists.

## Affected files

- `Sources/KokoPlatform/Engine/Engine.swift:498` — profile synchronization following reducer dispatch.
- `Tests/KokoPlatformTests/EngineProfilesTests.swift:188` — deterministic Engine queue regression with the existing held-observation fake and a temporary settings file.

Implementation steps and supporting evidence: [discovery](../work/02/discovery.md), [source trace](../work/02/evidence.md), [validation](../work/02/validation.md).

## Acceptance criteria

- [x] The Engine test holds launch observation 0, completes trigger scan 1, and proves through the FIFO that the observed event was handled before launch.
- [x] During that interval, the Engine and decoded file keep the selected profile and there is no recorded `.activeProfile = nil` settings write.
- [x] After launch and queued writes finish, the core, Engine settings and disk all select `casa`. Both profile definitions survive.
- [x] Existing tests for a uniquely matching DELL profile on launch and hotplug continue to persist the new selection.
- [ ] The implemented fresh-start scenario provides future owner sign-off for surrounding launch behavior. The deterministic Engine test covers the event interleaving.

E2E: quick, build-01

## Comments

- 2026-11-30: Three-agent discovery at `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e` traced a reachable queue order. Implementation, unit verification and owner sign-off remain pending.

- 2026-11-30, branch `issue/02-startup-active-profile`: docs(bug-audit): re-check Issue 02 discovery against the worktree; test: a scan before the launch keeps the saved active profile; fix: write a chosen profile back only after the core has launched; docs(bug-audit): review Issue 02. Deliver: no findings to fix. Tests: exit=0 at 9d493081 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/bug-audit-2026-11-30/02-deliver.log). Reviews: round 1: APPROVED (.scratch/bug-audit-2026-11-30/work/02/review.md, by claude).

- 2026-12-02: The [implementation review](../work/02/review.md) verified the startup regression and both DELL selection tests. The fix shipped in `a1281ea8`. Owner sign-off remains pending. The issue has no passing live report for `quick, build-01`.
