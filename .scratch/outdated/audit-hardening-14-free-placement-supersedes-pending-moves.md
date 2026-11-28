# 14: An accepted free placement supersedes older pending moves

**What to build:** An older move still waiting in an app's effect queue cannot undo a later accepted free placement for that window.

**Files:** .scratch/audit-hardening/issues/14-free-placement-supersedes-pending-moves.md, Sources/KokoPlatform/Engine/EffectDispatcher.swift, Sources/KokoPlatform/Engine/Engine.swift, Sources/KokoCore/Drag/WorkspaceState+Pointer.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Tests/KokoPlatformTests/EngineDispatchTests.swift, Tests/KokoPlatformTests/EnginePointerTests.swift, Tests/KokoCoreTests/DropTests.swift, Tests/KokoCoreTests/CrossingDisplaysTests.swift, Tests/KokoCoreTests/ZoneResizeTests.swift, docs/spec/zones-drag-and-snap.md, docs/spec/parking-and-rescue.md

**Blocked by:** none

**Status:** wontfix

**Priority:** P2

## Evidence and scope

Production reducer/dispatcher probes held one window's restore, queued another window's restore and accepted a later free drop returning no replacement effect. The old queued restore subsequently moved the dropped window back. Its newer placement survived and a later workspace switch recovered it; permanent placement loss was not established.

Related contracts: daily-workflow-gaps Issue 14 and existing latest-effect coalescing. This ticket covers pending work, not a promise to recall an already-issued native operation.

## Scheduling and scope limits

Next product interaction fix. Invalidate pending work only; cancellation of native operations already issued and universal physical convergence are out of scope.

## Acceptance criteria

- [x] Start with a regression proving the target's old move is pending, not executing, behind a gated call; accept a free drop through Engine pointer handling, drain and assert the old target move never reaches the window system.
- [x] Supersede obsolete pending work before the accepted intent's persistence await can let that work escape. Keep physical replacement effects ordered after required persistence.
- [x] Preserve the dropped physical frame, recorded shown frame and free placement; subsequent observations and an away/back switch retain the accepted placement.
- [x] Cover effect-free free resize and cross-display free placement where they use the same acceptance contract; unaccepted gestures do not invalidate work.
- [x] Preserve unrelated windows' effects, current-operation completion, snap/bar-correction replacement effects and pending/current/landed-move observation protections.
- [x] Document and test the distinction for an already-started move. Do not silently expand this ticket into corrective convergence for in-flight native operations.

E2E: zones-01, zones-02, displays-01

## Comments

- 2026-11-26: Owner-requested prioritization review; renumbered from audit-hardening 11 to 14. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
- 2026-11-26: Individual planning review by a dedicated reviewer: approved with no blocking findings in priority, scope, dependencies or references. Implementation criteria and any outstanding policy decisions remain open.
- 2026-11-26, regression and review. The regression at `01819509` reproduced an older queued restore undoing a later free placement. The corrected dispatch checks cover move, resize and crossing, including a native operation already in flight. All three independent review rounds approved the change.
- 2026-11-26, local delivery. The first batch suite stopped on the Issue 12 template receipt checks. After the receipt fix, the complete suite passed at `4042f459` with 1,775 Swift tests and 541 Bun tests. Bun skipped the compiled native selftest. TypeScript, the configured Swift build and repository lint passed. Owner AFK verification is pending for zones-01, zones-02, displays-01. [Full suite log](/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/audit-hardening/10-14-deliver-2.log).
- 2026-11-28: its code is on main (merged); the owner closed the open validation as wontfix and moved it to `.scratch/outdated/`, so audit-hardening could be archived.
