# Switching workspaces and show all

A switch shows another workspace on one display, the focused display (the display you are working on): its windows come back there, the windows of the workspace it hid are parked, and one of its windows gets focus. Every other display keeps its workspace, and its windows stay where they are. The desk also follows the user: ⌘-Tab, a Dock click or a click on an app with no window shown on any display takes the focused display to the activated window's workspace. Show all is the escape hatch: every parked window comes back for a while, and the next switch ends it. A switch starts from ⌃⌥⌘1–9, ⌃⌥⌘B (back to the previous workspace), a workspace row in the menu or the `koko://switch?number=n` URL, which may name the display (`&display=<uuid>%23<index>`) (the keys are the defaults; they can be changed in Settings) (see [Send and hotkeys](send-and-hotkeys.md), [Menu bar and login](menu-bar-and-login.md) and [Bar bridge](bar-bridge.md)); show all starts from ⌃⌥⌘0 or "Show All Windows" in the menu. While koko lacks the Accessibility permission none of these can start (see [Permissions and setup](permissions-and-setup.md)). How a window is parked and what happens when an app fights it is in [Parking and rescue](parking-and-rescue.md).

## Behaviors

### Switching to another workspace

`core` · `tested` · `hand-checked`

When you switch to another workspace, koko:

- brings each parked member of the target back to its placement on the display that switches: a zone placement becomes that zone's rectangle in that display's visible frame (the zone of the layout its placement names, until MVP 03 Issue 12), a free placement its saved frame (the last one a drop or another app's move or resize gave it, see [Zones, drag and snap](zones-drag-and-snap.md#a-free-window-keeps-the-frame-another-app-gives-it); a zoned member moved by another app comes back to its zone), mapped proportionally into that display's visible frame when it lies on another display (see [Displays](displays.md#a-frame-from-another-display-is-mapped-onto-the-display-that-restores-it)); a mapped frame whose centre would land off that display (a centre in the source's menu bar) is centred in its visible frame;
- parks every shown window whose workspace no display shows now, at its own display's corner, and remembers the frame it had as its last shown frame; the other displays' windows are left alone;
- leaves a member that is already on screen where it is, even if you moved it away from its placement;
- then focuses one window of the target (see the next behavior).

koko records the new desk in its runtime state file before any window moves, then issues all restores, then all parks, then the focus; each app carries out its share in that order, while different apps run side by side (see "Rapid switches" below). The workspace the display showed before is remembered as that display's `previous`, which ⌃⌥⌘B, Cancel at the name prompt and Delete use (see below and [Workspaces](workspaces.md)). Release gate items 4 and 8 switched real windows back and forth.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:22-30`, `:120-145`, `:163-171`, `SwitchTests` "switching restores the target's members to their placements, parks every other window, then focuses the target's last focused member", `ShowAllTests` "a switch after show all parks again according to the target" (shown members are not moved), `EngineEffectsTests` "every window-system call comes after the write that records it, and each app's part of a batch arrives as restores, then parks, then focus", release gate in `.scratch/mvp-01-one-display/spec.md` (passed per the ledger, 2026-11-19)

### A member whose zone is gone comes back where it was last shown

`corner case` · `tested`

When a member's placement names a zone that is no longer in the target's zone layout (or the member has no placement), the switch restores it at its last shown frame instead, mapped into the switching display's visible frame when it was last shown on another display (`FocusedDisplaySwitchTests` "a workspace switched onto the AW2724HF gets its zone fractions there and a placement resolving to nothing its mapped last shown frame").

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:133-134`, `SwitchTests` "a member whose zone is not in the arrangement is restored at its last shown frame"

### Which display a switch acts on

`core` · `tested` · `multi-display`

A switch, ⌃⌥⌘B, a menu row, `koko://switch`, [`koko switch --display focused`](cli.md#koko-switch), ⌘-Tab and a window back from being left alone act on the target display: the focused display, else the main display (ADR-0010, owner question 2). The focused display is the display of the last activated window koko tracks (an observation's frontmost window counts as activated when koko held another as focused), of the last mouse-down (on a window or on the bare desktop), of the last switch, or the display the focused window moved to (see [Send and hotkeys](send-and-hotkeys.md#the-window-you-type-in-keeps-the-hotkeys-when-it-moves-to-the-other-display)); koko's own activation and windows koko does not track leave it, and it is forgotten when that display goes away. One exception covers the readings a click on the bare desktop causes: after such a click, any activation naming no window koko tracks (Finder in front with no window, koko, a dialog or panel, an app with no window) makes the clicked display the focused one again. That lasts until a settled scan names a window koko tracks in front after an earlier scan since the click named none (Finder in front): that window was focused after the click, by ⌘-Tab or the Dock. The next mouse-down, a switch, ⌃⌥⌘N or its cancel, a relaunch, or that display going away end it too. So after a click on the AW2724HF's bare desktop, ⌘-Tab to a window on the MacBook focuses the MacBook, and then a dialog of that window, ⌘-Tab on to Finder with no window, or koko's activation after a send that empties the MacBook's workspace leave the MacBook focused, as [Send and hotkeys](send-and-hotkeys.md#which-window-counts-as-the-front-window) and owner answer 5 ask. It is not the display under the pointer. Hotkeys send no display. `koko://switch` may name one with `display=<uuid>%23<index>` (see [Bar bridge](bar-bridge.md)); a display that is not connected changes nothing, never the focused display instead (explicit-cli Issue 04), and a malformed key counts as none. `koko switch` must name one with `--display` (`focused`, `main`, an ordinal or a key; explicit-cli Issue 01); there a display that is not connected is refused as `no_such_display`, never taken as none (see [Workspace and display selectors](cli.md#workspace-and-display-selectors)). A switch changes the target display's `shown` and `previous` alone, and makes it the focused display. ⌃⌥⌘N shows the new workspace on the target display too, and keeps it the focused display (MVP 03 Issue 14).

A click on a bare desktop counts as a click there (owner answer 2), even when another app's window had the keyboard before it. On the real Mac (2026-11-22, main at fa62bd1, arrangement A, 4 runs out of 4), with T3 Code or Herdr focused on the MacBook, a click on the AW2724HF's bare desktop made Finder the front app with no focused window, and ⌃⌥⌘2 then switched the MacBook: a reading after the click still named T3 Code's window and moved the focus back to its display, and Finder's activation, naming no tracked window, left it there. Two paths can bring such a reading and neither was probed: a scan that reads the frontmost app before macOS reports Finder in front, and the app that lost the keyboard posting a focus change for its own window (Chrome did in the background, see [Send and hotkeys](send-and-hotkeys.md#the-window-you-type-in-keeps-the-hotkeys-when-it-moves-to-the-other-display)). Either way the last reading, the scan of the last trigger, names the app really in front, Finder with no window, and that now gives the focus back to the clicked display. With Finder or koko in front before the click, or a window's title bar clicked instead, it already worked: no reading named a window afterwards, or the last one named the clicked window (MVP 03 Issue 22).

Known limitation: the focused display can drift after a late post-scan activation, or after ⌘-Tab or a Dock click to a window koko does not track on the other display. Every left mouse-down sets it, so a click alone does not drift it for longer than the readings that follow it: a hotkey pressed between a late reading and the last scan after a bare-desktop click (tens of milliseconds) still switches the other display. A ⌘-Tab to a tracked window before any scan since the click has read Finder in front (also tens of milliseconds) keeps the click: a later activation naming no tracked window then focuses the clicked display again. The wrong display then switches, which is visible and recoverable (ADR-0010 accepts it).

A switch rule's new window can switch a display too, unless it fills a waiting place, which switches no display (see [An app that relaunches while koko runs fills its waiting places](windows-come-and-go.md#an-app-that-relaunches-while-koko-runs-fills-its-waiting-places)): the display that already shows its workspace keeps it and the window moves there; otherwise its workspace's preferred display when connected, else the target display, switches to it, as a switch would, and the window takes the keyboard. A rule without `switch` switches no display and changes neither the focused display nor any display's workspace (see [A ruled app's new window opens in its workspace](windows-come-and-go.md#a-ruled-apps-new-window-opens-in-its-workspace)). ⌃⌥⌘B then goes back on that display. A seated app's new window that goes to its seat in the workspace the other display shows changes neither the focused display nor any display's workspace (see [A seated app's new window goes to its seat on the other display](windows-come-and-go.md#a-seated-apps-new-window-goes-to-its-seat-on-the-other-display)).

Send, cycle and delete act on the focused display too (see [Send and hotkeys](send-and-hotkeys.md#sending-to-the-workspace-another-display-shows) and [Workspaces](workspaces.md#delete--deletes-any-workspace-after-a-confirmation)). The menu's workspace section (Arrange on Screen…, Rename…, Delete…) acts on the focused display, and the menu bar label and checkmarks show every display's workspace (see [Menu bar](menu-bar-and-login.md)). The bar snapshot's `active` stays the main display's workspace, with every display's in its `displays` (see [Bar bridge](bar-bridge.md)). The focus border, snapping, divider resize, new workspace, build mode and the name prompt still act on the main display (MVP 03 Issues 13, 14 and 16 move them).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:48-55`, `Sources/KokoCore/Workspace/WorkspaceState.swift:29-54`, `:100-102`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:13-18`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:33-36`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:460-473`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:43`, `Sources/KokoCore/Events/SwitchURL.swift:28`, `FocusedDisplaySwitchTests` "after activating a window on the AW2724HF, ⌃⌥⌘3 shows workspace 3 there and parks only its old windows", "a switch naming a display shows the workspace there, one naming none the focused display, and one naming a display that is gone changes nothing", `FocusedDisplayTests`, `MainDisplayReadsTests`, `EngineEveryDisplayTests` "a hotkey press after an activation on the other display switches that display alone", "a mouse-down on the other display then a switch URL without a display switches that display alone", "a click on the other display's bare desktop then a hotkey switches that display alone" (a scan before Finder is in front, a late focus change of T3 Code; arrangement A, the triggers in the order traced above), "after a bare-desktop click and ⌘Tab back, a send that activates koko keeps the display sent from", `FocusedDisplayTests` "after a bare-desktop click and ⌘Tab to a tracked window, an untracked activation keeps its display" (a dialog, a send), `EngineMenuTests` "a workspace row switches the focused display, the AW2724HF after an activation there", `RandomSequenceTests` (a guard counts switches that left the other displays untouched). Core- and Engine-tested on arrangements A and B; not checked by hand yet (the owner's check after install: typing in a window on the AW2724HF and pressing ⌃⌥⌘2 switches only the AW2724HF, in A and B). `scripts/smoke.sh displays` checks it on the real Mac: its `pointer.swift` clicks the AW2724HF's bare desktop and needs System Settings › Desktop & Dock › "Click wallpaper to reveal desktop" set to "Only in Stage Manager" (`com.apple.WindowManager EnableStandardClickToShowDesktop` = 0); otherwise it exits 2, since with "Always" the click slides every window aside right before the hotkey under test.

### Which window gets focus after a switch

`core` · `tested`

After a switch koko focuses the most recently focused member of the workspace the switching display now shows (the target) (the one that last had focus there, or the window last sent to it with ⌃⌥⌘⇧digit). When that member is gone, parked or left alone, koko focuses the target's shown, not-left-alone member with the lowest window key (in practice, the one koko started tracking first), and that window becomes the most recently focused member. When the target has no shown member (an empty workspace, or one whose members are all left alone), koko activates itself, so the app in front does not keep the keyboard with a window that is now parked; koko shows no window there, and its activation switches nothing (see [Send and hotkeys](send-and-hotkeys.md)). The same holds after Cancel at the name prompt returns to an empty workspace. Focusing raises the window and then brings its app forward.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:173-184`, `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:54-76`, `SwitchTests` "a switch focuses the target's shown member with the lowest key when its last focused member is left alone", "after two windows are sent to a workspace, a switch to it focuses the last one sent", "a switch to a workspace with no most recently focused member focuses its shown member with the lowest key, which becomes its most recently focused member", "a switch to a workspace with no members activates koko", "after a switch to an empty workspace, koko's own activation changes neither the desk nor any membership", "after a switch to an empty workspace, activating a Finder window parked in another workspace switches to it", `NewWorkspaceTests` "cancelling back to a workspace with no members activates koko", `Sources/KokoPlatform/Accessibility/AccessibilityPlan.swift:54`. koko's activation on the real Mac is not hand-checked after install yet (Issue 20).

### Back to the previous workspace

`core` · `tested`

⌃⌥⌘B switches the target display to its `previous`, the workspace it showed before its last switch, exactly as choosing it would, and leaves the other displays alone: the same restores, parks and focus, and it ends show all, and on the build display build mode and an open name prompt (a workspace just created with ⌃⌥⌘N stays, under its pre-filled name). The switch makes the workspace it left the new `previous`, so pressing it again comes back, like `cd -`. Only one step is remembered. With no `previous` (the first launch, after Cancel at the name prompt, or after `previous` was deleted) it does nothing and shows nothing, and so it does before the first launch. A switch to the active workspace keeps `previous`, so it does not change where ⌃⌥⌘B goes. A workspace move (⌃⌥⌘⇧→, ⌃⌥⌘⇧←, `koko move-workspace`) makes the workspace it hid on the destination that display's `previous`, so ⌃⌥⌘B there brings it back, and leaves the source display's `previous` as it was; a `koko swap` hides no workspace and leaves `previous` alone on both (see [Displays](displays.md#moving-the-shown-workspace-to-the-next-display); `MoveWorkspaceTests."a move sets the destination's previous and leaves the source's previous and returning alone"`).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:22-38`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:51-52`, `SwitchTests` "switching to the previous workspace does what switching to it does, and a second press comes back", `FocusedDisplaySwitchTests` "⌃⌥⌘B on the AW2724HF toggles its previous workspace and leaves the MacBook alone", "switching to the previous workspace with none, or before the first launch, changes nothing", "switching to the previous workspace while the name prompt is open closes it and keeps the new workspace", "switching to the previous workspace during show all or build mode does what switching to it does", `HotkeyBindingTests` "⌃⌥⌘B switches to the previous workspace". Not pressed on the real Mac (Issue 07 Comments name the missing key press for ⌃⌥⌘C; no hand check of ⌃⌥⌘B is recorded either).

### Switching to the workspace that is already active

`corner case` · `tested`

Switching to the workspace the target display shows puts the desk back in order: only windows out of place move (a parked member is restored, a shown non-member is parked), nothing is focused, and `previous` does not change. With everything in place it does nothing at all. It still ends build mode and show all and closes the name prompt.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:24-26`, `SwitchTests` "switching to the active workspace with everything in place returns no effects", "switching to the active workspace with one member wrongly parked returns exactly one restore", `BuildModeTests` "a switch to the active workspace while building ends build mode too"

### Switching to the workspace another display shows

`core` · `tested` · `multi-display`

Every connected display shows a workspace of its own, and none is shown on two (see [Displays](displays.md#every-connected-display-shows-a-workspace)). Switching to the workspace another display shows (⌃⌥⌘ and its number, ⌃⌥⌘B when it is `previous`, its menu row or `koko://switch`) moves no window and changes no display's `shown` or `previous` (owner question 1): that display becomes the focused display, and its front window is focused, its most recently focused member when shown, else its shown member with the lowest window key; when it shows no window, koko is activated. During show all, build mode or the name prompt the switch still ends them (a new workspace stays), with show all's re-assert of every display first, then that focus. This replaces MVP 03 Issue 03's "koko takes the keyboard".

The CLI does not make this move. A hotkey has no display argument, so acting on the focused display and going where the workspace is shown is its nature; `koko switch <workspace> --display <display>` names a display, and a focus move elsewhere is not what it asked. So `koko switch` to a workspace another display shows is refused (exit 4) and sends no event, so no mode ends; its message names `koko move-workspace` and `koko swap`, which bring the workspace to the display named, and `koko focus-display <key>`, which makes the focus move above without the switch (explicit-cli Issue 03; see [koko switch](cli.md#koko-switch) and [koko focus-display](cli.md#koko-focus-display)). The refusal is in the command layer (`CommandResolver.resolveSwitch`), so the reducer, which the hotkeys, the menu and `koko://switch` go through, keeps the move.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:35-50`, `FocusedDisplaySwitchTests` "a switch to the workspace the other display shows only focuses that display's front window and moves the focus there", "with show all on, the same collision ends it with the re-assert of every display, then the focus there", `OtherDisplayWorkspaceTests` "switching to the empty workspace shown on the AW2724HF only activates koko and moves the focus there", "switching to the workspace shown on the AW2724HF ends the main display's mode as a switch to its own workspace does, then moves the focus there". Core-tested on arrangement A; not checked by hand yet (the owner's check after install: ⌃⌥⌘ plus the MacBook's workspace number, typing on the AW2724HF, moves the keyboard to the MacBook and moves no window). The CLI's refusal: `Sources/KokoCore/Command/CommandResolver.swift` (`resolveSwitch`), `CommandResolverTests` "a workspace the other display shows is refused, naming move-workspace, swap and focus-display", `EngineRequestTests` "a switch to a workspace the other display shows is refused and handles nothing", "a refused switch to a workspace the other display shows leaves show all on"; resolver- and Engine-tested on arrangement A, not checked by hand.

### Only a switch on the build display ends build mode and closes the name prompt

`core` · `tested` · `multi-display`

A switch on the build display, to another workspace or to the active one, sets the normal view: build mode ends and an open name prompt closes. A workspace just created with ⌃⌥⌘N stays, under its pre-filled name. A workspace move (⌃⌥⌘⇧→, ⌃⌥⌘⇧←, `koko move-workspace`) and a `koko swap` end them the same way when they change the workspace the build display shows (`MoveWorkspaceTests."moving 1 to the MacBook with the name prompt open there ends the prompt and build mode, the new workspace keeps its name and is hidden, and the AW gets its pick"`; see [Displays](displays.md#moving-the-shown-workspace-to-the-next-display)). A switch, `koko new`, move, swap or delete on another display leaves build mode and its name prompt as they were (owner decision 2 of `.scratch/modes-and-show-all/spec.md`). See [Build mode and templates](build-mode-and-templates.md#build-mode-ends-only-when-asked).

Multi-display: core-tested on fixture A, and on three displays for a move or swap beside the build display. Not hand-checked on two monitors.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift` (`switchDesk`, `endModes(changing:)`), `BuildModeTests` "a switch while building ends build mode", "while building on the AW2724HF only a switch there ends build mode and clears the build display", `NewWorkspaceTests` "switching from a workspace being built returns to the normal view", "a switch or leaving build mode closes the prompt and keeps the new workspace", `BuildModeOnAnotherDisplayTests` "an action on the AW2724HF leaves build mode on the MacBook and its name prompt as they were", `MoveWorkspaceTests` "a move or swap between the AW and a third display leaves build mode on the MacBook and its name prompt"

### Switching to a workspace that does not exist

`corner case` · `tested`

⌃⌥⌘ plus a digit no workspace has shows the HUD message "No workspace n" and changes nothing else. A `koko://switch?number=n` URL is handled as the same digit, so it shows the same message (no test sends that URL through to the message). A switch naming a workspace id that no longer exists (for example a stale menu row) does nothing and shows nothing. Before koko's first launch has finished, every switch is ignored, and the digit shows no message.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:4-9`, `:79-81`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:23`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:8-10`, `Sources/KokoSpaces/AppDelegate.swift:35`, `SendTests` "switching to a number no workspace has announces it and changes nothing", "switching to a number before the first launch announces nothing and changes nothing", "switching to a number does what switching to its workspace does", `SwitchTests` "a switch before the first launch or to an unknown workspace changes nothing", `EngineHotkeyTests` "a pressed hotkey becomes its event in the stream"

### HUD messages during switching

`core` · `untested` · `hand-checked` · `multi-display`

"No workspace n" and "Show all ended" (a hotkey or menu row that ended show all, see [How show all ends](#how-show-all-ends)) are the only HUD messages a switch or show all shows itself; a successful switch shows no message (the menu bar label changes, see [Menu bar and login](menu-bar-and-login.md)), though the next scan can report a zoned window that does not fit its zone (see [A window that does not fit its zone](zones-drag-and-snap.md#a-window-that-does-not-fit-its-zone)). The HUD is a small click-through panel in the top-right corner of the screen under the mouse pointer (AppKit's `NSScreen.main` if none matches). It stays 2.2 s, then fades over 0.35 s; a newer message replaces it at once.

Evidence: `Sources/KokoPlatform/HUD/LiveHUD.swift:11-13`, `:27-51`, `:68-74`, `Sources/KokoPlatform/Engine/EffectDispatcher.swift:154-158` (the message text is tested through `EngineHotkeyTests` "a pressed hotkey becomes its event in the stream"; the panel itself has no test). Hand check (2026-11-21, the MacBook main with the AW2724HF above, Issue 23 Notes, `.scratch/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md`): "No workspace 9" appeared on the AW2724HF with the pointer there, and on the MacBook with the pointer there. With the AW2724HF main it was not checked.

### Windows left alone stay as they are

`core` · `tested`

A window that is minimized, in native fullscreen, or whose app is hidden (⌘H) is neither parked nor restored by a switch, and keeps its membership. So a minimized window of workspace 1 stays in the Dock after a switch to 2, and a parked window whose app is hidden stays parked when you switch back to its workspace, until the app is unhidden (next behavior).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:130`, `SwitchTests` "a window left alone is neither parked nor restored by a switch and keeps its membership" (minimized, app hidden, fullscreen), `ActivatedTests` "activating a parked member of the active workspace, left alone while its app is hidden, changes nothing"

### A window back from being left alone takes the desk with it

`core` · `tested` · `hand-checked`

When a left-alone window comes back (restored from the Dock, its app unhidden, out of fullscreen):

- a shown member of a workspace no display shows switches the target display (focused, else main) to its workspace, as ⌘-Tab would, wherever the window is, and is focused; on the build display this also ends build mode and closes the name prompt. With several at once, the lowest window key wins and the switch parks the others (no test covers this case). It happens even while the mouse button is down.
- a parked member of a workspace some display shows is restored to its placement on that display (one last shown on the AW2724HF whose workspace the MacBook now shows comes back inside the MacBook's visible frame).
- a parked member of a workspace no display shows stays parked and nothing switches.
- a shown member of a workspace some display shows just stops being left alone; nothing moves, on the main display or the other one, and koko does not take the keyboard.

During show all none of this moves anything. Release gate item 9 (minimize on 1, switch to 2, restore from the Dock: koko switches to 1) checked the first case.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:207`, `:216`, `:237-252`, `LeftAloneComebackTests` (all four tests), `FocusedDisplaySwitchTests` "a comeback of a shown window of a hidden workspace shows its workspace on the focused display", `MembersOnEveryDisplayTests` "un-minimizing a shown member of the AW2724HF's workspace changes nothing", "un-hiding a parked member of the MacBook's workspace whose display is the AW2724HF restores it there", `ShowAllTests` "a window of another workspace back from being left alone during show all switches nothing", `EngineDispatchTests` "a window restored from the Dock takes the desk to its workspace even when the parks before it landed late"

### ⌘-Tab, the Dock or a click on a window that is shown

`core` · `tested`

When you activate an app (⌘-Tab, Dock, click) and its focused window is on screen, nothing moves. That window becomes its workspace's most recently focused member. This holds for a window of the other display too: it becomes the most recently focused member of the workspace shown there. An activation whose window koko does not track (an app with no window, an ignored window) changes nothing.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:21-34`, `ActivatedTests` "activated for a shown member only makes it its workspace's most recently focused member", "activated for a window koko does not track changes nothing but the focused window"

### ⌘-Tab to an app that also has a window here

`core` · `tested` · `hand-checked`

When the activated window is parked but the same app has a shown window in a workspace some display shows, koko focuses that shown window instead and switches nothing. It looks at the focused display's workspace first, then the other displays' in display order (main first); within one workspace it takes the window focused most recently, else the lowest window key. This holds in build mode too. Release gate item 6 (Chrome in workspaces 1 and 2, ⌘-Tab to Chrome on 2: it stays on 2) checked it.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:35-39`, `:66-77`, `ActivatedTests` "activating a parked window whose app has a shown member here focuses that one and moves nothing", `FocusedDisplaySwitchTests` "activating a parked window of an app with a shown member on each display focuses the focused display's one"

### ⌘-Tab to an app whose windows are all elsewhere: the desk follows

`core` · `tested` · `hand-checked`

When the activated window is parked and its app has no shown window on any display, koko switches the target display (focused, else main) to the workspace that owns the window, with every effect of a normal switch, and focuses that window. A workspace has no home display (ADR-0010): one last shown on another display comes back on the target display at mapped frames. When the owner is shown on some display (a parked member of the other display's workspace, parked only while left alone), nothing happens and koko does not take the keyboard. Release gate item 6 (close Chrome on 2, ⌘-Tab: koko switches to 1) checked it. In build mode the desk does not follow; see the next behavior.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:39-48`, `ActivatedTests` "activating a parked window whose app has no shown window here switches to its workspace, then focuses that window", `FocusedDisplaySwitchTests` "with focus on the MacBook, ⌘Tab to a parked window last shown on the AW2724HF shows its workspace on the MacBook", "with focus on the AW2724HF, ⌘Tab to a parked window last shown there shows its workspace there", `MembersOnEveryDisplayTests` "windows of a hidden workspace placed on the AW2724HF come back on the MacBook at mapped frames" (⌘Tab), "⌘Tab to a parked member of the AW2724HF's workspace left alone changes nothing"

koko reads the activated window in the scan that follows macOS's "app activated" notification: the app frontmost when that scan ends, with its focused window, whichever app's trigger asked for the scan last (see [Focus border](focus-border.md)). The platform's event order is why. On the real Mac (2026-11-22, arrangement A) an activation from one app to another, Finder to TextEdit, posts only "app activated" when TextEdit keeps its focused window, and Finder, losing the focus, then posts a focus change with no window 10 to 50 ms later, which asks for a scan of its own after TextEdit's. While the scan's activation named the app that asked last, it paired Finder with TextEdit's window, matched no window koko tracks and switched nothing: TextEdit came to the front with its window still parked. koko, in front after a switch to an empty workspace, posts nothing (koko does not watch itself), so the same ⌘-Tab worked from there, which made it look like a matter of the focused display (MVP 03 Issue 18).

Evidence: `Sources/KokoPlatform/Engine/Engine+Observing.swift:26-47`, `Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:59-65`, `EngineEveryDisplayTests` "⌘Tab to a parked window shows its workspace on the focused display whatever app was in front" (Finder clicked on the AW2724HF, Finder with no focused window, koko). Engine-tested on arrangement A with the triggers in the order the real Mac sent them; the hand check after install (arrangement A) is still open.

### In build mode, ⌘-Tab brings the window into the workspace

`core` · `tested`

While building, activating a parked window of a workspace no display shows moves it into the workspace being built, with a free placement at its last shown frame (mapped onto the main display when it was last shown on another one), and restores it there. It leaves its old workspace (and stops being its most recently focused member). No switch happens. See [Build mode and templates](build-mode-and-templates.md).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:43-45`, `:84-102`, `ActivatedTests` "in the building view, activating a parked window of another workspace brings it into the active one at its last shown frame", "a window brought into the building view is no longer its old workspace's most recently focused member"

### koko's own focus never starts another switch

`safety` · `tested`

The focus koko gives after a switch makes macOS report an activation. That window is shown, so the activation only records it as focused, and no switch loop can start. [`koko focus`](cli.md#koko-focus) names only shown windows, so the activation it causes takes the same path.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:30-34`, `EngineDispatchTests` "after a switch, the activation that koko's own focus causes starts no further switch"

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

Evidence: `Sources/KokoPlatform/Engine/EffectDispatcher.swift:154-170`, `EngineDispatchTests` "switches 1, 2, 1, 2 back to back end on workspace 2's desk, only each window's latest pending move runs, and the last focus is workspace 2's", "a newer focus in one app drops the pending focus of another app", "with one app hung, the effects for the other apps complete without waiting for it", `EngineEffectsTests` "a failed effect does not stop the rest of the batch"

### Show all

`core` · `tested` · `hand-checked`

Show all restores every parked window, of every workspace, to its last shown frame. A parked window that is left alone (its app hidden after it was parked, say) gets the same restore, which only sets its size and position; it does not unhide or un-minimize it (see Not covered). Windows that are not parked are not touched. No membership or placement changes, and the active workspace stays the one show all returns to. The menu bar label reads "All windows" while it lasts. Pressing ⌃⌥⌘0 again ends it (see [How show all ends](#how-show-all-ends)); `koko show-all` during show all changes nothing. Release gate item 10 (⌃⌥⌘0 after a relaunch: everything comes back) checked it.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift:9-26`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:150-152`, `ShowAllTests` "show all restores every parked window to its last shown frame, keeps every membership and parks nothing", "show all restores a parked window that is left alone too, and a second show all ends it", `StatusMenuModelTests` "during show all the label reads \"All windows\" and the active workspace keeps its checkmark"

### Show all while building

`corner case` · `tested`

Show all (⌃⌥⌘0, the menu's Show all) while building is refused: nothing changes, build mode and an open name prompt stay, and the HUD shows "Finish build mode first (⌃⌥⌘M)". `koko show-all` while building answers `refused` with "build mode is on; finish it first (⌃⌥⌘M)"; `koko show-all --off` changes nothing. Build mode ends only when asked (see [Build mode and templates](build-mode-and-templates.md#build-mode-ends-only-when-asked)).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift` (`showAll`), `Sources/KokoCore/Command/CommandResolver.swift` (`resolveShowAll`), `ShowAllTests` "show all while building is refused with a HUD, and the name prompt and the new workspace stay", `BuildModeOnAnotherDisplayTests` "show all while building is refused with a HUD and changes nothing", `CommandResolverTests` "show-all while building is refused, and show-all --off changes nothing"

### What works differently during show all

`core` · `tested`

While show all lasts:

- dragging a window shows no zones and changes no placement (see [Zones, drag and snap](zones-drag-and-snap.md));
- a window that opens joins the active workspace with a free placement where it opened;
- ⌃⌥⌘⇧digit sends the window that has the keyboard, of any workspace, not the shown workspace's most recently focused member, and ends show all; with the keyboard on a window koko does not track it changes nothing and the HUD shows "No koko window has the keyboard" (see [Send and hotkeys](send-and-hotkeys.md#sending-during-show-all));
- a left-alone window coming back switches nothing;
- deleting a hidden workspace keeps show all; its windows on the delete's display stay where they are, and those on another display are restored onto the delete's display at once (see [Workspaces](workspaces.md#delete--deletes-any-workspace-after-a-confirmation));
- the focus border is not drawn (see [Focus border](focus-border.md));
- ⌘-Tab, the Dock or a click never switches: no window is parked, so every activation takes the "shown" rule above. The window it names becomes the focused window and its display the focused display, so the send hotkey then sends it.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift` (`sendKeyboardWindowDuringShowAll`), `Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:79-80`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:30-34`, `Sources/KokoCore/Drag/FocusBorderModel.swift:15`, `FocusBorderModelTests` "build mode and show all have no border", `ShowAllTests` "during show all a mouse-down over a window of any workspace arms nothing", "a window opened during show all joins the active workspace, which show all returns to", "sending the window with the keyboard during show all moves it, ends show all and parks it then", "during show all a click on a hidden workspace's window makes the send hotkey send it, not the shown workspace's front window", `DeleteTests` "deleting another workspace during show all keeps show all and moves nothing", "with the focus on the AW2724HF, deleting a hidden workspace last shown on both displays brings its windows onto the AW2724HF" (show all row), `SendTests` "on fixture A, a click during show all on a hidden workspace's window makes the send hotkey send it, not the MacBook's front window", `MembersOnEveryDisplayTests` "a hidden workspace deleted during show all while its windows are on the AW2724HF brings them to the MacBook at once" (that last item follows from invariant 5, "no window is parked in show all", which every core test checks)

### How show all ends

`core` · `tested`

Show all has an explicit off: ⌃⌥⌘0 again, the menu's Show All Windows row again, or `koko show-all --off` (see [CLI](cli.md#koko-show-all)). Either one parks the other workspaces' windows again on every display, according to the workspace each display shows, and gives the keyboard to the front window of the focused display (its most recently focused member, else its shown member with the lowest window key, else koko itself), never to a window it just parked. Members already on screen stay where they are. The HUD shows nothing for it.

Hotkeys and menu rows still end show all as a by-product, with the same re-assert of every display, and the HUD then says "Show all ended" (after any line of the action's own, which it replaces on screen):

- you switch to any workspace (⌃⌥⌘ and a digit, ⌃⌥⌘B, a menu row, `koko://switch`). Switching to the active one parks the other workspaces' windows and focuses nothing; switching to another one also focuses as usual.
- you enter build mode (⌃⌥⌘M or the menu); ⌃⌥⌘N also enters build mode and parks everything (show all cannot start while building, see [Show all while building](#show-all-while-building));
- you delete a workspace a display shows from the menu, the active one or the one another display shows, which switches that display (see [Workspaces](workspaces.md#left-alone-windows-and-a-delete-during-show-all));
- you move the shown workspace to another display (⌃⌥⌘⇧→, ⌃⌥⌘⇧←), which parks the hidden workspaces' windows (`MoveWorkspaceTests."from show all a move ends it and parks the hidden workspaces' windows"`; see [Displays](displays.md#moving-the-shown-workspace-to-the-next-display));
- you send the window that has the keyboard (⌃⌥⌘⇧ and a digit), which parks it when no display shows the workspace it went to, and gives the keyboard to the focused display's front window, else koko (see [Send and hotkeys](send-and-hotkeys.md#sending-during-show-all)). A send that sends nothing (the keyboard on a window koko does not track, a digit with no workspace, the window's own workspace) keeps show all.

The CLI never ends show all as a by-product: during show all it refuses every command that would move windows (`switch`, `move-workspace`, `swap`, `new`, `delete`, `send`, `zone`, and `template`, `variant` and an active `variant-delete` on a shown workspace) with "show all is on; run koko show-all --off first" (see [CLI](cli.md#show-all-refuses-the-commands-that-would-move-windows)).

Show all also ends, with no HUD, when the display configuration changes (see [Displays](displays.md)), and when koko relaunches: it resumes the active workspace in the normal view.

Leaving build mode while not building does not end it (untested). Quitting during show all leaves every window on screen (see [Persistence and recovery](persistence-and-recovery.md)).

Multi-display: the toggle, `--off` and every hotkey end re-assert every display; the core tests use fixture A (the MacBook and the AW2724HF). Not hand-checked on two monitors.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift` (`endShowAll`), `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift` (`announcesShowAllEnded`), `Sources/KokoCore/Command/CommandResolver.swift` (`showAllRefusal`), `ShowAllTests` "show all again ends it, parks the other workspaces' windows and focuses the front window, not one it just parked", `FocusedDisplaySwitchTests` "with the AW2724HF focused, show all again parks the hidden windows and focuses its front window", `EngineMenuTests` "choosing Show All Windows during show all ends it, as ⌃⌥⌘0 does, and parks the hidden windows again", "a switch hotkey during show all ends it and says so in the HUD", "new workspace during show all ends it and says so in the HUD", `CommandResolverTests` "a command that would move windows resolves in the normal view and is refused during show all", `EngineRequestTests` "a command that would move windows during show all is refused, names the way out and sends no event", "koko show-all restores every parked window, a second show-all changes nothing, and --off ends it once", `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:24`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:20-30`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:58-60`, `Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:71-78`, `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:126`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:35`, `ShowAllTests` "a switch after show all parks again according to the target", "entering build mode ends show all and parks the other workspaces' windows", "a relaunch from show all resumes the active workspace in the normal view", "quitting during show all keeps every window on screen", "sending the window with the keyboard during show all moves it, ends show all and parks it then", `DisplayChangeTests` "a display change during show all ends it and parks the other workspaces' windows again", `MembersOnEveryDisplayTests` "ending show all on the MacBook parks the AW2724HF's hidden windows at the AW2724HF's corner" (a switch, build mode, ⌃⌥⌘N), "a hidden workspace deleted during show all while its windows are on the AW2724HF brings them to the MacBook at once"

## Not covered

- A HUD or overlay naming the workspace you switched to. Only the menu bar label changes. (Out of MVP 02 scope: the only switching message is "No workspace n".)
- A history beyond one step, or a menu item for going back. ⌃⌥⌘B toggles between two workspaces only. (Why: Issue 06 asks for one step, like `cd -`.)
- ⌘-Tab to a window that a switch parks within the same scan. The activation koko reads after that scan names a window an event handled since the activation was asked for parked, and that nothing un-parked since, so it reaches no rule (daily-workflow-gaps Issue 22): the switch wins, and a second ⌘-Tab takes the desk to that window's workspace. Before, the activation took the desk back to the workspace the switch had hidden. Because koko keeps the stamp of the earliest activation still pending, a real ⌘-Tab to a window a switch just parked is also dropped while an older activation's scan has not run yet; a second ⌘-Tab takes the desk there. (`Sources/KokoPlatform/Engine/Engine.swift:359-367`, `EngineEveryDisplayTests` "after a display change to below, the activation asked for before a switch of the AW2724HF does not take the switch back", "an activation of a window a switch parked and a switch back restored shows its workspace after the unplug parks it".)
- A focus change from one app acting on another app's window. The post-scan activation names the app frontmost when the scan ends, even when that app sent no trigger. A scan asked for after a switch was handled (koko's own focus makes the new app post a focus change) can still end before macOS reports that app in front; when the app that had the keyboard keeps a focused window the switch parked, its activation switches the focused display back to that workspace. Only a scan asked for before the switch is caught (see the previous item). Not seen on the real Mac; visible and recoverable with a switch. If the owner's check of Issue 22 still loses the first switch after a display change, this is the next order to look at. (Known limitation; `Sources/KokoPlatform/Engine/Engine+Observing.swift:39-45`.)
- Show all bringing back minimized, hidden or fullscreen windows. Show all only sets the size and position of parked windows; it never un-minimizes, unhides or leaves fullscreen. (`Sources/KokoPlatform/Accessibility/AccessibilityPlan.swift:20-54`; restore is size and position only.)
- A message when a move fails during a switch. A failed restore, park or focus is only logged; a window left at its park point is reported as described in [Parking and rescue](parking-and-rescue.md). (`Sources/KokoPlatform/Engine/EffectDispatcher.swift:203-219`.)

## Multiple displays

- **Which display switches.** The focused display, else the main one (see above). Core- and Engine-tested on arrangements A and B; not checked by hand yet. Lid closed: core-tested only. A click on the other display's bare desktop with another app's window focused on the MacBook: Engine-tested on arrangement A; the check after install (T3 Code focused on the MacBook, a click on the AW2724HF's bare desktop, then ⌃⌥⌘ and a hidden number switches the AW2724HF only, 4 runs out of 4; `scripts/smoke.sh displays` in A and B) is still open.
- **A ruled window's switch.** A switch rule's new window switches its workspace's preferred display when connected, else the focused display, or moves to the display that shows its workspace; a rule without `switch` only moves it there, or parks it with a hidden workspace, and switches nothing. Core-tested on fixtures A and B and on `lidClosed` (`AppRulesTests`; a rule without `switch` on A only), Engine-tested on A; the hand check on A is still open; arrangement B, the lid closed and a preferred display coming back not hand-checked; three displays not tested.
- **The other display's workspace.** Each other display shows a workspace of its own, whose members are its windows; switching to it by hotkey, menu or URL moves the focus there and moves no window, and `koko switch` refuses it (see above). Core-tested on the owner's arrangement A; not checked by hand.
- **Windows on other displays.** A switch on one display re-asserts every display: it restores and parks only that display's windows (`FocusedDisplaySwitchTests` on arrangement A for the AW2724HF), and the other display's windows, members of the workspace shown there, get no effect and stay where they are. ADR-0010 replaces ADR-0007's one desk across displays. See [Displays](displays.md). Core-tested on arrangement A (`MembersOnEveryDisplayTests."a switch on the MacBook restores and parks only MacBook windows"`), Engine-tested on A and B (`EngineEveryDisplayTests`). The owner's check after install (a window opened on the AW2724HF stays visible after a switch on the MacBook, and `command koko state` lists it in the AW2724HF's workspace) is still open. Hand-checked on 2026-11-21, before those windows were members, with the MacBook main and the AW2724HF above: a tracked window moved onto the AW2724HF by Accessibility left its workspace and stayed visible there across switches; moved back onto the main display, it joined the active workspace.
- **Where restored windows go.** Zone placements are computed inside the switching display's visible frame, whatever display the zone names. A free placement or last shown frame centred on another display is mapped proportionally into the switching display's visible frame, and centred there when its centre would land off it. Invariant 6 itself only requires a known display. `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:211-249`. Core-tested on arrangement A (`MembersOnEveryDisplayTests`); the random-sequence tests mix display setups: `RandomSequenceTests` (switches, show all, activations; one to three displays) and `EngineRandomSequenceTests` (menu switches, activations; one or two displays). They check the invariants and the Engine's own consistency checks, not where each window ends up.
- **Where parked windows go.** A corner of the window's own display that no other display reaches, so a neighbour shows them only when every corner is reached. See [Parking and rescue](parking-and-rescue.md). `FocusedDisplaySwitchTests` checks a switch on the AW2724HF parks its windows at the AW2724HF's corner; `scripts/smoke.sh parking` checks it on the real Mac in six arrangements. ⌘-Tab with two displays is not recorded; focusing a window on another display was checked on 2026-11-21 (see [Displays](displays.md)).
- **koko's activation after a switch to an empty workspace.** koko shows no window, so no window on any display takes the keyboard. The tests use one display. Hand-checked on 2026-11-21 with the MacBook main and the AW2724HF above: with koko active on an empty workspace, its main menu was in the main display's menu bar.
- **Back to the previous workspace.** Per display: core-tested on arrangement A (`FocusedDisplaySwitchTests`); the random-sequence tests send ⌃⌥⌘B under one to three displays. Not hand-checked.
- **HUD.** "No workspace n" appears on the screen under the mouse pointer, which can be a secondary display. `Sources/KokoPlatform/HUD/LiveHUD.swift:68-74`. No test covers the HUD panel. Hand-checked on 2026-11-21 with the MacBook main and the AW2724HF above: it appeared on whichever display held the pointer.
- **Show all and display changes.** A display configuration change during show all ends it. `DisplayChangeTests` "a display change during show all ends it and parks the other workspaces' windows again" starts with two displays (laptop and an external one beside it) and changes to the external one alone. No hand check with multiple displays recorded for show all.
- **⌘-Tab to a window on another display.** A shown window there becomes its workspace's most recently focused member and its display the focused display, and nothing moves; a parked member of that display's workspace (left alone) changes nothing and koko does not take the keyboard. ⌘-Tab to a parked window of a hidden workspace shows it on the focused display, whichever app was in front before (see above). Core-tested on arrangement A (`MembersOnEveryDisplayTests`, `FocusedDisplaySwitchTests`), Engine-tested there with the real Mac's trigger order (`EngineEveryDisplayTests`). The owner's check after install (⌘-Tab to a parked window of a hidden workspace shows it on the focused display, in A) is still open.
- **Clicking a parked window that shows on a secondary display.** A parked window that spills onto another display (when no parking corner is clear) is still tracked and parked, so when macOS reports the click as a focus change or app activation, koko handles it as an activation of a parked window: koko focuses a shown window of the same app on some display, or switches the focused display to the window's workspace (in build mode it brings the window in). `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:37-55`. `FocusedDisplaySwitchTests` activates parked windows with two displays. No hand check with multiple displays recorded; release gate item 5 only dragged such a window.

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| "No workspace n" | HUD text for a digit with no workspace | `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:80` |
| 2.2 s, then 0.35 s fade | How long a HUD message stays and fades | `Sources/KokoPlatform/HUD/LiveHUD.swift:11-12` |
| 14 pt | HUD margin from the screen's top-right corner | `Sources/KokoPlatform/HUD/LiveHUD.swift:13` |
| "All windows" | Menu bar label during show all | `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:106` |
| Lowest window key | Fallback focus after a switch, and among an app's shown windows on ⌘-Tab | `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:69`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:76` |

## Divergences

None found.

## Open points

- Show all on a minimized window: the window is restored only by size and position, yet koko records it as shown. Whether macOS moves the minimized window, and what the user then sees, is not settled by the code or any recorded hand check.
- A switch by hotkey while you hold a window parks that window like any other: the switch has no mouse-button check, unlike re-parks. What the user sees mid-drag is not recorded. The only related test (`ZoneOverlayModelTests` "no zones show once show all starts or a switch parks the grabbed window mid-drag") uses ⌃⌥⌘N and checks only the zone overlay. See [Zones, drag and snap](zones-drag-and-snap.md).
