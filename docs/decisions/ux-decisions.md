# UX decisions (user-confirmed in a grilling session; these override BRIEF.md and every R1 report where they differ)

User's vision, in their words (translated): "Something practical: a shortcut or a button in the app creates a new empty workspace, I pick the layout, add apps to it, another shortcut/button and done, workspace + zones saved. Everything is part of one whole, not separate features; it should be fluid. Plonk's separate 'save workspace' was bad: it doesn't let me keep the same app in two workspaces, because sometimes I want to combine apps. Apps that open several sessions in separate windows must work."

## Model
1. A workspace is always live and saves itself. There is no Save button or step. Whatever the user does in it (snap a window, change the layout, add an app) is persisted immediately. Creating a workspace = New + name. (Exception, 2026-11-23: the zone layout editor edits a draft that Done applies; see [ADR-0012](../adr/0012-zone-editor-draft-and-holes.md).)
2. Membership is per window. Two windows of one app (two terminals, two Chrome profiles) can live in different workspaces.
3. Shared windows: the same window can be a member of several workspaces, each with its own zone/frame for it. Switching takes it along and fits it into that workspace's zone; workspaces that don't include it park it. (This replaces "a window belongs to at most one workspace".)
4. One desk across all displays: switching changes every display at once. (Superseded by [ADR-0010](../adr/0010-a-workspace-per-display.md): each display shows its own workspace and switches on its own.) Each workspace holds a zone layout per display (critical: the user often uses 2 monitors). (Superseded from MVP 03 Issue 12 by ADR-0010: one zone layout per workspace and display configuration.)
5. A workspace remembers one arrangement per display configuration (e.g. "MacBook + ultrawide" vs "MacBook alone"). The first time a configuration is seen the user arranges it; afterwards it switches automatically on plug/unplug.
6. Workspace numbers are fixed at creation (next free 1–9), never renumbered by name; reorder later.
7. Zones may hold several windows, overlapping; the front one shows; a hotkey cycles them (hotkey may come later).
8. Zone layouts: choosing a layout copies it into that workspace/display; editing changes only there. "Save as template" makes it reusable. No shared-library surprises. (The copy per workspace/display is superseded from MVP 03 Issue 12 by ADR-0010: one zone layout per workspace and display configuration.)
9. Closed apps: a per-workspace setting with three options: show as missing (default), reopen automatically, forget. A zone remembers "the Chrome goes here" so closing the app doesn't remove it from the workspace (unless set to forget).

## Flows
10. New workspace (⌃⌥⌘N or button): parks everything → asks for the name → enters build mode directly.
11. Build mode ("modo montagem") is on the real desktop, not a settings window: the zones are drawn on screen with a "+" on each; a floating panel holds the layout picker per display, the name, the closed-app setting and a "Done" button. Enter with ⌃⌥⌘M (or the menu); leave with Done, Esc or Enter (everything is already saved). (The layout picker per display is superseded from MVP 03 Issue 12 by ADR-0010: one zone layout per workspace and display configuration.)
12. Adding apps, both ways: drag an open window onto a zone, or click "+" on a zone, pick an app (or a running window) and koko opens/places it there.
13. Bringing a window that belongs to another workspace: moves it by default; holding ⌥ on drop (or "Share" in the "+" menu) shares it instead.
14. Removing/moving: ⌃⌥⌘⇧1–9 sends the front window to workspace n; in build mode each window/zone has an ✕ to remove it from the workspace.
15. Day to day (outside build mode): dragging any window shows the zones; dropping snaps and updates the live workspace. Holding ⇧ while dragging = free placement, and the free frame is remembered too.
16. New window opening while in a workspace: joins it; if the workspace has a "missing" zone waiting for that app, it fills it; otherwise it stays where macOS opened it. koko never re-arranges what the user arranged. (Amended by daily-workflow-gaps Issues 03 and 18: an app rule, or a seat in the workspace another display shows, sends the new window there.)
17. Missing apps on entering a workspace (setting = show): a discreet HUD "Chrome and Slack missing — Open", fades after a few seconds; clicking opens and fits them.
18. First launch with windows open and no workspaces: everything open becomes "Workspace 1", nothing moves.
19. ⌘Tab / Dock to an app: if the app has a visible window in the current workspace, focus it; only otherwise switch to the workspace that owns the activated window.
20. Deleting a workspace: its windows come back visible and join the current workspace. Never strand a window.

## Hotkeys (MVP 01, fixed; configurable in MVP 02)
⌃⌥⌘1–9 switch · ⌃⌥⌘⇧1–9 send front window to workspace n · ⌃⌥⌘N new workspace · ⌃⌥⌘M build mode · ⌃⌥⌘0 show all. All via Carbon RegisterEventHotKey (no permission, swallows the key). No Plonk ⌃⌥ / ⌃⌥⇧ zone hotkeys.

## Phasing decided (user-confirmed; supersedes any earlier phasing)
The domain model is designed from day one for several displays, shared windows and remembered apps, so later phases only add behaviour, never rewrite. Each phase ends with an app the user installs and uses daily.

| Phase | Name | What the user gets |
|---|---|---|
| MVP 01 | One display, the essentials | Painless permission onboarding; menu bar (active workspace name in the bar); live per-window workspaces (each window has at most one workspace in this phase); ⌃⌥⌘N new workspace → build mode with built-in zone layout templates (halves, thirds, 60/40, grid…) and drag-a-window-into-a-zone; zones on every drag (⇧ = free placement, remembered); ⌃⌥⌘1–9 switch with parking; ⌃⌥⌘⇧1–9 send window; ⌃⌥⌘0 show all; new window joins the active workspace; first launch = "Workspace 1"; delete → windows to current; ⌘Tab rule; runtime state file + crash recovery; re-match existing windows after koko itself restarts; launch at login (off by default). MAIN DISPLAY ONLY: windows on any other display are ignored entirely (never parked, never members). Closed app = its window simply leaves the workspace. |
| MVP 02 | Apps that come back | A zone remembers its app; per-workspace closed-app setting (show missing [default] / reopen / forget); missing-apps HUD with Open; "+" on a zone to pick and launch an app; re-match windows by fingerprint after the apps or the Mac restart. |
| MVP 03 | Several displays | Zone layout per display; parking corner clear of neighbour displays; one arrangement per display configuration, auto-switching on plug/unplug; second-display windows become members. Replanned on 2026-11-21 as a workspace per display: see [ADR-0010](../adr/0010-a-workspace-per-display.md) and [`mvp-03-scope.md`](mvp-03-scope.md). |
| MVP 04 | Edit and share | Visual zone layout editor (trimmed Plonk port); save layout as template; shared windows (⌥ on drop / "Share" in "+"); cycle overlapping windows in a zone. |
| MVP 05 | Polish | Visual workspace switcher (thumbnails); configurable hotkeys. |

Note: an earlier answer put the zone editor in MVP 02; the user then accepted this roadmap with "Apps that come back" as MVP 02, so the editor is MVP 04.

## Technical decisions
- Bundle id: dev.diegorv.koko-spaces (permanent).
- Dev signing identity: Developer ID Application when the keychain has one, so a local build keeps the Nightly's Accessibility grant, else Apple Development (auto-detected, KOKO_SIGN_IDENTITY override; no names/team ids committed). Installed in /Applications, where the Nightly .dmg goes.
- Language: 100% Swift. The TS/Tauri PoC is a source of requirements and lessons only, never code.

## Assumed defaults (not asked; flag if the reviewers disagree)
- Launch at login: off by default, a menu checkbox (SMAppService), MVP 01.
- "Show all" (⌃⌥⌘0) is a temporary view; switching to any workspace ends it.
- Rename/reorder workspaces from the build-mode panel and the menu.
- Accessibility is the only permission requested.
