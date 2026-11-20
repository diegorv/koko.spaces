# Sending windows and the global hotkeys

koko is driven from the keyboard through a fixed set of system-wide hotkeys: ⌃⌥⌘ and a digit switches workspaces, ⌃⌥⌘⇧ and a digit sends the front window to another workspace, and three more keys create a workspace, toggle build mode and show all. This file covers the bindings table, how the hotkeys come and go, and what sending does. What a switch, a new workspace, build mode and show all then do is described in their own files.

## Behaviors

### The bindings table

`core` · `tested` · `hand-checked`

The hotkeys are fixed:

| Keys | What it does | Described in |
| --- | --- | --- |
| ⌃⌥⌘1 … ⌃⌥⌘9 | Switch to the workspace with that number | [Switching](switching-and-show-all.md) |
| ⌃⌥⌘⇧1 … ⌃⌥⌘⇧9 | Send the front window to the workspace with that number | this file |
| ⌃⌥⌘N | Create a new workspace (name prompt, then build mode) | [Workspaces](workspaces.md) |
| ⌃⌥⌘M | Enter build mode, or leave it while building | [Build mode](build-mode-and-templates.md) |
| ⌃⌥⌘0 | Show all | [Switching](switching-and-show-all.md) |
| Esc (no modifier) | Leave build mode; registered only while building and no name prompt is open | below, and [Build mode](build-mode-and-templates.md) |

Return is never registered. No two bindings share a key combination. The release gate exercised ⌃⌥⌘N, ⌃⌥⌘M and Esc (item 3), ⌃⌥⌘ digits (item 4), ⌃⌥⌘⇧2 (item 7) and ⌃⌥⌘0 (item 10), and the ledger records it as passed.

Evidence: `Sources/KokoCore/Hotkeys/HotkeyBinding.swift:15-35`, `HotkeyBindingTests.every binding maps its key combination to the expected event`, `HotkeyBindingTests.no two bindings share a key combination`, `HotkeyBindingTests.while building only Esc is bound, to leave build mode, and Return is not`, `EngineHotkeyTests.Esc is registered while building, pressing it leaves build mode, and Return is never registered`, `.scratch/mvp-01-one-display/spec.md:399-406`, `.scratch/mvp-01-one-display/ledger.md:131`

### Hotkeys work from any app and the key never reaches it

`core` · `hand-checked`

The hotkeys are system-wide: they fire whatever app is in front. koko takes the key press, so the focused app never sees it. A press is queued for the Engine behind every event sent before it. The unit tests use a fake registry, so swallowing the key is checked only by hand: the platform check (⌃⌥⌘1 and bare Esc did not reach the focused app) and release-gate item 4 ("the digit never reaches the focused app").

Evidence: `Sources/KokoPlatform/Hotkeys/CarbonHotkeyRegistry.swift:53-63`, `Sources/KokoPlatform/Hotkeys/CarbonHotkeyRegistry.swift:97-101`, `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:88-93`, `Sources/KokoPlatform/Engine/Engine.swift:164-166`, `EngineHotkeyTests.a pressed hotkey becomes its event in the stream`, `.scratch/mvp-01-one-display/issues/07-platform-check-on-this-mac.md:38`, `.scratch/mvp-01-one-display/spec.md:400`

### Hotkeys exist only while koko holds the Accessibility permission

`core` · `tested`

Every binding registers when the permission is granted and unregisters when it is revoked; a new grant registers them again. While koko is untrusted the keys belong to whatever app is in front. If the permission is revoked while building, Esc is unregistered too and comes back with the next grant if build mode is still on. See [Permissions](permissions-and-setup.md).

Evidence: `Sources/KokoPlatform/Engine/Engine+Trust.swift:18-31`, `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:42-72`, `EngineHotkeyTests.the hotkeys register on the grant edge and unregister on revocation`, `EngineHotkeyTests.a revocation while building unregisters Esc and the next grant registers it again`

### A hotkey pressed while koko is still launching does nothing

`corner case` · `tested`

The hotkeys register on the grant, which can come before koko has read its runtime state and scanned the windows. Until that first launch is done, every hotkey press is dropped: no switch, no send, and no "No workspace n" for a workspace that does exist.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:8-10`, `SendTests.switching to a number before the first launch announces nothing and changes nothing`

### Switching by number

`core` · `tested`

⌃⌥⌘ and a digit does exactly what choosing that workspace in the menu does (see [Switching](switching-and-show-all.md)). With no workspace behind the digit, the HUD shows "No workspace n" and nothing changes. The digit of the active workspace re-asserts the desk, and that also ends build mode, show all and an open name prompt (see [Switching](switching-and-show-all.md)). A workspace without a number (a tenth one) has no hotkey and is reached from the menu. The bar's workspace pills reach the same numbered switch through a URL (see [Bar bridge](bar-bridge.md)).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:4-9`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:22-29`, `SendTests.switching to a number no workspace has announces it and changes nothing`, `SendTests.switching to a number does what switching to its workspace does`, `BuildModeTests.a switch to the active workspace while building ends build mode too`, `EngineHotkeyTests.a pressed hotkey becomes its event in the stream`

### Sending the front window

`core` · `tested` · `hand-checked`

When you press ⌃⌥⌘⇧ and a digit, the front window leaves the active workspace and joins the workspace with that number:

- It disappears from here (it is parked) and waits in the target at the frame it had, as a free placement. A window that was snapped to a zone here does not snap into the target's zones.
- Its placements in the workspace it left are dropped, for every display configuration.
- It becomes the target's most recently focused member, so switching there focuses it.
- The desk stays on the active workspace.

Membership is per window: another window of the same app stays where it is. Release-gate item 7 checked this by hand ("⌃⌥⌘⇧2 on a terminal: it disappears. On 2, it is at the same frame").

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:36-47`, `SendTests.sending moves the front window to the workspace at its frame, parks it and focuses the next most recently focused member`, `SendTests.two windows of one app sent to different workspaces stay apart and each comes back at its own frame`, `SwitchTests.after two windows are sent to a workspace, a switch to it focuses the last one sent`

### Which window counts as the front window

`core` · `tested`

The front window is the active workspace's most recently focused member, not whatever macOS has in front. koko updates it when a member window gets focus (⌘Tab, a click, the Dock), when a switch focuses a member, and when a send moves focus on. Focusing a window koko does not manage (a dialog, a panel, koko's own name prompt, or a window on another display) leaves it unchanged, so ⌃⌥⌘⇧n then sends the managed window you focused before. The most recently focused member is saved with the workspace and survives a relaunch.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:24-30`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:20-33`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:52-60`, `Sources/KokoCore/Workspace/Workspace.swift:11`, `ActivatedTests.activated for a shown member only makes it its workspace's most recently focused member`, `ActivatedTests.activated for a window koko does not track changes nothing but the focused window`, `SendTests.two windows of one app sent to different workspaces stay apart and each comes back at its own frame`, `SendTests.after a relaunch, which forgets the focus order, sending focuses the shown member with the lowest key`, `RuntimeStateCodecTests.a state with two workspaces, both placement kinds, two configurations and a parked window round-trips`

### Where focus goes after a send

`core` · `tested`

After the window is parked, koko focuses the member of the active workspace that had focus most recently before it, among the members that are on screen and not left alone. Pressing ⌃⌥⌘⇧n again then sends that one, so repeated presses send windows one after another. When none of the shown members has had focus since koko started, koko focuses the shown member with the lowest window key instead. The focus order is not saved, so this is what happens after a relaunch. With no other shown member, koko focuses nothing (untested), and the next ⌃⌥⌘⇧n does nothing until a member of this workspace gets focus.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:48`, `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:56-73`, `Sources/KokoCore/Workspace/WorkspaceState.swift:21-24`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:31`, `SendTests.sending moves the front window to the workspace at its frame, parks it and focuses the next most recently focused member`, `SendTests.after a relaunch, which forgets the focus order, sending focuses the shown member with the lowest key`, `SwitchTests.after two windows are sent to a workspace, a switch to it focuses the last one sent`

### Sending to a workspace that does not exist, or to the active one

`corner case` · `tested`

With a front window, a digit no workspace has shows "No workspace n" and changes nothing. The digit of the active workspace changes nothing and shows nothing. A workspace without a number cannot be a target.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:31-34`, `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:76-78`, `SendTests.sending to a number no workspace has announces it and changes nothing`, `SendTests.sending to the active workspace changes nothing`

### No front window, or a front window that is left alone

`corner case` · `tested`

A send does nothing, silently, when the active workspace has no most recently focused member, or that member's window is minimized, in native fullscreen or its app hidden (left alone), or is not on screen. The workspace has no most recently focused member right after its front window closed or moved to another display, until another member gets focus; a send then does nothing even though other members are on screen. This check comes before the target check, so in these cases a digit with no workspace behind it shows no "No workspace n" either. Only the "no most recently focused member" case is tested; the left-alone case and the missing announcement are read from the code.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:24-33`, `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:27-39`, `SendTests.with no tracked front window sending changes nothing`

### Sending during show all

`corner case` · `tested`

During show all the membership moves at once, but the window stays on screen and koko focuses nothing. When show all ends with a switch, it is parked unless the switch goes to the workspace it was sent to; the test ends show all with a switch to the workspace you were on, which parks it. See [Show all](switching-and-show-all.md).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:45`, `ShowAllTests.sending the front window during show all moves its membership and parks it only when show all ends`

### Sending in build mode and with the name prompt open

`corner case` · `untested`

Build mode does not change sending: the front window is parked and leaves the workspace being built, as in the normal view. Right after ⌃⌥⌘N the new workspace is active and has no members, so a send does nothing until a member of it has had focus. The send and switch hotkeys stay registered while the name prompt is open; only Esc is held back so the prompt gets it. What a switch does to the prompt is in [Workspaces](workspaces.md).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:23-49`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:38-52`, `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:53-61`

### Esc while building

`core` · `tested`

Esc is registered as a system-wide hotkey only while build mode is on and no name prompt (new workspace or rename) is open, so it leaves build mode whatever app is focused, and the prompt gets Esc itself while it is open. The flip side: while building, Esc never reaches the app in front, so it cannot close that app's dialog or cancel anything there. It is registered again once the prompt closes, and also after the workspace being renamed is deleted. See [Build mode](build-mode-and-templates.md).

Evidence: `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:53-61`, `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:76-84`, `EngineHotkeyTests.Esc is registered while building, pressing it leaves build mode, and Return is never registered`, `EngineHotkeyTests.Esc is not registered while the name prompt is open and is registered once the name is confirmed`, `EngineHotkeyTests.Esc is not registered while a rename prompt is open in build mode and is registered once it closes`, `EngineHotkeyTests.Esc is registered in build mode again after the workspace being renamed is deleted`

### A hotkey another app already holds

`corner case` · `tested`

When a binding cannot be registered (for example because another app holds that key combination), the other hotkeys still register, and the menu shows a disabled row naming the key, such as "⌃⌥⌘⇧3 is unavailable". The failure is also logged with its status code. The row disappears when the hotkeys stop on revocation. koko tries again only on the next grant; it does not notice when the other app lets the key go.

Evidence: `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:42-51`, `Sources/KokoPlatform/Hotkeys/CarbonHotkeyRegistry.swift:56-60`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:144-146`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:181`, `EngineHotkeyTests.a hotkey that fails to register is listed as unavailable until the service stops`, `StatusMenuModelTests.a hotkey that failed to register shows as a disabled row naming its key combination`

### Esc that cannot be registered

`corner case` · `untested`

If Esc fails to register on the way into build mode, nothing tells you: it gets no menu row (the menu lists only the table's bindings that failed at the grant). Done and ⌃⌥⌘M still leave build mode.

Evidence: `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:76-80`

## Not covered

- Changing the hotkeys. The bindings are fixed in the code; there is no setting or defaults key for them. (Why: the glossary's bindings table is "fixed in MVP 01"; configurable hotkeys are left to a later MVP.)
- Sending a window from the menu or by URL, to a workspace without a number (the tenth and later), or to a new workspace. There is only the ⌃⌥⌘⇧ digit; the `koko://switch` URL only switches. (Why: not built.)
- Send and follow: a send keeps you on the current workspace; there is no hotkey that sends the window and switches with it. (Why: not built.)
- Sending a window that is not managed, minimized, fullscreen or hidden. Nothing happens, with no message. (Why: only managed windows can be members; see [Eligibility](eligibility-and-first-launch.md).)
- Naming the app that holds a refused hotkey. The menu row names only the key combination. (Why: not built; `RegisterEventHotKey` reports only a status.)
- Picking up a refused hotkey once the other app frees it. That needs a revoke and re-grant, or a relaunch. (Why: not built.)
- Hotkeys to put a window in a zone or to cycle the windows of a zone. (Why: not built. The UX decisions drop Plonk's ⌃⌥ and ⌃⌥⇧ zone hotkeys, and leave a cycling hotkey for later; `docs/decisions/ux-decisions.md:12`, `:30`.)

## Multiple displays

- The hotkeys themselves are system-wide and do not depend on displays. No test uses more than one display for registration. No hand check with multiple displays recorded.
- Front window: only windows on the main display are tracked, so a window on another display can never be the front window. Focusing one leaves the previous main-display member as the front window, and ⌃⌥⌘⇧n sends that one. If you move the front window itself to another display (by dragging it there or otherwise), koko stops tracking it and the workspace has no front window, so ⌃⌥⌘⇧n does nothing until another main-display member gets focus. After a send, focus moves only to a main-display member. No test uses more than one display for this. No hand check with multiple displays recorded.
- The sent window is parked at the main display's parking corner (bottom-right), so a display to the right of or below the main one can show it (see [Parking](parking-and-rescue.md)). Its free placement in the target names the main display. No test uses more than one display for sending; the core random-sequence test sends under one-, two- and three-display setups but checks only the invariants. No hand check with multiple displays recorded.
- The target gets a placement only for the current display configuration, while the window loses its placements in the source for every configuration. What the target then does with it under another display configuration is in [Displays](displays.md). No test uses more than one display configuration for sending. No hand check with multiple displays recorded.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:37-47`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:21-28`, `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:27-39`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:59-60`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:169-171`, `Sources/KokoCore/Parking/ParkingGeometry.swift:18-20`, `Tests/KokoCoreTests/Support/RandomEvents.swift:79-102`, `Tests/KokoCoreTests/Support/RandomEvents.swift:145-170`

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| ⌃⌥⌘ (control, option, command) | Modifiers of every table hotkey; ⇧ added for sends | `Sources/KokoCore/Hotkeys/HotkeyBinding.swift:16-23` |
| Digits 1 to 9 | Workspace numbers reachable by hotkey | `Sources/KokoCore/Hotkeys/HotkeyBinding.swift:17` |
| "No workspace n" | HUD text for a digit with no workspace | `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:76-78` |
| "⌃⌥⌘⇧3 is unavailable" (key name + " is unavailable") | Menu row for a refused hotkey | `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:144-146` |
| Key codes 0x12 to 0x1D (the digits, not in order), 0x2D (N), 0x2E (M), 0x35 (Esc) | Carbon key codes for the bound keys (US-layout key positions) | `Sources/KokoPlatform/Hotkeys/Hotkey.swift:31-34` |
| 'KOKO' (0x4B4F4B4F) | Signature on every registered hotkey; presses with another signature are passed on | `Sources/KokoPlatform/Hotkeys/CarbonHotkeyRegistry.swift:14` |

## Divergences

- None found. Issue 13's summary says the refused-hotkey row names "the conflict"; its notes, and the code, name the key combination.

## Open points

- After a send with no other shown member, koko issues no focus. Which window macOS then gives keyboard focus (possibly the parked window, still focused but off-screen) is not settled by the code and no hand check is recorded.
- The key codes are fixed positions (`kVK_ANSI_…`). On a non-US keyboard layout, the physical key behind "N", "M" or a digit may differ from the printed one; the code does not translate, and no check on another layout is recorded.
- The Debug submenu's hotkey probe registers ⌃⌥⌘1 through the same registry while the hotkey service already holds it. Whether the probe then fails on the real Mac is not settled by the code; the platform check ran before the service existed. See [Menu bar](menu-bar-and-login.md).
