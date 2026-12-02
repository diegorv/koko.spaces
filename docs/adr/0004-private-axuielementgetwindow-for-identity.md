# 4. Use the private `_AXUIElementGetWindow` for window identity

Status: accepted. Its fingerprint sentence is superseded by [ADR-0015](0015-waiting-places-live-beside-members.md).

## Context

Membership is per window, so koko must tell windows apart reliably, including two windows of the same app. The PoC identified windows by app plus their index in the Accessibility window list, which changes whenever a window is raised. The public API offers no stable id for an AX window, and `AXUIElement` values make poor keys (equal elements can hash differently).

## Decision

The live identity of a window is its CoreGraphics window id, read with the private but exported `_AXUIElementGetWindow`, declared in a small C header as AeroSpace, Rectangle and yabai do. It is combined with the process id and process start time into a live binding. The core never stores the CG id as the identity itself: it uses its own window key and treats the live binding as replaceable, so a native-tab swap (exactly one id of an app disappears and exactly one appears in the same observation) re-points the same window key. A fingerprint (bundle id, last non-empty title) is kept for re-matching after an app or the Mac restarts (MVP 02) (superseded: a waiting place keeps the title as a match tier, ADR-0015).

## Consequences

- Windows keep their membership across koko restarts and crashes, because CG ids survive koko's own process.
- CG ids are valid only within one boot session; the runtime state records the boot session and drops bindings from an older one.
- A private symbol can disappear in a future macOS release. If it does, the C target is the single place to change. On each new major release, verify that open windows have nonzero ids and keep them across a koko restart. [Manual check 25](../manual-checks.md#25-window-identity-on-a-new-macos-major-version)
- On macOS 26, all three windows sampled on 2026-11-18 kept their nonzero ids after koko restarted. [Archived platform check](../../.scratch/archived/mvp-01-one-display/issues/07-platform-check-on-this-mac.md#comments)
