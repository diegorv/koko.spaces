# Permissions, setup window and native tiling

koko needs one macOS permission, Accessibility, to read, move and park other apps' windows. This capability covers what koko does before you grant it, how it notices the grant without a restart, what it turns on and off as the permission comes and goes, the setup window that helps you grant it, and the warning about macOS's own window tiling, which fights koko's zones. The menu rows that show these states belong to [Menu bar and login](menu-bar-and-login.md); what the first trusted launch does with your windows belongs to [Eligibility and first launch](eligibility-and-first-launch.md).

## Behaviors

### Launching without the permission

`core` · `tested`

When you start koko without Accessibility, it reads the permission once and then waits. It does not read the runtime state, scan any window, register hotkeys, listen to the mouse or draw any overlay. The menu bar shows a warning glyph and the menu's first row is "Accessibility Permission Needed" (see [Menu bar and login](menu-bar-and-login.md)). The setup window opens (next behavior).

Evidence: `Sources/KokoPlatform/Engine/Engine.swift:247-257`, `Sources/KokoPlatform/Engine/Engine+Trust.swift:14-17`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:260-274`, `EngineTrustTests.no service starts while untrusted`, `EngineTests.start takes no observation while untrusted, and the grant takes one`, `EngineTests.no observation is requested before the grant, and after it one observation leads to one launch`, `StatusMenuModelTests.untrusted shows the warning glyph and the Accessibility row first`. The later [CLI release gate](../../.scratch/archived/cli-evolution/work/release-gate.md) did not exercise a first install without a grant. [The MVP 01 platform check](../../.scratch/archived/mvp-01-one-display/issues/07-platform-check-on-this-mac.md) saw the same menu row after turning the permission off while koko ran (see "Revoking").

### The setup window opens at launch while untrusted

`core` · `untested`

At launch, if the first trust reading is not trusted, koko opens a small window titled "koko.spaces setup", centred, brought to the front even if macOS refuses to activate koko. If koko starts already trusted, the window does not open. Closing the window by hand leaves koko running in the menu bar; the menu's "Accessibility Permission Needed" row (and the tiling row) reopen it. Starting a second copy of koko while not trusted also brings the window back (see [Menu bar and login](menu-bar-and-login.md) for the single-instance handover).

Evidence: `Sources/KokoSpaces/SetupWindowController.swift:27-50`, `:52-58`, `Sources/KokoSpaces/KokoSpacesApp.swift:92-108`, `Sources/KokoSpaces/StatusMenu.swift:23-30`. The first trust reading is taken synchronously inside `engine.start()` (`LiveTrustSource.swift:60-61`), before `watchTrust()` reads `engine.trust`. No test covers the window controller or the second-copy path to it; no hand check record names the window opening at launch.

### What the setup window shows

`core` · `tested` · `hand-checked`

The window has up to two sections, in this order:

- **Accessibility permission**, shown while koko is not trusted (never granted, or revoked): one sentence, "koko.spaces needs Accessibility to move and park other apps' windows.", and three buttons. "Open System Settings" (the default button, Return) opens Privacy & Security > Accessibility. "Reveal koko.spaces in Finder" selects the app bundle in Finder so you can drag it into the list. "Reset entry…" is described below.
- **macOS window tiling**, shown while koko reads macOS's tiling as on: one sentence saying macOS's tiling grabs windows dragged to a screen edge or moved with ⌥ held, which fights koko's zones, and telling you to turn off the window tiling options in System Settings > Desktop & Dock. It has no button; koko never changes the setting.

The sections follow koko's current readings while the window is open: the Accessibility section disappears on the grant (and the window closes), and the tiling section follows the tiling reading, which koko refreshes only at the moments listed under "Detecting macOS's own window tiling" (clicking the setup window is one, because it activates koko). If you opened the window from the tiling row while trusted and then turn tiling off, the window is left with no section; nothing closes it.

Evidence: `Sources/KokoCore/Setup/SetupWindowModel.swift:14-19`, `Sources/KokoSpaces/SetupWindowView.swift:15-60`, `SetupWindowModelTests.the Accessibility section shows only while untrusted and the tiling section only while tiling is on`. The view's text and buttons are not tested. Hand check: release gate step 19 ("the setup window and the menu say where to turn it off").

### Granting the permission while koko runs

`core` · `tested` · `hand-checked`

You do not restart koko. As soon as it sees the grant, koko starts its services (window observers, hotkeys, the mouse tap, the zone overlay, the focus border (drawn only while a colour is set), and the effect dispatch that moves windows), starts the 2 s window-id check, shows the HUD tip "Drag a window to see zones. Hold ⇧ to place it freely." for about 2 s in the top-right corner of the screen under the cursor, and starts the first launch: it reads the runtime state and scans the windows (see [Eligibility and first launch](eligibility-and-first-launch.md)). Until that launch is handled, a hotkey or other event does nothing. The setup window closes itself. Seeing the same "trusted" reading twice does nothing more: the services start once and the tip shows once.

Evidence: `Sources/KokoPlatform/Engine/Engine+Trust.swift:14-25`, `Sources/KokoPlatform/Engine/Engine+Launch.swift:12-28`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:8-10`, `Sources/KokoSpaces/SetupWindowController.swift:32-33`, `Sources/KokoSpaces/KokoSpacesApp.swift:55-65`, `Sources/KokoPlatform/HUD/LiveHUD.swift:88-96`, `EngineTrustTests.services start exactly once on the grant edge`, `EngineTrustTests.the grant edge produces exactly one announcement with the tip's exact text`, `EngineHotkeyTests.the hotkeys register on the grant edge and unregister on revocation`, `EnginePointerTests.the mouse tap starts on the grant edge and stops on revocation`, `EngineTests.start takes no observation while untrusted, and the grant takes one`, `SendTests.switching to a number before the first launch announces nothing and changes nothing`. Hand check: Issue 07 fact 4 (grant HUD appeared, mouse tap worked with no restart), release gate steps 1 and 17.

### Launching already trusted

`core` · `tested`

When the permission is already there at launch, koko starts its services and the first launch at once, with no HUD tip and no setup window.

Evidence: `Sources/KokoPlatform/Engine/Engine+Trust.swift:15-16`, `:23-24`, `Sources/KokoSpaces/SetupWindowController.swift:32-36`, `EngineTrustTests.launching already trusted starts the services without the tip`, `EngineTests.launching already trusted takes the first observation at once`. The setup window part is not tested.

### How koko notices the permission change

`core` · `tested`

koko re-reads the permission:

- once at start;
- 250 ms after macOS posts its Accessibility notification (`com.apple.accessibility.api`), because the notification can arrive before the value changes; several notifications in a row lead to one re-read;
- at once whenever koko becomes the active app (for example when you click the setup window, which also activates koko when it opens);
- every second while not trusted, and never while trusted.

The notification is received even while koko is in the background, which a menu-bar app almost always is. Only a reading that differs from the previous one is passed on. Because nothing polls while trusted, a revocation is seen only through that notification or the next time koko becomes active.

Evidence: `Sources/KokoPlatform/Trust/LiveTrustSource.swift:11-14`, `:49-93`, `Sources/KokoPlatform/Trust/LiveSystemNotificationCenter.swift:31-36`, `LiveTrustSourceTests.trust is read once at start and reported`, `LiveTrustSourceTests.the poll reads every second while untrusted and stops once trusted`, `LiveTrustSourceTests.no poll runs while trusted`, `LiveTrustSourceTests.a system notification leads to exactly one re-read 250 ms later`, `LiveTrustSourceTests.becoming active re-reads at once`, `LiveTrustSourceTests.an unchanged reading is not reported again`, `LiveSystemNotificationCenterTests.a distributed notification reaches the observer on the main actor`. The coalescing of several notifications into one re-read is code-only (`LiveTrustSource.swift:65-71`). Hand check of background delivery: release gate step 17 (revocation seen within about a second with another app in front).

### Revoking the permission while koko runs

`safety` · `tested` · `hand-checked`

When you remove koko from the Accessibility list while it runs, koko stops the trusted services and the window-id check. It cancels any ordinary observation in flight, drops queued window moves, and stops dispatching the rest of a switch. A first launch already reading the windows can still finish handling that observation. Windows stay where they are: parked windows stay parked. The menu bar shows the warning glyph again and the Accessibility row gets a second line, "Windows stay parked until the permission is granted again." The setup window does not reopen by itself. koko keeps polling every second for a new grant.

Evidence: `Sources/KokoPlatform/Engine/Engine+Trust.swift:26-31`, `Sources/KokoPlatform/Engine/Engine+Observing.swift:68-76`, `Sources/KokoPlatform/Engine/EffectDispatcher.swift:78-91`, `Sources/KokoSpaces/SetupWindowController.swift:24-38`, `EngineTrustTests.services stop on revocation and start again on a second grant`, `EngineEffectsTests.after a revocation no window-system call is made`, `EngineEffectsTests.a revocation in the middle of a batch stops the rest of it`, `EngineObservingTests.revocation cancels the scan in flight, so its observation never reaches the core`, `EngineObservingTests.a scan requested just before a revocation reads no window`, `EngineObservingTests.a window-id check tick just before a revocation reads no window ids`, `EngineObservingTests.the window-id set check stops on revocation and runs again after a new grant`, `LiveTrustSourceTests.a revocation seen after the notification is reported and the poll starts again`, `StatusMenuModelTests.after a revocation the Accessibility row also says windows stay parked until it is granted`, `EngineRandomSequenceTests.a thousand random steps keep the invariants, touch no window untrusted and write the state before its effects`. Hand check: release gate step 17, Issue 07 fact 4.

### What stays usable while not trusted

`safety` · `tested`

The menu disables workspace switching, New Workspace, Arrange on Screen…, Delete…, Show All Windows and Apply Saved Arrangement, and the build-mode panel disables Delete workspace…. Global hotkeys are unregistered, Debug probes are disabled, and koko logs and drops switch URLs from the bar. You can still open Settings, use the menu's Rename… prompt or quit. Save Arrangement remains clickable and reports a refusal on the HUD.

In Settings, you can change Launch at login and record hotkeys for the next grant. On the Workspaces page, New Workspace and Arrange on Screen… are disabled. Submitting a workspace rename there goes through the same permission check as a CLI mutation. The page displays the refusal beside the control. The command socket remains available for reads such as `koko state`, which reports trust and readiness separately. Before the first trusted launch it reports `ready: false`. Revoking permission after launch leaves `ready: true`, but mutations are refused. See [Menu bar and login](menu-bar-and-login.md) and [Bar bridge](bar-bridge.md).

Evidence: [menu controls](../../Sources/KokoSpaces/StatusMenu.swift), [Workspaces controls and refusal messages](../../Sources/KokoSpaces/WorkspacesPageView.swift), [Engine mutation and read tests](../../Tests/KokoPlatformTests/EngineRequestTests.swift), `EngineHotkeyTests.hotkeys changed while untrusted are the ones the next grant registers`, `DebugProbesTests.no probe starts while untrusted`.

### Granting the permission again after a revocation

`core` · `tested`

When you grant the permission again, koko restarts every service and the window-id check and shows the HUD tip again. It does not run the launch again if the first launch had already scanned the windows; if the first launch ended before its scan or while waiting for a readable window list, the next grant starts the launch again. After a completed launch, a re-grant alone requests no scan. The next scan comes from the next window or app event, or from the window-id check when the set of window ids has changed.

Evidence: `Sources/KokoPlatform/Engine/Engine+Trust.swift:18-25`, `Sources/KokoPlatform/Engine/Engine+Launch.swift:12-24`, `Sources/KokoPlatform/Engine/Engine+Observing.swift:61-64`, `:84-97`, `Sources/KokoPlatform/Observing/LiveObservationTriggers.swift:35-70` (starting the observers requests no scan), `EngineTrustTests.services stop on revocation and start again on a second grant`, `EngineTests.a grant revoked before the launch's scan starts reads no window, and the next grant launches`, `EngineTests.no observation is requested before the grant, and after it one observation leads to one launch`, `EngineObservingTests.the window-id set check stops on revocation and runs again after a new grant`, `EngineHotkeyTests.a revocation while building unregisters Esc and the next grant registers it again`.

### Windows a revocation left out of place, after the re-grant

`corner case` · `untested`

A revocation can leave the screen disagreeing with what koko recorded: a switch cut short, a move dropped, or a parked window you dragged back by hand while koko could not touch it. koko repairs nothing at the re-grant; the next scan handles each window by the usual rules:

- Once the displays have settled and the mouse button is up, an eligible parked window seen away from its park point can be parked again, including one that reappears on another display. Koko uses the window's last display if connected and the main display otherwise. It dispatches at most three such re-parks per window per minute. See [Parking and rescue](parking-and-rescue.md).
- If a restore was dropped, an eligible window recorded as shown can still be at its park point. A later observation can log that condition. Reporting it does not retry the restore.
- When a shown window is back on its own display and koko has finished moving it, an observation updates its recorded frame. A move across displays follows the [crossing rules](displays.md).

Evidence: [observed windows](../../Sources/KokoCore/Workspace/WorkspaceState+Observed.swift), [re-park limit](../../Sources/KokoPlatform/Engine/EffectDispatcher.swift), [park points and escaped windows on multiple displays](../../Tests/KokoCoreTests/ObservedTests.swift), `EngineDispatchTests.a window whose restore failed is reported at the next scan, once`. These tests exercise the observation rules separately. The full revoke, move and re-grant sequence still needs a hand check.

### Resetting a stale Accessibility entry

`corner case` · `tested`

When the grant looks broken (koko is in the list but still not trusted), the setup window's "Reset entry…" asks first: "Reset the Accessibility entry of koko.spaces?", with "Reset" and "Cancel". Only on Reset does koko run `tccutil reset Accessibility <koko's bundle id>`, which removes koko's own entry and no other app's. You then grant the permission again; koko does not wait for the command and notices the result on its next trust reading. Nothing resets the entry automatically. The button exists only while koko is not trusted, because the whole Accessibility section is hidden once trusted. If `tccutil` cannot start, koko only writes a log line; if it starts and fails, its exit status is not read at all. Either way you are not told.

Evidence: `Sources/KokoSpaces/SetupWindowView.swift:38`, `:62-72`, `Sources/KokoPlatform/Setup/AccessibilityEntryResetter.swift:13-16`, `Sources/KokoPlatform/Setup/TCCAccessibilityEntryResetter.swift:15-22`, `Sources/KokoSpaces/KokoSpacesApp.swift:83-85`, `AccessibilityEntryResetterTests.the reset runs only after the confirmation is answered yes`, `AccessibilityEntryResetterTests.cancelling the confirmation resets nothing`. The real `tccutil` run is not tested.

### Detecting macOS's own window tiling

`core` · `tested` · `hand-checked`

koko reads three Desktop & Dock options from the `com.apple.WindowManager` preferences: `EnableTilingByEdgeDrag`, `EnableTopTilingByEdgeDrag` and `EnableTilingOptionAccelerator`. Tiling counts as on when any one is on, and a missing key counts as on (macOS's default), so a Mac that never touched these settings reads as on. koko reads them at start, whenever it becomes active, and whenever any of its menus opens, so turning tiling on or off while koko runs shows or hides the menu's "macOS Window Tiling Is On…" row the next time you open the menu. The reading does not depend on the permission. koko only reads these settings and never writes them.

Evidence: `Sources/KokoPlatform/NativeTiling/LiveNativeTilingDetector.swift:12`, `:31-50`, `Sources/KokoPlatform/NativeTiling/WindowManagerDefaults.swift:5-12`, `Sources/KokoPlatform/Engine/Engine.swift:254-257`, `LiveNativeTilingDetectorTests.all three options off reads as off`, `LiveNativeTilingDetectorTests.any one option on reads as on`, `LiveNativeTilingDetectorTests.an absent key reads as on`, `LiveNativeTilingDetectorTests.an empty domain reads as on`, `LiveNativeTilingDetectorTests.the setting is reported at start and again when koko becomes active and it changed`, `LiveNativeTilingDetectorTests.turning tiling on or off while koko runs shows or hides the menu row the next time the menu opens`, `EngineTrustTests.the native-tiling state follows the detector`. Hand check: Issue 07 fact 8 (the three keys confirmed; the menu re-read on open was added after that check failed), release gate step 19 and [Issue 29](../../.scratch/archived/mvp-01-one-display/issues/29-menu-rows-added-on-open-are-not-cut-off.md) (the row appeared at the release gate, cut short).

### What you are told when tiling is on

`core` · `tested` · `hand-checked`

While tiling is on, whatever the permission state, the menu shows "macOS Window Tiling Is On…", which opens the setup window, and the setup window shows the tiling section. koko does not open the setup window by itself for tiling: at launch it opens only when koko is not trusted, and when you grant the permission the window closes even if tiling is still on, leaving only the menu row. Nothing else changes while tiling is on: koko's zones and drags work as usual and macOS's tiling may still grab the window.

Evidence: `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:268-274`, `Sources/KokoSpaces/StatusMenu.swift:32-33`, `Sources/KokoCore/Setup/SetupWindowModel.swift:17`, `Sources/KokoSpaces/SetupWindowController.swift:32-36`, `Sources/KokoPlatform/Engine/Engine.swift:254-257` (the tiling state feeds only the menu, the setup window and the `native tiling` log line; see persistence-and-recovery.md), `StatusMenuModelTests.the tiling row shows only while native tiling is on`, `StatusMenuModelTests.untrusted with tiling on lists the Accessibility row, then the tiling row, then the workspaces`, `SetupWindowModelTests.the Accessibility section shows only while untrusted and the tiling section only while tiling is on`. Hand check: release gate step 19.

### Accessibility is the only permission

`core` · `tested` · `hand-checked`

koko asks for no other privacy permission. The mouse tap listens only (it cannot block or change events) and only to the left mouse button's down, drag and up; ⇧ is read from the keyboard's current modifier state rather than from a keyboard tap, so no Input Monitoring prompt is triggered. Window titles come from Accessibility, not from the window server's list, so Screen Recording is not needed. The app bundle declares no privacy usage strings. If the mouse tap cannot be created, koko writes a log line and drags show no zones; you are not told. (Launch at login may need approval under Login Items; see [Menu bar and login](menu-bar-and-login.md).)

Evidence: `Sources/KokoPlatform/MouseTap/LiveMouseTap.swift:15-25`, `:43-59`, `Sources/KokoPlatform/Pointer/PointerService.swift:92-98`, `Sources/KokoPlatform/WindowSystem/WindowListReader.swift:25-34`, `Bundle/Info.plist:1-39`, `LiveMouseTapTests.the event mask holds the left mouse down, dragged and up types and nothing else`, `LiveMouseTapTests.the event mask holds no keyboard type`. Hand check: Issue 07 fact 5 (no Input Monitoring prompt, koko not listed there) and release gate step 18. No test covers the tap failure path through `PointerService`.

## Not covered

- Quitting after revocation can leave a parked window off-screen. Quit updates the in-memory desk and attempts its final write, but the stopped effect dispatcher cannot carry out restores. After trust is available again, the next launch re-matches eligible windows and reasserts the desk from the available state and observed positions. See [Persistence and recovery](persistence-and-recovery.md), [quit handling](../../Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift) and [effect dispatch](../../Sources/KokoPlatform/Engine/EffectDispatcher.swift).
- A setup window that reopens on its own after a revocation. Instead the menu's Accessibility row says windows stay parked and opens the window on click. (Why: Issue 03 asks the menu to say so; `SetupWindowController.swift:24-26`.)
- koko turning macOS's tiling off for you, or a button that opens System Settings > Desktop & Dock. The tiling section is text only. (Why: Issue 03 and story 13, koko never changes the setting.)
- A tiling row that shows in full when tiling was turned on while the menu was closed: the row is added as the menu opens and can show cut short ("macOS wind…tiling is on…"). (Why: Issue 29 wontfix.)
- macOS's own "would like to control this computer" prompt: koko only reads trust (`AXIsProcessTrusted`, `LiveTrustSource.swift:31`) and never asks macOS to prompt. You go through the setup window's buttons instead.
- A message when the reset fails or when the mouse tap cannot start. Both are log lines only (a failing `tccutil` exit is not even logged).
- A repair of windows a revocation left at the park point while koko holds them as shown: after the re-grant they are only logged (see "Windows a revocation left out of place"). (Why: hardening Issue 03 reports and does not repair, by the owner's choice.)

## Multiple displays

- Trust reading, the services' start and stop, and the tiling detection do not depend on displays: the permission and macOS's tiling settings are system-wide. The trust lifecycle tests do not need a multi-display setup (`EngineTrustTests` uses no display, `EngineTests` one). No hand check with multiple displays recorded.
- The setup window is placed by AppKit's `NSWindow.center()` (`SetupWindowController.swift:45`); the code does not choose a screen. Untested; no hand check with multiple displays recorded.
- The grant tip appears in the top-right corner of the screen under the cursor, falling back to the main screen (`Sources/KokoPlatform/HUD/LiveHUD.swift:88-96`). No test uses more than one display; no hand check with multiple displays recorded.
- Revocation leaves parked windows where they were on their respective displays. On the next eligible observation after the grant, an escaped parked window can be re-parked even if you dragged it onto a secondary display. The [observation tests](../../Tests/KokoCoreTests/ObservedTests.swift) cover secondary displays. They exercise the parking rule independently of the permission change.

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| `com.apple.accessibility.api` | The system notification that triggers a trust re-read | `Sources/KokoPlatform/Trust/LiveTrustSource.swift:11` |
| 250 ms | Delay between that notification and the re-read | `Sources/KokoPlatform/Trust/LiveTrustSource.swift:13` |
| 1 s | Trust poll interval, only while untrusted | `Sources/KokoPlatform/Trust/LiveTrustSource.swift:14` |
| "Drag a window to see zones. Hold ⇧ to place it freely." | HUD tip on each grant while running | `Sources/KokoPlatform/Engine/Engine+Trust.swift:6` |
| 2.2 s, then a 0.35 s fade | How long any HUD message, the tip included, stays | `Sources/KokoPlatform/HUD/LiveHUD.swift:12-13` |
| `EnableTilingByEdgeDrag`, `EnableTopTilingByEdgeDrag`, `EnableTilingOptionAccelerator` | The tiling options read; any on (or absent) means tiling is on | `Sources/KokoPlatform/NativeTiling/LiveNativeTilingDetector.swift:12` |
| `com.apple.WindowManager` | Preferences domain the tiling options are read from | `Sources/KokoPlatform/NativeTiling/WindowManagerDefaults.swift:6` |
| `x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility` | Where "Open System Settings" goes | `Sources/KokoSpaces/SetupWindowView.swift:9-10` |
| `/usr/bin/tccutil reset Accessibility <bundle id>` | What "Reset entry…" runs | `Sources/KokoPlatform/Setup/TCCAccessibilityEntryResetter.swift:18` |
| "koko.spaces setup", 460 pt wide | Setup window title and content width | `Sources/KokoSpaces/SetupWindowController.swift:55`, `Sources/KokoSpaces/SetupWindowView.swift:26` |
| 2 s | Window-id check interval, started on each grant and stopped on revocation | `Sources/KokoPlatform/Engine/Engine+Observing.swift:47` |

## Divergences

- Issue 03 (resolved) says the tiling row "opens the setup window at its tiling section", but the status menu model's comment (`StatusMenuModel.swift:93-94`) now says it "opens the whole setup window, the same as the Accessibility row". The row calls the same `show()` as the Accessibility row (`StatusMenu.swift:32`, `KokoSpacesApp.swift:118`): it opens the whole window, with the Accessibility section first while not trusted, and nothing scrolls to or highlights the tiling section. With only two short sections the effect is small.

## Open points

- Events that still reach the workspaces while revoked: the build-mode panel's Gather, template picker, name field, Save as template…, template Rename… and Overwrite, and Done (`BuildModePanelView.swift:33-101`), and the name prompt have no trust gate. Their moves are dropped like any other, so after the re-grant the windows they affect fall under "Windows a revocation left out of place". A recorded placement may need a separate check against the actual window. The [revoked-trust issue](../../.scratch/outdated/audit-hardening-15-revoked-trust-refuses-window-actions.md) records the Gather and open-confirmation cases.
- How to bring back a window left at its park point while koko holds it as shown (after a cut switch and a re-grant) was not traced here: Show all restores only windows koko holds as parked (`WorkspaceState+ShowAll.swift:33-42`), so it may not help. See [Parking and rescue](parking-and-rescue.md).
- The setup window can reveal the app in Finder so you can add it to the Accessibility list yourself. The mechanism by which macOS may list a fresh installation automatically was not established by the recorded checks.
- The setup window controller follows `Engine.trust` with `Observations`, which delivers values asynchronously. Whether a very fast revoke-and-grant could be coalesced so the window misses a close is not settled by the code; no test covers the controller.
