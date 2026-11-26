# 14: An accepted free placement supersedes older pending moves

**What to build:** An older move still waiting in an app's effect queue cannot undo a later accepted free placement for that window.

**Files:** .scratch/audit-hardening/issues/14-free-placement-supersedes-pending-moves.md, Sources/KokoPlatform/Engine/EffectDispatcher.swift, Sources/KokoPlatform/Engine/Engine.swift, Sources/KokoCore/Drag/WorkspaceState+Pointer.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Tests/KokoPlatformTests/EngineDispatchTests.swift, Tests/KokoPlatformTests/EnginePointerTests.swift, Tests/KokoCoreTests/DropTests.swift, Tests/KokoCoreTests/CrossingDisplaysTests.swift, Tests/KokoCoreTests/ZoneResizeTests.swift, docs/spec/zones-drag-and-snap.md, docs/spec/parking-and-rescue.md

**Blocked by:** none

**Status:** ready-for-agent

**Priority:** P2

## Evidence and scope

Production reducer/dispatcher probes held one window's restore, queued another window's restore and accepted a later free drop returning no replacement effect. The old queued restore subsequently moved the dropped window back. Its newer placement survived and a later workspace switch recovered it; permanent placement loss was not established.

Related contracts: daily-workflow-gaps Issue 14 and existing latest-effect coalescing. This ticket covers pending work, not a promise to recall an already-issued native operation.

## Scheduling and scope limits

Next product interaction fix. Invalidate pending work only; cancellation of native operations already issued and universal physical convergence are out of scope.

## Acceptance criteria

- [ ] Start with a regression proving the target's old move is pending, not executing, behind a gated call; accept a free drop through Engine pointer handling, drain and assert the old target move never reaches the window system.
- [ ] Supersede obsolete pending work before the accepted intent's persistence await can let that work escape. Keep physical replacement effects ordered after required persistence.
- [ ] Preserve the dropped physical frame, recorded shown frame and free placement; subsequent observations and an away/back switch retain the accepted placement.
- [ ] Cover effect-free free resize and cross-display free placement where they use the same acceptance contract; unaccepted gestures do not invalidate work.
- [ ] Preserve unrelated windows' effects, current-operation completion, snap/bar-correction replacement effects and pending/current/landed-move observation protections.
- [ ] Document and test the distinction for an already-started move. Do not silently expand this ticket into corrective convergence for in-flight native operations.

E2E: zones-01, zones-02, displays-01

## Comments

- 2026-11-26: Owner-requested prioritization review; renumbered from audit-hardening 11 to 14. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
- 2026-11-26: Individual planning review by a dedicated reviewer: approved with no blocking findings in priority, scope, dependencies or references. Implementation criteria and any outstanding policy decisions remain open.
