# 19: Decide which foreground intents supersede pending focus

**What to build:** A bounded event contract for the pending-focus fix, based on demonstrable newer foreground evidence and explicit handling of ambiguous notifications.

**Files:** .scratch/audit-hardening/issues/19-decide-foreground-focus-supersession.md, docs/spec/switching-and-show-all.md, docs/spec/parking-and-rescue.md

**Blocked by:** none

**Status:** resolved

**Priority:** P3

## Evidence and scope

The audit reproduced pending focus A executing after accepted shown-window activation B. However, an activation event can originate from background AX notifications, and an ordinary observation can merely report focus that predates the request for A. Cancelling on every activation or focus-state change would introduce new bugs.

Related contracts: daily-workflow-gaps Issue 22's stale-activation protection and existing background-focus limitations. This is not a request to remove those protections.

## Scheduling and scope limits

Deferred preparation for the focus fix. Limit the contract to concrete event sequences and demonstrable foreground evidence; do not redesign all Accessibility focus attribution.

## Acceptance criteria

- [x] Define the evidence and ordering that qualifies a newer foreground intent in the sequences below. Preserve current behavior for ambiguous notifications and state that limitation; a complete taxonomy of Accessibility events is out of scope.
- [x] Specify outcomes for old observation after explicit focus, old activation before switch, genuine activation after switch, and background main/focused-window notifications.
- [x] Cover observation-before-activation where the accepted activation produces no focus-state delta, and pending activation of Koko itself.
- [x] Distinguish pending focus cancellation from a focus operation already issued to macOS; do not promise retroactive cancellation.
- [x] Provide deterministic event sequences and expected calls suitable for fake-window-system tests; identify any platform assumption needing a separate hand check.
- [x] Record the bounded contract for Issue 20. Obtain owner approval only for an actual ambiguous product-policy change; this ticket must not expand into a general focus redesign.

## Comments

- 2026-11-26: Owner-requested prioritization review; renumbered from audit-hardening 12 to 19. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
- 2026-11-26: Individual planning review by a dedicated reviewer: approved with no blocking findings in priority, scope, dependencies or references. Implementation criteria and any outstanding policy decisions remain open.
- 2026-11-26: Bounded contract delivered locally after independent approval at `a2cf764`. Original notification order/PID plus fresh shown-window confirmation qualify newer foreground intent; stale, AX-only and possible native-feedback cases retain existing behavior. Eight deterministic sequences cover Issue 20, with pending-only cancellation before persistence. No new ambiguous product-policy choice was required, so no additional owner approval was requested. Documentation-only diff and review lint passed; no runtime changes or push. Actual macOS notification ordering remains an owner hand check for Issue 20.
