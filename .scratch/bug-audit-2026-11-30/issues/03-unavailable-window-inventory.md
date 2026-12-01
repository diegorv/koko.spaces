# 03. Preserve the desk when CoreGraphics cannot enumerate windows

**Status:** ready-for-agent

**Blocked by:** none

Priority: High (loss of persisted membership and placements)

## Problem

At `4c3bf683`, a failed full CoreGraphics window-list read becomes a successful empty inventory. An unlocked running session with a main display can forget the open windows' keys, members and placements. The next runtime write can persist the loss. Same-boot relaunch uses the missing inventory to reject existing bindings even before the routine scan guards run. Production frequency has not been measured.

## Expected behavior

An unavailable inventory defers the full observation or launch. The next successful inventory resumes processing, including when it contains zero windows or the same IDs as the last good one. Quitting while launch awaits a usable inventory preserves the saved desk.

## Affected files

The platform reader, window-system protocol and live implementation, Engine observation/launch/trust/quit coordination, the debug front-window probe and platform test fakes. The [discovery](../work/03/discovery.md) names files, symbols and commit order. [Evidence](../work/03/evidence.md) · [Independent validation](../work/03/validation.md)

## Acceptance criteria

- [ ] The real full reader's conversion distinguishes nil from a present empty array. A failed cheap ID poll preserves the baseline. A genuine closure still removes its member.
- [ ] One failed full scan between valid reads preserves window keys, member IDs, live bindings, variant placements, parked state and the durable desk. The failure dispatches no window action or paired activation.
- [ ] The next trusted polling opportunity retries a missed full scan at unchanged IDs and respects an in-flight scan. Previously captured destruction evidence reaches the next valid scan. Existing freshness rules govern activation.
- [ ] A failed initial inventory defers both first launch and same-boot recovery. The prepared state survives, and one successful launch restores retained bindings. Revocation prevents new reads until the next grant.
- [ ] Termination while waiting for a valid first inventory preserves saved runtime bytes, completes, and emits no late launch. Successful empty-inventory, removed-window, locked-session and different-boot controls retain their established behavior.
- [ ] The front-window debug action reports an unavailable read and moves no window.
- [ ] Future owner sign-off checks ordinary startup and parked windows across switches. Fault injection and exact membership comparisons belong to the platform regression tests.

E2E: quick, day-02

## Comments

- 2026-11-30: Static review traced both loss paths. The exact failed-read trigger remains unobserved on an owner's desktop. Coordinate `Engine+Launch.swift` edits with issue 02.
