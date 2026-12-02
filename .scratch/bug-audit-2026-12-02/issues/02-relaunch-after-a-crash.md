# 02: koko comes back by itself after a crash

**What to build:** When koko exits abnormally, launchd starts it again, so launch recovery brings the parked windows back without the owner noticing the crash first. A Quit from the status menu (a clean exit) leaves koko stopped.

**Blocked by:** None (can start immediately).

Status: needs-triage
Source: bug audit 2026-12-02 (engine area; a second reading confirmed the gap)

## Problem and evidence

`Sources/KokoPlatform/LoginItem/LiveLoginItemService.swift:8` registers only `SMAppService.mainApp`, which starts koko at login and has no KeepAlive. Nothing else in `Sources` restarts koko. `docs/spec/persistence-and-recovery.md:256` lists "After a crash, parked windows stay off-screen until koko is started again" as not covered, as a consequence of ADR-0005, not as a decision against restarting. ADR-0005 makes launch recovery idempotent, so a relaunch is safe. `Sources/KokoPlatform/HUD/LiveHUD.swift:36-41` records a past AppKit exception that ended koko.

Until the owner notices and relaunches koko, every window of every hidden workspace stays a sliver at its parking corner. koko is now the owner's only window manager (AeroSpace is no longer installed), so nothing else brings them back.

This is an improvement, not a bug: the owner decides whether an automatic restart is wanted.

## Acceptance criteria

- [ ] After koko is killed with SIGKILL, or traps, it runs again within the throttle interval, and launch recovery restores the active workspace's parked windows.
- [ ] Quit from the status menu leaves koko stopped, and so does a logout.
- [ ] A crash loop is throttled and never runs two copies (single instance still holds).
- [ ] The login item row in Settings and its status still read correctly.
- [ ] `docs/spec/menu-bar-and-login.md` and `persistence-and-recovery.md:256` describe the restart.
- [ ] A hand check in `docs/manual-checks.md`: kill koko with a hidden workspace holding windows, and see them come back.

A possible shape: a LaunchAgent in the bundle, registered through `SMAppService.agent`, with `KeepAlive` `{SuccessfulExit: false}` and a `ThrottleInterval`.

## Comments

- 2026-12-02: Found by a static audit at `de420a07`. The crash trigger itself is hypothetical; the gap is that no restart path exists.
