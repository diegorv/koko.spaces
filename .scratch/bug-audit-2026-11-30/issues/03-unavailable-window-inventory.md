# 03. Preserve the desk when CoreGraphics cannot enumerate windows

**Status:** ready-for-agent

**Blocked by:** none

Priority: High (loss of persisted membership and placements)

## Problem

At `4c3bf683`, a failed full CoreGraphics window-list read becomes a successful empty inventory. An unlocked running session with a main display can forget the open windows' keys, members and placements. The next runtime write can persist the loss. Same-boot relaunch uses the missing inventory to reject existing bindings even before the routine scan guards run. Production frequency has not been measured.

## Expected behavior

Lean scope, chosen by the owner: a failed full window-list read is never handed to the core. A failed scan is skipped and the next window-id check asks again; launch waits for a valid read. A successful read with zero windows keeps today's behaviour.

## Affected files

The platform reader, the window-system protocol and live implementation, Engine observing and launch, the debug front-window probe and the platform test fake. The [discovery](../work/03/discovery.md) has the plan and what is deferred. [Evidence](../work/03/evidence.md) · [Independent validation](../work/03/validation.md)

## Acceptance criteria

- [ ] The full reader returns nil when CoreGraphics returns nil, and `[]` for a present empty list (unit-tested through a pure function).
- [ ] One failed full scan between valid reads keeps window keys, members, placements, parked state and state.json; it sends nothing to the core and moves no window. The next window-id check tick scans again.
- [ ] A successful empty observation still removes tracked windows; a successful one missing a window removes only that window.
- [ ] A failed launch read sends no `launched` and writes nothing; launch retries every window-id check interval and, once a read succeeds, restores the saved bindings. A revocation while waiting stops the wait and the next grant launches.
- [ ] The front-window debug action reports an unavailable read and moves no window.

E2E: quick, day-02

## Comments

- 2026-11-30: Trimmed to a lean scope before implementation; the fuller design is listed as deferred in the discovery.
- 2026-11-30: Static review traced both loss paths. The exact failed-read trigger remains unobserved on an owner's desktop. Coordinate `Engine+Launch.swift` edits with issue 02.
