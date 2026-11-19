# MVP 01: One display, the essentials

Status: ready-for-agent

Read first: the glossary (every domain word below is used as defined there), ADRs 0001 to 0008, and the Swift guidelines (rules cited as SW-n). relay-lite hands all of them to every agent through its `docs` setting. A tag `[OQ-n]` points to decision n in the open-questions decision record, published as `docs/decisions/open-questions.md`. Every decision there is answered by the user, and the story or rule that carries the tag states the answer.

Trace tags after each user story: `[UX-n]` = user-confirmed UX decision n; `[Phase]` = the MVP 01 row of the confirmed phase table; `[Default]` = an assumed default listed with the UX decisions; `[BRIEF-n]` = earlier decision n; `[BRIEF]` = the brief's product description and the research it cites; `[Lesson]` = a proof-of-concept lesson recorded in the brief. The UX decisions are published as `docs/decisions/ux-decisions.md` and the brief as `docs/decisions/brief.md`.

## Problem Statement

The user works on a MacBook Air, often with a second monitor, and keeps several groups of windows going at once: a coding set, a browser, chat, music. Today AeroSpace keeps them apart, but every change means editing a TOML file and remembering keyboard commands. The user's first attempts at a replacement taught them three things:

- Saving a workspace as a separate step is wrong. Plonk's "save workspace" captured windows from other workspaces, was buried in a settings page, and could not keep two windows of one app in different workspaces.
- Switching must be dependable. In the proof of concept a crash left windows stranded off-screen, a quick second switch was dropped, the parking corner landed on the other monitor, and ⌘Tab pulled windows into the wrong place.
- Getting the Accessibility permission was painful: the app did not appear in the list, a rebuild revoked the grant, and the app had to be restarted after granting.

The user wants something practical and fluid: press a key, get an empty desk, pick a zone layout, put windows into zones, and be done. The workspace should simply exist from then on and keep itself up to date.

## Solution

koko.spaces is a menu-bar app. In MVP 01 it manages the main display only and does the following:

- **Live workspaces.** A workspace is a named, numbered group of windows. Whatever the user does in it (snap a window, change the zone layout, open a window) is saved immediately. There is no Save.
- **New workspace in one key.** ⌃⌥⌘N parks every window, asks for a name, and enters build mode on the real desktop. The zones are drawn on screen and a small floating panel offers built-in templates. The user drags windows into zones and presses Done (or Esc).
- **Zones on every drag.** Outside build mode, dragging any window shows the active workspace's zones. Dropping snaps the window into a zone. Holding ⇧ while dragging places it freely, and that frame is remembered too.
- **Switching.** ⌃⌥⌘1–9 switches workspaces by parking the windows that do not belong and bringing back the ones that do. ⌃⌥⌘⇧1–9 sends the front window to another workspace. ⌃⌥⌘0 shows everything.
- **Sensible defaults.** On first launch everything already open becomes "Workspace 1" and nothing moves. A new window joins the active workspace. ⌘Tab focuses a window here if there is one, and otherwise switches to where the window lives. Deleting a workspace brings its windows into the current one.
- **Safety.** The runtime state is written to disk before any window moves. After a crash, koko re-matches the windows and resumes. Quitting, or logging out, unparks everything.
- **Painless setup.** One permission (Accessibility), a setup window that explains it, no restart after granting, and a build signed with a stable identity, so the grant survives rebuilds. When macOS's own window tiling is on, koko says how to turn it off.

## User Stories

### Install and permission

1. As the user, I want koko.spaces installed as a normal app in my Applications folder by one script, so that it shows up in the Accessibility list like any other app. [Lesson] [UX tech: bundle id]
2. As the user, I want every build signed with the same Apple Development identity, auto-detected and overridable with an environment variable, so that the Accessibility grant survives every rebuild. [UX tech: signing] [BRIEF-12]
3. As the user, I want the install script to refuse to produce an ad-hoc-signed app, so that I never silently lose the permission. [Lesson]
4. As the user, I want the install script to warn me when the signing identity changed since the last install, so that I know macOS will ask for Accessibility again. [Lesson]
5. As the user, on first launch without the permission, I want one small setup window that says why koko needs Accessibility and has a button that opens the right System Settings pane, so that granting it takes seconds. [Phase] [Default: Accessibility only]
6. As the user, I want a "Reveal koko.spaces in Finder" button in the setup window, so that I can drag the app into the list if it did not appear. [Lesson]
7. As the user, I want a "Reset entry…" button that clears a stale permission entry only when I click it, so that a broken grant can be fixed without the terminal. [Lesson]
8. As the user, I want koko to start working the moment I grant the permission, with no restart, so that the first run feels immediate. [Lesson]
9. As the user, I want closing the setup window to leave koko in the menu bar showing "Accessibility permission needed", so that I can come back to it later. [Phase]
10. As the user, I want koko to stop moving windows if the permission is revoked while it runs, and to tell me in the menu that windows are parked until I grant it again, so that nothing fails silently. [Phase]
11. As the user, I want koko to ask for no permission other than Accessibility, so that setup stays one step. [Default]
12. As the user, I want a short tip after the grant ("Drag a window to see zones. Hold ⇧ to place it freely."), so that I learn the one modifier that matters. [UX-15]
13. As the user, when macOS's own window tiling (dragging to a screen edge, or ⌥-dragging) is on, I want the setup window and the menu to tell me where to turn it off in System Settings > Desktop & Dock, so that macOS's tiling does not fight koko's zones. koko never changes the setting itself. [OQ-14]

### Menu bar

14. As the user, I want the active workspace's name shown next to koko's icon in the menu bar, so that I always know where I am even though the other windows are out of sight. [Phase]
15. As the user, I want long names shortened in the menu bar, so that the notch never hides the icon. [Phase]
16. As the user, I want the menu to list my workspaces by number, with a checkmark on the active one, its ⌃⌥⌘ digit and the number of windows it holds, so that I can switch with a click, learn the hotkeys and see that koko tracks my windows. [UX-6] [Phase]
17. As the user, I want the menu to offer New workspace (⌃⌥⌘N), Arrange this workspace (⌃⌥⌘M), Show all windows (⌃⌥⌘0), Rename, Delete workspace, Launch at login and Quit, so that every action is reachable without remembering keys. [UX-10] [UX-11] [UX-20] [Default]
18. As the user, I want the menu bar to say "All windows" while show all is on, so that I know it is a temporary view. [Default: show all is temporary]
19. As the user, I want the menu icon to switch to a warning state when the permission is missing, so that a broken setup is visible. [Phase]

### First launch

20. As the user, when I start koko for the first time with windows open and no workspaces, I want everything open on the main display to become "Workspace 1" without anything moving, so that I can start using it at once. [UX-18]
21. As the user, I want Workspace 1 to start with the Halves template on the main display, so that dragging snaps to something useful straight away. [OQ-6]

### Creating a workspace and build mode

22. As the user, I want ⌃⌥⌘N (or the menu item) to park every window and give me an empty desk, so that I build the new workspace from scratch. [UX-10]
23. As the user, I want to be asked for the name right after the desk empties, with "Workspace n" pre-filled and selected, so that Return accepts the default immediately. [UX-10]
24. As the user, I want Cancel or Esc at the name prompt to discard the new workspace and bring back the one I came from, so that a mistaken ⌃⌥⌘N costs nothing. [OQ-8]
25. As the user, I want a new workspace to get the lowest free number from 1 to 9 at creation and keep it whatever I rename it to, so that my hotkeys never shift. [UX-6]
26. As the user, I want to create a tenth workspace even when 1 to 9 are taken, reachable from the menu without a hotkey, so that the limit is the keyboard's, not the model's. [OQ-7]
27. As the user, I want to enter build mode directly after naming the workspace, so that the flow is one motion from "new" to "arranged". [UX-10]
28. As the user, I want build mode to happen on the real desktop, with the zones drawn on screen and numbered, so that I arrange real windows, not a diagram. [UX-11]
29. As the user, I want a small floating panel in build mode with the workspace name, a zone layout picker for the main display and a Done button, so that everything I need is in one place. [UX-11]
30. As the user, I want to pick a built-in template (Full, Halves, Thirds, 60 / 40, 40 / 60, Quarters, Priority) and see the zones change on screen right away, so that I can try zone layouts quickly. [Phase] [UX-8]
31. As the user, I want choosing a template to copy it into this workspace only, so that changing one workspace never changes another. [UX-8]
32. As the user, when I change the zone layout, I want windows already in zones to move to the closest zone of the new zone layout, so that I do not have to re-place them. [UX-8]
33. As the user, I want to drag any window on the main display onto a zone in build mode and have it snap and join the workspace, so that adding windows is direct manipulation. [UX-12] [Phase]
34. As the user, I want a new window I open while building (from the Dock, Spotlight or the app) to join the workspace being built, so that I can add apps that were not open. [UX-16]
35. As the user, while building, I want ⌘Tab or a Dock click on an app whose windows are all parked in other workspaces to bring its window here instead of switching away, so that I can add windows that already belong elsewhere. [UX-12] [UX-13] [OQ-2]
36. As the user, I want to rename the workspace from the build-mode panel, so that names can change as the workspace evolves. [Default]
37. As the user, I want to leave build mode with Done or Esc, knowing that everything is already saved, so that leaving is never a decision. Return stays with the app I am typing in, so Spotlight still opens apps while I build. [UX-1] [UX-11] [OQ-13]
38. As the user, I want ⌃⌥⌘M (or the menu) to enter build mode for the active workspace at any time, so that rearranging later is the same flow as creating. [UX-11]

### Dragging and snapping, day to day

39. As the user, I want the active workspace's zones to appear on the main display as soon as I start moving any window, with no modifier, so that snapping is always one drag away. [UX-15] [Lesson]
40. As the user, I want the zone under the cursor highlighted while I drag, so that I know where the window will land. [UX-15]
41. As the user, I want dropping on a zone to fit the window to it and record that in the live workspace, so that the window returns there every time I switch back. [UX-1] [UX-15]
42. As the user, I want to hold ⇧ while dragging to hide the zones and place the window freely, and have that free frame remembered, so that not every window has to live in a zone. [UX-15]
43. As the user, I want pressing or releasing ⇧ mid-drag to take effect immediately, even without moving the mouse, so that the overlay never lags my hand. [Lesson]
44. As the user, I want the window I actually grabbed to be the one that snaps, even when it was a background window, so that dragging never moves the wrong window. [Lesson]
45. As the user, I want resizing a zoned window by an edge it shares with another zone to move that divider, and resizing by an outer edge, with ⇧, or a free window to remember the new frame as a free placement, never showing zones, so that resizing and snapping never fight. [UX-15] [OQ-12]
46. As the user, I want several windows to be able to share one zone, overlapping, with the front one visible, so that a zone can hold a stack. [UX-7]
47. As the user, I want the overlay to fade in and out quickly and to respect Reduce Motion, so that it feels native. [UX-15]
48. As the user, I want koko never to rearrange windows I arranged unless I switch, snap or change the zone layout, so that my work is never undone behind my back. [UX-16]

### Switching and parking

49. As the user, I want ⌃⌥⌘1–9 to switch to workspace n from anywhere, with the key swallowed so it never reaches the focused app, so that switching is instant and safe. [Phase] [Lesson]
50. As the user, I want switching to bring the target workspace's windows back to their zones or free frames and park every other window, so that the desk shows exactly that workspace. [BRIEF] [Phase]
51. As the user, I want the windows that come back to appear before the others are parked, so that switching does not flicker through an empty desk. [BRIEF]
52. As the user, I want the most recently focused window of the target workspace to get focus after a switch, so that I can keep typing where I left off. [BRIEF]
53. As the user, I want pressing a digit with no workspace behind it to show a brief "No workspace n" message, so that a typo is not silent. [Phase]
54. As the user, I want switching quickly through several workspaces to always end on the last one I pressed, with no switch dropped, so that rapid switching is reliable. [Lesson]
55. As the user, I want parked windows tucked into the bottom-right corner of the main display, so that they are out of sight on a single display; I accept that with a second display to the right of or below the main one they may show on it until MVP 03, and if I drag one of them there, koko does not pull it back while I hold the mouse button. [OQ-1] [Lesson]
56. As the user, I want minimized windows, windows of hidden (⌘H) apps and windows in native fullscreen left alone by switching, while they keep their workspace, so that koko never fights macOS states. [BRIEF]
57. As the user, I want a window that escapes its parked position by itself to be parked again, without an endless loop, so that a misbehaving app cannot break the desk. [BRIEF]

### Sending windows

58. As the user, I want ⌃⌥⌘⇧1–9 to send the front window to workspace n, where it disappears from here and waits at the same frame, so that I can sort windows without opening build mode. [UX-14] [Phase]
59. As the user, I want two windows of the same app (two terminals, two Chrome profiles) to be able to live in different workspaces, so that membership follows windows, not apps. [UX-2]
60. As the user, I want focus to move to another window of the current workspace after I send the front one away, so that I am not left with nothing focused. [UX-14]

### Show all

61. As the user, I want ⌃⌥⌘0 to bring every parked window back to where it last was, without changing any membership, so that I have an escape hatch when something looks lost. [Phase] [BRIEF]
62. As the user, I want any switch to end show all and park things again, so that show all is a temporary view. [Default]
63. As the user, I want windows opened during show all to join the workspace I return to, so that nothing ends up belonging nowhere. [UX-16] [OQ-4]

### New and closed windows

64. As the user, I want a window that opens while a workspace is active to join that workspace and stay where macOS put it, so that opening apps just works. [UX-16] [Phase]
65. As the user, I want a window I close (or whose app quits) to simply leave its workspace in MVP 01, so that workspaces never show stale entries. [Phase]
66. As the user, I want koko to treat windows that vanish while the screen is locked or the Mac is waking, and the windows of an app that is slow or not answering, as still present, so that locking the Mac or a hung app never empties my workspaces. [BRIEF] [Lesson]
67. As the user, I want dialogs, popups, panels, always-on-top mini players and other non-standard windows left alone (visible in every workspace), while a window that looks non-standard only for a moment as it opens (Electron, Chrome) is still picked up, so that koko never hides a window I need and never misses a real one. [BRIEF]
68. As the user, I want tearing a tab out of a browser while dragging not to confuse snapping, so that tab drag-outs behave. [BRIEF]
69. As the user, I want a native-tab switch (Terminal, Finder) that changes a window's system id to keep the window in its workspace, so that tabs do not leak windows. [BRIEF-5]

### ⌘Tab and the Dock

70. As the user, when I ⌘Tab or click an app in the Dock and that app has a visible window in the current workspace, I want that window focused and nothing switched, so that an app open in two workspaces stays local. [UX-19]
71. As the user, when the app I activate has no visible window here, I want koko to switch to the workspace that owns the activated window, so that ⌘Tab takes me to my work. [UX-19] [BRIEF-7]
72. As the user, when I bring back a minimized window (from the Dock, for example) or unhide an app whose window belongs to another workspace, I want koko to switch to that workspace, so that the window I clicked does not vanish again. [UX-19]

### Rename and delete

73. As the user, I want to rename a workspace from the build-mode panel or the menu, keeping its number, so that names are cheap to change. [Default] [UX-6]
74. As the user, I want deleting a workspace (after a confirmation) to bring its windows back on screen and make them members of the current workspace, so that no window is ever stranded. [UX-20]
75. As the user, I want deleting the active workspace to switch me to the workspace I was in before, and to take the deleted workspace's windows along into it, so that deleting the workspace I am looking at is safe. [UX-20]
76. As the user, I want "Delete" to be unavailable when only one workspace is left, so that there is always a workspace for windows to belong to. [OQ-5]

### Crash, quit and restart

77. As the user, I want koko to write its state to disk before it moves any window, so that a crash at any moment leaves a record of every parked window. [BRIEF-4] [Phase]
78. As the user, after koko crashes or is killed, I want the next launch to re-match my windows, keep their workspaces and resume the workspace I was on, so that a crash costs me nothing. [Phase] [Lesson]
79. As the user, I want koko, at every launch (after a crash, a quit, a logout or a reboot), to pull back any managed window it finds off-screen that it does not know as parked, so that apps that reopen at the parked spot are not lost. [BRIEF]
80. As the user, I want quitting koko, or logging out, to bring every window back on screen, so that nothing is stranded if I do not start koko again. [BRIEF]
81. As the user, I want the next launch after a quit to resume the workspace I was on and park the rest again, so that quitting and relaunching is seamless. [Phase]
82. As the user, after the Mac restarts, I want my workspaces (names, numbers, zone layouts) to still be there, with the open windows joining the workspace I was on, so that nothing is lost even before apps can be re-matched (MVP 02). [Phase]
83. As the user, if the runtime state cannot be read, I want koko to keep a copy aside and start fresh instead of crashing, so that a bad file never blocks me. [BRIEF-4]

### Displays (main display only)

84. As the user, I want windows on any display other than the main one to be ignored entirely (never parked, never members), so that MVP 01 never surprises me on my second monitor. [Phase]
85. As the user, I want dragging a window off the main display to take it out of its workspace, and dragging one onto the main display to add it to the active workspace, so that the rule "main display only" stays simple. [Phase]
86. As the user, when I plug or unplug a display, close the lid, or another display becomes the main one, I want every window to keep its workspace, parked windows to stay parked at the bottom-right corner of the main display, and the active workspace's windows to come back on the main display, so that a display change never empties a workspace. [Lesson] [UX-5] [OQ-1]
87. As the user, I want each workspace to remember its arrangement for each display configuration, seeded from the last one the first time a configuration is seen, so that the model is ready for several displays without surprises today. [UX-5] [OQ-3]

### Launch at login and single instance

88. As the user, I want a "Launch at login" checkbox in the menu, off by default, that shows what macOS actually settled on, so that autostart is my choice. [Default] [Phase]
89. As the user, I want a second copy of koko to hand over to the running one and exit, so that two instances never fight over my windows. [Phase]
90. As the user, I want koko to have no Dock icon, so that it lives in the menu bar only. [BRIEF-11]

### Developer (the user, learning Swift through this codebase)

91. As the developer, I want the project to be one SwiftPM package with a pure core module, a platform module and a thin app, so that I can read and test logic without macOS APIs in the way. [BRIEF-16] [ADR-0006]
92. As the developer, I want Swift 6 strict concurrency from the first commit, so that data races are compile errors while I learn. [BRIEF-13]
93. As the developer, I want `swift test` to run every unit test headless in seconds, with no permission and no windows, so that relay-lite agents and I can check changes cheaply. [BRIEF-14]
94. As the developer, I want a one-file test command that fails when the file declares no matching suite, so that a typo can never look like a pass. [BRIEF-14]
95. As the developer, I want a lint check that fails when the core imports AppKit or Accessibility, so that the pure core stays pure. [BRIEF-4]
96. As the developer, I want the geometry code and its tests copied from Plonk, with the licence notice kept, so that the first tests are real and proven. [BRIEF-3] [ADR-0008]
97. As the developer, I want every behaviour of the core described by tests that read as sentences, so that the tests teach me what the app does. [BRIEF-16]
98. As the developer, I want logs under one subsystem with a category per area, so that I can watch koko with `log stream` while I use it. [BRIEF-16]
99. As the developer, I want a Debug submenu that lists the tracked windows and probes the platform (a hotkey, the mouse tap, one window move), and a hand check of those facts on this Mac early on, so that a macOS 26 surprise shows up before the tickets that rely on it. [OQ-15]

## Implementation Decisions

### Modules (ADR-0006)

- **KokoCore** (pure, Foundation and CoreGraphics value types only, SW-14, SW-43): the workspace state and reducer, zone geometry and built-in templates, parking geometry and corner choice, the managed-window eligibility rule, display-configuration seeding, drag tracking, the derived view models (status menu, zone overlay, build-mode panel), the window-under-cursor rule, and the runtime-state codec with migrations.
- **CKokoPrivate**: a C header declaring `_AXUIElementGetWindow` (ADR-0004).
- **KokoPlatform**: the per-app Accessibility workers (SW-4, SW-5, SW-6), observation scanning (AX plus the CoreGraphics window list), display reading and identity, the listen-only mouse event tap, Carbon hotkeys (SW-8), click-through overlay panels, the HUD, the runtime-state file, accessibility trust, native-tiling detection, launch at login, and the **Engine**.
- **KokoSpaces** (executable, main-actor by default, SW-2): the composition root, the `MenuBarExtra` menu with its Debug submenu, the setup window, the build-mode panel and the name prompt (AppKit-owned panels hosting SwiftUI, SW-17).

### The core model

These type shapes are not from a prototype. They stay because they fix the persisted schema, which later MVPs must extend without reshaping. They are a target for the core ticket, not a finished API; names follow the glossary.

```swift
struct WorkspaceState: Codable, Equatable, Sendable {   // ADR-0002, ADR-0005: one value, one file
    var schemaVersion: Int
    var bootSession: BootSessionID            // bindings from another boot are invalid
    var cleanShutdown: Bool                   // false while running
    var workspaces: [Workspace]               // by number, then creation order
    var desk: Desk                            // active, previous, view (normal, building, showingAll)
    var windows: [WindowKey: TrackedWindow]   // managed windows on the main display (MVP 01)
    var displays: [Display]                   // last observed; main display first
    var nextIDs: IDCounters                   // keys and ids come from counters (SW-43)
    var drag: DragState = .idle               // transient, never encoded
}

struct Workspace: Codable, Equatable, Identifiable, Sendable {
    let id: WorkspaceID
    var number: Int?                          // 1...9, fixed at creation; nil when all are taken
    var name: String
    var members: [MemberID: Member]
    var arrangements: [DisplayConfigurationID: Arrangement]
    var closedAppPolicy: ClosedAppPolicy      // stored from day one; MVP 01 always acts as .forget
    var lastFocused: MemberID?
}

struct Member: Codable, Equatable, Sendable { // shared windows (MVP 04) are several members, one window
    let id: MemberID
    var app: BundleID
    var window: WindowKey?                    // nil = missing app (MVP 02); always set in MVP 01
    var fingerprint: Fingerprint?             // snapshot, kept only while the member is missing
}

struct Arrangement: Codable, Equatable, Sendable {
    var zoneLayouts: [DisplayID: ZoneLayout]  // copies of templates, never references (UX-8)
    var placements: [MemberID: Placement]
}

enum Placement: Codable, Equatable, Sendable {
    case zone(id: ZoneID, display: DisplayID)
    case free(frame: Frame, display: DisplayID)
}

struct TrackedWindow: Codable, Equatable, Sendable {
    let key: WindowKey
    var binding: LiveBinding                  // pid, process start, CG window id; never nil
    var fingerprint: Fingerprint              // bundle id + last non-empty title
    var display: DisplayID
    var visibility: Visibility
    var isLeftAlone: Bool                     // minimized, app hidden, or native fullscreen right now
    var parkedTopLeft: CGPoint?               // top-left macOS reported once a park landed or while parked; nil before either and once seen shown on the main display
}

enum Visibility: Codable, Equatable, Sendable {
    case shown(frame: Frame)
    case parked(lastShown: Frame)             // a parked window always knows where it was (ADR-0003)
}
```

- **JSON shape.** `WindowKey`, `MemberID`, `ZoneID`, `DisplayID` and `DisplayConfigurationID` conform to `CodingKeyRepresentable`, so every dictionary above encodes as a JSON object with string keys. A key type that is only `Codable` would encode as a flat `[key, value, key, value]` array. Associated values carry labels, so the JSON has no `_0` keys.
- **Display ids.** A `DisplayID` is the display's UUID plus its index among the connected displays that report the same UUID, ordered by position, so two identical monitors stay apart. A `DisplayConfigurationID` is a canonical string made of the sorted display ids, so MVP 03 needs no key migration.
- **Missing app, one encoding.** A missing app is a member with `window == nil` and its fingerprint snapshot on the member. A tracked window always has a live binding; a window without one is not tracked.

**Events**, the inputs of `handle(_:)`. From macOS, through the Engine: `launched(persisted, observation, bootSession)`; `observed(observation)` after any AX, NSWorkspace, display or timer signal; `activated(pid, focusedWindow)` for ⌘Tab, the Dock and clicks; `pointer` (down with the window under the cursor, dragged, up, ⇧ changed). From the user, through hotkeys, the menu and the build-mode panel: `switchTo`, `switchToNumber`, `newWorkspace`, `cancelNewWorkspace`, `rename`, `setBuildMode`, `chooseTemplate`, `sendFrontWindow`, `showAll`, `delete` and `quit`. Each ticket declares the cases it handles.

**Observation**: the displays; the CoreGraphics window list (window id, pid, layer, bounds) of every on-screen and off-screen window; for each regular app, either `answered(windows)` with its AX window candidates, or `notAnswering` when its AX calls timed out or returned nothing usable; the pids of running apps; the frontmost window; whether the session is locked; whether the left mouse button is down; and a monotonic time passed in by the Engine (SW-43).

**Effects**: `restore` (size, position, size; animations off), `park` (position only), `focus`, and `announce` (HUD text). Every window effect carries the window key and the live binding to act on. The Engine coalesces by window key, because a tab swap changes the binding.

The zone overlay, the build-mode panel and the status menu are not effects. They are pure projections of the state (for example `ZoneOverlayModel(state)`), which the UI renders and which are tested like the reducer.

### Core rules

| Event | Rule |
|---|---|
| `launched(nil, …)` | Create Workspace 1 (number 1, Halves on the main display). Every managed window on the main display becomes a member with a free placement at its current frame. Nothing on screen moves; off-screen windows are rescued (below). |
| `launched(persisted, …)`, same boot session | Re-match windows by live binding (pid, process start within 0.5 s, CG window id). Matched windows keep their membership. Unmatched records are dropped (MVP 01). Unmatched managed main-display windows join the active workspace. Resume the desk: effects only for windows out of place. Rescue unknown off-screen windows. |
| `launched(persisted, …)`, other boot | Workspaces, zone layouts and numbers are kept; all window records and members are dropped; every managed main-display window joins the active workspace; nothing is parked. Rescue unknown off-screen windows. |
| `observed` | Diff against the state. A new managed main-display window joins the active workspace (during show all: the workspace show all returns to) with a free placement where it opened. A tracked window is gone only when its CG window id is missing from the CG window list or its app has terminated; a gone window leaves every workspace. The windows of an app that is `notAnswering` keep their state. With an unchanged display configuration, a window now centred on another display leaves every workspace, unless it is shown, not left alone, and sits at its own park point; when the configuration changed, no window leaves for that reason and the desk is re-asserted (see "Main display only"). A window's park point here is the top-left macOS reported for it once its park landed or while it was parked (macOS may refuse a park's y), or the computed park point before either; it is forgotten once the window is seen shown on the main display. A window koko is still moving keeps its recorded frame and does not leave. Exactly one id gone and one new for the same pid in one observation means a tab swap: re-bind the same window key. Titles refresh the fingerprint only when non-empty. A member of a non-active workspace whose left-alone state ends (restored from the Dock, app unhidden) switches the desk to its workspace, as ⌘Tab would. A parked window seen back on screen is parked again, unless the left mouse button is down. While the session is locked, or when no display is reported, nothing joins or leaves. |
| `switchTo(b)` | `previous = active`, `active = b`, view becomes normal. Members of b are restored to their placements in the arrangement for the current display configuration. Every other tracked window is parked, keeping the frame it was shown at. Then b's most recently focused member is focused; when it is nil, not shown or left alone, b's shown member (not left alone) with the lowest window key is focused and becomes b's most recently focused member. A b with no shown member focuses nothing. Switching to the active workspace re-asserts the desk (idempotent). |
| `switchToNumber(n)` | No workspace n: announce "No workspace n". |
| `newWorkspace` | Create a workspace with the lowest free number (or none), name "Workspace n", Halves on the main display, no members. It becomes active, everything is parked, and the view becomes building. The UI shows the name prompt. |
| `cancelNewWorkspace` | Delete the workspace that was just created and switch to `previous`. |
| `chooseTemplate(l, d)` | Copy `l` into the active workspace's arrangement for display `d`. Each zone-placed member on `d` moves to the new zone with the largest overlap with its old zone, and shown windows are restored there. |
| `pointer` (drop) | Snap: the placement becomes `.zone` and the window is restored to the zone frame. Divider (a resize without ⇧ of a window placed in a zone on the main display, by an edge inside the zone layout): each such edge moves its divider to the dropped edge, the zone layout takes the new rects with every zone keeping its id, the window keeps its zone, and every shown member in a changed zone, the resized one included, is restored to its new zone frame [OQ-12]. Free (⇧, a resize by an outer edge or of a free window, or a drop outside every zone): the placement becomes `.free` at the dropped frame. A drop with the cursor on another display takes the window out of every workspace (see "main display only"); a window dragged in from another display was never armed and joins through the next observation, like a new window. |
| `sendFrontWindow(n)` | The front window must be a tracked member of the active workspace. n missing: announce. n active: no-op. Otherwise the member moves to n with a free placement at its current frame and becomes n's most recently focused member (it was the front window), the window is parked, and the active workspace's next most recently focused member is focused. |
| `activated(pid, w)` | w shown: update `lastFocused`. w parked and the active workspace has a shown member window of the same app: focus that one. w parked and the view is building: move w into the active workspace at its last shown frame and restore it [OQ-2]. Otherwise switch to w's workspace and focus w. |
| `showAll` | The view becomes showingAll and every parked window is restored to its last shown frame. Memberships do not change. Drags do not show zones and change no placement [OQ-4]. Any switch, entering build mode or a display configuration change ends it (the desk re-assert parks windows, which show all forbids). |
| `delete(w)` | Refused when w is the only workspace. If w is active, switch to `previous` (or the lowest-numbered workspace) first. w's members join the active workspace with free placements at their last shown frames and are restored. |
| `quit` | Restore every parked window to its last shown frame. Set `cleanShutdown`; the desk is kept so the next launch resumes it. The same happens when the user logs out (the Engine delays termination until the restores finish). |

Rescue, in every `launched` row: a managed window whose centre is on no display and that koko does not know as parked is centred on the main display.

Invariants, checked after every event in tests:

1. After launch, `desk.active` (and `desk.previous`, when set) refer to existing workspaces.
2. MVP 01: every tracked window is a member of exactly one workspace, and every member points at a tracked window.
3. Every member has a placement in its workspace's arrangement for the current display configuration.
4. In the normal and building views, the active workspace's members are shown and every other tracked window is parked; windows left alone (minimized, app hidden, native fullscreen) are exempt from both.
5. In the showingAll view, no window is parked.
6. A parked window's last shown frame has its centre on a known display. A frame that is on no display never becomes a last shown frame or a free placement.
7. Workspace numbers are unique and between 1 and 9.
8. MVP 01: every tracked window's display is the main display.

### Main display only, and display configurations

- The main display is the one that carries the menu bar. A window whose centre is on another display is not tracked. A parked window counts as being on the display it was parked from.
- A display configuration is the set of connected displays, keyed by its `DisplayConfigurationID`. Arrangements are keyed by it from day one (UX-5). When the current configuration has no arrangement in a workspace, one is seeded from that workspace's most recently used arrangement: the main display's zone layout is copied onto the new main display, zone placements keep their zone ids, and free frames are mapped proportionally [OQ-3]. The most recently used arrangement is the one for the configuration koko leaves (the state's displays before the change): locked and zero-display observations change nothing, so it is always the last one used, and no counter is kept.
- On a configuration change (a display plugged or unplugged, the lid closed, another display made main), the core keeps every membership and re-asserts the desk on the new main display. It first remaps every last shown frame and free placement whose centre is not on the main display proportionally onto it, then restores the active members to their placements and re-parks every other tracked window at the new main display's park point. The "other display ⇒ leave" rule applies only to drops and to observations with an unchanged configuration. No other code moves windows.
- Another display made main with the same displays connected keeps the configuration id, so nothing is seeded: the zone layouts and zone placements move with the main display.
- A change seen while the left mouse button is down remaps the frames at once, but its restores and parks wait for the first observation with the button up (story 55); until then no window leaves or counts as escaped.
- Known limitation: a relaunch in another configuration remaps the frames, but the resume goes by where CoreGraphics lists each window, not by the re-assert. An active member listed on the main display is taken as shown at its placement although nothing moved it there, and a parked window of another workspace is not re-parked at the new park point. Both are put in place by the next switch.
- An observation with zero displays (sleep and wake glitches) is ignored.

### Parking geometry (ADR-0003)

- The park point is one point inside the bottom-right corner of the main display's visible frame. Zoom gets no one-point offset.
- MVP 01 always uses the bottom-right corner [OQ-1]. Known limitation: a second display to the right of or below the main one can show parked windows. The corner choice is one pure function (display frames in, corner out) so that MVP 03 replaces it with AeroSpace's six-probe rule without touching callers. koko never re-parks a window while the left mouse button is down, so a parked window the user drags onto such a display is not pulled from their hand.
- Within each app, the effects of one batch run in this order: every restore, then every park, then focus. Different apps' effects run independently, so a hung app delays only itself (SW-4, SW-6): one app's focus can land before another app's park.

### Managed-window eligibility (pure, in the core)

A window is managed only if all of these hold: its app's activation policy is regular and the app is not koko; the AX role is a window with the standard subrole; it has a non-zero CG window id; it is at CG layer 0; it is at least 100×50 points; and its position can be set. Only a "managed" decision is kept. An "unmanaged" decision is made again on every observation for 5 s after the window is first seen (observation time), because Electron and Chrome windows can report a non-standard subrole or a tiny size as they open. A window first seen minimized is registered once it is restored. Minimized, hidden-app and native-fullscreen states are refreshed on every observation as `isLeftAlone`, and effects skip such windows. When in doubt, the window is not managed: it stays visible in every workspace.

### Drag tracking (pure, in the core)

- Pointer events come from a listen-only event tap for mouse events only: down, dragged, up. A tap on keyboard events such as modifier changes may trigger the Input Monitoring prompt, which would break "Accessibility only", so while a drag is moving the Engine reads the modifier flags of the combined session state on a 30 Hz timer and sends a ⇧ change as a pointer event. Window frames during a drag come from the CoreGraphics window list, not AX, so a hung app costs nothing. At mouse-down, the pure `windowUnderCursor(point, cgWindowList)` picks the topmost layer-0 window whose bounds contain the point.
- States: idle, then armed (on a mouse-down over a shown tracked window), then moving (the origin moved at least 4 pt with the same size) or resizing (the size changed). Mouse-up returns to idle. Parked windows are never armed. Nothing is armed during show all.
- While moving on the main display without ⇧, the overlay shows the active workspace's zones and highlights the smallest zone under the cursor. The highlight changes only once the cursor is 6 pt inside the new zone. All tuning numbers live in one struct.
- The overlay is drawn on click-through, non-activating panels above normal windows. It fades in over 0.12 s and out over 0.09 s, and is instant under Reduce Motion.
- New-window registration is deferred while the left button is down (tab drag-out).

### Build mode

- Build mode is a desk view, not a window. While it is on, the main display's zones are drawn persistently, with their numbers, and a floating panel shows the name field, the template picker for the main display (names with a small drawn preview), Done, and "Delete workspace…".
- The ⌃⌥⌘N flow: the reducer parks everything and creates the workspace. koko activates and shows the name prompt with "Workspace n" selected. Return confirms the name (a `rename` event); Esc or Cancel sends `cancelNewWorkspace`. Build mode follows.
- Esc is the only key registered as a global Carbon hotkey for build mode, only while build mode is on and the name prompt is closed, so it works whatever app is focused and leaves build mode. Return is never registered: it would stop Spotlight from opening apps while the user builds [OQ-13]. Done and ⌃⌥⌘M always work; ⌃⌥⌘M toggles build mode.

### Engine (the imperative shell)

- One serial event loop on the main actor consumes a single ordered stream of events (SW-7, SW-12).
- After each event, if the persisted part of the state changed in a way that moves, parks or re-assigns a window, the Engine writes the runtime state atomically and waits for the write before it dispatches any effect (ADR-0005, SW-33, SW-34). Title-only changes are written debounced (a few seconds) and flushed on quit and on screen lock.
- Effects are dispatched to the target app's AX worker. A newer effect for the same window key cancels a pending older one (latest wins), and a newer focus cancels any pending older focus, whatever its app. A hung app never blocks other apps (SW-4, SW-6).
- Restore sets size, position and size again, with the app's enhanced-user-interface flag turned off around the move (AeroSpace). Park sets only the position.
- The core re-parks a window that escapes. The Engine caps re-parks per window (for example 3 per minute), then logs and leaves the window alone.
- Observation triggers: per-app AX observers (window created, destroyed, focused, main changed, moved, resized, minimized, restored); NSWorkspace (launch, terminate, activate, hide, unhide, wake); display reconfiguration; mouse-up; and a cheap check of the CG window-id set about every 2 s that triggers a scan only when the set changed. A new scan cancels and replaces one in flight. An app whose AX calls time out is reported as `notAnswering` in that observation, never as an app with no windows.
- Services (observers, event tap, hotkeys, effect dispatch) start on the "not trusted to trusted" edge of accessibility trust and stop on the reverse edge. Nothing event-related exists before the grant. Trust is read at launch, after the system accessibility notification (re-read after 250 ms), on app activation, and by a 1 s poll only while untrusted.
- The single-instance check runs first, before the runtime state or any UI is touched: the `@main` type is an enum whose `static func main()` checks for another instance and only then starts the SwiftUI app (SW-46). An existing instance wins.
- At logout, `applicationShouldTerminate` answers `.terminateLater` until the quit restores have finished, with a timeout (for example 3 s), so a logout never leaves windows parked.

### Persistence

- One runtime-state file in Application Support, in the folder named after the bundle id, pretty-printed with sorted keys (SW-32). It carries a top-level `schemaVersion` and has a migration path from the first version (SW-35). An undecodable file is renamed with `.bad` and koko starts as on first launch.
- The boot session id comes from the boot session uuid (`kern.bootsessionuuid`), not the kernel boot time, which macOS adjusts while the Mac runs. Bindings from another boot session are invalid.

### Menu, hotkeys, HUD

- `MenuBarExtra` with `.menu` style (SW-17). The label is a template glyph plus the active workspace name, truncated to 12 characters with an ellipsis; it reads "All windows" during show all and shows a warning glyph when untrusted. Each workspace row shows the number of windows it holds. The menu is rendered from a pure `StatusMenuModel(state, trust, tiling, login item status)`.
- Hotkeys are fixed in MVP 01: ⌃⌥⌘1–9 switch, ⌃⌥⌘⇧1–9 send, ⌃⌥⌘N new workspace, ⌃⌥⌘M build mode, ⌃⌥⌘0 show all. All go through Carbon `RegisterEventHotKey`, which needs no permission and swallows the key. A hotkey that fails to register appears as a disabled menu row naming the conflict. The bindings are data, so MVP 05 can make them configurable.
- The HUD is a small fading panel (trimmed from Plonk's). It is used for "No workspace n", the first-run tip, and errors worth showing once.
- **Native tiling** [OQ-14]: macOS 15 and later can tile a window dragged to a screen edge, or ⌥-dragged, which races koko's zones. The platform reads the Desktop & Dock tiling settings at launch and on activation (the exact defaults keys are confirmed by the platform check) and hands the core one value. While tiling is on, the setup window has a section and the menu a row that say where to turn it off in System Settings > Desktop & Dock. koko never changes the setting.
- **Debug submenu**: lists the tracked windows (app, title, CG window id, workspace) and holds the platform probes for the early platform check: register ⌃⌥⌘1 and bare Esc for 10 s, listen to the mouse for 10 s, and move the front window by 20 pt and back. The probes use the same hotkey wrapper, mouse tap and AX write as the services that come later.

### Launch at login and bundle

- `SMAppService.mainApp`, off by default. The menu checkbox shows the status macOS reports.
- Bundle id `dev.diegorv.koko-spaces`, `LSUIElement`, minimum macOS 26, not sandboxed, no entitlements.
- The install script does a release build, assembles the `.app`, signs it with the auto-detected Apple Development identity (overridable through `KOKO_SIGN_IDENTITY`; no names or team ids are committed), refuses ad-hoc signing, compares the designated requirement with the previous install and warns when it changed, installs into the user's Applications folder and relaunches. It is run by a human only.
- Relay-lite checks: `setup` resolves packages; `typecheck` builds with tests and runs the lint (format plus the core import fence); `testFile` runs the one-file test script (SW-42); `suite` runs `swift test`.

### Code copied in MVP 01 (ADR-0008, SW-44)

- **From Plonk**: clamping helper; the fraction rectangle and zone rectangle (HTTP parsers and zone names removed); zone geometry and the built-in templates (as an ordered list, plus Full and 40 / 60); fraction conversion; the parameterised coordinate flip; display identity by UUID (legacy index fallbacks removed); the Accessibility wrapper; the CG window-list reader; the event tap (made main-actor, mouse events only, port invalidated on teardown); the zone overlay with a plain appearance struct and a six-colour palette; the trimmed HUD; the Carbon hotkey pattern, with a signature check added. The tests that come with them: zone geometry, zone gaps, fraction round-trip, and the zone rectangle tests that do not involve names.
- **From AeroSpace**: the park-point offsets including the Zoom exception, the corner-choice rule, the frame-setting order and the animation toggle, the private header declaration, the per-app AX thread pattern, and the tab-swap re-bind idea.
- **Not copied**: Plonk's drag manager. It is rewritten as the pure drag tracker above, using its classification thresholds and the smallest-zone rule merged into one geometry function.

## Testing Decisions

- **A good test** drives the public entry point with plain values and asserts on what the user would see: the new state, the returned effects, or a projected view model. It never reaches into private helpers. Names are sentences (SW-20). Every core test also checks the invariants after each step (SW-23).
- **Seam 1, the main one: `WorkspaceState.handle(_:)`.** Every row of the core rules table, and every user story that does not need a real window, gets at least one test here. This covers drag tracking, build mode, show all, ⌘Tab, send, delete, first launch, crash recovery (through `launched`), display changes, the lock guard and tab swaps. Parking geometry, corner choice, eligibility, template copying and configuration seeding are pure functions reached through this seam, with their tables as `@Test(arguments:)` (two-display arrangements for the corner choice; eligibility cases transcribed from AeroSpace's AX dumps as data). A seeded random-sequence test (SW-47) feeds 1,000 random events and checks the invariants after each one.
- **Seam 2: the Engine**, driven by a `FakeWindowSystem` (an in-memory window table that records calls and can simulate a hung app), an in-memory runtime-state file and a fake trust source (SW-15, SW-22). It covers only what the reducer cannot express: the state is written before the first effect; within each app, restores run before parks, which run before focus; per-window coalescing (latest wins); a hung app does not delay others; the re-park cap; services start only on the trust edge and stop on revocation; title-only changes are debounced; on quit the unparks happen before the clean-shutdown write; a logout waits for those unparks; a ⇧ change during a drag is read on the flags timer.
- **Derived views** (status menu model, zone overlay model, build-mode panel model) are pure functions of the state and are tested next to seam 1.
- **Codec**: a state round-trips through JSON; every dictionary encodes as a JSON object with string keys and no `_0` key appears; an unknown future field is ignored; an undecodable file leads to `.bad` plus a first-launch state (through the fake file).
- **Ported tests** from Plonk (zone geometry, templates, gaps and fractions; the zone layout editing tests wait for MVP 04) land in the first ticket and prove the test setup. Their style (Swift Testing, sentence names, inline literals) is the prior art for every new test.
- **Platform pure helpers** (coordinate flip, display UUID handling) get small unit tests. AX, CG, panels and hotkeys get none: they are verified by hand (SW-24).

## Rules for agents

- **No acceptance criterion may depend on live windows.** That includes a running koko, the Accessibility permission, real displays, hotkeys reaching the system, or anything drawn on screen. Every criterion must be checkable with `swift build --build-tests`, the lint and `swift test`, using fakes.
- **Real-window checks are never acceptance criteria.** The release check is the spec's `## Release gate`, which the main session records in the ledger. The early platform check is the one `ready-for-human` Issue, because its result gates later Issues. An agent never marks either done.
- Never run the install script. Never touch the user's Applications folder, TCC, the keychain or `tccutil`.
- Use the glossary's words in code, tests, issue titles and comments. Cite SW rules where a choice follows one. Flag any conflict with an ADR instead of overriding it silently.
- `KokoCore` stays pure and deterministic (SW-14, SW-43). The lint fence is never relaxed to make something compile.
- Never weaken, skip or delete a test, threshold or acceptance criterion to make a check pass. If a criterion is wrong, say why in Comments and wait.
- Copied code follows SW-44 and updates the third-party notices file.
- Everything written is in English.
- The last criterion of every agent ticket: typecheck and suite pass.

## Out of Scope

- Everything assigned to MVP 02 to 05 in the roadmap below. In particular: missing apps and the closed-app policy (MVP 01 always forgets closed windows), the "+" on a zone, launching apps, fingerprint re-matching, the ✕ remove button [OQ-9], second-display members and per-display zone layouts beyond the main display, the zone layout editor, user templates, shared windows, cycling a zone's windows, the visual switcher, configurable hotkeys, and changing a workspace's number [OQ-10].
- Pinned apps that are visible in every workspace, per-app ignore lists, per-app home workspaces [OQ-11].
- Zone gaps, zone names, edge snapping, spanning two zones, Esc to cancel a drag, drop animations, haptics, shake to activate.
- Recording moves that do not come from a drag (keyboard window tools, apps resizing themselves). Only drops change a placement [OQ-12].
- Settings window, localization, CLI, notarized distribution, Xcode project, any third-party dependency.

## Release gate

MVP 01 is released when the human has installed a build with the install script, worked through this list on real windows and displays, and the main session has recorded the result as a feature-level Log line in the ledger (relay-lite's convention). No Issue lists these items (SW-24).

1. Fresh install: koko appears in the Accessibility list. Grant it, and zones work without a restart. Reinstall twice: the grant survives, and the install script warned only if the identity changed.
2. First launch with five windows open: Workspace 1 holds them all and nothing moves. Dialogs and a mini player stay visible everywhere. Each menu row shows its window count.
3. ⌃⌥⌘N: everything parks, the name prompt appears, and Return gives build mode. Pick 60 / 40, drag two windows into zones, open a new app through Spotlight with Return (Spotlight opens it and build mode stays on), then press Esc. Press ⌃⌥⌘M: build mode comes back. Click the build-mode panel's name field and type a new name (the keys reach the field, not the app behind), then click Done without Return: the menu shows the new name. ⌃⌥⌘M again enters build mode, and ⌃⌥⌘M once more leaves it.
4. Switch 1, 2, 1, 2 quickly: the final desk is workspace 2, with no window left on screen that should be parked. The digit never reaches the focused app. Then switch to 1 and straight back to 2 within 2 s, and again to 1 within 2 s: every member of 1 is back on screen, and none stays near the parking corner.
5. With an external display to the right and to the bottom-right of the MacBook, note where parked windows show (the known MVP 01 limitation [OQ-1]) and that nothing is stranded. Drag one of the visible parked windows: koko does not pull it from your hand.
6. Chrome in workspace 1 and workspace 2. On 2, ⌘Tab to Chrome: it stays on 2. Close Chrome on 2, then ⌘Tab: koko switches to 1.
7. ⌃⌥⌘⇧2 on a terminal: it disappears. On 2, it is at the same frame.
8. ⇧-drag a window to a free frame, switch away and back: the frame is kept. Press and release ⇧ mid-drag without moving: the zones hide and show at once.
9. Minimize a window of workspace 1, switch to 2, and restore it from the Dock: koko switches to 1.
10. `kill -9` koko while on workspace 2, then relaunch: workspace 2 is resumed and nothing is stranded. Then ⌃⌥⌘0: everything comes back.
11. Quit from the menu: every window is on screen. Relaunch: workspace 2 is resumed.
12. Log out with windows parked and log back in: koko unparked them before the logout, and no window sits at the park point after login. Then reboot with windows parked: after login, no window sits at the park point either.
13. Lock the screen for a minute and unlock: all workspaces still hold their windows.
14. Unplug the external display while windows are parked: no parked window appears. Close the lid with the external display connected, then open it: every workspace keeps its windows.
15. Delete a non-active workspace: its windows appear and join the current one.
16. Launch at login: tick the box, log out and in, and koko starts and resumes. Then toggle koko in System Settings > General > Login Items and open koko's menu: the box shows the new value without a click.
17. Revoke the permission while running: the menu shows the warning. Grant it again: koko recovers without a restart. Then, with another app in front so koko stays in the background, revoke it again: within about a second, `log stream --level info --predicate 'subsystem == "dev.diegorv.koko-spaces"'` shows the revocation and the menu shows the warning when opened.
18. No Input Monitoring prompt appears at any point.
19. With macOS window tiling on, the setup window and the menu say where to turn it off. With it off, a drop near a screen edge snaps only to koko's zones.
20. The unverified platform facts that the platform check did not cover (see Further Notes) hold on this Mac; note any that do not.

## Roadmap

The domain model is designed from day one for several displays, shared windows and remembered apps, so later phases only add behaviour and never rewrite. Each phase ends with an app the user installs and uses daily. Later phases are deliberately thin specs (`needs-triage`) and get detailed only after MVP 01 is in daily use.

| Phase | Name | What the user gets |
|---|---|---|
| MVP 01 | One display, the essentials | Painless permission onboarding; menu bar (active workspace name in the bar); live per-window workspaces (each window has at most one workspace in this phase); ⌃⌥⌘N new workspace → build mode with built-in zone layout templates (halves, thirds, 60/40, grid…) and drag-a-window-into-a-zone; zones on every drag (⇧ = free placement, remembered); ⌃⌥⌘1–9 switch with parking; ⌃⌥⌘⇧1–9 send window; ⌃⌥⌘0 show all; new window joins the active workspace; first launch = "Workspace 1"; delete → windows to current; ⌘Tab rule; runtime state file + crash recovery; re-match existing windows after koko itself restarts; launch at login (off by default). Main display only: windows on any other display are ignored entirely (never parked, never members). Closed app = its window simply leaves the workspace. |
| MVP 02 | Apps that come back | A zone remembers its app; per-workspace closed-app policy (show missing [default] / reopen / forget); missing-apps HUD with Open; "+" on a zone to pick and launch an app; re-match windows by fingerprint after the apps or the Mac restart. |
| MVP 03 | Several displays | Zone layout per display; parking corner clear of neighbour displays; one arrangement per display configuration, auto-switching on plug/unplug; second-display windows become members. |
| MVP 04 | Edit and share | Visual zone layout editor (trimmed Plonk port); save a zone layout as template; shared windows (a modifier on drop, to be decided because ⌥ conflicts with macOS tiling [OQ-14], or "Share" in "+"); cycle overlapping windows in a zone. |
| MVP 05 | Polish | Visual workspace switcher (thumbnails); configurable hotkeys. |

## Further Notes

- **Lesson from the earlier project:** dozens of tickets were written before any daily use, and most were never needed. Here, MVP 01 is ticketed in full. MVP 02 to 05 stay as short `needs-triage` specs until the user has lived with MVP 01.
- **Slicing.** MVP 01 is ticketed in full. Each large piece of platform work is split into a pure, tested part first and a platform part second. A Debug submenu and the `ready-for-human` platform check follow the first platform slices, and the Issues that rely on those platform facts are blocked by the check [OQ-15].
- Numbers marked "for example" (re-park cap, debounce, scan interval, drag thresholds) are starting values to tune during daily use, not requirements.
- **Unverified platform facts.** The early platform check confirms: `_AXUIElementGetWindow` on macOS 26; AX position writes; a mouse event tap created after the grant receiving events with no restart; whether that tap triggers an Input Monitoring prompt; Carbon `RegisterEventHotKey` accepting ⌃⌥⌘1 and bare Esc on macOS 26 (macOS 15 already restricted some Option-only combinations); CG window ids surviving koko's restart; and how macOS's own window tiling behaves and how its settings are read. The release gate confirms the rest: the accessibility distributed notification still firing, the deep link into the Accessibility pane, and how macOS 26 treats parked windows on a display change.
