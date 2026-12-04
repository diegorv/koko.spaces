# Bar bridge

An external status bar (the owner's sketchybar) can show koko's workspaces, light the active one, show the apps in each, and switch workspace on a click. koko gives it four things: a snapshot file of the desk, a distributed notification after each change to that file, a `koko://switch?number=N` URL, and a top inset that keeps koko's zones below the bar. This file states that contract precisely enough to write a bar against it. Why it exists ahead of a CLI is in ADR-0009.

## Behaviors

### The snapshot file: where it is

`core` · `untested`

koko writes the desk to `~/Library/Application Support/<bundle id>/snapshot.json`, the same folder as `state.json`. The bundle id is the app's own (`dev.diegorv.koko-spaces` in `Bundle/Info.plist`, which is also the fallback). koko creates the folder if it is missing and replaces the file atomically, so a reader never sees half a file. koko only writes this file: it never reads it back, never deletes it, and keeps no `.bad` copy or migration for it.

Evidence: `Sources/KokoPlatform/BarSnapshot/LiveBarSnapshotFile.swift`, `Sources/KokoSpaces/KokoSpacesMain.swift`, `Sources/KokoSpaces/KokoSpacesApp.swift`

### The snapshot file: exact contents

`core` · `tested`

The file is pretty-printed JSON with sorted keys. It always has seven top-level keys:

- `protocolVersion`: always `1`.
- `pid`: koko's process id.
- `ready`: `true` once koko has launched, `false` before.
- `active`: the **id** (not the number) of the workspace the main display shows, or `null` when not ready or while no main display is known (a first launch that observed no main display). Bars that read this field keep the main display's workspace highlighted when another display takes the focus.
- `displays`: one object per connected display, the main display first, then the others by frame (x, then y); an empty array before koko has launched. Each has exactly `id` (the display's key, `<uuid>#<index>`, which the switch URL's `display=` takes), `frame` (`{x, y, width, height}` in points, origin at the main display's top-left, y growing downward), `isMain` and `active` (the **id** of the workspace the display shows, or `null` when it shows none). `displays` was added within `protocolVersion` 1: a bar that ignores unknown keys keeps working unchanged.
- `focused`: the **id** of the workspace the focused display shows (the display of the window you type in or last clicked; the main display's while no display is focused), or `null` when that display shows none. A bar can highlight that workspace on every display. When a click on another display's bare desktop changes only `focused`, koko writes the snapshot and posts the notification. The click requires no `state.json` write. Added within `protocolVersion` 1.

  Evidence: `Sources/KokoCore/BarSnapshot/BarSnapshot.swift` (`focused`), `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift` (`persist`, the `.none` case), `BarSnapshotTests.focused names the workspace the focused display shows, the main display's when none is focused`, `EngineBarSnapshotTests.a click that only moves the focus to the other display writes a snapshot with its workspace as focused`
- `workspaces`: one object per workspace, in koko's order (by number, then creation; unnumbered workspaces last), each with exactly `id` (integer), `number` (integer 1 to 9, or `null` for an unnumbered workspace; the key is always present), `name` (string), and `apps`.

`id`, `number` and `name` are independent: a workspace with id 4 can sit on ⌃⌥⌘2 and be named "Workspace 3". `apps` lists each distinct app among the workspace's members that have a window, one entry per bundle id, sorted by bundle id, as `{ "appName": ..., "bundleId": ... }`. Two windows of one app give one entry. An unchanged desk always encodes to the same bytes, whatever order macOS listed the displays in.

Evidence: `Sources/KokoCore/BarSnapshot/BarSnapshot.swift`, `Sources/KokoCore/Workspace/WorkspaceState.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`, `BarSnapshotTests."with two displays the snapshot lists both, main first, and active stays the main display's"`, `BarSnapshotTests."in arrangement B the AW2724HF is main, so it comes first and gives active"`, `BarSnapshotTests."the same desk encodes to the same bytes, whatever order the displays were observed in"`, `BarSnapshotTests.the Contract's example keeps id, number and name apart and gives the active workspace's id`, `BarSnapshotTests.two windows of one app give one app entry, and apps are ordered by bundle id`, `BarSnapshotTests.a small state encodes to the Contract's JSON with null for an unnumbered workspace`, `BarSnapshotTests.the state before the first launched event is not ready and has no workspaces`

### The app name

`core` · `tested` · `hand-checked`

`appName` is the name macOS shows for the app: the running app's localized name (what `lsappinfo` reports as `LSDisplayName`), else the installed bundle's `CFBundleDisplayName`, else its `CFBundleName`. When none of these is found, `appName` is the bundle id. The name is looked up each time the snapshot is built. The owner checked that every app in use shows its own logo in the bar; WhatsApp's name carries a leading U+200E that the bar strips.

Evidence: `Sources/KokoPlatform/Apps/AppDisplayName.swift`, `Sources/KokoSpaces/KokoSpacesApp.swift`, `Sources/KokoCore/BarSnapshot/BarSnapshot.swift`, `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift`, `BarSnapshotTests.an app whose name the lookup cannot give uses its bundle id as its name` (fallback only; the live lookup has no test), Issue 05 check 7 and Comments

### When the snapshot is written

`core` · `tested` · `hand-checked`

After koko saves a workspace switch, creation, deletion or rename, a change to window membership or placement, or a display change, it builds a snapshot. It also builds one when the focused display's workspace changes without a change to saved state. A title-only change skips the snapshot. Focusing another window in the same workspace can update the workspace's most recently focused member in `state.json` and trigger a snapshot build. koko compares the result with the last snapshot it wrote successfully. When the contents match, it skips both the file write and the notification. This also applies when entering show all or build mode, moving a window, or adding a second window of an app the workspace already lists. The owner measured pill 2 lighting 89 ms after koko wrote the snapshot for ⌃⌥⌘2.

Evidence: `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift`, `Sources/KokoCore/RuntimeState/RuntimeStateChange.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift` (`markFocused`), `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift`, `EngineBarSnapshotTests.a switch writes a snapshot whose active is the new workspace, after state.json and before the post`, `EngineBarSnapshotTests.a title-only change writes no snapshot and posts nothing`, `EngineBarSnapshotTests."a switch on the AW2724HF writes one snapshot that differs only in the AW's active, and posts once"`, `EngineBarSnapshotTests.a focus change within the workspace leaves the snapshot as it was and posts nothing`, Issue 05 checks 3 and 5 (show all and build mode not writing are read from the code; no test)

### A new workspace shows up before it is named

`corner case` · `tested`

Choosing New workspace writes a snapshot at once: the new workspace is already in it, shown on the display where it was created, with its default name ("Workspace N"), while the name prompt is still open. Confirming a different name (trimmed; an empty one keeps the default) rewrites the snapshot with it. Cancelling the prompt deletes the workspace and makes the previous one active, which writes the snapshot again without it.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift`, `EngineBarSnapshotTests.a switch writes a snapshot whose active is the new workspace, after state.json and before the post` (asserts the snapshot after New workspace has the new workspace active; the cancel case is read from the code)

### Order: state, then snapshot, then notification

`safety` · `tested`

A title-only change schedules a state write with a three-second delay and skips the bar snapshot. For other changes to persistent state, koko queues the snapshot and builds it once the corresponding state write succeeds. When focus alone moves to a display showing a different workspace, the snapshot waits for state writes already started. It can reach the bar while a title-only write is still waiting for its timer. Snapshot writes run one at a time in event order. After each successful write, koko posts the notification so the bar can read the latest file. Window moves proceed independently of the snapshot write.

Evidence: `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift`, `Sources/KokoPlatform/Engine/Engine.swift`, `EngineBarSnapshotTests.a switch writes a snapshot whose active is the new workspace, after state.json and before the post`, `EngineBarSnapshotTests.while the snapshot write is held, a switch's restores and parks still run, and the post waits for the write`, `EngineBarSnapshotTests.two switches in a row write their snapshots one at a time, the second after the first`

### A failed write

`safety` · `tested`

If the `state.json` write fails, no snapshot is written for that change. If the snapshot write itself fails, koko logs it (category `bar-snapshot`) and posts nothing. On the next event that triggers a snapshot, koko compares the current desk with the last snapshot it successfully wrote. If they differ, a successful retry updates the file and posts the notification.

Evidence: `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift`, `EngineBarSnapshotTests.a failed snapshot write posts nothing, and the next change writes and posts again`, `EngineBarSnapshotTests.a failed state write is followed by no snapshot, and the next change catches up`

### The change notification

`core` · `tested` · `hand-checked`

After each snapshot write, koko posts the distributed notification `dev.diegorv.koko-spaces.deskChanged`, with no object and no payload, delivered immediately even while koko is in the background. It is posted once per write, never without a write. The bar registers it as a sketchybar event; the owner checked that the bar repaints on it.

Evidence: `Sources/KokoPlatform/BarSnapshot/LiveDeskChangeNotifier.swift`, `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift`, `LiveDeskChangeNotifierTests.a post reaches an observer of the distributed notification`, `EngineBarSnapshotTests.two switches in a row write their snapshots one at a time, the second after the first` (four writes, four posts), Issue 05 check 3

### Launch and the `ready` flag

`corner case` · `tested`

Before the first `launched` event, every event leaves the state unchanged, so nothing is written: the first snapshot of a run comes from the launch and already has `ready: true` and a new `pid`. It is always written, even when the desk matches the file on disk, because koko starts with no record of a last snapshot. Until then, including while koko waits for the Accessibility permission, `snapshot.json` still holds the previous run's desk with the previous run's `pid`. A `ready: false` snapshot can be built but, from the code paths read, is never written by the running app.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift`, `Sources/KokoPlatform/Engine/Engine+Launch.swift`, `Sources/KokoPlatform/Engine/Engine.swift` (`lastSnapshot` starts nil), `EngineBarSnapshotTests.a switch writes a snapshot whose active is the new workspace, after state.json and before the post` (the first snapshot written, by the launch, has an active workspace), `SendTests.switching to a number before the first launch announces nothing and changes nothing` (the "nothing before the launch" part is tested for this event only)

### Quit

`corner case` · `tested` · `hand-checked`

On quit, koko waits for any pending snapshot write and its notification before it exits, within the 3-second quit timeout (past it, koko exits anyway). Quitting does not change the snapshot (a quit restores parked windows but changes no workspace, membership or active workspace), so nothing new is written and the file keeps the last desk and koko's now-dead `pid`. The bar detects koko is gone by checking the `pid`. The owner checked that quitting leaves the pills as they were and relaunching repaints them.

Evidence: `Sources/KokoPlatform/Engine/Engine.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift`, `Sources/KokoPlatform/Engine/Engine+Termination.swift`, `EngineBarSnapshotTests.quit returns only after the pending snapshot write and its post` (also asserts one snapshot write for the launch and the quit together), Issue 05 check 6

### The switch URL

`core` · `tested` · `hand-checked`

Opening `koko://switch?number=N`, with N from 1 to 9, sends the same event as the corresponding ⌃⌥⌘ digit hotkey. If a display already shows the workspace, koko directs focus there. For a hidden workspace, koko first tries its connected preferred display, then the display of its most recently focused member's parked window, then the main display. The pointer follows to the destination when `pointerFollowsDisplay` is enabled and no drag is in progress. If there is no workspace with that number, koko announces “No workspace N”. The bar's pills omit the display. A pill click is a mouse-down on that bar's display, which makes it the focused display, but a hidden workspace still opens on its own display. [Switching](switching-and-show-all.md)

To show a hidden workspace on a particular connected display, append `&display=<uuid>%23<index>` using the display key from the snapshot. A raw `#` starts the URL fragment and leaves the key malformed. koko treats a malformed key as an omitted display. A valid key for a disconnected display produces no switch or announcement and the event log records `switch refused: display gone`. The app handles multiple URLs in order. In the owner's clamshell test on 2026-11-19, build `1922fa9` switched in about 70–300 ms after a pill click. [Bar check](../../.scratch/archived/bar-bridge/issues/05-bar-works-end-to-end.md)

Evidence: `Bundle/Info.plist`, `Sources/KokoSpaces/AppDelegate.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Send.swift`, `SwitchURLTests.a switch URL gives its workspace number, and anything else gives nil`, `SwitchURLTests."a switch URL's display key gives that display, and a raw #, a malformed key or none gives nil"`, `Sources/KokoCore/Events/SwitchURL.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift`, `FocusedDisplaySwitchTests."a switch naming a display shows the workspace there, a row naming none the focused display, a number naming none its own display, and one naming a display that is gone changes nothing"`, `FocusedDisplaySwitchTests."a switch to a number no workspace has, naming a display that is gone, announces nothing"`, `EngineEveryDisplayTests."a switch URL naming a display that is gone changes nothing, and switches no focused display instead"`, `EngineDispatchTests."a switch or a focus naming a gone display writes no marker, and the switch says display gone"`, `EngineEveryDisplayTests."a mouse-down on the built-in display then a switch URL without a display shows a hidden workspace on the AW2724HF it prefers"`, `PreferredDisplaySwitchTests`, `SendTests.switching to a number does what switching to its workspace does`, `SendTests.switching to a number no workspace has announces it and changes nothing`, Issue 05 check 4 and Comments

### Invalid switch URLs

`corner case` · `tested`

The scheme and host match case-insensitively (`KOKO://Switch?number=4` works). koko ignores, and logs at notice level under the `url` category, any URL that is not a switch URL: another scheme or host, any path (even a lone `/`), no `number`, an empty or non-numeric `number`, or a number outside 1 to 9 (0, 10, -1). Only the first `number` query item counts, and only the first `display` one; other query items are ignored. The number is read as a plain integer, so a leading `+` or zero is accepted (`number=+4` and `number=04` give 4; read from the code, no test).

Evidence: `Sources/KokoCore/Events/SwitchURL.swift`, `Sources/KokoSpaces/AppDelegate.swift`, `SwitchURLTests.a switch URL gives its workspace number, and anything else gives nil`

### Switch URLs while not trusted

`safety` · `untested`

koko drops a switch URL (and logs it at notice level under `url`) unless its last permission reading says it holds the Accessibility permission, including after the permission was revoked. The trust check in the delegate has no test.

Evidence: `Sources/KokoSpaces/AppDelegate.swift`, `Sources/KokoPlatform/Engine/Engine.swift`, `Sources/KokoPlatform/Engine/Engine+Trust.swift`

### A click that launches koko does not switch

`corner case` · `untested` · `hand-checked`

When koko is not running, a click on a pill starts koko but does not switch. From the code, koko reads the permission synchronously while it starts, in the composition root. If AppKit hands over the URL after that, which is the usual order but not visible in the code, a granted permission means the URL passes the trust check and is queued as a switch. The launch first reads `state.json` and scans windows, and koko ignores every event before the launch has been handled, so a URL queued ahead of it does nothing and is not logged. Without the permission, the URL is dropped and logged. The owner checked the launch case: koko opened on the saved workspace.

Evidence: `Sources/KokoSpaces/KokoSpacesApp.swift`, `Sources/KokoPlatform/Trust/LiveTrustSource.swift`, `Sources/KokoPlatform/Engine/Engine+Trust.swift`, `Sources/KokoPlatform/Engine/Engine+Launch.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift`, `SendTests.switching to a number before the first launch announces nothing and changes nothing`, Issue 05 Comments (see Open points: the Issue's Notes give a different reason)

### The top inset

`core` · `tested` · `hand-checked`

A `barTopInset` of 54 makes koko treat the top 54 points of every display's visible frame (below the macOS menu bar) as unusable. Everything koko computes from a display's visible frame uses the smaller frame: where zoned windows go, the zone overlay and drop targets while you drag, resizing zones by a window's edges, build mode templates (built-in and yours), the rescue of a lost window, and moving windows onto the main display after a display change (centring, or proportional mapping from the old display's frame). So zoned windows sit below the bar, and koko also corrects free windows above the bar as described below. The value is read once at launch, so a change needs a relaunch (next behavior for where it comes from). A negative value counts as 0 (it is passed through and clamped when the frame is cut). An inset taller than the display leaves a zero-height usable area at the bottom. A bottom parking corner's park point is at the bottom of the visible frame, so the inset does not move it; a top corner's park point is the visible frame's top, so the inset moves it down by the same amount. The owner checked, with the inset set through the defaults key in MVP 01, that after a relaunch the visible frame started at y=84 and a zoned window moved below the bar at the next switch.

Evidence: `Sources/KokoSpaces/KokoSpacesApp.swift`, `Sources/KokoCore/Displays/BarTopInset.swift`, `Sources/KokoCore/Workspace/Frame.swift`, `Sources/KokoPlatform/Displays/LiveDisplayProvider.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`, `Sources/KokoCore/Parking/ParkingGeometry.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift`, `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift`, `BarTopInsetTests.a defaults value becomes points and anything not a number counts as 0`, `FrameTests.a top inset moves the top down and never leaves a negative height`, Issue 01, Issue 05 Comments

### Setting the inset: settings.json and the Settings window

`core` · `tested` · `hand-checked`

The inset is the `barTopInset` entry of `settings.json`, in points; a missing entry is 0. On the first launch without `settings.json`, the `barTopInset` defaults key is copied into the file once (a number or a numeric string, which is what a plain `defaults write dev.diegorv.koko-spaces barTopInset 54` stores; missing, non-numeric, NaN or infinite counts as 0) and never read again, so a later `defaults write` has no effect. The Settings window has a "Bar top inset (points)" field on the General page whose description ends "Applies after koko relaunches.": the displays keep the inset koko launched with, since a live change would recompute every zone and re-fit zoned windows. A negative or non-finite value typed there is refused and changes nothing. Neither Restore Default Hotkeys… nor Appearance's Restore Defaults… changes it, in koko or in `settings.json`. The value is written to `settings.json`, so the next launch uses it.

Evidence: `Sources/KokoCore/Settings/UserSettings.swift`, `Sources/KokoCore/Settings/UserSettings+Codable.swift`, `Sources/KokoPlatform/Settings/LiveSettingsFile.swift`, `Sources/KokoPlatform/Engine/Engine+Settings.swift`, `Sources/KokoSpaces/SettingsWindowView.swift`, `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift`, `UserSettingsTests.the defaults values become the settings`, `UserSettingsTests.values the defaults keys rejected are rejected the same way`, `LiveSettingsFileTests.with no file the defaults keys are copied into a new file`, `LiveSettingsFileTests.once the file exists the defaults keys are not read`, `EngineSettingsTests.the inset is written`, `EngineSettingsTests.a negative or non-finite inset changes and writes nothing`, `UserSettingsTests.the two resets together, in either order, reset the hotkeys, the width and the padding and keep the rest`, `EngineSettingsTests.each change is written to settings.json, keeping a hand edit made after launch to the other fields`, `SettingsWindowModelTests.the border and inset rows have their titles`, `SettingsWindowModelTests.General lists Launch at login, the approval while pending, and the bar top inset, no Restore defaults`. With build `7631a67` on 2026-11-21, changing the inset to 60 in Settings and relaunching moved the top of zoned windows from y=87 to y=93. [Settings check](../../.scratch/archived/mvp-02-daily-polish/issues/13-focus-border-and-bar-inset-in-settings.md)

### No window sits over the bar

`core` · `tested` · `hand-checked`

The inset rule applies only to shown, tracked windows. koko skips minimized, hidden and native-fullscreen windows and leaves untracked floating panels alone. Once the left mouse button is up and the displays are settled, an observation that finds an eligible tracked window above the inset visible frame of the display holding its centre (it just opened there, or another app or the user moved it, or it crossed from the other display) moves it down until its top aligns with the inset visible frame, keeping its x and width; when it would then run past the bottom of the visible frame, its height shrinks to fit. That is one restore, and a free placement records the moved frame, unless the placement is not centred on this display: it is then the window's frame elsewhere, which a restore mapped onto this display (a move of the shown workspace, a switch), and it stays, so a window reported over the bar on the smaller display comes back at its own frame (daily-workflow-gaps Issue 13, see [A frame from another display is mapped onto the display that restores it](displays.md#a-frame-from-another-display-is-mapped-onto-the-display-that-restores-it)). A restore koko computes for a free frame (a switch, a relaunch, the desk re-assert after a display change with its proportional mapping, a send, a bring-in, a delete) and a rescue are moved the same way before the restore, so no second move follows; a relaunch also moves the shown windows it finds over the bar. A free drop (⇧, outside every zone, or onto the other display) over the bar's band is recorded below it and restored there on the drop; during koko's drag nothing moves. A window its app puts back at the frame koko moved it from is left there, so koko and the app do not fight: koko moves it again only when it is seen at a new frame over the bar, or after koko restores it again (a switch, a move of the shown workspace), which ends that guard. Zoned windows already sit below the bar; parked windows and the park point are not affected. Each display uses its own inset visible frame. With `barTopInset` 0 nothing moves: each display carries the inset it was cut by, and the rule only acts with one. Show all's restores use each window's last shown frame unchanged; one over the bar is moved by the next observation. An inset taller than a display leaves no room below the bar, and nothing is moved there.

On 2026-11-23, build `288abe5` was checked on the MacBook and the AW2724HF in arrangement A with an inset of 54. Chrome, Terminal and Spotify sat below the bar on the MacBook (top y=87). On the AW2724HF, Terminal and Spotify moved down to y=−996, and Chrome sat below the bar at y=−850. [Two-display check](../../.scratch/archived/mvp-03-multi-display/issues/24-no-window-sits-over-the-bar.md)

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift`, `Sources/KokoCore/Displays/Display.swift`, `Sources/KokoCore/Workspace/Frame.swift`, `Sources/KokoCore/Workspace/TrackedWindow.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift`, `Sources/KokoPlatform/Displays/LiveDisplayProvider.swift`, `BelowTheBarTests` (every test, on arrangement A with an inset of 54 on both displays), `MoveWorkspaceTests."in fixture B with the bar, a free window wider than the MacBook holds, reported clamped there, comes back at its frame after a swap there and back, three times"`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift` (`handle`), `FrameTests.a frame above an area's top moves down to it and shrinks to fit only then`, `FrameTests.a frame above a zero-height area is not moved`, MVP 03 Issue 24

### koko's own panels ignore the inset

`corner case` · `untested`

The announcement panel (for example "No workspace N"), the build mode panel and the name prompt are placed from the visible frame macOS reports, not the one cut by `barTopInset`. The announcement sits 14 points from the top-right of the screen under the pointer and the build mode panel 12 points below the top centre of the build display, so with a 54-point inset both land inside the bar's band. Both are drawn at the screen-saver level or above; whether they cover the bar on screen has not been checked. The name prompt sits a quarter of the way down its display and is not affected in practice.

Evidence: `Sources/KokoPlatform/HUD/LiveHUD.swift`, `Sources/KokoPlatform/Displays/PanelPlacement.swift`, `Sources/KokoSpaces/BuildModePanelController.swift`

## What a bar can and cannot do through this bridge

A bar can:

- read which workspaces exist, their ids, numbers and names, which workspace the main display shows, which workspace the focused display shows, the connected displays with their keys, frames and the workspace each shows, and the distinct apps in each workspace (by bundle id and display name);
- learn that the desk changed, as soon as the file is written;
- tell that koko is not running (dead `pid`);
- switch to a workspace numbered 1 to 9, while koko holds the Accessibility permission.

A bar cannot:

- switch to an unnumbered workspace, or by id or name;
- create, rename, delete or reorder workspaces, send a window, change zones, start show all or build mode, or quit koko;
- read windows, window counts per app, titles, zones or placements, the focused window, show all or build mode state, displays' visible frames, or whether koko holds the Accessibility permission;
- get a reply to a switch URL: a dropped or failed URL only shows in koko's log;
- tell from the file alone that koko quit cleanly: it relies on the `pid` check, and a reused `pid` would look alive.

## Not covered

- A focus border that takes the active workspace's colour through this bridge. Not built. (Why: Issue 06 wontfix; JankyBorders was uninstalled and koko draws its own border, see [Focus border](focus-border.md).)
- Changing `barTopInset` without a relaunch, from the Settings window too. The value is read once at launch. (Why: Issue 01, by design; MVP 02 Issue 13 kept the relaunch, since a live change would recompute every zone.)
- An inset per display, or only on the display that shows the bar. The same inset applies to every display. (Why: not built.)
- A snapshot file per display. There is one file; its `displays` say what each display shows. (Why: ADR-0010 keeps one pool of workspaces.)
- Apps whose windows wait to come back. The bar lists apps with windows only, and a waiting place is never listed. (Why: a waiting place shows only in `koko state` and the Settings window; ADR-0015, `.scratch/archived/apps-come-back/spec.md`, "Places elsewhere in koko".)
- Authentication of the URL. Any local process can switch workspaces through it, as the hotkey can. (Why: ADR-0009.)
- Switching through a URL that launches koko. The click starts koko, which opens on the saved workspace and does not switch. (Why: the URL arrives before the launch is handled, see [A click that launches koko does not switch](#a-click-that-launches-koko-does-not-switch); Issue 05 Comments.)
- Keeping koko's announcement and build mode panels out of the bar's band. They are placed from macOS's own visible frame. (Why: not built; `barTopInset` only reaches the display provider.)

## Multiple displays

- The snapshot lists every connected display in `displays`, with the main display first. A bar can highlight the main display's workspace using `active`, the focused display's workspace using `focused`, or each display's own workspace using `displays[].active`. In arrangement A on 2026-11-22, build `a6adcee` reported both workspaces, and the bars on both displays highlighted the main display's workspace after a switch. That check predates the `focused` field. [Snapshot and menu check](../../.scratch/archived/mvp-03-multi-display/issues/11-menu-bar-and-koko-state-per-display.md)
- The same inset applies to each connected display. Zone placement uses the display showing the workspace, the drag overlay follows the pointer across displays, and build mode uses the build display. A parked window uses its last shown display while connected and falls back to the main display. Stray windows rescued to the main display use its inset. [Top inset check](#no-window-sits-over-the-bar)
- koko's own panels: the announcement appears on the display under the pointer, at the top of macOS's visible frame there, whatever the inset; the build mode panel and the name prompt open on their display (the build display; for Rename…, the focused display) since MVP 03 Issue 15, from macOS's visible frame there. Untested against the inset. Hand-checked on 2026-11-21 with the MacBook main and the AW2724HF above, before Issue 15: "No workspace 9" appeared on whichever display held the pointer, and with the pointer on the AW2724HF the name prompt and the build mode panel opened on the main display. Their position against the inset was not checked.
- A switch URL can name a connected display explicitly. Without `display=`, it focuses the display already showing the workspace or opens a hidden workspace on its own display. On 2026-12-02, build `0.2.709-0354a05` was checked with the AW2724HF as the main display. A pill clicked on the built-in display opened the hidden workspace on its preferred external display. [Preferred-display check](../../.scratch/archived/preferred-display-switch/issues/01-a-hidden-workspace-opens-on-its-preferred-display.md)
- Notification: does not depend on displays.

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| `snapshot.json` in `~/Library/Application Support/<bundle id>/` | Snapshot file location | `Sources/KokoPlatform/BarSnapshot/LiveBarSnapshotFile.swift` |
| `dev.diegorv.koko-spaces` | Bundle id fallback, defaults domain, folder name | `Sources/KokoSpaces/KokoSpacesMain.swift`, `Bundle/Info.plist` |
| `1` | `protocolVersion` | `Sources/KokoCore/BarSnapshot/BarSnapshot.swift` |
| Pretty-printed, sorted keys | JSON formatting of the snapshot | `Sources/KokoCore/BarSnapshot/BarSnapshot.swift` |
| `dev.diegorv.koko-spaces.deskChanged` | Notification name | `Sources/KokoPlatform/BarSnapshot/LiveDeskChangeNotifier.swift` |
| `koko` scheme, `switch` host, `number` 1...9, optional `display=<uuid>%23<index>` | Switch URL format | `Sources/KokoCore/Events/SwitchURL.swift`, `Sources/KokoCore/Displays/DisplayID.swift`, `Bundle/Info.plist` |
| `barTopInset`, default 0 points | Top inset entry of `settings.json`; the defaults key of the same name is read once, on the first launch without the file | `Sources/KokoCore/Settings/UserSettings+Codable.swift`, `Sources/KokoCore/Settings/UserSettings.swift`, `Sources/KokoCore/Displays/BarTopInset.swift` |
| "Applies after koko relaunches." | End of the description of the Settings window's inset field | `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift` |
| 3 s | Longest quit wait, which bounds the wait for the last snapshot | `Sources/KokoPlatform/Engine/Engine+Termination.swift` |
| `bar-snapshot`, `url` | Log categories for failed snapshot writes and dropped URLs | `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift`, `Sources/KokoSpaces/AppDelegate.swift` |

## Divergences

- None found.

## Open points

- A boolean `barTopInset` defaults key (`defaults write ... -bool true`) counts as 1 point when it is copied on the first launch, since it reads as a number. A review noted it and judged it harmless (Issue 01 Comments); no test covers it.
- The app name is looked up only when a snapshot is built, including when focus moves to a display showing a different workspace. If the name macOS reports for an app changes while nothing else does, the file keeps the old name until koko next builds a snapshot. The effect on the bar has not been checked.
- Why a click that launches koko does not switch. Issue 05 Notes say the URL arrives before the first permission reading and is dropped by the trust check, and the end result was hand-checked. The code reads the permission synchronously in the composition root (`KokoSpacesApp.init`, through `engine.start()`), which AppKit normally runs before it delivers a launch URL; if so, a trusted launch queues the switch and the core ignores it because it comes before `launched`, with no log line. Which path runs (and so whether the `url` log shows the drop) needs a look at the log on the real Mac.
- After a crash, `snapshot.json` keeps the dead process's `pid`. If macOS reuses that `pid` for another process before koko writes again, a bar using the `pid` check would treat the stale desk as live. The code has no guard against this; whether it matters is the bar's call.
