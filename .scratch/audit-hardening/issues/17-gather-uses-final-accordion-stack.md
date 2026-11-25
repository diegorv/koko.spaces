# 17: Gather lays out the completed accordion stack

**What to build:** Gathering multiple seated apps into an accordion zone places every affected window using the final stack, not an intermediate stack that existed partway through gathering.

**Files:** .scratch/audit-hardening/issues/17-gather-uses-final-accordion-stack.md, Sources/KokoCore/Workspace/WorkspaceState+Seats.swift, Tests/KokoCoreTests/GatherTests.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, docs/spec/build-mode-and-templates.md, docs/spec/zones-drag-and-snap.md

**Blocked by:** none

**Status:** ready-for-agent

**Priority:** P2

## Evidence and scope

A production-core probe gathered two apps into an empty horizontal zone: the first restore used the one-window width, while the second used the final two-window width. Postprocessing preserved the earlier restore, and later observations did not repair it. Follow-up to daily-workflow-gaps Issue 05 and archived explicit-seats Issue 02.

## Acceptance criteria

- [ ] Gather two or more distinct seated apps into one empty accordion; all recorded frames and emitted restores match the completed stack in ascending window-key order.
- [ ] Cover horizontal and vertical directions, reversed seat/key ordering and an already-occupied destination stack, including insertion before existing keys.
- [ ] Through fake window-system execution, verify one final restore per affected window and no need for later observations to repair geometry.
- [ ] Exercise panel and CLI gather paths. Preserve ordinary zones, single arrivals, zero/constrained padding and report-only app size refusal behavior.
- [ ] Retain one eligible lowest-key window per app, existing-app exclusion, left-alone exclusion and refusal to gather from another shown workspace.
- [ ] Preserve seats, member identity and source placement memory; gather focuses nothing, variant changes alone gather nothing, and repeated gather remains a no-op.
