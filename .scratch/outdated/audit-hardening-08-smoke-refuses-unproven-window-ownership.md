# 08: Smoke never claims a restored owner terminal window

**What to build:** Smoke manipulates and closes only terminal windows it can prove it created. When cold-start provenance cannot be established, it refuses instead of treating the sole restored window as test-owned.

**Files:** .scratch/audit-hardening/issues/08-smoke-refuses-unproven-window-ownership.md, scripts/smoke/kk.py, scripts/smoke/setup.py, scripts/smoke/teardown.py, scripts/smoke.sh, scripts/smoke/tests/test_window_ownership.py

**Blocked by:** none

**Status:** wontfix

**Priority:** P1

## Evidence and scope

Production acquisition/cleanup functions with fake external ports claimed a single restored Terminal or iTerm window and authorized close plus app quit. PID identity proves which process owns a window, not that smoke created it.

This follows up mvp-03-multi-display Issue 23 and protects the still-active smoke while real-e2e Issue 20's removal remains gated. Do not duplicate or prematurely perform smoke retirement.

## Scheduling and scope limits

Required before another smoke run while the old tool is used. If smoke is suspended, defer this patch; if its separately gated retirement lands first, reassess as obsolete. Do not expand or retire smoke here.

## Acceptance criteria

- [ ] A sole restored Terminal/iTerm window is never registered as smoke-owned, moved by setup or closed by cleanup.
- [ ] Prefer conservative refusal whenever creation of a fresh window is not positively established. Do not fall back to whichever candidate happens to be the only one.
- [ ] Preserve working explicit-new-window acquisition where identity is established; reject missing, multiple, delayed or otherwise ambiguous candidates.
- [ ] Revalidate window/process identity during cleanup, and do not authorize app quit merely because smoke launched the process or has no remaining recorded windows.
- [ ] Fake-port regressions exercise the actual acquisition and cleanup functions for restored-only, restored-plus-new, ambiguous and stale-identity cases for both apps.
- [ ] Report refusal clearly and retain owner windows unchanged. Record live session-restoration validation as an owner-run check rather than requiring automated interaction with existing windows.

## Comments

- 2026-11-26: Owner-requested prioritization review; renumbered from audit-hardening 10 to 08. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
- 2026-11-26: Individual planning review by a dedicated reviewer: approved with no blocking findings in priority, scope, dependencies or references. Implementation criteria and any outstanding policy decisions remain open.
- 2026-11-28: closed as wontfix by the owner and moved it to `.scratch/outdated/`, so audit-hardening could be archived.
