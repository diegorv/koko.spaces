# 10: Gather lays out the completed accordion stack

**What to build:** Gathering multiple seated apps into an accordion zone places every affected window using the final stack, not an intermediate stack that existed partway through gathering.

**Files:** .scratch/audit-hardening/issues/10-gather-uses-final-accordion-stack.md, Sources/KokoCore/Workspace/WorkspaceState+Seats.swift, Tests/KokoCoreTests/GatherTests.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, docs/spec/build-mode-and-templates.md, docs/spec/zones-drag-and-snap.md, Sources/KokoCore/Workspace/Workspace.swift, Sources/KokoCore/Workspace/WorkspaceState+Membership.swift

**Blocked by:** none

**Status:** wontfix

**Priority:** P2

## Evidence and scope

A production-core probe gathered two apps into an empty horizontal zone: the first restore used the one-window width, while the second used the final two-window width. Postprocessing preserved the earlier restore, and later observations did not repair it. Follow-up to daily-workflow-gaps Issue 05 and archived explicit-seats Issue 02.

## Scheduling and scope limits

Early low-cost product fix: supported Gather and accordion behavior fails without a timing race.

## Acceptance criteria

- [x] Gather two or more distinct seated apps into one empty accordion; all recorded frames and emitted restores match the completed stack in ascending window-key order.
- [x] Cover horizontal and vertical directions, reversed seat/key ordering and an already-occupied destination stack, including insertion before existing keys.
- [x] Through fake window-system execution, verify one final restore per affected window and no need for later observations to repair geometry.
- [x] Verify panel and CLI reach the corrected gather behavior, with one Engine/window-system integration regression and focused core geometry tests; do not duplicate the entire geometry matrix across interfaces. Preserve ordinary zones, single arrivals, zero/constrained padding and report-only app size refusal behavior.
- [x] Retain one eligible lowest-key window per app, existing-app exclusion, left-alone exclusion and refusal to gather from another shown workspace.
- [x] Preserve seats, member identity and source placement memory; gather focuses nothing, variant changes alone gather nothing, and repeated gather remains a no-op.

E2E: presets-01

## Comments

- 2026-11-26: Owner-requested prioritization review; renumbered from audit-hardening 17 to 10. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
- 2026-11-26: Individual planning review by a dedicated reviewer: approved with no blocking findings in priority, scope, dependencies or references. Implementation criteria and any outstanding policy decisions remain open.
- 2026-11-26, regression and review. The Gather regression at `5f60dfae` exposed intermediate accordion frames. The source placement regression at `d35013d0` verified that a gathered member also needs its previous arrangements on return. Both controls passed after the fixes. All three independent review rounds approved the change.
- 2026-11-26, local delivery. The first batch suite stopped on the Issue 12 template receipt checks. After the receipt fix, the complete suite passed at `4042f459` with 1,775 Swift tests and 541 Bun tests. Bun skipped the compiled native selftest. TypeScript, the configured Swift build and repository lint passed. Owner AFK verification is pending for presets-01. [Full suite log](/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/audit-hardening/10-14-deliver-2.log).
- 2026-11-28: its code is on main (merged); the owner closed the open validation as wontfix and moved it to `.scratch/outdated/`, so audit-hardening could be archived.
