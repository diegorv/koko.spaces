# Which windows koko manages and the first launch

koko only takes charge of some windows: a regular app's standard, movable, normal-level window on a display. Everything else (dialogs, panels, sheets, always-on-top players, windows of menu-bar apps, koko's own windows) is left alone and stays visible in every workspace. On the very first launch, once koko holds the Accessibility permission, it creates Workspace 1 and takes in every managed window already open, on the main display or another one, without moving any of them.

## Behaviors

### The eligibility rule

`core` · `tested` · `hand-checked`

A window is managed only when all of these hold: its app is a regular app (one with a Dock icon) and is not koko; it is an `AXWindow` with the `AXStandardWindow` subrole; it has a non-zero CoreGraphics window id; it sits at CoreGraphics layer 0; it is at least 100 × 50 points; and its position can be set. A window that fails any one of these is not managed. Tested cases that are not managed: a dialog, a system dialog, a floating panel, a sheet, a window with no subrole, a window at layer 3 or -1, a 99 × 49, 99 × 600 or 900 × 49 window, a zero window id, a window whose position cannot be set, koko's own window, and a window of an accessory or prohibited app. Rows taken from AeroSpace's AX dumps cover Finder, Terminal and Calendar settings (managed) and Chrome picture-in-picture, the Spotify mini player, a Chrome extension popup, an alert, a Transmission inspector, Raycast and About This Mac (not managed). The release gate recorded that dialogs and a mini player stay visible everywhere. An app's launch panel that reports a standard window is managed: TextEdit's Open panel, shown when TextEdit opens with no document, was joined and seated like a document window on the owner's Mac (2026-11-22, daily-workflow-gaps Issue 08), and no field the rule reads tells the two apart. What happens to the panel and to the window after it is in [Windows that come and go](windows-come-and-go.md#a-window-you-open-joins-the-active-workspace-where-it-opened).

Evidence: `Sources/KokoCore/Eligibility/Eligibility.swift:55-62`, `EligibilityTests.the eligibility rule decides at first sight` (tables `rules` and `axDumps`), release gate item 2 (`.scratch/mvp-01-one-display/spec.md:398`, passed per `.scratch/mvp-01-one-display/ledger.md:131`)

### Apps koko never reads

`core` · `untested`

koko scans only regular apps, and never its own process: menu-bar (accessory) apps and background apps are not asked for their windows at all, so their windows (a menu-bar app's settings window, for example) are never managed. A window that the CoreGraphics window list does not show, or whose position and size Accessibility cannot read, is dropped before the rule runs. If the app's window list cannot be read, or any window attribute cannot complete in time, the whole app counts as not answering for that scan and none of its windows is decided, rather than some being missed (only the last step, a failed read becoming "not answering", is tested: `AppAnswerReadingTests.a read that failed is not answering, never an app with no windows`). The rule's own checks on the app's policy and on koko repeat the app filter, and only those core checks have tests.

Evidence: `Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:27-29`, `Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:53-56`, `Sources/KokoPlatform/Accessibility/AccessibilityElement.swift:18-35`, `Sources/KokoPlatform/Accessibility/AccessibilityElement.swift:127-132`, `Sources/KokoPlatform/WindowSystem/AppAnswer+Reading.swift:7-12`

### A window gets 5 seconds to look like a standard window

`corner case` · `tested`

Some apps (Electron, Chrome) open a window with a non-standard subrole or a tiny size and fix it a moment later. A "not managed" decision is therefore made again on every scan for 5 seconds from the first time koko saw the window. If the window passes the rule within that time, it is managed from then on. If it still fails 5 seconds after it was first seen (at exactly 5 s it already counts as too late), it stays unmanaged for as long as it exists, even if it later becomes a standard, full-size window. Once a window is managed it stays managed, even if a later scan reports it as a dialog. Decisions are kept per app and window id, so the same id in another app is decided separately.

There is no timed re-check: the window is decided again only when some other trigger takes a scan within those 5 seconds (an Accessibility window notification such as moved or resized, an app launch, hide or activation, a mouse-up, or the 2-second check finding a changed set of window ids). An app that fixes its window's subrole without any of these happening misses the chance. This part has no test.

Evidence: `Sources/KokoCore/Eligibility/Eligibility.swift:30-43`, `Sources/KokoPlatform/Engine/Engine+Observing.swift:84-97`, `Sources/KokoPlatform/Accessibility/AccessibilityWatcher.swift:23-30`, `Sources/KokoPlatform/Observing/LiveObservationTriggers.swift:46-61`, `Sources/KokoPlatform/Observing/LiveObservationTriggers.swift:95-112`, `Sources/KokoPlatform/Pointer/PointerService.swift:89`, `EligibilityTests.a window first seen non-standard and standard 2 s later becomes managed`, `EligibilityTests.a window still non-standard 5 s after it was first seen stays unmanaged for good`, `EligibilityTests.a managed window stays managed when a later observation reports a non-standard subrole`, `EligibilityTests.the same window id in another app is decided on its own`

### A minimized window is decided once it is restored

`corner case` · `tested`

A window that is minimized when koko first sees it is not decided, and its 5-second clock does not start. When you restore it, however long that takes, the rule decides it then. Only minimizing defers the decision: a window of a hidden app or a fullscreen window is decided at once.

Evidence: `Sources/KokoCore/Eligibility/Eligibility.swift:33`, `EligibilityTests.a window first seen minimized registers once it is restored, however long that takes`, `ObservedTests.a window first seen minimized joins once it is observed restored`

### Decisions are forgotten when the window goes, and when koko restarts

`corner case` · `tested`

koko drops what it decided about a window once the window leaves the CoreGraphics window list or its app quits. The decisions are not saved in the runtime state, and a relaunch from a saved state also starts with none, so every start of koko decides every window afresh. A window that stayed unmanaged for good in the last run (it opened tiny, then grew) is decided again at the next start, and is managed at once if it now passes. The app-quit case has no test of its own.

Evidence: `Sources/KokoCore/Eligibility/Eligibility.swift:47-53`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:85`, `Sources/KokoCore/Workspace/WorkspaceState.swift:19-20`, `Sources/KokoCore/Workspace/WorkspaceState.swift:88-95`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:30`, `ObservedTests.a window gone from the window list stops being an eligibility sighting`, `RuntimeStateCodecTests.the drag state and the eligibility decisions are not in the JSON`

### Ignored windows stay visible in every workspace

`core` · `untested` · `hand-checked`

A window koko does not manage never becomes a member of a workspace, so switching never parks or moves it: it stays where it is, on top of whatever workspace you switch to. Every window move koko makes names a tracked window, and an ignored window is never tracked. Grabbing an ignored window does not show zones. Clicking or ⌘Tabbing to one changes nothing except that koko no longer considers any tracked window focused. The release gate recorded dialogs and a mini player staying visible everywhere; no unit test asserts that a switch leaves an ignored window alone.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:6-20` (the only way a window becomes tracked), `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:156-167`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:21-29`, `DragTrackerTests.a mouse-down during show all, over the bare desktop or over a window koko does not track does not arm`, `ActivatedTests.activated for a window koko does not track changes nothing but the focused window`, release gate item 2

### Sending while an ignored window is in front

`corner case` · `untested`

With a dialog or panel in front, ⌃⌥⌘⇧ + digit does not act on that window. It sends the active workspace's most recently focused managed window, because focusing an ignored window does not change which member was focused last. See [Send and hotkeys](send-and-hotkeys.md).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:21-29`, `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:24-31`

### First launch: Workspace 1 with the managed windows, nothing moves

`core` · `tested` · `hand-checked`

The first time koko launches (no runtime state on disk), it creates Workspace 1: number 1, named "Workspace 1", active, in the normal view, with a copy of the Halves template on the main display. Every managed window whose centre is on the main display becomes a member of Workspace 1 with a free placement at the frame it has now (windows on another display join that display's workspace, below). No window moves and none is snapped into the Halves zones, even when it happens to overlap one. Windows that are not managed, and windows of an app that does not answer within the scan, are not taken in. The platform check after the grant showed "Workspace 1 · 3 windows" for three open windows, and the release gate's first launch with five windows passed.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:85-109`, `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:6-20`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:95-103`, `FirstLaunchTests.a first launch on one display creates Workspace 1 with Halves on the main display`, `FirstLaunchTests."a first launch makes exactly the managed windows members of the workspace shown on their display, moving nothing"`, `FirstLaunchTests.at first launch an app that is not answering adds no member`, `FirstLaunchTests.every zone copied into Workspace 1 gets its own id`, `.scratch/mvp-01-one-display/issues/07-platform-check-on-this-mac.md:33`, release gate item 2

### First launch with a second display: it shows a workspace of its own, with its windows

`core` · `tested` · `multi-display`

Every other connected display gets a new workspace at first launch, numbered and named as ⌃⌥⌘N would, and every managed window centred on that display becomes a member of it with a free placement on that display at the frame it has now. With the AW2724HF connected, Workspace 1 shows on the MacBook with the MacBook's windows and Workspace 2 on the AW2724HF with the AW2724HF's. Nothing moves on either display. See [Displays](displays.md#windows-on-every-display-are-members-of-the-workspace-shown-there).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:80-112`, `Sources/KokoCore/Workspace/WorkspaceState+DisplayAssignment.swift`, `DisplayAssignmentTests."a first launch in arrangement A shows Workspace 1 on the MacBook and Workspace 2 on the AW2724HF, each with its display's window"`, `FirstLaunchTests."a first launch makes exactly the managed windows members of the workspace shown on their display, moving nothing"`, `MembersOnEveryDisplayTests."a first launch makes the managed windows on each display members of that display's workspace"`. Core-tested on arrangement A and with a display to the right; not checked by hand.

### First launch: hidden, fullscreen and minimized windows

`core` · `tested`

A window of a hidden app (⌘H) and a window in native fullscreen become members of Workspace 1 marked left alone, with a free placement at their current frame. A minimized window is not taken in at first launch; it is decided when you restore it (see [Windows come and go](windows-come-and-go.md)).

Evidence: `Sources/KokoCore/Events/WindowCandidate.swift:40`, `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:15`, `FirstLaunchTests.at first launch windows of a hidden app and fullscreen windows are members left alone`, `FirstLaunchTests.at first launch a minimized window is not tracked`, `RandomSequenceTests.random first launches track windows, some of them left alone`

### First launch: a window lost off-screen is brought back

`safety` · `tested`

A managed window whose centre is on no connected display (for example one left at the park point by an earlier run whose state is gone) is moved to the centre of the main display's visible area, keeping its size, and joins Workspace 1 with a free placement there. This is the only window first launch moves. A window left alone is never moved this way. Rescue in general is described in [Parking and rescue](parking-and-rescue.md).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:82-123`, `FirstLaunchTests.at first launch a managed window centred on no display is centred on the main display and joins Workspace 1`

### First launch also happens after a lost or damaged state

`safety` · `tested`

koko launches as on a first launch when the runtime state file is missing, when it holds no active workspace, or when it cannot be decoded, including a file written with a newer schema version (the file is set aside first). Everything from the earlier run is then dropped. See [Persistence and recovery](persistence-and-recovery.md).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:12-16`, `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:16-29`, `RelaunchTests.a persisted state without its active workspace launches as a first launch`, `EngineRuntimeStateTests.a runtime state that cannot be decoded is set aside under the bad name and koko launches as on first launch`

### First launch without the Accessibility permission

`core` · `tested` · `hand-checked`

While koko is not trusted it reads no window and creates no workspace: the launch waits. On the grant (or right away when koko starts already trusted) it reads the runtime state, takes one scan of the windows and launches with it, without a restart. The launch happens once per run: revoking and granting again later does not launch a second time. If the permission is revoked before the launch's scan starts, no window is read and the next grant launches. The platform check recorded "Workspace 1 · 3 windows" right after the grant, and the release gate recorded zones working after the grant without a restart. What the menu and the setup window show meanwhile, and the tip shown on the grant, are in [Permissions and setup](permissions-and-setup.md).

Evidence: `Sources/KokoPlatform/Engine/Engine+Trust.swift:14-32`, `Sources/KokoPlatform/Engine/Engine+Launch.swift:12-28`, `EngineTests.no observation is requested before the grant, and after it one observation leads to one launch`, `EngineTests.start takes no observation while untrusted, and the grant takes one`, `EngineTests.a grant revoked before the launch's scan starts reads no window, and the next grant launches`, `EngineTests.launching already trusted takes the first observation at once`, `.scratch/mvp-01-one-display/issues/07-platform-check-on-this-mac.md:33`, release gate item 1 (`.scratch/mvp-01-one-display/spec.md:397`)

### Nothing happens before the first launch

`safety` · `tested`

Hotkeys start on the grant, a moment before the launch has read the runtime state and scanned the windows. Until the launch is handled, koko ignores every input except the launch itself: a ⌃⌥⌘ digit announces nothing (no "No workspace n" for a workspace that exists), and switching, new workspace, build mode, renaming, window scans and Quit change nothing.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:8-10`, `SendTests.switching to a number before the first launch announces nothing and changes nothing`, `SwitchTests.a switch before the first launch or to an unknown workspace changes nothing`, `NewWorkspaceTests.a new workspace before the first launch changes nothing`, `BuildModeTests.build-mode events before the first launch change nothing`, `ObservedTests.an observation before the first launch changes nothing`, `RelaunchTests.quit before the first launch changes nothing`

### First launch takes the scan as it is

`corner case` · `untested`

Unlike later scans, the first launch takes windows in even when the left mouse button is down or the screen is locked: neither is checked on that path. A launch scan with no display at all creates Workspace 1 with no zones and no members.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:85-109`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:95-103`, compare `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:26` and `:216`

## Not covered

- Choosing which apps or windows koko ignores, or keeping an app visible in every workspace on purpose. Only the fixed rule decides. (Why: per-app ignore lists and pinned apps are out of scope for MVP 01, `.scratch/mvp-01-one-display/spec.md:388`, OQ-11, and an ignore list is out of MVP 02 scope too.)
- Managing a window the rule rejects, such as a picture-in-picture player, an always-on-top window, or a menu-bar app's settings window. It stays visible everywhere. (Why: the eligibility rule; no override exists.)
- A window that opened small or non-standard and only became a normal window more than 5 seconds later is never managed while it exists. It stays visible everywhere until it is closed or koko restarts. (Why: settling time in the eligibility rule.)
- Snapping the windows open at first launch into Workspace 1's Halves zones. They keep free placements at their current frames. (Why: first launch moves nothing, story 20.)

## Multiple displays

- First launch takes in the managed windows centred on every display, each into the workspace its display shows (above). Hidden later, each parks at its own display's corner (MVP 03 Issue 05). Core-tested with a second display and on the owner's arrangement A (`FirstLaunchTests`, `MembersOnEveryDisplayTests`, `DisplayAssignmentTests`); not checked by hand.
- Workspace 1 gets the Halves template on the main display only; no other display gets zones. The state lists the main display first. Tested with a second display: `FirstLaunchTests.the main display comes first among the displays the state keeps` (it checks the main display's layout comes first, not that the other display has none). No hand check with multiple displays recorded.
- A window on another display is decided by the eligibility rule like any other and joins the workspace shown there (`ObservedTests."a new window on another display joins the workspace shown there, and an unmanaged one does not join"`). No hand check with multiple displays recorded.
- Rescue at first launch only moves windows centred on no display. A window that sits at the main display's park point but whose centre falls on another display (possible only when no parking corner is clear) counts as on a display: it is neither rescued nor taken in, and stays at the corner. No test uses more than one display for rescue. No hand check with multiple displays recorded.
- The random-sequence tests start with first launches on random display setups (laptop alone, laptop with an external display, external display alone or main, three displays with two identical monitors) and check the invariants, including "every tracked window's display is a connected display" (invariant 8, which checks the display a window is recorded on, not its frame): `RandomSequenceTests.a thousand random events keep every invariant and the same seed replays to the same state`. No hand check with multiple displays recorded.

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| 5 s | How long a "not managed" decision is reconsidered after a window is first seen | `Sources/KokoCore/Eligibility/Eligibility.swift:10` |
| 100 × 50 pt | Smallest window koko manages | `Sources/KokoCore/Eligibility/Eligibility.swift:11-12` |
| layer 0 | Only normal-level windows are managed | `Sources/KokoCore/Eligibility/Eligibility.swift:59` |
| `AXWindow` / `AXStandardWindow` | Required AX role and subrole | `Sources/KokoCore/Eligibility/Eligibility.swift:57` |
| 1, "Workspace 1" | Number and name of the workspace first launch creates | `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:91-93` |
| Halves | Template copied onto the main display at first launch | `Sources/KokoCore/Zones/BuiltInTemplates.swift:7` |
| 3 s | Scan deadline per app; an app slower than this is "not answering" and adds no window | `Sources/KokoPlatform/WindowSystem/WindowScan.swift:14` |

## Divergences

- None found. Issue 04 says first launch "returns no effects"; Issue 12 (resolved) later added the rescue of off-display windows to every launch, which the code does. That is a later decision, not a divergence.

## Open points

- Windows on other macOS Spaces (Mission Control desktops): whether Accessibility lists them during the scan cannot be settled from the code. If it does and their centre is on a display, they would join that display's workspace like any other window.
- A first launch whose scan reports no display creates Workspace 1 with no zones. What the next scan with displays does to that workspace (seeding from an arrangement with no zones) was not traced here; see [Displays](displays.md).
- The live filter that skips non-regular apps and koko's own process (`LiveWindowSystem.swift:29`) has no test; only the core rule's equivalent checks are tested.
