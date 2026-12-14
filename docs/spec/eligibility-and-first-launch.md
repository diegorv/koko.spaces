# Which windows koko manages and the first launch

koko groups a regular app’s standard, movable, normal-level windows into workspaces. Dialogs, panels, sheets, always-on-top players, windows of menu-bar apps and koko’s own windows stay outside those workspaces. At first launch with Accessibility permission, each connected display shows a workspace. Managed windows already on a display join its workspace at their existing frames. koko brings eligible off-screen windows back to the main display.

## Behaviors

### The eligibility rule

`core` · `tested` · `hand-checked`

A window is managed only when all of these hold: its app is a regular app (one with a Dock icon) and is not koko; it is an `AXWindow` with the `AXStandardWindow` subrole; it has a non-zero CoreGraphics window id; it sits at CoreGraphics layer 0; it is at least 100 × 50 points; and its position can be set. A window that fails any one of these is not managed. Tested cases that are not managed: a dialog, a system dialog, a floating panel, a sheet, a window with no subrole, a window at layer 3 or -1, a 99 × 49, 99 × 600 or 900 × 49 window, a zero window id, a window whose position cannot be set, koko's own window, and a window of an accessory or prohibited app. Rows taken from AeroSpace's AX dumps cover Finder, Terminal and Calendar settings (managed) and Chrome picture-in-picture, the Spotify mini player, a Chrome extension popup, an alert, a Transmission inspector, Raycast and About This Mac (not managed). The release gate recorded that dialogs and a mini player stay visible everywhere. An app's launch panel that reports a standard window is managed: TextEdit's Open panel, shown when TextEdit opens with no document, was joined and seated like a document window on the owner's Mac (2026-11-22, daily-workflow-gaps Issue 08), and no field the rule reads tells the two apart. What happens to the panel and to the window after it is in [Windows that come and go](windows-come-and-go.md#a-window-you-open-joins-the-active-workspace-where-it-opened).

Evidence: `Sources/KokoCore/Eligibility/Eligibility.swift` (`passesRule`), `EligibilityTests.the eligibility rule decides at first sight` (tables `rules` and `axDumps`), [MVP 01 release gate](../../.scratch/archived/mvp-01-one-display/spec.md#release-gate), item 2. The [MVP 01 ledger](https://github.com/diegorv/koko.spaces/blob/2e9c4e874376b7980dc123f93cfe018a3e74cddf/.scratch/archived/mvp-01-one-display/ledger.md#L131) records the owner completing the gate on 2026-11-19.

### Apps koko never reads

`core` · `untested`

koko scans only regular apps, and never its own process: menu-bar (accessory) apps and background apps are not asked for their windows at all, so their windows (a menu-bar app's settings window, for example) are never managed. A window that the CoreGraphics window list does not show, or whose position and size Accessibility cannot read, is dropped before the rule runs. If the app's window list cannot be read, or any window attribute cannot complete in time, the whole app counts as not answering for that scan and none of its windows is decided, rather than some being missed (only the last step, a failed read becoming "not answering", is tested: `AppAnswerReadingTests.a read that failed is not answering, never an app with no windows`). The rule's own checks on the app's policy and on koko repeat the app filter, and only those core checks have tests.

Evidence: `Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:27-29`, `Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:53-56`, `Sources/KokoPlatform/Accessibility/AccessibilityElement.swift:18-35`, `Sources/KokoPlatform/Accessibility/AccessibilityElement.swift:144-149`, `Sources/KokoPlatform/WindowSystem/AppAnswer+Reading.swift:7-12`

### A window gets 5 seconds to look like a standard window

`corner case` · `tested`

Some apps (Electron, Chrome) open a window with a non-standard subrole or a tiny size and fix it a moment later. A "not managed" decision is therefore made again on every scan for 5 seconds from the first time koko saw the window. If the window passes the rule within that time, it is managed from then on. If it still fails 5 seconds after it was first seen (at exactly 5 s it already counts as too late), it stays unmanaged for as long as it exists, even if it later becomes a standard, full-size window. Once a window is managed it stays managed, even if a later scan reports it as a dialog. Decisions are kept per app and window id, so the same id in another app is decided separately.

One refusal is never final: a window whose only failing check, at every scan that refused it, was that its position cannot be set is decided again at every scan for as long as it exists, and is managed from the first scan that finds it passing the rule. It then joins like any window that opens. Windows App's remote session window cannot be moved while it connects, for longer than 5 seconds, and was left visible everywhere until koko restarted (2026-12-14). A window refused even once for another reason, except while minimized, keeps the 5-second limit. As in the first 5 seconds, there is no timed re-check: the window joins at the next scan another trigger takes, usually the next click or activation. An app rule with `--switch` then switches to its workspace, however long after the window opened.

There is no timed re-check: the window is decided again only when some other trigger takes a scan within those 5 seconds (an Accessibility window notification such as moved or resized, an app launch, hide or activation, a mouse-up, or the 2-second check finding a changed set of window ids). An app that fixes its window's subrole without any of these happening misses the chance. This part has no test.

Evidence: `Sources/KokoCore/Eligibility/Eligibility.swift` (`decision`, `isManaged`), `Sources/KokoPlatform/Engine/Engine+Observing.swift:84-97`, `Sources/KokoPlatform/Accessibility/AccessibilityWatcher.swift:23-30`, `Sources/KokoPlatform/Observing/LiveObservationTriggers.swift:46-61`, `Sources/KokoPlatform/Observing/LiveObservationTriggers.swift:95-112`, `Sources/KokoPlatform/Pointer/PointerService.swift:89`, `EligibilityTests.a window first seen non-standard and standard 2 s later becomes managed`, `EligibilityTests.a window still non-standard 5 s after it was first seen stays unmanaged for good`, `EligibilityTests.a managed window stays managed when a later observation reports a non-standard subrole`, `EligibilityTests.the same window id in another app is decided on its own`, `EligibilityTests.a window whose position becomes settable after its settling time becomes managed then`, `EligibilityTests.a window refused for another reason, then unsettable, then passing stays unmanaged for good`, `EligibilityTests.a window unsettable past its settling time, then small, then passing stays unmanaged for good`, `EligibilityTests.a window seen minimized is not refused for what it reports while minimized`, `ObservedTests.a window unmovable past its settling time joins once it is observed movable`

### A minimized window is decided once it is restored

`corner case` · `tested`

A window that is minimized when koko first sees it is not decided, and its 5-second clock does not start. When you restore it, however long that takes, the rule decides it then. Only minimizing defers the decision: a window of a hidden app or a fullscreen window is decided at once.

Evidence: `Sources/KokoCore/Eligibility/Eligibility.swift:33`, `EligibilityTests.a window first seen minimized registers once it is restored, however long that takes`, `ObservedTests.a window first seen minimized joins once it is observed restored`

### Decisions are forgotten when the window goes, and when koko restarts

`corner case` · `tested`

koko drops what it decided about a window once the window leaves the CoreGraphics window list or its app quits. The decisions are not saved in the runtime state, and a relaunch from a saved state also starts with none, so every start of koko decides every window afresh. A window that stayed unmanaged for good in the last run (it opened tiny, then grew) is decided again at the next start, and is managed at once if it now passes. The app-quit case has no test of its own.

Evidence: `Sources/KokoCore/Eligibility/Eligibility.swift:47-53`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:149`, `Sources/KokoCore/Workspace/WorkspaceState.swift:39-40`, `Sources/KokoCore/Workspace/WorkspaceState.swift:210`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:78`, `ObservedTests.a window gone from the window list stops being an eligibility sighting`, `RuntimeStateCodecTests.the drag state and the eligibility decisions are not in the JSON`

### Ignored windows stay visible in every workspace

`core` · `untested` · `hand-checked`

A window koko does not manage never becomes a member of a workspace, so switching never parks or moves it: it stays where it is, on top of whatever workspace you switch to. Every window move koko makes names a tracked window, and an ignored window is never tracked. Grabbing an ignored window does not show zones. Activating one clears the focused window. If the last click was on the bare desktop, koko can return focus tracking to that display. The release gate recorded dialogs and a mini player staying visible everywhere; no unit test asserts that a switch leaves an ignored window alone.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:6-20` (the only way a window becomes tracked), `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:16-22, 251-260`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:35-43`, `DragTrackerTests.a mouse-down during show all, over the bare desktop or over a window koko does not track does not arm`, `ActivatedTests.activated for a window koko does not track changes nothing but the focused window`, release gate item 2

### Sending while an ignored window is in front

`corner case` · `tested` (Show All) · `untested` (normal view with an ignored window in front)

With a dialog or panel in front, ⌃⌥⌘⇧ + digit can send the most recently focused managed member of the workspace shown on the focused display. During Show All the shortcut uses the window with the keyboard. When that window is ignored, the HUD says “No koko window has the keyboard” and nothing moves. See [Send and hotkeys](send-and-hotkeys.md).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift` (`activate`), `Sources/KokoCore/Workspace/WorkspaceState+Send.swift` (`sendFrontWindow`, `sendStep(toNumber:)`), `ShowAllTests.during show all the send hotkey with the keyboard on a window koko does not track only says so`.

### First launch: Workspace 1 with the managed windows, nothing moves

`core` · `tested` · `hand-checked`

With no runtime state to resume, koko creates Workspace 1 and shows it on the main display in the normal view. Its default layout is Halves. If settings already define variants for a numbered workspace, it starts on the first variant. Each eligible window centred on a connected display joins the workspace shown there at its current frame, with a free placement. An app that misses the scan deadline contributes no windows to this observation. Off-screen windows are handled by the rescue rule below. On the owner’s Mac, the platform check showed “Workspace 1 · 3 windows” after the grant.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift` (`firstLaunch`), `WorkspaceState+Membership.swift` (`joinWorkspace`), `FirstLaunchTests.a first launch on one display creates Workspace 1 with one Halves layout`, `FirstLaunchTests.a first launch makes exactly the managed windows members of the workspace shown on their display, moving nothing`, `FirstLaunchTests.at first launch an app that is not answering adds no member`, [MVP 01 platform check](../../.scratch/archived/mvp-01-one-display/issues/07-platform-check-on-this-mac.md).

### First launch with a second display: it shows a workspace of its own, with its windows

`core` · `tested` · `multi-display`

Each additional display gets a new workspace with the next available number and the default Halves layout, unless settings supply a variant for that number. In arrangement A, the MacBook is the main display and shows Workspace 1. The AW2724HF shows Workspace 2. Each eligible window joins the workspace of the display containing its centre and keeps its frame. See [Displays](displays.md#windows-on-every-display-are-members-of-the-workspace-shown-there).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift`, `Sources/KokoCore/Workspace/WorkspaceState+DisplayAssignment.swift`, `DisplayAssignmentTests."a first launch in arrangement A shows Workspace 1 on the MacBook and Workspace 2 on the AW2724HF, each with its display's window"`, `FirstLaunchTests."a first launch makes exactly the managed windows members of the workspace shown on their display, moving nothing"`, `MembersOnEveryDisplayTests."a first launch makes the managed windows on each display members of that display's workspace"`. Core-tested on arrangement A and with a display to the right. The [2026-11-22 installed-app check](../../.scratch/archived/mvp-03-multi-display/issues/04-windows-on-every-display-are-members.md) confirmed that Finder on the AW belonged to Workspace 2 while the MacBook switched workspaces (build `f4eebd5`).

### First launch: hidden, fullscreen and minimized windows

`core` · `tested`

A window of a hidden app (⌘H) and a window in native fullscreen join the workspace shown on their display. koko marks them left alone and records their current frames as free placements. A minimized window is not taken in at first launch; it is decided when you restore it (see [Windows come and go](windows-come-and-go.md)).

Evidence: `Sources/KokoCore/Events/WindowCandidate.swift:40`, `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:15`, `FirstLaunchTests.at first launch windows of a hidden app and fullscreen windows are members left alone`, `FirstLaunchTests.at first launch a minimized window is not tracked`, `RandomSequenceTests.random first launches track windows, some of them left alone`

### First launch: a window lost off-screen is brought back

`safety` · `tested`

A managed window whose centre lies outside every connected display is rescued to the main display and joins Workspace 1 with a free placement. koko centres its existing frame within the visible area. With a bar top inset, a window too tall to fit is shortened and moved below the bar. koko skips windows marked left alone. See [Parking and rescue](parking-and-rescue.md).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift` (`rescue`, `rescueFrame`), `Sources/KokoCore/Displays/Display.swift` (`keptBelowBar`), `FirstLaunchTests.at first launch a managed window centred on no display is centred on the main display and joins Workspace 1`.

### First launch also happens after a lost or damaged state

`safety` · `tested`

koko starts a fresh desk when the runtime state file is missing, when the saved desk has no workspace shown on its main display, or when the file cannot be read or decoded. On a read or decode error, koko tries to set the file aside as `state.json.bad`. Settings, including saved variant definitions, are stored separately. See [Persistence and recovery](persistence-and-recovery.md).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:56-62`, `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:16-29`, `RelaunchTests.a persisted state without its active workspace launches as a first launch`, `EngineRuntimeStateTests.a runtime state that cannot be decoded is set aside under the bad name and koko launches as on first launch`

### First launch without the Accessibility permission

`core` · `tested` · `hand-checked`

While koko lacks Accessibility permission it leaves the desk uninitialized. On grant, or immediately when started with permission, it reads the runtime state and requests a window scan. If the CoreGraphics window list is unavailable, it retries every 2 seconds without sending a launch event or writing desk state. Once the window list is available, koko reads the apps in parallel. A hung app can delay launch until its 3-second scan deadline. koko then marks it as not answering and launches with the other apps’ answers, without retrying the whole scan. Revoking trust before scanning or during the retry wait lets the next grant try again. Once launch succeeds, later grants resume services on the same desk. See [Permissions and setup](permissions-and-setup.md).

Evidence: `Sources/KokoPlatform/Engine/Engine+Launch.swift` (`launchObservation`), `Engine+Observing.swift` (`windowListCheckInterval`), `Sources/KokoPlatform/WindowSystem/WindowScan.swift` (`answers`, `answerTimeout`), `EngineTests.an app that hangs past the timeout is not answering, the others answer, and the scan does not wait for it`, `EngineRelaunchResolutionTests.a launch that cannot read the window list sends and writes nothing and reads again until it can`, `EngineRelaunchResolutionTests.a revocation while the launch waits for the window list ends the wait, and the next grant launches`, [MVP 01 platform check](../../.scratch/archived/mvp-01-one-display/issues/07-platform-check-on-this-mac.md).

### Nothing happens before the first launch

`safety` · `tested`

Hotkeys start on the grant, a moment before the launch has read the runtime state and scanned the windows. Until the launch is handled, koko accepts the launch settings for accordion padding, waiting places and pointer-following, but ignores desk actions: a ⌃⌥⌘ digit announces nothing (no "No workspace n" for a workspace that exists), and switching, new workspace, build mode, renaming, window scans and Quit change nothing.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:25-30`, `SendTests.switching to a number before the first launch announces nothing and changes nothing`, `SwitchTests.a switch before the first launch or to an unknown workspace changes nothing`, `NewWorkspaceTests.a new workspace before the first launch changes nothing`, `BuildModeTests.build-mode events before the first launch change nothing`, `ObservedTests.an observation before the first launch changes nothing`, `RelaunchTests.quit before the first launch changes nothing`

### First launch takes the scan as it is

`corner case` · `tested` (no display) · `untested` (button down or session locked at first launch)

First launch admits eligible windows even when the left mouse button is down or the screen is locked. If the scan reports no displays, koko creates Workspace 1 with no members and shows it nowhere. It starts on the first valid variant defined for Workspace 1 in settings, or with Halves by default. When the main display first appears, it shows Workspace 1 with that variant’s zones and seats. Eligible windows that join there keep their observed frames unless the active variant seats their app. A matching seat can move the window to its zone.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift` (`firstLaunch`), `WorkspaceState+VariantDefinitions.swift` (`adoptVariantDefinitions`), `WorkspaceState+DisplayChange.swift` (`adoptDisplays`), `WorkspaceState+Observed.swift` (`apply`), `WorkspaceState+Seats.swift` (`seatNewcomer`), `FirstLaunchTests.a first launch with no main display shows Workspace 1 nowhere, and the next observation on the main display gives the MVP 02 result`.

## Not covered

- Choosing which apps or windows koko ignores, or keeping an app visible in every workspace on purpose. Only the fixed rule decides. (Why: per-app ignore lists and pinned apps are out of scope for MVP 01, `.scratch/archived/mvp-01-one-display/spec.md:388`, OQ-11, and an ignore list is out of MVP 02 scope too.)
- Managing a window the rule rejects, such as a picture-in-picture player, an always-on-top window, or a menu-bar app's settings window. It stays visible everywhere. (Why: the eligibility rule; no override exists.)
- A window that opened small or non-standard and only became a normal window more than 5 seconds later is never managed while it exists (a window refused only because its position could not be set is the exception, above). It stays visible everywhere until it is closed or koko restarts. (Why: settling time in the eligibility rule.)
- Snapping existing on-screen windows into zones on first launch. They start with free placements on their own displays.

## Multiple displays

- First launch uses the same eligibility and membership rules on every display. The state lists the main display first. Each new workspace starts with its own layout. See `FirstLaunchTests`, `DisplayAssignmentTests` and `MembersOnEveryDisplayTests`.
- An eligible window whose centre falls on a neighbouring display joins the workspace shown there, even if the frame starts at the main display’s parking corner. First-launch rescue only applies when the centre falls outside every connected display.
- The random-sequence tests cover the laptop alone, the laptop with an external display, the external alone or main, and three displays with two identical monitors. They check that every tracked window belongs to a connected display. The installed-app result for arrangement A is recorded above.

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| 5 s | How long a "not managed" decision is reconsidered after a window is first seen | `Sources/KokoCore/Eligibility/Eligibility.swift:10` |
| 100 × 50 pt | Smallest window koko manages | `Sources/KokoCore/Eligibility/Eligibility.swift:11-12` |
| layer 0 | Only normal-level windows are managed | `Sources/KokoCore/Eligibility/Eligibility.swift:59` |
| `AXWindow` / `AXStandardWindow` | Required AX role and subrole | `Sources/KokoCore/Eligibility/Eligibility.swift:57` |
| 1, "Workspace 1" | Number and name of the workspace first launch creates | `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:300-303` |
| Halves | Default layout of each new workspace | `Sources/KokoCore/Zones/BuiltInTemplates.swift:7` |
| 2 s | Delay before retrying an unavailable CoreGraphics window list at launch | `Sources/KokoPlatform/Engine/Engine+Observing.swift:47` |
| 3 s | Scan deadline per app; an app slower than this is "not answering" and adds no window | `Sources/KokoPlatform/WindowSystem/WindowScan.swift:14` |

## Divergences

- None found. Issue 04 says first launch "returns no effects"; Issue 12 (resolved) later added the rescue of off-display windows to every launch, which the code does. That is a later decision, not a divergence.

## Open points

- Windows on other macOS Spaces (Mission Control desktops): whether Accessibility lists them during the scan cannot be settled from the code. If it does and their centre is on a display, they would join that display's workspace like any other window.
- The live filter that skips non-regular apps and koko's own process (`LiveWindowSystem.swift:29`) has no test; only the core rule's equivalent checks are tested.
