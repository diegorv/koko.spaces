# Brief: koko.spaces (product context and early decisions)

> Historical. This is the brief the project started from (2026-11-17). [UX decisions](ux-decisions.md) superseded it where they differ, and the menu names, hotkey set and some decisions below changed later. For current behavior see the [as-built spec](../spec/README.md).


## Product

koko.spaces is a native macOS menu-bar app (Swift) that replaces AeroSpace for one user (an experienced developer, Apple silicon MacBook Air M4, macOS 26, Swift 6.4 + Xcode installed). AeroSpace's tiling works but its UX (editing a TOML file, keyboard-only) is what the user hates. koko.spaces must NOT depend on AeroSpace. Native macOS Spaces are ruled out (private SkyLight APIs, fragile).

Core experience, validated by a hands-on proof of concept on 2026-11-17:
- **Zone layout** (a.k.a. zone set): a set of rectangles on a display, drawn by hand in a visual editor (click to split, drag dividers). Built-in templates too (e.g. "60 / 40").
- **Snap by dragging**: while dragging a window, the zones of that display are drawn as an overlay; dropping over a zone fits the window to it.
- **Workspace**: a named set of windows plus a zone layout per display. The user builds one by arranging windows, then saves it. It is live state, not just a snapshot.
- **Switching** workspaces AeroSpace-style: windows not in the target workspace are *parked* just off-screen in a corner of the display (AeroSpace's MacWindow.hideInCorner trick); the target workspace's windows come back to their places and its zone layout becomes active.
- **Empty desk**: park everything, so the user can open/bring apps, arrange them and save a new workspace.
- **Show all**: bring every parked window back (escape hatch).

## Decisions made at the start (do not reopen unless you find a hard blocker; then flag it)

1. Language: Swift, native AppKit/SwiftUI. Not Tauri/TS (the app's core is Accessibility, global mouse events, overlay windows).
2. New repo, from scratch: this repository (remote github.com/diegorv/koko.spaces). Issues/specs live in `.scratch/<feature>/` per docs/agents/issue-tracker.md.
3. Copy (MIT, keep the copyright notice) the good parts of Plonk: the Accessibility wrapper, coordinate helpers, screen identity, zone geometry + its tests, drag-snap state machine, zone overlay drawing, event tap, the visual zone editor. Do NOT carry over Plonk's AppDelegate god object, its global Config blob, its 650-key localization system, its settings window, DeskWatcher/DeskMemory, or the launcher-as-switching-engine.
4. A **WorkspaceState** core written fresh: a pure, unit-tested state machine with no AX/AppKit inside, persisted in its own runtime file (separate from user settings) so a crash never strands windows off-screen; crash recovery at launch.
5. Window identity: a stable per-window id via the private `_AXUIElementGetWindow` (CGWindowID), as AeroSpace and Rectangle do, plus a fingerprint (bundle id, title, frame) to re-match windows after a restart.
6. A window that opens while a workspace is active joins that workspace.
7. ⌘Tab / Dock to an app whose windows are parked: switch to the workspace that owns that window (AeroSpace behaviour), not pull it into the current one.
8. Membership is per window, not per app (Chrome window 1 in workspace A, Chrome window 2 in workspace B must work).
9. Parking picks a corner clear of neighbouring displays (AeroSpace logic), works with multiple monitors.
10. Window AX work runs off the main thread; the UI never freezes on a hung app.
11. Menu-bar-centric UX: workspace list with a check on the active one, "New empty desk", "Save current as…", "Layout for this workspace ▸", "Show all". Minimal hotkeys: ⌃⌥⌘1…9 to switch, ⌃⌥⌘0 show all (from the PoC). Zones appear on drag without holding a modifier.
12. Stable code-signing identity for dev builds so the Accessibility permission survives rebuilds.
13. Swift 6 language mode with strict concurrency from day one.
14. Tests: the project must have a real test setup from ticket 01 so the relay-lite plugin's checks (setup, typecheck, testFile <file>, suite) can run.

15. Tickets are grouped into evolutionary MVP phases: MVP 01, MVP 02, … Each phase ends with something the user can install and use daily, and each later phase builds on the previous one. MVP 01 is the smallest daily-usable app, not a demo.
16. The user has never written Swift (background: TypeScript, Rust/Tauri). The project must follow current Swift best practices, idioms, patterns and testing, because the codebase is also how they will learn the language. Prefer clear, idiomatic, well-tested code over cleverness; choices should be the ones an experienced Swift/macOS engineer would make in 2026.

## Proof-of-concept lessons (hands-on session, 2026-11-17)

- Works and the user liked it: dragging into zones, drawing a custom layout, saving a workspace and having apps return to place, ⌃⌥⌘ switching with parking, empty desk, per-workspace zone layouts.
- Confusing: too many similar hotkeys (⌃⌥N zone, ⌃⌥⇧N layout, ⌃⌥⌘N workspace); zones only appeared while holding ⇧ (default `zonesRequireShift = true`); saving a workspace is buried in a settings page; "save" originally captured every window including other workspaces' ones.
- Permission pain: an app run from /tmp never appeared in the Accessibility list (not registered with LaunchServices); after granting, the app had to be restarted before global mouse monitors received events; with ad-hoc signing every rebuild revoked the permission.
- Bugs found by review of the PoC's bolt-on switching: parked state memory-only (crash strands windows); parking always bottom-right (lands on a neighbour monitor); rapid switching drops the second switch (launcher busy); AX walk on the main thread; display change restores parked windows (Plonk's desk restore + restorePlacements ignore parking); window identity by app + AX index (unstable); unpark on any app activation; global NSEvent hotkey monitor cannot swallow the key.
- Drag bug found in Plonk: the dragged window is resolved from the frontmost app's focused window at drag start, so dragging a background window can miss; use the window under the cursor at mouse-down. Pressing the modifier while not moving the mouse shows nothing.

