# 13: New foreground intent supersedes older pending focus

**What to build:** A qualified newer foreground choice keeps the keyboard instead of being overridden by an older focus effect still waiting to execute.

**Blocked by:** 12 — Decide which foreground intents supersede pending focus.

**Status:** ready-for-agent

**Priority:** P2

## Evidence and scope

Production reducer/dispatcher probes held a restore for app A with focus A pending, accepted shown-window B in another app, then observed focus A run anyway. Merely comparing focus state before/after activation misses the case where an observation already recorded B. Apply Issue 12's attribution contract rather than cancelling all activations indiscriminately.

## Acceptance criteria

- [ ] A regression gates A before its pending focus starts, accepts a qualifying newer foreground B, drains and proves obsolete focus A is never invoked while required moves still complete.
- [ ] Handle observation-before-activation with no state delta, cross-app lanes and pending activation of Koko itself.
- [ ] Invalidate pending focus before a persistence suspension can allow it to execute.
- [ ] Preserve intended explicit focus/switch behavior across incidental observations, rejected stale activations, background notifications and Koko-generated feedback as defined in Issue 12.
- [ ] Retain latest-focus coalescing and restore-before-focus ordering. An unrelated window move does not incorrectly cancel legitimate focus.
- [ ] Exercise Engine and dispatcher integration with deterministic fake services; keep already-issued focus behavior explicitly outside the pending-cancellation guarantee.
