# 20: New foreground intent supersedes older pending focus

**What to build:** A qualified newer foreground choice keeps the keyboard instead of being overridden by an older focus effect still waiting to execute.

**Files:** .scratch/audit-hardening/issues/20-new-foreground-intent-supersedes-pending-focus.md, Sources/KokoPlatform/Observing/LiveObservationTriggers.swift, Sources/KokoPlatform/Accessibility/AccessibilityWatcher.swift, Sources/KokoPlatform/Engine/Engine+Observing.swift, Sources/KokoPlatform/Engine/Engine.swift, Sources/KokoPlatform/Engine/EffectDispatcher.swift, Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Events/Observation.swift, Sources/KokoPlatform/WindowSystem/WindowSystem.swift, Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift, Tests/KokoPlatformTests/Support/FakeWindowSystem.swift, Tests/KokoPlatformTests/EngineObservingTests.swift, Tests/KokoPlatformTests/EngineDispatchTests.swift, docs/spec/focus-border.md, docs/spec/switching-and-show-all.md, docs/spec/parking-and-rescue.md

**Blocked by:** 19

**Status:** ready-for-human

**Priority:** P3

## Evidence and scope

Production reducer/dispatcher probes held a restore for app A with focus A pending, accepted shown-window B in another app, then observed focus A run anyway. Merely comparing focus state before/after activation misses the case where an observation already recorded B. Apply Issue 19's attribution contract rather than cancelling all activations indiscriminately.

## Scheduling and scope limits

Deferred behind deterministic product bugs; raise priority with observed keyboard stealing. Preserve current behavior for explicitly documented ambiguous notifications.

## Acceptance criteria

- [x] A regression gates A before its pending focus starts, accepts a qualifying newer foreground B, drains and proves obsolete focus A is never invoked while required moves still complete.
- [x] Handle observation-before-activation with no state delta, cross-app lanes and pending activation of Koko itself.
- [x] Invalidate pending focus before a persistence suspension can allow it to execute.
- [x] Preserve intended explicit focus/switch behavior across incidental observations, rejected stale activations, background notifications and Koko-generated feedback as defined in Issue 19.
- [x] Retain latest-focus coalescing and restore-before-focus ordering. An unrelated window move does not incorrectly cancel legitimate focus.
- [x] Exercise Engine and dispatcher integration with deterministic fake services; keep already-issued focus behavior explicitly outside the pending-cancellation guarantee.

E2E: day-02, day-03

## Manual checks

- Use [a real Command-Tab](../../../docs/manual-checks.md#9-a-real-tab) for the platform assumptions identified in Issue 19. The listed scenarios check ordinary focus behavior; controlled pending-focus ordering and ambiguous-notification refusals are proved with fake services.

## Comments

- 2026-11-26: Owner-requested prioritization review; renumbered from audit-hardening 13 to 20. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
- 2026-11-26: Individual planning review by a dedicated reviewer: approved with no blocking findings in priority, scope, dependencies or references. Implementation criteria and any outstanding policy decisions remain open.

- 2026-11-26, local coordinated delivery of 16/18/20. The approved Issue 19 evidence contract removes obsolete queued focus before persistence without canceling required moves or issued native focus. The suspended-write regression went red then green and stale/AX/feedback controls pass; independently approved at bd9fc88. Owner day-02/day-03 and Command-Tab notification check remain pending. Full suite: Swift 1,771; Bun 577 passed, one compiled-native selftest skipped; TypeScript/build/lint passed. Local squash only; no push. Live checks were not run during implementation. See [delivery evidence](../work/20/delivery.md).
