# 01: Show All and Quit bring back a window a failed restore left at its park point

**What to build:** Show All and Quit also restore a window koko holds as shown when an observation saw it at its own park point (its restore failed or was ignored). koko still makes no automatic repair while it runs.

**Blocked by:** None (can start immediately).

Status: ready-for-agent
Original audit number: 13
Priority: owner-prioritized (2026-12-01). Needs a restore that fails and an app that answers again; the owner has logged one failed move so far (Calculator, nothing visibly wrong).

## Problem and evidence

A switch marks a member shown before its restore runs (`Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:294`). If the restore fails, the dispatcher only logs it (`EffectDispatcher.swift:274`) and the state keeps `.shown(lastShown)`. The next observation's `refresh` forgets the pending restore (`WorkspaceState+Observed.swift:652-653`), sees the window at its park point and returns `.stays` without recording anything (`:683-686`). The detector `windowsLeftAtParkPoint` (`:777-795`) is a query the Engine runs on the pre-observation state and only logs (`Engine.swift:509`, `:216-219`). Show All (`WorkspaceState+ShowAll.swift:11-16`) and Quit (`WorkspaceState+Relaunch.swift:271-276`) both call `restoreEveryParkedWindow`, which picks only `.parked` windows (`ShowAll.swift:38`). So the window stays a sliver at the parking corner, even after Quit.

Re-run at `b06c2ce9` (Sources unchanged since the audit): `AuditShownAtParkOnQuitTests` passes its `windowsLeftAtParkPoint(in:) == [key]` check and fails at line 24, Quit sends no restore. It drives the real reducer (`handle`) with a switch, `parkLanded` and `observed`; only the failed restore is simulated. Single display.

This narrows a recorded decision. `docs/spec/parking-and-rescue.md:133-137` documents the behaviour and `:160` lists repair as Not covered because the owner chose report only (hardening E3, `.scratch/archived/mvp-01-hardening/spec.md:37`). Taken here as: E3 still forbids automatic repair while running; an explicit Show All or Quit is the escape hatch the GLOSSARY and story 80 (`.scratch/archived/mvp-01-one-display/spec.md:147`, Quit brings every window back) promise. Owner to confirm (question 1 in the discovery).

The clean-shutdown flag is not part of the problem: launch ignores it (`persistence-and-recovery.md:83`, `:294`); it only skips invariant 4 after a quit and gates the variant-mirror retry.

[Discovery](../work/01/discovery.md) · [Investigation and reproduction](../work/evidence/audit_switch_send.md) · [Validation ledger](../work/validation.md)

## Acceptance criteria

- [ ] An observation that answers for a window koko holds as shown and sees it at its park point (the existing `isAtParkPoint`, 2 pt on each axis) records that evidence for the window. Windows koko is still moving are never marked (`refresh` already returns early at `:651`), nor are left-alone windows.
- [ ] Show All and Quit restore every window with that evidence to its recorded shown frame, exactly once per window, in the same restore list as the parked windows. A window 3 pt away from its park point is not restored.
- [ ] The evidence is cleared when a later observation sees the window anywhere else, when koko sends the window any restore or park (`WorkspaceState+Handle.swift:47-49`), on a display change, on a re-bind (tab swap, new window ID) and when the window or its process goes.
- [ ] Hidden workspaces' windows are still parked again when Show All ends.
- [ ] `cleanShutdown` stays true after Quit. The termination log names each window the quit restored this way.
- [ ] Quit still answers termination within the 3 s limit when the stuck window's app hangs (extend the "at logout with one app hung" Engine test).
- [ ] The evidence is not part of the revision key (`ReadModelTests` "park frames, park points, titles and bindings stay out of the revision key").
- [ ] Existing assertions stay as they are (see the storage default in the discovery).
- [ ] Spec updated: `parking-and-rescue.md:133-137` and `:160` (Not covered narrows to repair while running), `permissions-and-setup.md:98`, `:143`, `:175`, and the Quit/logout lines in `persistence-and-recovery.md:43`, `:51` and the Show All section of `switching-and-show-all.md` where they say only parked windows are restored.
- [ ] A hand check is added to `docs/manual-checks.md` (procedure in the discovery).
- Multi-display: core tests include one two-display row (a park point on a neighbour display's edge). Engine tests use one display. Nothing here is hand-checked with two displays. The blind spot where a park frame is adopted as the placement (`Observed.swift:656`, open point in `zones-drag-and-snap.md:219`) is out of scope.

Desk behaviour that only hands can check: see the new entry in `docs/manual-checks.md`. No `E2E:` line: `day-05` is not in the quick profile, has no implementation, and a live run cannot make an app ignore a restore.

## Comments

- 2026-12-01: Audited at 8a893529923ce3ef7d343f73a1893a4cae272249. Reproduction uses synthetic inputs or temporary files. No product fix or live E2E was performed.
- 2026-12-01: Owner approved the fourteen-ticket breakdown and publication in the conversation ("Publicar os 14 tickets").
- 2026-12-01: Refined after an independent ticket review, a regression-risk review and a discovery pass that re-ran the reproduction at `b06c2ce9` and prototyped the fix (22 lines in 4 files; the audit test passed; then discarded). Changes: the clean-shutdown criterion became "stays true, log the restores"; the E2E line became a manual check; the spec lines to change and the must-keep behaviours were added. Owner prioritized this ticket with 03, 11 and 12; implementation not started.
