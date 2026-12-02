# UX decisions

The owner agreed to these flows and the roadmap in the original grilling session. At the time they superseded the [brief](brief.md) and the R1 reports wherever they differed. Later decisions are noted alongside the original proposals. For current behavior, see the [as-built spec](../spec/README.md).

User's vision, in their words (translated): "Something practical: a shortcut or a button in the app creates a new empty workspace, I pick the layout, add apps to it, another shortcut/button and done, workspace + zones saved. Everything is part of one whole, not separate features; it should be fluid. Plonk's separate 'save workspace' was bad: it doesn't let me keep the same app in two workspaces, because sometimes I want to combine apps. Apps that open several sessions in separate windows must work."

## Model
1. A workspace is always live and saves itself. There is no Save button or step. Whatever the user does in it (snap a window, change the layout, add an app) is persisted immediately. Creating a workspace = New + name. (Exception, 2026-11-23: the zone layout editor edits a draft that Done applies; see [ADR-0012](../adr/0012-zone-editor-draft-and-holes.md).)
2. Membership is per window. Two windows of one app (two terminals, two Chrome profiles) can live in different workspaces.
3. Shared windows: the same window can be a member of several workspaces, each with its own zone/frame for it. Switching takes it along and fits it into that workspace's zone; workspaces that don't include it park it. (This replaces "a window belongs to at most one workspace".) **Not built.** Each tracked window belongs to exactly one workspace today; see the glossary entry **Shared window**.
4. One desk across all displays: switching changes every display at once. (Superseded by [ADR-0010](../adr/0010-a-workspace-per-display.md): each display shows its own workspace and switches on its own.) Each workspace holds a zone layout per display (critical: the user often uses 2 monitors). (Superseded from MVP 03 Issue 12 by ADR-0010: one zone layout per workspace and display configuration.)
5. A workspace remembers one arrangement per display configuration (e.g. "MacBook + ultrawide" vs "MacBook alone"). The first time a configuration is seen the user arranges it; afterwards it switches automatically on plug/unplug.
6. Workspace numbers are fixed at creation (next free 1–9), never renumbered by name; reorder later.
7. Zones may hold several windows, overlapping; the front one shows; a hotkey cycles them (hotkey may come later).
8. Zone layouts: choosing a layout copies it into that workspace/display; editing changes only there. "Save as template" makes it reusable. No shared-library surprises. (The copy per workspace/display is superseded from MVP 03 Issue 12 by ADR-0010: one zone layout per workspace and display configuration.)
9. The original closed-app proposal offered three choices per workspace — show as missing (default), reopen automatically, or forget. **Superseded.** When an app quits, koko keeps a waiting place for each eligible window. If the app reopens, a window of its new process can recover the original workspace and placements. [ADR-0015](../adr/0015-waiting-places-live-beside-members.md) and [ADR-0016](../adr/0016-a-waiting-place-beats-an-app-rule.md).

## Flows
10. New workspace (⌃⌥⌘N or button): parks everything → asks for the name → enters build mode directly.
11. The original build-mode proposal (“modo montagem”) drew zones with a “+” on the desktop and put the name, a per-display layout picker, the closed-app setting and Done in a floating panel. It proposed entering from the menu or with ⌃⌥⌘M and leaving with Done, Esc or Enter. **Revised.** Done or the configured build-mode shortcut (⌃⌥⌘M by default) ends build mode. With no name prompt open, Esc also ends build mode and Return stays available to Spotlight. At the new-workspace name prompt, Esc or Cancel returns the build display to its previous workspace if hidden, otherwise to the lowest-numbered hidden workspace (unnumbered ones come last, in creation order). Windows that joined while the prompt was open go there before koko discards the new workspace. If every workspace is shown, the new workspace and its prompt stay open. At any other name prompt, Esc or Cancel dismisses just that prompt. The panel edits the workspace on the build display for the current display configuration. [OQ-8 and OQ-13](open-questions.md), [ADR-0010](../adr/0010-a-workspace-per-display.md) and [current build-mode controls](../spec/build-mode-and-templates.md).
12. Adding apps, both ways: drag an open window onto a zone, or click "+" on a zone, pick an app (or a running window) and koko opens/places it there. **Partly built.** Dragging a window onto a zone works; the "+" picker does not exist ([build mode spec](../spec/build-mode-and-templates.md)).
13. Bringing a window that belongs to another workspace: moves it by default; holding ⌥ on drop (or "Share" in the "+" menu) shares it instead. **Not built.** Bringing a window in always moves it; there is no share modifier ([build mode spec](../spec/build-mode-and-templates.md)).
14. Removing/moving: ⌃⌥⌘⇧1–9 sends the front window to workspace n; in build mode each window/zone has an ✕ to remove it from the workspace. **Partly built.** ⌃⌥⌘⇧1–9 send works; the build-mode ✕ is not in the panel (see [OQ-9](open-questions.md)).
15. Day to day (outside build mode): dragging any window shows the zones; dropping snaps and updates the live workspace. Holding ⇧ while dragging = free placement, and the free frame is remembered too.
16. The original proposal had a new window fill a “missing” zone in the current workspace or stay where macOS opened it, and koko would never re-arrange what the user arranged. **Revised.** While koko runs in normal view with the new-workspace name prompt closed, a returning window can fill a valid waiting place during its new process’s restore burst, even in a hidden workspace. On a settled observation in that view, koko checks app rules and seats on other displays for the remaining newcomers. A seat on another display can take a window only if no rule names its app, the window is not left alone, the workspace where it opened has no seat for the app, and the other display shows a workspace that seats the app and has no window of it yet. A window that joins the workspace shown where it opened can take its app’s seat there, including in build mode or show all. [ADR-0016](../adr/0016-a-waiting-place-beats-an-app-rule.md) and [window routing](../spec/windows-come-and-go.md).
17. The original proposal offered an “Open” button in a missing-apps HUD when entering a workspace. **Superseded.** Switching leaves closed apps alone. The Workspaces page shows the waiting count, and the HUD names the app and workspace when a window fills a place. [ADR-0015](../adr/0015-waiting-places-live-beside-members.md) and [returning windows](../spec/windows-come-and-go.md#an-app-that-relaunches-while-koko-runs-fills-its-waiting-places).
18. First launch with windows open and no workspaces: everything open becomes "Workspace 1", nothing moves.
19. ⌘Tab / Dock to an app: if the app has a visible window in the current workspace, focus it; only otherwise switch to the workspace that owns the activated window.
20. Deleting a workspace: its windows come back visible and join the current workspace. Never strand a window.

## Hotkeys (original proposal: fixed in MVP 01)
⌃⌥⌘1–9 switch · ⌃⌥⌘⇧1–9 send front window to workspace n · ⌃⌥⌘N new workspace · ⌃⌥⌘M build mode · ⌃⌥⌘0 show all. All via Carbon RegisterEventHotKey (no permission, swallows the key). No Plonk ⌃⌥ / ⌃⌥⇧ zone hotkeys.

Revised 2026-11-20: configurable hotkeys shipped in MVP 02 ([MVP 02 scope](mvp-02-scope.md)); the default set is now larger, see [Send and hotkeys](../spec/send-and-hotkeys.md).

## Original roadmap

The table records the phases the owner agreed to at this session. The later MVP 02 scope changed the delivery order. Decisions 9, 16 and 17 above record what became of the original closed-app proposals. The MVP 02 row's closed-app setting, missing-apps HUD and "+" on a zone were not built, and the MVP 05 configurable hotkeys moved to MVP 02. [MVP 02 scope](mvp-02-scope.md).

The domain model is designed from day one for several displays, shared windows and remembered apps, so later phases only add behaviour, never rewrite. Each phase ends with an app the user installs and uses daily.

| Phase | Name | What the user gets |
|---|---|---|
| MVP 01 | One display, the essentials | Painless permission onboarding; menu bar (active workspace name in the bar); live per-window workspaces (each window has at most one workspace in this phase); ⌃⌥⌘N new workspace → build mode with built-in zone layout templates (halves, thirds, 60/40, grid…) and drag-a-window-into-a-zone; zones on every drag (⇧ = free placement, remembered); ⌃⌥⌘1–9 switch with parking; ⌃⌥⌘⇧1–9 send window; ⌃⌥⌘0 show all; new window joins the active workspace; first launch = "Workspace 1"; delete → windows to current; ⌘Tab rule; runtime state file + crash recovery; re-match existing windows after koko itself restarts; launch at login (off by default). MAIN DISPLAY ONLY: windows on any other display are ignored entirely (never parked, never members). Closed app = its window simply leaves the workspace. |
| MVP 02 | Apps that come back | A zone remembers its app; per-workspace closed-app setting (show missing [default] / reopen / forget); missing-apps HUD with Open; "+" on a zone to pick and launch an app; re-match windows by fingerprint after the apps or the Mac restart. |
| MVP 03 | Several displays | Zone layout per display; parking corner clear of neighbour displays; one arrangement per display configuration, auto-switching on plug/unplug; second-display windows become members. Replanned on 2026-11-21 as a workspace per display: see [ADR-0010](../adr/0010-a-workspace-per-display.md) and [`mvp-03-scope.md`](mvp-03-scope.md). |
| MVP 04 | Edit and share | Visual zone layout editor (trimmed Plonk port); save layout as template; shared windows (⌥ on drop / "Share" in "+"; not built); cycle overlapping windows in a zone. |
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
