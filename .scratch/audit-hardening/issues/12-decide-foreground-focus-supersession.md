# 12: Decide which foreground intents supersede pending focus

**What to build:** A precise event contract identifying when a newer foreground choice invalidates older queued focus without confusing observations, background notifications or Koko's own effects with user intent.

**Files:** .scratch/audit-hardening/issues/12-decide-foreground-focus-supersession.md, docs/spec/switching-and-show-all.md, docs/spec/parking-and-rescue.md

**Blocked by:** none

**Status:** needs-info

**Priority:** P2

## Evidence and scope

The audit reproduced pending focus A executing after accepted shown-window activation B. However, an activation event can originate from background AX notifications, and an ordinary observation can merely report focus that predates the request for A. Cancelling on every activation or focus-state change would introduce new bugs.

Related contracts: daily-workflow-gaps Issue 22's stale-activation protection and existing background-focus limitations. This is not a request to remove those protections.

## Acceptance criteria

- [ ] Define the evidence and ordering that qualifies a newer foreground intent, distinguishing direct notifications, scan-derived results and effect feedback.
- [ ] Specify outcomes for old observation after explicit focus, old activation before switch, genuine activation after switch, and background main/focused-window notifications.
- [ ] Cover observation-before-activation where the accepted activation produces no focus-state delta, and pending activation of Koko itself.
- [ ] Distinguish pending focus cancellation from a focus operation already issued to macOS; do not promise retroactive cancellation.
- [ ] Provide deterministic event sequences and expected calls suitable for fake-window-system tests; identify any platform assumption needing a separate hand check.
- [ ] Resolve the contract with owner approval where behavior is ambiguous, so Issue 13 has no unspecified attribution policy.
