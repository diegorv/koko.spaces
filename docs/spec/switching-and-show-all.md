# Switching workspaces and show all

A switch shows a workspace on one display. Its parked members return to their placements there, and the windows of the workspace it replaces are parked. The other displays keep the workspaces they show. A numbered hotkey (⌃⌥⌘1–9 by default), a bar pill and `koko switch <workspace>` without `--display` show a hidden workspace on its own display. A menu row and Back (⌃⌥⌘B) act on the focused display. A URL or CLI command can name a display explicitly. Show All Windows in the menu and ⌃⌥⌘0 toggle show all. The CLI enters it with `koko show-all` and leaves it with `koko show-all --off`. These actions require Accessibility permission. See [Send and hotkeys](send-and-hotkeys.md), [Menu bar and login](menu-bar-and-login.md), [Bar bridge](bar-bridge.md), [Permissions and setup](permissions-and-setup.md) and [Parking and rescue](parking-and-rescue.md).

## Behaviors

### Switching to another workspace

`core` · `tested` · `hand-checked`

When you switch to another workspace, koko:

- brings each parked member of the target back to its placement on the display that switches: a zone placement becomes that zone's rectangle in that display's visible frame, a free placement its saved frame (the last one a drop or another app's move or resize gave it, see [Zones, drag and snap](zones-drag-and-snap.md#a-free-window-keeps-the-frame-another-app-gives-it); a zoned member moved by another app comes back to its zone), mapped proportionally into that display's visible frame when it lies on another display (see [Displays](displays.md#a-frame-from-another-display-is-mapped-onto-the-display-that-restores-it)); a mapped frame whose centre would land off that display (a centre in the source's menu bar) is centred in its visible frame;
- parks every shown window whose workspace no display shows now, at its own display's corner, and remembers the frame it had as its last shown frame; the other displays' windows are left alone;
- leaves a member that is already on screen where it is, even if you moved it away from its placement;
- then requests focus on an eligible target window, or asks macOS to activate koko if there is none (see [Which window gets focus after a switch](#which-window-gets-focus-after-a-switch)).

koko attempts to write the new desk before dispatching window moves. A failed write is logged and the moves can still run (see [Persistence and recovery](persistence-and-recovery.md)). A switch issues all restores, then all parks, then the focus; each app carries out its share in that order, while different apps run side by side (see "Rapid switches" below). The workspace the display showed before is remembered as that display's `previous`, which ⌃⌥⌘B, Cancel at the name prompt and Delete use (see below and [Workspaces](workspaces.md)). Release gate items 4 and 8 switched real windows back and forth.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`, `SwitchTests` "switching restores the target's members to their placements, parks every other window, then focuses the target's last focused member", `ShowAllTests` "a switch after show all parks again according to the target" (shown members are not moved), `EngineEffectsTests` "every window-system call comes after the write that records it, and each app's part of a batch arrives as restores, then parks, then focus", release gate in `.scratch/archived/mvp-01-one-display/spec.md` (passed per the ledger, 2026-11-19)

### A member whose zone is gone comes back where it was last shown

`corner case` · `tested`

When a member's placement names a zone that is no longer in the target's zone layout (or the member has no placement), the switch restores it at its last shown frame instead, mapped into the switching display's visible frame when it was last shown on another display (`FocusedDisplaySwitchTests` "a workspace switched onto the AW2724HF gets its zone fractions there and a placement resolving to nothing its mapped last shown frame").

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`, `SwitchTests` "a member whose zone is not in the arrangement is restored at its last shown frame"

### Which display a switch acts on

`core` · `tested` · `multi-display`

⌃⌥⌘B, a menu row and `koko switch <workspace> --display focused` use the focused display, or the main display if none is focused. An activation or a window coming back from being left alone also uses that display when it needs to show a hidden workspace. The digit hotkeys, a pill with no `display=`, and `koko switch <workspace>` without `--display` use the [workspace’s own display](#a-pill-or-digit-hotkey-shows-a-hidden-workspace-on-its-own-display) for a hidden workspace.

The focused display follows a tracked window receiving focus, the last mouse-down on a window or the desktop, a switch, or the focused window moving to another display. After a bare-desktop click, an activation with no tracked window restores focus to the clicked display. That rule ends when a scan sees a tracked front window after an earlier scan with none, or after another click, a switch, `koko focus-display`, a workspace move or swap, creating or cancelling a new workspace, relaunch, or disconnection of that display. Moving the pointer alone does not select a display.

A URL may name a display with `display=<uuid>%23<index>`. A well-formed key for a disconnected display changes nothing and a malformed key counts as absent. The optional CLI selector `--display` accepts `focused`, `main`, an ordinal, or a connected key and returns `no_such_display` for a disconnected key. A switch that replaces a workspace updates that display’s `shown` and `previous`. The letter-N hotkey, ⌃⌥⌘N, creates a new workspace on the focused display. See [Workspace and display selectors](cli.md#workspace-and-display-selectors).

A click on a bare desktop counts as a click there (owner answer 2), even when another app's window had the keyboard before it. On the real Mac (2026-11-22, main at fa62bd1, arrangement A, 4 runs out of 4), with T3 Code or Herdr focused on the MacBook, a click on the AW2724HF's bare desktop made Finder the front app with no focused window, and ⌃⌥⌘2 then switched the MacBook: a reading after the click still named T3 Code's window and moved the focus back to its display, and Finder's activation, naming no tracked window, left it there. Two paths can bring such a reading and neither was probed: a scan that reads the frontmost app before macOS reports Finder in front, and the app that lost the keyboard posting a focus change for its own window (Chrome did in the background, see [Send and hotkeys](send-and-hotkeys.md#the-window-you-type-in-keeps-the-hotkeys-when-it-moves-to-the-other-display)). Either way the last reading, the scan of the last trigger, names the app really in front, Finder with no window, and that now gives the focus back to the clicked display. With Finder or koko in front before the click, or a window's title bar clicked instead, it already worked: no reading named a window afterwards, or the last one named the clicked window (MVP 03 Issue 22).

Known limitation: the focused display can drift after a late post-scan activation, or after ⌘-Tab or a Dock click to a window koko does not track on the other display. Every left mouse-down sets it, so a click alone does not drift it for longer than the readings that follow it: a hotkey pressed between a late reading and the last scan after a bare-desktop click (tens of milliseconds) still switches the other display. A ⌘-Tab to a tracked window before any scan since the click has read Finder in front (also tens of milliseconds) keeps the click: a later activation naming no tracked window then focuses the clicked display again. The wrong display then switches, which is visible and recoverable (ADR-0010 accepts it).

A switch rule's new window can switch a display too, unless it fills a waiting place, which switches no display (see [An app that relaunches while koko runs fills its waiting places](windows-come-and-go.md#an-app-that-relaunches-while-koko-runs-fills-its-waiting-places)): the display that already shows its workspace keeps it and the window moves there; otherwise its workspace's preferred display when connected, else the target display, switches to it, as a switch would, and the window takes the keyboard. A rule without `switch` switches no display and changes neither the focused display nor any display's workspace (see [A ruled app's new window opens in its workspace](windows-come-and-go.md#a-ruled-apps-new-window-opens-in-its-workspace)). ⌃⌥⌘B then goes back on that display. A seated app's new window that goes to its seat in the workspace the other display shows changes neither the focused display nor any display's workspace (see [A seated app's new window goes to its seat on the other display](windows-come-and-go.md#a-seated-apps-new-window-goes-to-its-seat-on-the-other-display)).

Send, cycle and delete act on the focused display too (see [Send and hotkeys](send-and-hotkeys.md#sending-to-the-workspace-another-display-shows) and [Workspaces](workspaces.md#delete-a-workspace-after-a-confirmation)). The menu's workspace section (Arrange on Screen…, Rename…, Delete…) acts on the focused display, and the menu bar label and checkmarks show every display's workspace (see [Menu bar](menu-bar-and-login.md)). The bar snapshot's `active` stays the main display's workspace, with every display's in its `displays` (see [Bar bridge](bar-bridge.md)). The focus border follows the focused zoned window. Snapping and divider resize work on the display where you drag. Build mode and its name prompt use the display where the session starts.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift`, `Sources/KokoCore/Workspace/WorkspaceState.swift`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`, `Sources/KokoCore/Events/SwitchURL.swift`, `FocusedDisplaySwitchTests` "after activating a window on the AW2724HF, a menu row shows workspace 3 there and parks only its old windows", "a switch naming a display shows the workspace there, a row naming none the focused display, a number naming none its own display, and one naming a display that is gone changes nothing", `FocusedDisplayTests`, `MainDisplayReadsTests`, `EngineEveryDisplayTests` "a click on the other display's bare desktop then a menu row switches that display alone" (a scan before Finder is in front, a late focus change of T3 Code; arrangement A, the triggers in the order traced above), "after a bare-desktop click and ⌘Tab back, a send that activates koko keeps the display sent from", `FocusedDisplayTests` "after a bare-desktop click and ⌘Tab to a tracked window, an untracked activation keeps its display" (a dialog, a send), `EngineMenuTests` "a workspace row switches the focused display, the AW2724HF after an activation there", `RandomSequenceTests` (a guard counts switches that left the other displays untouched). On 2026-11-22, build `8cd19d8` registered a click on the AW2724HF’s bare desktop after working on the MacBook in four out of four runs, and the displays smoke passed in arrangements A and B. The digit used in that test followed the focused display in that build. Current digits follow the own-display rule below. [Issue 22](../../.scratch/archived/mvp-03-multi-display/issues/22-a-desktop-click-focuses-its-display.md)

<a id="a-pill-or-n-shows-a-hidden-workspace-on-its-own-display"></a>

### A pill or digit hotkey shows a hidden workspace on its own display

`core` · `tested` · `hand-checked` · `multi-display`

A sketchybar pill (`koko://switch?number=N`, no `display=`) and ⌃⌥⌘1–9, which share one event, name a workspace and no display (ADR-0017). A workspace a display shows stays there: the switch acts on the target display as above, and when another display shows it, koko requests focus there (see [Switching to the workspace another display shows](#switching-to-the-workspace-another-display-shows)). A hidden workspace is shown on its own display, whatever display was clicked or has the keyboard: its preferred display when it is connected (see [A hidden workspace may prefer a display](displays.md#a-hidden-workspace-may-prefer-a-display)), else the display its most recently focused window is parked on, else, with no such window or one koko does not know (never focused, or after a reboot), the main display. It takes the place of what that display showed, which becomes that display's `previous`; that display becomes the focused display, and a switch there ends its build mode and closes its name prompt as any switch of it does. With pointer following enabled and no drag in progress, the mouse pointer is on the display that shows workspace N (see [Switching to the workspace another display shows](#switching-to-the-workspace-another-display-shows) for where it lands), also when the focused display already showed it: then it aims at the focused window there, else the centre of its visible frame. With one display the pointer is on it already and koko does not move it. [`koko switch` without `--display`](cli.md#koko-switch) places a workspace the same way, numbered or not (one with no number has no preferred display), and never moves the pointer, whatever `pointerFollowsDisplay` says: agents run `koko` in the background, and a switch must not take the mouse from the owner (preferred-display-switch Issue 02). Menu rows, ⌃⌥⌘B, ⌘-Tab, a Dock click, a comeback, ⌃⌥⌘⇧←/→, `koko switch --display` and a URL with `display=` keep their own rules: a named display is never steered.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift` (`switchToOwnDisplay(_:)`, `ownDisplay(of:)`), `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift` (`switchToNumber`), `PreferredDisplaySwitchTests`, `FocusedDisplaySwitchTests` "a switch naming a display shows the workspace there, a row naming none the focused display, a number naming none its own display, and one naming a display that is gone changes nothing", `BuildModeOnAnotherDisplayTests`, `EngineEveryDisplayTests` "a hotkey press after an activation on the other display shows an empty hidden workspace on the main display", "a mouse-down on the other display then a switch URL without a display shows an empty hidden workspace on the main display", "a mouse-down on the built-in display then a switch URL without a display shows a hidden workspace on the AW2724HF it prefers"; for `koko switch` without `--display`, `Sources/KokoCore/Command/CommandResolver.swift` (`resolveSwitch`), `PreferredDisplaySwitchTests` (the `koko switch with no --display` cases), `CommandResolverTests` "switch with no display sends a hidden workspace to its own display, the AW2724HF it prefers", `EngineEveryDisplayTests` "koko switch with no display to the workspace the other display shows gives it the keyboard, not the pointer". Core-tested on arrangement A and Engine-tested on A and B. On 2026-12-02, all nine steps of [manual check 24](../manual-checks.md#24-the-pointer-follows-a-switch-to-another-display) ran on 0.2.709-0354a05 with the AW2724HF main. The owner verified the next mouse move and click after steps 1, 2 and 4.

### Which window gets focus after a switch

`core` · `tested`

When the target display changes workspace, koko requests focus on the target workspace's most recently focused member (the one that last had focus there, or the window last sent to it with ⌃⌥⌘⇧digit). Selecting the workspace that display already shows issues no focus request. When that member is gone, parked or left alone, koko requests focus on the target's shown, not-left-alone member with the lowest window key (in practice, the one koko started tracking first), and that window becomes the most recently focused member. When the target has no eligible shown member, koko asks macOS to activate koko. If macOS keeps the previous app active, its parked window can still receive typing. An activation of koko itself switches nothing (see [Send and hotkeys](send-and-hotkeys.md)). The same holds after Cancel at the name prompt returns to an empty workspace. The focus request asks to raise the window and then activate its app.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Send.swift`, `SwitchTests` "a switch focuses the target's shown member with the lowest key when its last focused member is left alone", "after two windows are sent to a workspace, a switch to it focuses the last one sent", "a switch to a workspace with no most recently focused member focuses its shown member with the lowest key, which becomes its most recently focused member", "a switch to a workspace with no members activates koko", "after a switch to an empty workspace, koko's own activation changes neither the desk nor any membership", "after a switch to an empty workspace, activating a Finder window parked in another workspace switches to it", `NewWorkspaceTests` "cancelling back to a workspace with no members activates koko", `Sources/KokoPlatform/Accessibility/AccessibilityPlan.swift`. On 2026-12-01 a hotkey gave koko the keyboard in two of two checks, while a CLI switch did so in neither of two. [Activation investigation](../../.scratch/koko-activation/research.md)

### Back to the previous workspace

`core` · `tested`

⌃⌥⌘B switches the target display to its `previous`, the workspace it showed before its last switch, exactly as choosing it would, and leaves the other displays alone: the same restores, parks and focus, and it ends show all, and on the build display build mode and an open name prompt (a workspace just created with ⌃⌥⌘N stays, under its pre-filled name). When it replaces a shown workspace, the switch makes the workspace it left the new `previous`, so pressing it again comes back, like `cd -`. Only one step is remembered. With no `previous` (the first launch, after Cancel at the name prompt, or after `previous` was deleted) it does nothing and shows nothing, and so it does before the first launch. A switch to the active workspace keeps `previous`, so it does not change where ⌃⌥⌘B goes. A workspace move (⌃⌥⌘⇧→, ⌃⌥⌘⇧←, `koko move-workspace`) makes the workspace it hid on the destination that display's `previous`, so ⌃⌥⌘B there brings it back, and leaves the source display's `previous` as it was; a `koko swap` hides no workspace and leaves `previous` alone on both (see [Displays](displays.md#moving-the-shown-workspace-to-the-next-display); `MoveWorkspaceTests."a move sets the destination's previous and leaves the source's previous and returning alone"`).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift`, `SwitchTests` "switching to the previous workspace does what switching to it does, and a second press comes back", `FocusedDisplaySwitchTests` "⌃⌥⌘B on the AW2724HF toggles its previous workspace and leaves the MacBook alone", "switching to the previous workspace with none, or before the first launch, changes nothing", "switching to the previous workspace while the name prompt is open closes it and keeps the new workspace", "switching to the previous workspace during show all or build mode does what switching to it does", `HotkeyBindingTests` "⌃⌥⌘B switches to the previous workspace". Step 6 of [manual check 24](../manual-checks.md#24-the-pointer-follows-a-switch-to-another-display) used Back after creating a workspace on build 0.2.709-0354a05.

### Switching to the workspace that is already active

`corner case` · `tested`

Switching to the workspace the target display shows puts the desk back in order: only windows out of place move (a parked member is restored, a shown non-member is parked), nothing is focused, and `previous` does not change. With everything in place, no window needs to move. A hotkey or menu switch ends show all and ends build mode and its name prompt only when it acts on the build display. The CLI refuses a switch during show all.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`, `SwitchTests` "switching to the active workspace with everything in place returns no effects", "switching to the active workspace with one member wrongly parked returns exactly one restore", `BuildModeTests` "a switch to the active workspace while building ends build mode too"

### Switching to the workspace another display shows

`core` · `tested` · `multi-display`

Every connected display shows a workspace of its own, and none is shown on two (see [Displays](displays.md#every-connected-display-shows-a-workspace)). Switching to the workspace another display shows (⌃⌥⌘ and its number, ⌃⌥⌘B when it is `previous`, its menu row or `koko://switch`) moves no window and changes no display's `shown` or `previous` (owner question 1): that display becomes the focused display. If its most recently focused member is shown and eligible, koko requests focus on it. Otherwise it requests focus on the eligible shown member with the lowest window key, or asks macOS to activate koko if none qualifies. A hotkey, menu or URL switch ends show all and re-asserts each display before requesting focus on the other one. Build mode and its name prompt end only if the switch was requested on the build display. A new workspace stays under its current name.

The mouse pointer follows the focus there (pointer-follows-display Issue 01), so the next click goes to that display. The pointer target is the centre of the window chosen for focus, or the centre of the display’s visible frame if no window qualifies. The point is kept inside that visible frame, so a window that crosses onto another display still sends the pointer to this one. A pointer already anywhere on that display, menu bar and Dock included, stays where it is. While the left button holds a window (a drag), the pointer stays, since the held window would follow it to the other display. The move posts no mouse event (`CGWarpMouseCursorPosition`), so it starts no drag and moves no window. A pill or a digit hotkey also moves it onto the display that shows the workspace when the focused display already showed it, or when it shows a hidden workspace on its own display (see [A pill or digit hotkey shows a hidden workspace on its own display](#a-pill-or-digit-hotkey-shows-a-hidden-workspace-on-its-own-display)). No other switch moves the pointer: a menu row or ⌃⌥⌘B that keeps the focused display never does, nor does any `koko switch`, nor a ruled app's switch, nor `koko focus-display` or the Settings window's "Arrange on Screen…" (owner, 2026-12-01). The `settings.json` key `pointerFollowsDisplay` (a Boolean, `true` by default, see [The settings file](persistence-and-recovery.md#the-settings-file)) set to `false` turns the move off. The event log names the effect when the dispatcher carries it out, `movePointer`, or skips it because the pointer is on that display already, `movePointer skipped: already on the display` (see [Event log](persistence-and-recovery.md#event-log)).

The CLI does not make this move. A hotkey has no display argument, so acting on the focused display (or, for a hidden workspace, showing it on its own display, ADR-0017) and going where the workspace is shown is its nature; `koko switch <workspace> --display <display>` names a display, and a focus move elsewhere is not what it asked. So `koko switch --display` to a workspace another display shows is refused (exit 4) and sends no event, so no mode ends; its message names `koko move-workspace` and `koko swap`, which bring the workspace to the display named, and `koko focus-display <key>`, which makes the focus move above without the switch (explicit-cli Issue 03; see [koko switch](cli.md#koko-switch) and [koko focus-display](cli.md#koko-focus-display)). The refusal is in the command layer (`CommandResolver.resolveSwitch`), so the reducer, which the hotkeys, the menu and `koko://switch` go through, keeps the move. `koko switch` without `--display` names no display, so, outside show all, koko requests focus there as after the hotkey, and the pointer stays where it is (preferred-display-switch Issue 02).

Evidence: `FocusedDisplaySwitchTests`, `OtherDisplayWorkspaceTests`, `CommandResolverTests`, `EngineRequestTests`, and `EngineEveryDisplayTests` exercise the display, focus, mode and pointer rules. On 2026-11-22 with build `613f31a`, selecting the MacBook’s visible workspace from the AW2724HF moved the keyboard to the MacBook and left all tracked windows in place. [Issue 09](../../.scratch/archived/mvp-03-multi-display/issues/09-switching-acts-on-the-focused-display.md). On 2026-12-02 the pill and CLI checks on 0.2.709-0354a05 distinguished pointer movement from keyboard focus. [manual check 24](../manual-checks.md#24-the-pointer-follows-a-switch-to-another-display).

### Only a switch on the build display ends build mode and closes the name prompt

`core` · `tested` · `multi-display`

A switch on the build display, to another workspace or to the active one, sets the normal view: build mode ends and an open name prompt closes. A workspace just created with ⌃⌥⌘N stays, under its pre-filled name. A workspace move (⌃⌥⌘⇧→, ⌃⌥⌘⇧←, `koko move-workspace`) and a `koko swap` end them the same way when they change the workspace the build display shows (`MoveWorkspaceTests."moving 1 to the MacBook with the name prompt open there ends the prompt and build mode, the new workspace keeps its name and is hidden, and the AW gets its pick"`; see [Displays](displays.md#moving-the-shown-workspace-to-the-next-display)). A switch, move, swap or delete acting only on other displays preserves the build session. If the name prompt is open, the CLI refuses `koko new` on another display and leaves the prompt open (owner decision 2 of `.scratch/archived/modes-and-show-all/spec.md`). See [Build mode and templates](build-mode-and-templates.md#leaving-build-mode).

Multi-display: core-tested on fixture A, and on three displays for a move or swap beside the build display. Not hand-checked on two monitors.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift` (`switchDesk`, `endModes(changing:)`), `BuildModeTests` "a switch while building ends build mode", "while building on the AW2724HF only a switch there ends build mode and clears the build display", `NewWorkspaceTests` "switching from a workspace being built returns to the normal view", "a switch or leaving build mode closes the prompt and keeps the new workspace", `BuildModeOnAnotherDisplayTests` "an action on the AW2724HF leaves build mode on the MacBook and its name prompt as they were", `MoveWorkspaceTests` "a move or swap between the AW and a third display leaves build mode on the MacBook and its name prompt"

### Switching to a workspace that does not exist

`corner case` · `tested`

⌃⌥⌘ plus a digit no workspace has shows the HUD message "No workspace n" and changes nothing else. A `koko://switch?number=n` URL is handled as the same digit, so it shows the same message (no test sends that URL through to the message). A switch naming a workspace id that no longer exists (for example a stale menu row) does nothing and shows nothing. Before koko's first launch has finished, every switch is ignored, and the digit shows no message.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift`, `Sources/KokoSpaces/AppDelegate.swift`, `SendTests` "switching to a number no workspace has announces it and changes nothing", "switching to a number before the first launch announces nothing and changes nothing", "switching to a number does what switching to its workspace does", `SwitchTests` "a switch before the first launch or to an unknown workspace changes nothing", `EngineHotkeyTests` "a pressed hotkey becomes its event in the stream"

### HUD messages during switching

`core` · `untested` · `hand-checked` · `multi-display`

"No workspace n" and "Show all ended" (a hotkey or menu row that ended show all, see [How show all ends](#how-show-all-ends)) are the only HUD messages a switch or show all shows itself; a successful switch shows no message (the menu bar label changes, see [Menu bar and login](menu-bar-and-login.md)), though the next scan can report a zoned window that does not fit its zone (see [A window that does not fit its zone](zones-drag-and-snap.md#a-window-that-does-not-fit-its-zone)). The HUD is a small click-through panel in the top-right corner of the screen under the mouse pointer (AppKit's `NSScreen.main` if none matches). It stays 2.2 s, then fades over 0.35 s; a newer message replaces it at once.

Evidence: `Sources/KokoPlatform/HUD/LiveHUD.swift`, `Sources/KokoPlatform/Engine/EffectDispatcher.swift` (the message text is tested through `EngineHotkeyTests` "a pressed hotkey becomes its event in the stream"; the panel itself has no test). Hand check (2026-11-21, the MacBook main with the AW2724HF above, Issue 23 Notes, `.scratch/archived/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md`): "No workspace 9" appeared on the AW2724HF with the pointer there, and on the MacBook with the pointer there. With the AW2724HF main it was not checked.

### Windows left alone stay as they are

`core` · `tested`

A window that is minimized, in native fullscreen, or whose app is hidden (⌘H) is neither parked nor restored by a switch, and keeps its membership. So a minimized window of workspace 1 stays in the Dock after a switch to 2, and a parked window whose app is hidden stays parked when you switch back to its workspace, until the app is unhidden (next behavior).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`, `SwitchTests` "a window left alone is neither parked nor restored by a switch and keeps its membership" (minimized, app hidden, fullscreen), `ActivatedTests` "activating a parked member of the active workspace, left alone while its app is hidden, changes nothing"

### A window back from being left alone takes the desk with it

`core` · `tested` · `hand-checked`

When a left-alone window comes back (restored from the Dock, its app unhidden, out of fullscreen):

- a shown member of a workspace no display shows switches the target display (focused, else main) to its workspace, as ⌘-Tab would, wherever the window is, and is focused; on the build display this also ends build mode and closes the name prompt. With several at once, the lowest window key wins and the switch parks the others (no test covers this case). It happens even while the mouse button is down.
- a parked member of a workspace some display shows is restored to its placement on that display (one last shown on the AW2724HF whose workspace the MacBook now shows comes back inside the MacBook's visible frame).
- a parked member of a workspace no display shows stays parked and nothing switches.
- a shown member of a workspace some display shows just stops being left alone; nothing moves, on the main display or the other one, and koko does not take the keyboard.

During show all, a comeback keeps the view in place. Release gate item 9 (minimize on 1, switch to 2, restore from the Dock: koko switches to 1) checked the first case.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift`, `LeftAloneComebackTests` (all four tests), `FocusedDisplaySwitchTests` "a comeback of a shown window of a hidden workspace shows its workspace on the focused display", `MembersOnEveryDisplayTests` "un-minimizing a shown member of the AW2724HF's workspace changes nothing", "un-hiding a parked member of the MacBook's workspace whose display is the AW2724HF restores it there", `ShowAllTests` "a window of another workspace back from being left alone during show all switches nothing", `EngineDispatchTests` "a window restored from the Dock takes the desk to its workspace even when the parks before it landed late"

### ⌘-Tab, the Dock or a click on a window that is shown

`core` · `tested`

When you activate an app (⌘-Tab, Dock, click) and its focused window is on screen, nothing moves. That window becomes its workspace's most recently focused member. This holds for a window of the other display too: it becomes the most recently focused member of the workspace shown there. An activation whose window koko does not track (an app with no window, an ignored window) clears the focused window, except for [a floating window koko ignores](#-tab-or-the-dock-to-an-app-whose-only-window-on-screen-is-one-koko-ignores). If koko is still tracking a bare-desktop click, the clicked display becomes focused again. No window moves.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift`, `ActivatedTests` "activated for a shown member only makes it its workspace's most recently focused member", "activated for a window koko does not track changes nothing but the focused window"

### ⌘-Tab or the Dock to an app whose only window on screen is one koko ignores

`core` · `tested` · `hand-checked`

Meet's picture in picture is a floating Chrome window koko never manages. When Chrome's own windows are all parked in a hidden workspace, macOS gives that floating window the focus when the Dock or ⌘-Tab brings Chrome forward. koko then switches to the workspace of Chrome's most recently focused parked window and focuses that window, as if that window had been activated. This holds only for a window off the normal window layer that koko has already refused for good, and only while it stays off that layer. A window that has just opened, or is still within its settling time, may still join the shown workspace, so it switches nothing. A refused window at the normal layer, such as a dialog or a window too small to manage, switches nothing either. Nothing switches when the app has a shown window in a shown workspace, or when its only parked windows are minimized. In build mode the parked window is brought into the build display's workspace and focused instead of a switch, as for [any parked window activated while building](build-mode-and-templates.md).

A click inside the floating window (muting in Meet) switches nothing: every mouse-down notes the windows under the cursor at any layer, and an activation of one of them comes from that click. Nor does a close or a minimize that hands the app's focus from its focused window to the floating window. An activation of any other window ends both exceptions: once the focus goes to another window, including the one behind the picture in picture, ⌘-Tab back to the app switches again. The next mouse-down anywhere else ends them too. An activation that names no window does not: Finder with no window open reports one just after the click takes the keyboard from it, and the lock screen reports one too.

After a click in the floating window, Chrome is already the active app. A click on its Dock item changes no app and no focused window, so macOS reports nothing. While the focused window is one koko does not track, every mouse-down therefore asks the Dock, through Accessibility, which application item is under it. After a click on an item, the mouse-up asks for a scan. That app's activation follows the scan only when the app is in front then, and the rule above applies to it. A press and hold (the item's menu) or a drag on another app's item activates nothing, so it switches nothing. On the item of the app already in front, a press and hold, a Control-click and a drag switch as a click does: koko sees only the mouse-down and the mouse-up.

Three limits remain. ⌘-Tab to Chrome right after a click in the floating window changes no app, because Chrome is already active, so nothing switches. The Dock covers that case. ⌘-Tab from the clicked floating window to an app with no window and back switches nothing either, because that app's activation names no window. And a click in the floating window switches as a Dock click would if macOS reports the activation it causes before koko has read the window list for that mouse-down. That has not been seen on the build checked by hand below.

Multiple displays: core-tested and Engine-tested on one display only. Not hand-checked with two displays. Which display switches follows [⌘-Tab to an app whose windows are all elsewhere](#-tab-to-an-app-whose-windows-are-all-elsewhere-the-desk-follows). The Dock read uses the global pointer location, so it does not depend on where the Dock is. Only the Dock at the bottom of the MacBook was hand-checked.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift` (`followedParkedWindow`), `Sources/KokoCore/Eligibility/Eligibility.swift` (`isRefusedFloating`), `Sources/KokoPlatform/Pointer/PointerService.swift`, `Sources/KokoPlatform/Engine/Engine+Observing.swift` (`requestScan(thenActivateIfFrontmost:)`), `Sources/KokoPlatform/Accessibility/AccessibilityWorker+Dock.swift`.

`ActivatedTests`:
- "an activation naming a floating window koko refused, of an app whose windows are all parked, switches to their workspace"
- "an activation naming a window koko has not refused for good switches nothing"
- "an activation naming a layer-0 window koko refused switches nothing"
- "an activation naming a refused floating window the last mouse-down was on switches nothing"
- "once another window took the focus after a click on the refused floating window, activating it again switches"
- "after a click on the refused floating window over another window, ⌘Tab to that window and back switches"
- "after a click on the refused floating window, a Dock click elsewhere then its activation switches"
- "the activation of a clicked refused floating window, repeated after the scan, still switches nothing"
- "an activation naming no window keeps the click on the refused floating window from switching"
- "once another untracked window took the focus after a click on the refused floating window, activating it again switches"
- "an activation naming a refused window that dropped to the normal layer switches nothing"
- "in the building view, an activation naming a refused floating window brings the parked window in and focuses it"
- "an activation naming a refused floating window focuses the parked window focused most recently"
- "an activation naming a refused floating window of an app whose parked window is minimized switches nothing"

`FloatingWindowHandoffTests`:
- "a close or minimize that hands the focus to a refused floating window, reported before the scan, switches nothing"
- "… reported after the scan, switches nothing"

`EnginePointerTests`:
- "a mouse-down notes every window under the cursor, at any layer"
- "a click on the Dock item of the app in front, on a floating window koko refused, shows its parked windows' workspace"
- "a click on another app's Dock item that activates nothing switches nothing"
- "an activation asked for after a Dock press on an app not in front is sent for the app in front"
- "a Dock press on an app not in front leaves an activation already asked for to be sent"
- "an activation naming a refused floating window, read before a switch parked its app's window, does not take the switch back"
- "a click while koko tracks the focused window asks the Dock nothing"
- "a grab switched to a resized window keeps the windows under the mouse-down"

On 2026-12-08 the owner checked by hand, with a Meet call, on one display (the MacBook). With build `1faec71`, which cleared the click exception by an older rule, a Dock click on Chrome switched to Chrome's workspace from Herdr, GitHub, an editor, KokoBrain and WhatsApp. A click on the picture in picture's microphone did not switch. A Dock click on Chrome right after that microphone click switched to Chrome's workspace. The close and minimize handoff, ⌘-Tab to the window behind the picture in picture, and a press and hold on another app's Dock item are not hand-checked.

The same day, with build `0.4.20-040c31f` on the AW2724HF alone and synthetic clicks: a click in the picture in picture with Herdr in front, or with Finder in front showing a window, did not switch; a Dock click on Chrome after it switched, and so did a press and hold, a Control-click and a short drag on Chrome's item. Closing or minimizing Chrome's only shown window, in front (5 times) or behind Herdr (4 times), did not switch. With Finder in front and no Finder window open, the click in the picture in picture switched: Finder's activation naming no window ended the exception. An activation naming no window no longer ends it; that change is core-tested and not hand-checked.

### When minimizing a window hands focus to a parked window

`core` · `tested`

When macOS reports a parked window as focused, koko checks the previously focused window first in both normal view and build mode. If it is a different window of the same app process and is now left alone (for example, just minimized), the newly activated window stays parked. No workspace switches and no window changes membership. On the previous window’s display, koko requests focus [as after a switch](#which-window-gets-focus-after-a-switch). If that workspace has no eligible shown member, koko asks macOS to activate koko. macOS can leave the previous app active.

Closing the focused window (⌘W or the close button) takes the same handoff. When a scan finds the focused window gone, koko keeps its app and display while it is still the focused window. A parked window of that app reported as focused then stays parked too: nothing switches, in build mode it is not brought into the workspace being built, and the workspace shown on the closed window's display takes the focus: its shown, not-left-alone member that had focus most recently, else as above. This holds for the reports after the scan. The report that comes before the scan, while the closing window is still listed, focuses that window, which is the workspace's most recently focused member, so no switch follows either. Once another window, an app with no tracked window, or koko itself takes the focus, the handoff is over: a later ⌘-Tab to the app [makes the desk follow](#-tab-to-an-app-whose-windows-are-all-elsewhere-the-desk-follows). That macOS hands the focus on after a close, as after a minimize, is not hand-checked yet.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift` (`activate`), `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift` (`apply`), `ActivatedTests` "the app's focus handed to a parked window after a minimize goes to the most recent window shown here", "the app's focus handed to a parked window after a minimize activates koko when no window is shown here", "the app's focus handed to a parked window after its focused window closed switches nothing", "the app's focus handed to a parked window after its focused window closed goes to the most recent window shown here", "the app's focus handed to a parked window after its focused window closed goes to the most recently focused of several windows shown here", "the app's focus handed to a parked window around the scan that sees its focused window closed switches nothing", "after the close handoff, an activation of the app once another window took the focus shows its workspace".

### ⌘-Tab to an app that also has a window here

`core` · `tested` · `hand-checked`

If the parked-window activation did not follow the handoff above, koko searches the visible workspaces for a shown window of the same app process that is not left alone. It searches the focused display first, then the remaining displays in display order (main first). In the first workspace with a match, it requests focus on the most recently focused match, falling back to the lowest window key. No workspace switches. This holds in build mode too. Release gate item 6 (Chrome in workspaces 1 and 2, ⌘-Tab to Chrome on 2: it stays on 2) checked it.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift`, `ActivatedTests` "activating a parked window whose app has a shown member here focuses that one and moves nothing", `FocusedDisplaySwitchTests` "activating a parked window of an app with a shown member on each display focuses the focused display's one"

### ⌘-Tab to an app whose windows are all elsewhere: the desk follows

`core` · `tested` · `hand-checked`

If neither the handoff nor the shown-sibling rule applies, koko checks which workspace owns the parked window. A workspace already shown on any display stays there and koko issues no focus request. In normal view, if the workspace is hidden, koko switches the target display (focused, else main) to it. The activated window is first in line for focus under the [usual switch rule](#which-window-gets-focus-after-a-switch). ⌘-Tab never reads a workspace's own display (ADR-0010; ADR-0017 covers pills, digit hotkeys and CLI switches without an explicit display): one last shown on another display comes back on the target display at mapped frames. Release gate item 6 (close Chrome on 2, ⌘-Tab: koko switches to 1) checked it. In build mode, the window [joins the workspace being built](#in-build-mode--tab-brings-the-window-into-the-workspace).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift`, `ActivatedTests` "activating a parked window whose app has no shown window here switches to its workspace, then focuses that window", `FocusedDisplaySwitchTests` "with focus on the MacBook, ⌘Tab to a parked window last shown on the AW2724HF shows its workspace on the MacBook", "with focus on the AW2724HF, ⌘Tab to a parked window last shown there shows its workspace there", `MembersOnEveryDisplayTests` "windows of a hidden workspace placed on the AW2724HF come back on the MacBook at mapped frames" (⌘Tab), "⌘Tab to a parked member of the AW2724HF's workspace left alone changes nothing"

koko reads the activated window in the scan that follows macOS's "app activated" notification: the app frontmost when that scan ends, with its focused window, whichever app's trigger asked for the scan last (see [Focus border](focus-border.md)). The platform's event order is why. On the real Mac (2026-11-22, arrangement A) an activation from one app to another, Finder to TextEdit, posts only "app activated" when TextEdit keeps its focused window, and Finder, losing the focus, then posts a focus change with no window 10 to 50 ms later, which asks for a scan of its own after TextEdit's. While the scan's activation named the app that asked last, it paired Finder with TextEdit's window, matched no window koko tracks and switched nothing: TextEdit came to the front with its window still parked. koko, in front after a switch to an empty workspace, posts nothing (koko does not watch itself), so the same ⌘-Tab worked from there, which made it look like a matter of the focused display (MVP 03 Issue 18).

Evidence: `Sources/KokoPlatform/Engine/Engine+Observing.swift`, `Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift`, `EngineEveryDisplayTests` "⌘Tab to a parked window shows its workspace on the focused display whatever app was in front" (Finder clicked on the AW2724HF, Finder with no focused window, koko). On 2026-11-22, build `aa752dc` showed a parked Terminal window on whichever display had focus when Terminal was activated. The run used app activation. It did not record pressing physical ⌘Tab. [Issue 18](../../.scratch/archived/mvp-03-multi-display/issues/18-cmd-tab-to-a-parked-window-with-the-other-display-focused.md)

### In build mode, ⌘-Tab brings the window into the workspace

`core` · `tested`

If neither the handoff nor the shown-sibling rule applies while building, activating a parked window of a hidden workspace brings it into the workspace on the build display. If that workspace has a seat for the app, koko restores the window to its zone. Otherwise it restores its last shown frame, mapped onto the build display, as a free placement. The window leaves its old workspace and becomes the most recently focused member of the workspace being built. See [Build mode and templates](build-mode-and-templates.md).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift` (`activate`, `bringIntoActiveWorkspace`), `ActivatedTests`, `SeatsTests`.

### koko's own focus never starts another switch

`safety` · `tested`

When macOS grants koko’s request to focus a window after a switch, it reports an activation. That window is shown, so the activation only records it as focused, and no switch loop can start. [`koko focus`](cli.md#koko-focus) names only shown windows, so the activation it causes takes the same path.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift`, `EngineDispatchTests` "after a switch, the activation that koko's own focus causes starts no further switch"

### A newer foreground choice keeps the keyboard

If a switch or explicit focus request still has a focus call waiting, an accepted activation of a different shown window can supersede it. This also applies when a switch to an empty workspace has queued activation of koko.

For this rule, the Engine needs both a macOS app-activation notification received **after** the pending focus request and a subsequent observation confirming the notified PID is frontmost with a focused window whose PID and window ID match a tracked, shown member. Apply the existing stale-activation check first. Keep the notification's original order and PID through replacement scans. An ordinary scan or a losing app's AX notification can request another scan without making earlier evidence newer or changing which app supplied it. A newer app-activation notification supersedes the earlier candidate. Accept the qualifying activation even when the preceding observation has already recorded the same focused window.

AX main-window and focused-window notifications alone carry insufficient evidence of foreground intent. They keep their normal focus bookkeeping. A missing window, a mismatched PID, a parked or untracked target, or an observation by itself gives no authority under this rule. A same-app click that produces only AX notifications can therefore leave an earlier focus pending.

Treat a notification matching an outstanding activation issued by koko as possible feedback. Match by **app PID** because a native focus call activates that app and it may initially report another of its windows. Keep at most one such expectation per PID. Consume it on the first corresponding app-activation notification, including one delivered after the call returns. A confirmed activation of a different frontmost app after the call finishes also clears the old expectation. Discard outstanding evidence when observation services stop. Capture this attribution when the notification is received and carry it through any replacing scan. A queued call that has never been issued creates no feedback expectation. An activation of koko itself supplies no tracked shown window. If an owner activates the same app and the notification is indistinguishable from outstanding feedback, keep the pending request. No elapsed-time guess establishes user input.

The following sequences specify the expected fake-window-system calls. A and B are shown, tracked windows of different apps. Hold A's restore so its later `focus(A)` stays queued. Release the restore and drain the dispatcher after each sequence.

| Events in Engine order | Expected calls |
|---|---|
| Explicit focus A, then an observation reporting the previously focused B | Finish A's restore and call `focus(A)` once. |
| B's app activation is received, then a switch requests A, then a replacement scan confirms B | Keep the switch's focus A. If the switch parked B, apply the existing stale-scan rejection. |
| Switch requests A, then B's app activates and a fresh scan confirms B | Finish the restore. Never call the queued `focus(A)`. No extra focus call for B is needed. |
| Same sequence, with the observation setting the core's focus to B before the activation is accepted | Same calls, even when accepting B changes no stored focus value. A background AX notification replacing B's scan gives the same result when the new scan confirms B. |
| Background app sends an AX main- or focused-window notification, then a scan sees B | Keep `focus(A)`. Also keep it when B's app-activation notification is followed by a scan naming another frontmost PID. |
| A prior native focus of B was issued, focus A is now queued, and B's corresponding app-activation notification arrives | Consume B's feedback. Keep `focus(A)`. |
| Activation of koko is queued behind a held native call on its lane, then a newer foreground B qualifies | Finish the held call. Never invoke the queued `activateKoko()`. |
| B qualifies after `focus(A)` has already entered the window system | The existing call may finish. Do not issue a compensating focus call. |

The owner hand check is to use ⌘Tab between two apps with shown windows, then repeat with a focus requested by koko. Check which app supplied the workspace notification, whether the scan confirms its frontmost PID and window, and whether a losing-app notification replaces the scan. The Engine dispatch tests cover the ordering of the notification, confirming observation, runtime-state write and native calls. The notification sequence for these cases still needs verification on the Mac. [A real ⌘Tab](../manual-checks.md#9-a-real-tab)

### Rapid switches end on the last one

`core` · `tested` · `hand-checked`

Every switch is handled, in order, but the moves are coalesced per window: when a window already has a move waiting, a newer restore or park replaces it, and across all apps only the latest focus is kept. So pressing 1, 2, 1, 2 quickly ends on workspace 2's desk without replaying every step. Each app's moves run on their own lane, so a hung app delays only its own windows, and a move that fails does not stop the rest. Release gate item 4 checked rapid switching.

Evidence: `Sources/KokoPlatform/Engine/EffectDispatcher.swift`, `EngineDispatchTests` "switches 1, 2, 1, 2 back to back end on workspace 2's desk, only each window's latest pending move runs, and the last focus is workspace 2's", "a newer focus in one app drops the pending focus of another app", "with one app hung, the effects for the other apps complete without waiting for it", `EngineEffectsTests` "a failed effect does not stop the rest of the batch"

### Show all

`core` · `tested` · `hand-checked`

Show all restores every parked window, of every workspace, to its last shown frame. A parked window that is left alone (its app hidden after it was parked, say) gets the same restore, which only sets its size and position; it does not unhide or un-minimize it (see Not covered). Windows that are not parked are not touched. No membership or placement changes, and the active workspace stays the one show all returns to. The menu bar label reads "All windows" while it lasts. Pressing ⌃⌥⌘0 again ends it (see [How show all ends](#how-show-all-ends)); `koko show-all` during show all changes nothing. Release gate item 10 (⌃⌥⌘0 after a relaunch: everything comes back) checked it.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift`, `ShowAllTests` "show all restores every parked window to its last shown frame, keeps every membership and parks nothing", "show all restores a parked window that is left alone too, and a second show all ends it", `StatusMenuModelTests` "during show all the label reads \"All windows\" and the active workspace keeps its checkmark"

### Show all while building

`corner case` · `tested`

Show all (⌃⌥⌘0, the menu's Show All Windows) while building is refused: nothing changes, build mode and an open name prompt stay, and the HUD shows "Finish build mode first (⌃⌥⌘M)". `koko show-all` while building answers `refused` with "build mode is on; finish it first (⌃⌥⌘M)"; `koko show-all --off` changes nothing. Show all leaves the build session in place (see [Build mode and templates](build-mode-and-templates.md#leaving-build-mode)).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift` (`showAll`), `Sources/KokoCore/Command/CommandResolver.swift` (`resolveShowAll`), `ShowAllTests` "show all while building is refused with a HUD, and the name prompt and the new workspace stay", `BuildModeOnAnotherDisplayTests` "show all while building is refused with a HUD and changes nothing", `CommandResolverTests` "show-all while building is refused, and show-all --off changes nothing"

### What works differently during show all

`core` · `tested`

While show all lasts:

- dragging a window shows no zones and changes no placement (see [Zones, drag and snap](zones-drag-and-snap.md));
- a newly opened window usually joins the workspace shown on its opening display. A seat for the app in that workspace can determine its placement. Waiting places and cross-workspace app rules apply again in the normal view. See [Windows come and go](windows-come-and-go.md).
- ⌃⌥⌘⇧digit sends the window that has the keyboard, of any workspace, not the shown workspace's most recently focused member, and ends show all; with the keyboard on a window koko does not track it changes nothing and the HUD shows "No koko window has the keyboard" (see [Send and hotkeys](send-and-hotkeys.md#sending-during-show-all));
- a left-alone window coming back switches nothing;
- to delete a hidden workspace through Settings → Workspaces or the CLI, first leave show all. Both use the same command resolver, which refuses the deletion while show all is active. See [Workspaces](workspaces.md#left-alone-windows-and-a-delete-during-show-all).
- the focus border is not drawn (see [Focus border](focus-border.md));
- ⌘-Tab, the Dock or a click never switches: no window is parked, so every activation takes the "shown" rule above. The window it names becomes the focused window and its display the focused display, so the send hotkey then sends it.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift` (`sendStep(toNumber:)`, `endShowAllAfterSend()`), `Sources/KokoCore/Workspace/WorkspaceState+Delete.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift`, `Sources/KokoCore/Drag/FocusBorderModel.swift`, `FocusBorderModelTests` "build mode and show all have no border", `ShowAllTests` "during show all a mouse-down over a window of any workspace arms nothing", "a window opened during show all joins the active workspace, which show all returns to", "sending the window with the keyboard during show all moves it, ends show all and parks it then", "during show all a click on a hidden workspace's window makes the send hotkey send it, not the shown workspace's front window". The command-layer delete refusal is covered by `CommandResolverTests` (`resolveDelete` in `CommandResolver.swift`), also used by the Settings Workspaces page.

### How show all ends

`core` · `tested`

Show all has an explicit off: ⌃⌥⌘0 again, the menu's Show All Windows row again, or `koko show-all --off` (see [CLI](cli.md#koko-show-all)). Each parks the other workspaces' windows again on every display, according to the workspace each display shows, and requests focus on the focused display [as after a switch](#which-window-gets-focus-after-a-switch), including a request to activate koko if no eligible shown member remains. Members already on screen stay where they are. The HUD shows nothing for it.

Hotkeys and menu rows still end show all as a by-product, with the same re-assert of every display, and the HUD then says "Show all ended" (after any line of the action's own, which it replaces on screen):

- you switch to any workspace (⌃⌥⌘ and a digit, ⌃⌥⌘B, a menu row, `koko://switch`). Switching to the active one parks the other workspaces' windows and focuses nothing; switching to another one also focuses as usual.
- you enter build mode (⌃⌥⌘M or the menu); ⌃⌥⌘N also enters build mode and parks windows belonging to the workspaces now hidden (show all cannot start while building, see [Show all while building](#show-all-while-building));
- you confirm Delete Workspace in the status menu for the workspace shown on the focused display, which switches that display (see [Workspaces](workspaces.md#left-alone-windows-and-a-delete-during-show-all));
- you move the shown workspace to another display (⌃⌥⌘⇧→, ⌃⌥⌘⇧←), which parks the hidden workspaces' windows (`MoveWorkspaceTests."from show all a move ends it and parks the hidden workspaces' windows"`; see [Displays](displays.md#moving-the-shown-workspace-to-the-next-display));
- you send the window that has the keyboard (⌃⌥⌘⇧ and a digit), which parks it when no display shows the workspace it went to, and requests focus on the focused display’s front window, or activation of koko if no eligible shown member remains (see [Send and hotkeys](send-and-hotkeys.md#sending-during-show-all)). A send that sends nothing (the keyboard on a window koko does not track, a digit with no workspace, the window's own workspace) keeps show all.

The CLI never ends show all as a by-product: during show all it refuses every command that would move windows (`switch`, `move-workspace`, `swap`, `new`, `delete`, `send`, `zone`, and `template`, `variant` and an active `variant-delete` on a shown workspace) with "show all is on; run koko show-all --off first" (see [CLI](cli.md#show-all-refuses-the-commands-that-would-move-windows)).

Show all also ends, with no HUD, when the display configuration changes (see [Displays](displays.md)), and when koko relaunches from show all. It resumes the desk in the normal view.

Leaving build mode while not building does not end it (untested). Quitting during show all leaves every window on screen (see [Persistence and recovery](persistence-and-recovery.md)).

Multi-display: the toggle, `--off` and every hotkey end re-assert every display; the core tests use fixture A (the MacBook and the AW2724HF). Not hand-checked on two monitors.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift` (`endShowAll`), `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift` (`announcesShowAllEnded`), `Sources/KokoCore/Command/CommandResolver.swift` (`showAllRefusal`), `ShowAllTests` "show all again ends it, parks the other workspaces' windows and focuses the front window, not one it just parked", `FocusedDisplaySwitchTests` "with the AW2724HF focused, show all again parks the hidden windows and focuses its front window", `EngineMenuTests` "choosing Show All Windows during show all ends it, as ⌃⌥⌘0 does, and parks the hidden windows again", "a switch hotkey during show all ends it and says so in the HUD", "new workspace during show all ends it and says so in the HUD", `CommandResolverTests` "a command that would move windows resolves in the normal view and is refused during show all", `EngineRequestTests` "a command that would move windows during show all is refused, names the way out and sends no event", "koko show-all restores every parked window, a second show-all changes nothing, and --off ends it once", `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Delete.swift`, `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift`, `ShowAllTests` "a switch after show all parks again according to the target", "entering build mode ends show all and parks the other workspaces' windows", "a relaunch from show all resumes the active workspace in the normal view", "quitting during show all keeps every window on screen", "sending the window with the keyboard during show all moves it, ends show all and parks it then", `DisplayChangeTests` "a display change during show all ends it and parks the other workspaces' windows again", `MembersOnEveryDisplayTests` "ending show all on the MacBook parks the AW2724HF's hidden windows at the AW2724HF's corner" (a switch, build mode, ⌃⌥⌘N), "a hidden workspace deleted during show all while its windows are on the AW2724HF brings them to the MacBook at once"

## Not covered

- A HUD or overlay naming the workspace you switched to. Only the menu bar label changes. (Out of MVP 02 scope: the only switching message is "No workspace n".)
- A history beyond one step, or a menu item for going back. ⌃⌥⌘B toggles between two workspaces only. (Why: Issue 06 asks for one step, like `cd -`.)
- ⌘-Tab to a window that a switch parks within the same scan. The activation koko reads after that scan names a window an event handled since the activation was asked for parked, and that nothing un-parked since, so it reaches no rule (daily-workflow-gaps Issue 22); an activation naming a floating window koko ignores counts as one of the parked window it stands for: the switch wins, and a second ⌘-Tab takes the desk to that window's workspace. Before, the activation took the desk back to the workspace the switch had hidden. Because koko keeps the stamp of the earliest activation still pending, a real ⌘-Tab to a window a switch just parked is also dropped while an older activation's scan has not run yet; a second ⌘-Tab takes the desk there. (`Sources/KokoPlatform/Engine/Engine.swift`, `EngineEveryDisplayTests` "after a display change to below, the activation asked for before a switch of the AW2724HF does not take the switch back", "an activation of a window a switch parked and a switch back restored shows its workspace after the unplug parks it".)
- ⌘-Tab back to a window within a second of koko focusing it, after a switch parked it. When koko switches it focuses a window, and that window's app reports the focus a little later, up to about 0.5 s on the real Mac. If another switch parked the window in between, koko used to take the report for a ⌘-Tab and switch back; with two apps reporting late, each switch back caused the other app's report, and the desk flipped between their workspaces without end until show all (seen on the real Mac on 2026-12-08, after switches less than about 0.1 s apart, from the pills and from `koko switch`). An activation naming a parked window koko focused less than a second ago, and parked since, now reaches no rule. A real ⌘-Tab to that window inside that second is dropped too; a second ⌘-Tab takes the desk there. Engine-tested on one display; the fix is not hand-checked. (`Sources/KokoPlatform/Engine/Engine.swift` (`isReportOfOwnFocus`), `EnginePointerTests` "an app's report of a focus koko gave its window, arriving after a switch parked that window, switches nothing", "⌘Tab to a window a switch parked, a while after koko focused it, shows its workspace".)
- A focus change from one app acting on another app's window. The post-scan activation names the app frontmost when the scan ends, even when that app sent no trigger. A scan asked for after a switch was handled (koko's own focus makes the new app post a focus change) can still end before macOS reports that app in front; when the app that had the keyboard keeps a focused window the switch parked, its activation switches the focused display back to that workspace. Only a scan asked for before the switch is caught (see the previous item). Not seen on the real Mac; visible and recoverable with a switch. If the owner's check of Issue 22 still loses the first switch after a display change, this is the next order to look at. (Known limitation; `Sources/KokoPlatform/Engine/Engine+Observing.swift`.)
- Show all bringing back minimized, hidden or fullscreen windows. Show all only sets the size and position of parked windows; it never un-minimizes, unhides or leaves fullscreen. (`Sources/KokoPlatform/Accessibility/AccessibilityPlan.swift`; restore is size and position only.)
- A message when a move fails during a switch. A failed restore, park or focus is only logged; a window left at its park point is reported as described in [Parking and rescue](parking-and-rescue.md). (`Sources/KokoPlatform/Engine/EffectDispatcher.swift`.)

## Multiple displays

- **Which display switches.** A menu switch and Back use the focused display, or the main one if no display is focused. A pill, digit or CLI switch without a named display opens a hidden workspace on its own display. See [Which display a switch acts on](#which-display-a-switch-acts-on) for the dated desktop-click checks and [manual check 24](../manual-checks.md#24-the-pointer-follows-a-switch-to-another-display) for the own-display checks with the AW2724HF main.
- **A ruled window's switch.** A switch rule's new window switches its workspace's preferred display when connected, else the focused display, or moves to the display that shows its workspace; a rule without `switch` only moves it there, or parks it with a hidden workspace, and switches nothing. Core-tested on fixtures A and B and on `lidClosed` (`AppRulesTests`; a rule without `switch` on A only), Engine-tested on A; the hand check on A is still open; arrangement B, the lid closed and a preferred display coming back not hand-checked; three displays not tested.
- **The other display's workspace.** A numbered hotkey, menu row or URL can focus it without moving any windows. A CLI switch without a display requests focus there without moving the pointer. Naming a different display explicitly in the CLI is refused. See [Switching to the workspace another display shows](#switching-to-the-workspace-another-display-shows) for the test and hand-check evidence.
- **Windows on other displays.** On 2026-11-22, with build `f4eebd5` and the MacBook main, a Finder window on the AW2724HF stayed visible through switches on the MacBook and appeared in the AW2724HF’s workspace in the state. `MembersOnEveryDisplayTests` and `EngineEveryDisplayTests` exercise the behavior in fixtures. [Issue 04](../../.scratch/archived/mvp-03-multi-display/issues/04-windows-on-every-display-are-members.md)
- **Where restored windows go.** Zone placements are computed inside the switching display's visible frame, whatever display the zone names. A free placement or last shown frame centred on another display is mapped proportionally into the switching display's visible frame, and centred there when its centre would land off it. Invariant 6 itself only requires a known display. `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`. Core-tested on arrangement A (`MembersOnEveryDisplayTests`); the random-sequence tests mix display setups: `RandomSequenceTests` (switches, show all, activations; one to three displays) and `EngineRandomSequenceTests` (menu switches, activations; one or two displays). They check the invariants and the Engine's own consistency checks, not where each window ends up.
- **Where parked windows go.** A corner of the window's own display that no other display reaches, so a neighbour shows them only when every corner is reached. See [Parking and rescue](parking-and-rescue.md). `FocusedDisplaySwitchTests` checks a switch on the AW2724HF parks its windows at the AW2724HF's corner; `scripts/smoke.sh parking` checks it on the real Mac in six arrangements. ⌘-Tab with two displays is not recorded; focusing a window on another display was checked on 2026-11-21 (see [Displays](displays.md)).
- **Activation on an empty workspace.** When the target has no eligible member to focus, koko asks for activation. On 2026-11-21, with the MacBook main and the AW2724HF above, the main menu appeared in the main display’s menu bar when koko was active. The [keyboard checks on 2026-12-01](../../.scratch/koko-activation/research.md) found the CLI could leave the previous app active.
- **Back to the previous workspace.** Per display: core-tested on arrangement A (`FocusedDisplaySwitchTests`); the random-sequence tests send ⌃⌥⌘B under one to three displays. For a recorded use of Back, see step 6 of [manual check 24](../manual-checks.md#24-the-pointer-follows-a-switch-to-another-display).
- **HUD.** "No workspace n" appears on the screen under the mouse pointer, which can be a secondary display. `Sources/KokoPlatform/HUD/LiveHUD.swift`. No test covers the HUD panel. Hand-checked on 2026-11-21 with the MacBook main and the AW2724HF above: it appeared on whichever display held the pointer.
- **Show all and display changes.** A display configuration change during show all ends it. `DisplayChangeTests` "a display change during show all ends it and parks the other workspaces' windows again" starts with two displays (laptop and an external one beside it) and changes to the external one alone. No hand check with multiple displays recorded for show all.
- **⌘-Tab or the Dock to an app whose only window on screen is one koko ignores.** Core-tested and Engine-tested on one display only. Hand-checked on 2026-12-08 on the MacBook alone, with the Dock at its bottom. Not hand-checked with two displays. See [that section](#-tab-or-the-dock-to-an-app-whose-only-window-on-screen-is-one-koko-ignores).
- **⌘-Tab to a window on another display.** A shown window there becomes its workspace’s most recently focused member and its display the focused display. For a parked window, koko checks for a [focus handoff](#when-minimizing-a-window-hands-focus-to-a-parked-window) and an eligible shown sibling first. If neither applies and the workspace is hidden, a normal-view activation shows it on the focused display, or on the main display if none is focused. Core-tested on arrangement A (`MembersOnEveryDisplayTests`, `FocusedDisplaySwitchTests`), Engine-tested there with the real Mac's trigger order (`EngineEveryDisplayTests`). The recorded two-display activation used a parked Terminal on 2026-11-22. [Issue 18](../../.scratch/archived/mvp-03-multi-display/issues/18-cmd-tab-to-a-parked-window-with-the-other-display-focused.md)
- **Clicking a parked window that shows on a secondary display.** A parked window that spills onto another display (when no parking corner is clear) is still tracked and parked, so when macOS reports the click as a focus change or app activation, the same [parked-window activation rules](#when-minimizing-a-window-hands-focus-to-a-parked-window) apply. `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift`. `FocusedDisplaySwitchTests` activates parked windows with two displays. No hand check with multiple displays recorded; release gate item 5 only dragged such a window.

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| "No workspace n" | HUD text for a digit with no workspace | `Sources/KokoCore/Workspace/WorkspaceState+Send.swift` |
| 2.2 s, then 0.35 s fade | How long a HUD message stays and fades | `Sources/KokoPlatform/HUD/LiveHUD.swift` |
| 14 pt | HUD margin from the screen's top-right corner | `Sources/KokoPlatform/HUD/LiveHUD.swift` |
| "All windows" | Menu bar label during show all | `Sources/KokoCore/StatusMenu/StatusMenuModel.swift` |
| Lowest window key | Fallback focus after a switch, and among an app's shown windows on ⌘-Tab | `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift` |

## Divergences

None found.

## Open points

- Show all on a minimized window: the window is restored only by size and position, yet koko records it as shown. Whether macOS moves the minimized window, and what the user then sees, is not settled by the code or any recorded hand check.
- A switch by hotkey while you hold a window parks that window like any other: the switch has no mouse-button check, unlike re-parks. What the user sees mid-drag is not recorded. The only related test (`ZoneOverlayModelTests` "no zones show once show all starts or a switch parks the grabbed window mid-drag") checks only the zone overlay. See [Zones, drag and snap](zones-drag-and-snap.md).
