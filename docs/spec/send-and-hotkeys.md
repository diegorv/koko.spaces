# Sending windows and the global hotkeys

koko is driven from the keyboard through system-wide hotkeys. By default ⌃⌥⌘ and a digit switches workspaces, ⌃⌥⌘⇧ and a digit sends the front window to another workspace, ⌃⌥⌘ and F1 to F9 put the front window in a zone, and five more keys create a workspace, toggle build mode, show all, go back to the previous workspace and cycle the windows stacked in a zone. The hotkeys are read from `settings.json` and can be recorded in the Settings window. This file covers the bindings table, where it comes from and how it changes, how the hotkeys come and go, what sending does, what putting a window in a zone does, and what cycling a zone does. What a switch, a new workspace, build mode and show all then do is described in their own files.

## Behaviors

### The bindings table

`core` · `tested` · `hand-checked`

The default hotkeys:

| Keys | What it does | Described in |
| --- | --- | --- |
| ⌃⌥⌘1 … ⌃⌥⌘9 | Switch the focused display to the workspace with that number | [Switching](switching-and-show-all.md) |
| ⌃⌥⌘⇧1 … ⌃⌥⌘⇧9 | Send the front window to the workspace with that number | this file |
| ⌃⌥⌘F1 … ⌃⌥⌘F9 | Put the front window in the zone with that number | this file, and [Zones](zones-drag-and-snap.md) |
| ⌃⌥⌘N | Create a new workspace (name prompt, then build mode) | [Workspaces](workspaces.md) |
| ⌃⌥⌘M | Enter build mode, or leave it while building | [Build mode](build-mode-and-templates.md) |
| ⌃⌥⌘0 | Show all | [Switching](switching-and-show-all.md) |
| ⌃⌥⌘B | Switch the focused display back to its previous workspace; again to come back | [Switching](switching-and-show-all.md) |
| ⌃⌥⌘C | Bring forward the next window stacked in the front window's zone | this file |
| Esc (no modifier) | Leave build mode; registered only while building and no name prompt is open | below, and [Build mode](build-mode-and-templates.md) |

Every row but Esc comes from the hotkey settings (next behaviors), so the keys can differ; the digits 1 to 9 of the switch and send families, and F1 to F9 of the zone family, cannot. Return is never registered. No two bindings share a key combination: a set where two would is not used (next behavior). The release gate exercised ⌃⌥⌘N, ⌃⌥⌘M and Esc (item 3), ⌃⌥⌘ digits (item 4), ⌃⌥⌘⇧2 (item 7) and ⌃⌥⌘0 (item 10), and the ledger records it as passed. ⌃⌥⌘B and ⌃⌥⌘C have not been pressed on the real Mac (Issue 07 Comments).

Evidence: `Sources/KokoCore/Hotkeys/HotkeySettings.swift:38-83`, `Sources/KokoCore/Hotkeys/HotkeyBinding.swift:11-14`, `HotkeySettingsTests."the default bindings are today's table"`, `HotkeyBindingTests."⌃⌥⌘0 shows all"`, `HotkeyBindingTests."⌃⌥⌘B switches to the previous workspace"`, `HotkeyBindingTests."⌃⌥⌘C cycles the windows stacked in the front window's zone"`, `HotkeyBindingTests."⌃⌥⌘M toggles build mode"`, `HotkeyBindingTests."⌃⌥⌘F1 … ⌃⌥⌘F9 put the front window in zones 1 to 9"`, `HotkeyBindingTests."the bindings are named as the user presses them"`, `HotkeyBindingTests."no two bindings share a key combination"`, `HotkeyBindingTests."while building only Esc is bound, to leave build mode, and Return is not"`, `EngineHotkeyTests."Esc is registered while building, pressing it leaves build mode, and Return is never registered"`, `.scratch/mvp-01-one-display/spec.md:399-406`, `.scratch/mvp-01-one-display/ledger.md:131`

### The hotkeys come from settings.json

`core` · `tested`

At launch koko reads the hotkeys from the `hotkeys` entry of `settings.json` (see [Persistence](persistence-and-recovery.md)): a modifier set for the switch family and one for the send family, each pressed with the digits 1 to 9, one for the zone family (`zoneModifiers`, by default ⌃⌥⌘), pressed with F1 to F9, and a whole key combination for each of new workspace, build mode, show all, back and cycle. Modifiers are written as the names `control`, `option`, `command` and `shift`; a key is one character, and a letter written in lowercase is read as its key. A missing entry, or a missing field in it, takes its default. Only the keys that print one character on a US layout can be bound: the letters, the digits and the punctuation keys `` -=[];',./\` ``. F1 to F9 are bound only by the zone family, whose keys are fixed: the file holds its modifiers, never a key. A file written before the zone family existed has no `zoneModifiers` and reads ⌃⌥⌘; an older koko ignores the key. `settings.json` keeps its schema version.

A set of hotkeys is used whole or not at all. When the entry does not decode (an unknown modifier name, a key that is not one character), or the set cannot be used, koko uses the default hotkeys, all of them, and writes a log line saying why (category `settings`). The rest of the file is still read, and the file keeps the hand edit so it can be fixed. A set cannot be used when, in table order, a combination uses a key koko cannot bind, has no modifier but ⇧, has no modifier but ⌘ (with or without ⇧, such as ⌘C or ⇧⌘C, which would take an app shortcut from every app), or is bound twice. A family that collides with the other digit family or with a single binding counts as one of its digits bound twice. A function key passes the key check only on a zone binding, so a single binding with F1 to F9 uses a key koko cannot bind, and the zone family, which no other binding can share, is never bound twice; the ⇧-only and ⌘-only checks apply to it as to the others. ⌘ with ⌃ or ⌥ is allowed. A change made to the file while koko runs takes effect at the next launch.

Evidence: `Sources/KokoCore/Hotkeys/HotkeySettings.swift:1-35`, `:85-104`, `Sources/KokoCore/Hotkeys/HotkeySettings+Codable.swift:3-37`, `Sources/KokoCore/Hotkeys/KeyCombination+Codable.swift:3-19`, `Sources/KokoCore/Hotkeys/KeyCombination+Modifiers+Codable.swift:3-20`, `Sources/KokoCore/Hotkeys/KeyCombination.swift:37-46`, `Sources/KokoCore/Settings/SettingsCodec.swift:32-68`, `Sources/KokoPlatform/Settings/LiveSettingsFile.swift:50-74`, `HotkeySettingsTests."a family's modifiers apply to all nine digits and each single binding keeps its own combination"`, `HotkeySettingsTests."a combination used twice, an unbindable key, no modifier but shift or only command makes the set invalid"`, `HotkeySettingsTests."command with control or option is a usable hotkey"`, `HotkeySettingsTests."a family on modifiers no other binding uses leaves the digits free for a single binding"`, `HotkeySettingsTests."the bindable keys are the letters, the digits and the US punctuation keys"`, `SettingsCodecTests."the hotkeys are written as modifier names for each family and a key with modifiers for each single"`, `SettingsCodecTests."a hotkey missing from the file takes its default and the others are read as written"` (no `zoneModifiers` reads ⌃⌥⌘), `SettingsCodecTests."settings round-trip"` (`zoneModifiers` ⌃⌥), `HotkeySettingsTests."the function keys are named F1 to F9"`, `SettingsCodecTests."a letter written in lowercase is read as its key"`, `SettingsCodecTests."a hotkey that is not a one-character key with modifier names is the default hotkeys, the rest read"`, `LiveSettingsFileTests."hotkeys written in the file are the ones read at launch"`, `LiveSettingsFileTests."an invalid set of hotkeys is read as the default hotkeys, and the file keeps it"`, `LiveSettingsFileTests."a hand-edited command-only hotkey is read as the default hotkeys, and the rest of the file is kept"`, `LiveSettingsFileTests."a hotkey that does not decode is read as the default hotkeys, and the rest of the file is kept"`, `HotkeyTests."every key a binding can use has a key code"`

### Recording a hotkey in the Settings window

`core` · `tested`

The Settings window lists the hotkeys in table order, one row each: Switch to workspace and Send window to workspace (the digit families, shown as "⌃⌥⌘ 1–9"), Put window in zone (the zone family, shown as "⌃⌥⌘ F1–F9"), then New workspace, Build mode, Show all windows, Previous workspace and Cycle stacked windows. Clicking a row's button shows "Press keys…" and records the next key press; clicking it again stops. A family row keeps only the modifiers pressed, and the change moves all nine keys; a single row takes the whole combination. A family row takes the modifiers pressed with a letter, a digit or F1 to F9, so ⌃⌥F1 on Put window in zone moves all nine zone hotkeys to ⌃⌥. The note under the rows reads "Click a hotkey, then press its new keys; Esc cancels. Switch and send keep the digits 1–9, zones keep F1–F9, and each takes the modifiers you press." Esc alone cancels and keeps the old hotkey. A press is refused, with a red message under the row until the next recording, when:

- the key has no key code, such as an arrow, F10 and up, or a non-US key: "That key cannot be a hotkey."; on a family row too;
- the key is not one koko can bind on that row, such as F1 to F9 on a single row: "… cannot be a hotkey." ("⌃⌥F5 cannot be a hotkey." on Cycle stacked windows);
- the combination has no modifier but ⇧: "A hotkey needs ⌃ or ⌥.";
- its only modifier is ⌘, with or without ⇧: "A ⌘-only hotkey would take ⌘C from every app. Add ⌃ or ⌥." (with the combination pressed), on a family row too;
- another row holds it: "⌃⌥⌘N is already used by New workspace."

Recording a row's own combination again is accepted unchanged. While a row records, every koko hotkey, Esc included, is unregistered, so the press reaches the row and switches nothing; key presses that reach the Settings window are swallowed, so ⌘W or ⌘Q are recorded, not acted on. Recording also stops when the window stops being the key window or closes, and when Restore defaults is clicked, and the hotkeys register again.

Evidence: `Sources/KokoCore/Hotkeys/HotkeyRow.swift:1-69`, `Sources/KokoCore/Hotkeys/HotkeyRecording.swift:1-9`, `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:16-30`, `:44-49`, `:72-83`, `Sources/KokoSpaces/SettingsWindowView.swift:69-74`, `:97-149`, `Sources/KokoSpaces/HotkeyRecorder.swift:4-20`, `Sources/KokoPlatform/Hotkeys/Hotkey.swift:57-74`, `Sources/KokoPlatform/Engine/Engine+Settings.swift:46-54`, `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:14-17`, `:79-90`, `HotkeyRowTests."a combination recorded on a single row becomes its binding"`, `HotkeyRowTests."a family keeps only the recorded modifiers and moves all nine bindings"`, `HotkeyRowTests."⌃⌥F1 recorded on the zone row moves all nine zone hotkeys to ⌃⌥"`, `HotkeyRowTests."a function key recorded on a single row is refused"`, `HotkeyRowTests."a combination another binding holds is refused with a message naming it"`, `HotkeyRowTests."a family whose digit a single binding holds is refused naming the single"`, `HotkeyRowTests."recording a row's own combination again is accepted unchanged"`, `HotkeyRowTests."a combination that cannot be registered is refused with why"`, `HotkeyRowTests."a family with no modifier is refused"`, `HotkeyRowTests."a family with command as its only modifier is refused"`, `HotkeyRowTests."command with option is accepted"`, `HotkeyRowTests."a key with no character is refused"`, `HotkeyRowTests."Esc alone cancels the recording"`, `HotkeyRowTests."the rows are listed in table order with their titles"`, `HotkeyRowTests."the rows' combinations together are the bindings table"`, `SettingsWindowModelTests."each hotkey row shows its combination, a family with the digits"`, `SettingsWindowModelTests."the hotkey and restore texts"`, `HotkeyTests."F1 to F9 map to their key codes and come back from them"`, `HotkeyTests."a key event's modifier flags become the hotkey's modifiers and other flags are ignored"`, `EngineHotkeyTests."while a row records every hotkey is released, Esc too, and ending it registers them again"`. The button, the key monitor and the stop on resigning key are SwiftUI and AppKit code no test drives; Issue 14's manual check is still open.

### A recorded hotkey applies at once

`core` · `tested`

An accepted press changes koko's hotkeys at once, without a relaunch: the old table is unregistered and the new one registered, the same path as a grant, and the menu's shortcut texts and the Settings rows follow. Settings that change nothing in the table (a border colour, the inset) register nothing again. Hotkeys changed while koko is untrusted are the ones the next grant registers. Restore defaults (see [Menu bar](menu-bar-and-login.md)) brings back the default table the same way. A set the Engine would refuse (any of the problems above) changes nothing. koko then writes the new hotkeys to `settings.json`, as one entry, so the next launch has them (see [Persistence](persistence-and-recovery.md)).

Evidence: `Sources/KokoPlatform/Engine/Engine+Settings.swift:29-44`, `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:79-110`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:155-157`, `:176-178`, `Sources/KokoSpaces/StatusMenu.swift:18-20`, `:84-92`, `EngineHotkeyTests."new hotkeys re-register at once and the old ones are released, without a relaunch"`, `EngineHotkeyTests."a settings change other than hotkeys and a build-mode toggle register the table only once"`, `EngineHotkeyTests."hotkeys changed while untrusted are the ones the next grant registers"`, `EngineHotkeyTests."restoring defaults registers today's table again"`, `EngineSettingsTests."new hotkeys are written, keeping the other settings"`, `EngineSettingsTests."hotkeys that cannot all be registered change and write nothing"`, `EngineSettingsTests."each change is written to settings.json, keeping a hand edit made after launch to the other fields"`, `StatusMenuModelTests."the shortcut texts follow the hotkeys in the settings"`, `HotkeySettingsTests."a menu takes a letter in lowercase, since an uppercase one adds shift"`

### Hotkeys work from any app and the key never reaches it

`core` · `hand-checked`

The hotkeys are system-wide: they fire whatever app is in front. koko takes the key press, so the focused app never sees it. A binding carries no display: ⌃⌥⌘ and a digit and ⌃⌥⌘B act on the focused display, the display of the window you are working in, the last click or the last switch, else the main display (see [Switching](switching-and-show-all.md#which-display-a-switch-acts-on)). A press is queued for the Engine behind every event sent before it. The unit tests use a fake registry, so swallowing the key is checked only by hand: the platform check (⌃⌥⌘1 and bare Esc did not reach the focused app) and release-gate item 4 ("the digit never reaches the focused app").

Evidence: `Sources/KokoPlatform/Hotkeys/CarbonHotkeyRegistry.swift:53-63`, `Sources/KokoPlatform/Hotkeys/CarbonHotkeyRegistry.swift:97-101`, `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:130-137`, `Sources/KokoPlatform/Engine/Engine.swift:191-193`, `EngineHotkeyTests.a pressed hotkey becomes its event in the stream`, `.scratch/mvp-01-one-display/issues/07-platform-check-on-this-mac.md:38`, `.scratch/mvp-01-one-display/spec.md:400`

### Hotkeys exist only while koko holds the Accessibility permission

`core` · `tested`

Every binding registers when the permission is granted and unregisters when it is revoked; a new grant registers them again. While koko is untrusted the keys belong to whatever app is in front. If the permission is revoked while building, Esc is unregistered too and comes back with the next grant if build mode is still on. See [Permissions](permissions-and-setup.md).

Evidence: `Sources/KokoPlatform/Engine/Engine+Trust.swift:18-31`, `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:57-77`, `:92-116`, `EngineHotkeyTests.the hotkeys register on the grant edge and unregister on revocation` (32 hotkeys per grant), `EngineHotkeyTests.a revocation while building unregisters Esc and the next grant registers it again`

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

When you press ⌃⌥⌘⇧ and a digit, the front window leaves the workspace shown on the focused display and joins the workspace with that number:

- When no display shows the target, the window disappears from here (it is parked at its own display's corner) and waits in the target at the frame it had, as a free placement on its own display. A window that was snapped to a zone here does not snap into the target's zones.
- Its placements in the workspace it left are dropped, for every display configuration.
- It becomes the target's most recently focused member, so switching there focuses it.
- No display switches workspace. Sending to the workspace another display shows is its own behavior, below.

Membership is per window: another window of the same app stays where it is. Release-gate item 7 checked this by hand ("⌃⌥⌘⇧2 on a terminal: it disappears. On 2, it is at the same frame").

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:46-62`, `SendTests.sending moves the front window to the workspace at its frame, parks it and focuses the next most recently focused member`, `SendTests.two windows of one app sent to different workspaces stay apart and each comes back at its own frame`, `SwitchTests.after two windows are sent to a workspace, a switch to it focuses the last one sent`

### Which window counts as the front window

`core` · `tested`

The front window is the most recently focused member of the workspace shown on the focused display (see [Switching](switching-and-show-all.md#which-display-a-switch-acts-on)), not simply whatever macOS has in front: a window koko does not track or one that is parked never counts. koko updates it when a member window gets focus (⌘Tab, a click, the Dock), when a switch focuses a member, when a send moves focus on, and when an observation finds a shown member in front that is not the focused window (see [the next behavior](#the-window-you-type-in-keeps-the-hotkeys-when-it-moves-to-the-other-display)). Focusing a window koko does not manage (a dialog, a panel, koko's own name prompt) leaves it unchanged, so ⌃⌥⌘⇧n then sends the managed window you focused before. The one exception is the readings right after a click on a bare desktop: there such a focus makes the clicked display the focused one again, until a scan names a managed window in front after Finder (see [Switching](switching-and-show-all.md#which-display-a-switch-acts-on)); after ⌘Tab back to a managed window, a dialog or koko's activation after a send leaves it unchanged again. Focusing a window of another display's workspace makes that display the focused one, so ⌃⌥⌘⇧n then sends that window. Moving the window you are typing in to the other display does the same (next behavior). The most recently focused member is saved with the workspace and survives a relaunch.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:34-40`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:20-36`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:59-69`, `Sources/KokoCore/Workspace/Workspace.swift:11`, `ActivatedTests.activated for a shown member only makes it its workspace's most recently focused member`, `ActivatedTests.activated for a window koko does not track changes nothing but the focused window`, `SendTests.two windows of one app sent to different workspaces stay apart and each comes back at its own frame`, `SendTests.after a relaunch, which forgets the focus order, sending focuses the shown member with the lowest key`, `RuntimeStateCodecTests.a state with two workspaces, both placement kinds, two configurations and a parked window round-trips`

### The window you type in keeps the hotkeys when it moves to the other display

`core` · `tested` · `multi-display`

When the window that has the keyboard moves to the other display and joins the workspace shown there (see [Displays](displays.md#moving-a-window-to-another-display-moves-it-to-the-workspace-shown-there)), the hotkeys follow it: it becomes that workspace's most recently focused member and the head of the focus order, and its new display becomes the focused display (owner answer 2, "the window you type in or last clicked"). ⌃⌥⌘⇧ and the old display's workspace number then sends it back there. It does not matter how it moved: a drag, dropped freely or snapped into a zone of the other display, or another app moving it by Accessibility with no mouse at all. macOS reports no activation for such a move, since the app and its focused window stay the same, so koko does this at the crossing itself. A window that moves to the other display without the keyboard changes neither the most recently focused member of the workspace it joins nor the focused display. This is about a window that moves by itself; after a send the keyboard still stays on the display sent from (owner answer 5).

Which window has the keyboard is not taken from activations alone, since on the real Mac none may ever name it. A just-launched app's first window is focused before koko watches the app: macOS activates the app, the scan that activation asks for runs before the window is listed, and no focus change follows, so that window joins its workspace without ever being the focused window. Another app can also post a focus change naming its own window while it is not in front. So every observation also reads the frontmost app and its focused window, and when that is a shown window koko tracks and not the one koko holds as focused, it takes the focus as an activation of it would: it becomes the focused window and its workspace's most recently focused member, and its display the focused display. This comes before the observation's crossings, so a window moved by another app with the keyboard hands it over at once; after a drop that crossed without it, the observation that follows the drop hands it over. A frontmost window koko does not track, one that is parked, or none (a failed read reports none) changes nothing, and neither does the observation of a display change. When the focused window already is the frontmost one, nothing changes either, so after a send to the other display the keyboard stays on the display sent from. Newcomers join their workspace after this check, so a just-launched window takes the keyboard only from the observation after the one that lists it: a send right after a launch, before that next observation, still acts on the front window from before the launch, or on none, and so does a send that comes before the observation that sees a crossing.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:46-76`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:213-217`, `:418-437`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:82`, `:91`, `CrossingDisplaysTests."the frontmost window an observation reports takes the keyboard when no activation named it"`, `CrossingDisplaysTests."an observation that still reports the window just sent in front keeps the keyboard on the display sent from"`, `CrossingDisplaysTests."a window dropped onto the other display without the keyboard takes it from the observation that follows"`, `EngineEveryDisplayTests."a just-launched window moved onto the other display by Accessibility is sent back by the old number"`, `EngineEveryDisplayTests."a window dragged onto the other display is sent back by the old number, not that display's last focused"` (arrangement A, the platform's trigger order), `CrossingDisplaysTests."the focused window dragged onto the other display takes the keyboard there and is sent back by the old number"`, `CrossingDisplaysTests."the focused window snapped into the other display's zone takes the keyboard there and is sent back by the old number"`, `CrossingDisplaysTests."the focused window seen on the other display takes the keyboard there and is sent back by the old number"`, `CrossingDisplaysTests."a window that crosses without the keyboard changes neither the most recently focused member nor the focused display"` (arrangements A and B, both directions). Found by hand on 2026-11-22 (MVP 03 Issue 19): TextEdit, with the keyboard, dragged from the AW2724HF onto the MacBook in arrangement A, was not sent back by ⌃⌥⌘⇧2, and `scripts/smoke.sh displays` sent the wrong TextEdit window after an Accessibility move. With that rule installed (main at 3718b55, arrangement A), a Terminal window opened by `open -a Terminal` on the MacBook and moved onto the AW2724HF by Accessibility was not sent back by ⌃⌥⌘⇧1, and one dragged from the AW2724HF onto the MacBook was not sent by ⌃⌥⌘⇧2 (MVP 03 Issue 21). A passive probe on 2026-11-22 (Accessibility observers on every regular app and NSWorkspace's notifications, with `state.json` read every 100 ms, moving nothing) showed why: Terminal was activated at 24.489 s and reported launched at 24.615 s with its window already focused, and no workspace's most recently focused member changed after the launches of Terminal, Chrome, Spotify and iTerm2 until each was activated again (iTerm2's own focus change for its new window reached the probe, not koko); Chrome posted a focus change for one of its windows while Finder was in front. The check after install (those steps, Issue 21's two runs, and `scripts/smoke.sh displays` in A and B) is still open.

### Where focus goes after a send

`core` · `tested`

After the window is parked, or restored on another display, koko focuses the member of the workspace it left that had focus most recently before it, among the members that are on screen and not left alone. Pressing ⌃⌥⌘⇧n again then sends that one, so repeated presses send windows one after another. When none of the shown members has had focus since koko started, koko focuses the shown member with the lowest window key instead. The focus order is not saved, so this is what happens after a relaunch. With no other shown member, koko activates itself (next behavior), so the keyboard never stays with the window just parked; the next ⌃⌥⌘⇧n then does nothing until a member of this workspace gets focus.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:64-66`, `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:69-91`, `Sources/KokoCore/Workspace/WorkspaceState.swift:21-24`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:31`, `SendTests."sending moves the front window to the workspace at its frame, parks it and focuses the next most recently focused member"`, `SendTests."after a relaunch, which forgets the focus order, sending focuses the shown member with the lowest key"`, `SendTests."sending the active workspace's last shown member parks it and activates koko"`, `SwitchTests."after two windows are sent to a workspace, a switch to it focuses the last one sent"`

### koko takes the keyboard when no shown window is left

`safety` · `tested` · `hand-checked`

When the last send leaves the focused display's workspace with no shown member, and when a switch lands on a workspace with no shown member (see [Switching](switching-and-show-all.md)), koko activates itself. koko shows no window there, so no window holds the keyboard and no other app's window, parked or not, comes forward. koko's activation runs on its own lane and counts as a focus: it replaces a pending focus of any app, and a newer focus replaces it. While koko is active the menu bar shows koko's own menus, which leave out Quit (see [Menu bar](menu-bar-and-login.md)).

koko tracks none of its own windows, so the activation macOS then reports changes nothing but clear the focused window: no switch and no membership change. The next activation of another app's window switches as usual, a Finder window parked in another workspace included. macOS may refuse the activation (cooperative activation) without telling koko; the keyboard then stays where it was, with the app whose window was just parked. That is accepted, and nothing is logged. During show all nothing is focused.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:64-66`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:286-297`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:15-29`, `Sources/KokoCore/Events/Effect.swift:14-18`, `Sources/KokoPlatform/Engine/EffectDispatcher.swift:15-17`, `:46-47`, `Sources/KokoPlatform/WindowSystem/WindowSystem.swift:39-42`, `Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:89-91`, `SendTests."sending the active workspace's last shown member parks it and activates koko"`, `SendTests."with a Finder window parked in another workspace, the last send activates koko, and koko's own activation changes neither the desk nor any membership"`, `SendTests."after the last send, activating a window parked in another workspace, Finder's included, switches to it"`, `EngineEffectsTests."sending the last shown window away parks it and activates koko"`, `EngineEffectsTests."with a Finder window parked in another workspace, the last send activates koko, not Finder, and never that window"`, `EngineDispatchTests."koko's activation drops the pending focus of another app"`, `EngineDispatchTests."a newer focus drops koko's pending activation"`. `NSApp.activate()` runs only on the real Mac (the tests use the fake window system). On 2026-11-21 a prototype of this change passed `scripts/smoke.sh prompts` and `race` (20 of 20) with a Finder window parked in workspace 2 (Issue 20 Notes); the run after install is recorded in Issue 20's Comments. Hand check (2026-11-21, the MacBook main with the AW2724HF above, Issue 23 Notes, `.scratch/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md`): on a build with Issues 01 to 21, koko active on an empty workspace had its main menu in the main display's menu bar. This check looked only at the menu bar, and only with the MacBook main; the arrangement with the AW2724HF main was not checked.

### Sending to a workspace that does not exist, or to the one it is in

`corner case` · `tested`

With a front window, a digit no workspace has shows "No workspace n" and changes nothing. The digit of the focused display's own workspace changes nothing and shows nothing. A workspace without a number cannot be a target.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:41-44`, `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:96-99`, `SendTests.sending to a number no workspace has announces it and changes nothing`, `SendTests.sending to the active workspace changes nothing`

### Sending to the workspace another display shows

`core` · `tested` · `multi-display`

With a front window, the digit of the workspace another display shows (see [Displays](displays.md#every-connected-display-shows-a-workspace)) moves the window onto that display: it becomes a member of that workspace and is restored there once, at its frame mapped proportionally from its display's visible frame into the other display's, with a free placement there at that frame. It stays on screen; nothing is parked and nothing is announced. koko then focuses the next member of the workspace it left, as after any send, or activates itself when none is shown, even while the other display shows windows: the keyboard stays on the display you sent from (owner answer 5), so pressing ⌃⌥⌘⇧n again sends the next window from there. The next observation sees the window where it now belongs and changes nothing. macOS may clamp the restored frame on the other display (a height or a y near the menu bar); koko keeps what the next observation reports.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:46-56`, `SendTests."sending the front MacBook window to the workspace shown on the AW2724HF restores it there at the mapped frame and focuses the next MacBook member"`, `SendTests."sending the last shown MacBook window to the AW2724HF's workspace activates koko and keeps the focus on the MacBook"`, `SendTests."after a send to the AW2724HF's workspace, an observation of the window there changes nothing"`, `OtherDisplayWorkspaceTests."sending the front window to the empty workspace shown on the AW2724HF moves it there"`, `EngineDispatchTests."a send to the AW2724HF's workspace then a switch on the MacBook keeps one pending move per window and dispatches one focus"`. Core- and Engine-tested on arrangement A; `scripts/smoke.sh displays` sends one in A and B. The owner's hand check of a send in A and B is still open (Issue 10).

### No front window, or a front window that is left alone

`corner case` · `tested`

A send does nothing, silently, when the focused display's workspace has no most recently focused member, or that member's window is minimized, in native fullscreen or its app hidden (left alone), or is not on screen. The workspace has no most recently focused member right after its front window closed or moved to another display, until another member gets focus; a send then does nothing even though other members are on screen. This check comes before the target check, so in these cases a digit with no workspace behind it shows no "No workspace n" either. Only the "no most recently focused member" case is tested; the left-alone case and the missing announcement are read from the code.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:34-40`, `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:24-44`, `SendTests.with no tracked front window sending changes nothing`

### Sending during show all

`corner case` · `tested`

During show all the membership moves at once, but the window stays on screen and koko focuses nothing. When show all ends with a switch, it is parked unless the switch goes to the workspace it was sent to; the test ends show all with a switch to the workspace you were on, which parks it. A send to the workspace another display shows still restores the window onto that display at once, with that display as its own, so it stays there when show all ends. See [Show all](switching-and-show-all.md).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:53-58`, `ShowAllTests.sending the front window during show all moves its membership and parks it only when show all ends`, `SendTests."during show all a send to a hidden workspace moves only the membership, and one to the AW2724HF's workspace restores the window there to stay"`

### Sending in build mode and with the name prompt open

`corner case` · `untested`

Build mode does not change sending: the front window is parked and leaves the workspace being built, as in the normal view. Right after ⌃⌥⌘N the new workspace is active and has no members, so a send does nothing until a member of it has had focus. The send and switch hotkeys stay registered while the name prompt is open; only Esc is held back so the prompt gets it. What a switch does to the prompt is in [Workspaces](workspaces.md).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:24-52`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:46-60`, `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:19-22`, `:79-90`

### Esc while building

`core` · `tested`

Esc is registered as a system-wide hotkey only while build mode is on, no name prompt is open (a new workspace, a rename, a template's name or a template's new name) and no Settings row is recording, so it leaves build mode whatever app is focused, and the prompt gets Esc itself while it is open. The flip side: while building, Esc never reaches the app in front, so it cannot close that app's dialog or cancel anything there. It is registered again once the prompt closes, and also after the workspace being renamed is deleted. See [Build mode](build-mode-and-templates.md).

Evidence: `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:19-22`, `:79-90`, `:118-128`, `EngineHotkeyTests."Esc is registered while building, pressing it leaves build mode, and Return is never registered"`, `EngineHotkeyTests."Esc is not registered while the name prompt is open and is registered once the name is confirmed"`, `EngineHotkeyTests."Esc is not registered while a rename prompt is open in build mode and is registered once it closes"`, `EngineHotkeyTests."Esc is not registered while the template name prompt is open and is registered once it closes"`, `EngineHotkeyTests."Esc is not registered while a template of yours is being renamed and is registered once it closes"`, `EngineHotkeyTests."Esc is registered in build mode again after the workspace being renamed is deleted"`, `EngineHotkeyTests."while a row records every hotkey is released, Esc too, and ending it registers them again"`

### A hotkey another app already holds

`corner case` · `tested`

When a binding cannot be registered (for example because another app holds that key combination), the other hotkeys still register, the menu shows a disabled row naming the key, such as "⌃⌥⌘⇧3 is unavailable", and the Settings window shows "unavailable" in red on the row that binds it (a family row when any of its nine keys failed). The failure is also logged with its status code. The rows disappear when the hotkeys stop on revocation, and they are kept while a Settings row records. koko tries again on the next grant and whenever the table changes (a recorded hotkey, Restore defaults); it does not notice when the other app lets the key go.

Evidence: `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:34-37`, `:71-77`, `:92-110`, `Sources/KokoPlatform/Hotkeys/CarbonHotkeyRegistry.swift:56-60`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:140-143`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:190`, `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:21-23`, `:81-82`, `Sources/KokoSpaces/SettingsWindowView.swift:105-108`, `EngineHotkeyTests."a hotkey that fails to register is listed as unavailable until the service stops"`, `EngineHotkeyTests."a recorded hotkey the system refuses is listed as unavailable until defaults are restored"`, `StatusMenuModelTests."a hotkey that failed to register shows as a disabled row naming its key combination"`, `SettingsWindowModelTests."a row is unavailable when any of its combinations failed to register"`, `SettingsWindowModelTests."the zone row is unavailable when ⌃⌥⌘F4 failed to register"`

### Esc that cannot be registered

`corner case` · `untested`

If Esc fails to register on the way into build mode, nothing tells you: it gets no menu row (the menu lists only the table's bindings that failed at the grant). Done and ⌃⌥⌘M still leave build mode.

Evidence: `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:118-128`

### Putting the front window in a zone

`core` · `tested` · `multi-display`

⌃⌥⌘ and F-n put the front window in zone n of the workspace shown on the focused display, else the main one, as a drop of that window on that zone would: its placement for the current display configuration becomes that zone, naming that display, and the window is restored to the zone's frame in that display's visible frame. Zone n is the n-th zone of the zone layout, the number build mode draws on it (see [Build mode](build-mode-and-templates.md)); a divider move keeps the order, so the numbers stay. The front window is the one a send and ⌃⌥⌘C act on (above). A zone that already holds windows takes it stacked, and koko then focuses it, so it comes in front of them and ⌃⌥⌘C goes on to the others; the focus also makes it the most recently focused member. A window already in zone n is restored there again and focused. The focus border then outlines it at the zone's frame. The drop and the hotkey go through one rule (`snap`), so they leave the same placement and frame.

With fewer than n zones, or none, the HUD shows "No zone n" and nothing moves. This check comes before the front window, so the HUD shows even with no front window. With zone n present and no front window, or a front window that is left alone or not on screen, nothing happens, silently, like a send. During show all nothing happens and no HUD shows, as a drop does nothing then. In build mode the hotkey works as in the normal view, on the focused display, which may not be the build display. Before the first launch nothing happens. No state is added: `state.json` does not change.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:1-38`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:58-59`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:84-90`, `Sources/KokoCore/Hotkeys/HotkeySettings.swift:73-75`, `PutInZoneTests."⌃⌥⌘F2 puts the front window in zone 2: its placement is that zone on that display, it is restored to the zone's frame and focused"`, `PutInZoneTests."the hotkey leaves the same placement and frame as a drop on that zone"`, `PutInZoneTests."after the hotkey the focus border outlines the window at the zone's frame"`, `PutInZoneTests."a window put in a zone that holds another stacks there and ⌃⌥⌘C then goes to the other"`, `PutInZoneTests."zone n is the n-th zone of the layout, the number build mode draws"`, `PutInZoneTests."with no zone n the HUD says No zone n and nothing changes"`, `PutInZoneTests."with no front window, a front window left alone, or during show all, nothing changes"`, `PutInZoneTests."before the first launch nothing changes"`, `PutInZoneTests."in build mode the hotkey snaps as in the normal view"`, `EngineHotkeyTests."⌃⌥⌘F2 restores the front window to zone 2's frame through the window system"`, `EngineHotkeyTests."⌃⌥⌘F3 with Halves shows No zone 3"`, `RandomSequenceTests` (`zonePuts`), `DropTests` (unchanged). Not yet pressed on the real Mac: the manual check in `.scratch/daily-workflow-gaps/issues/06-a-hotkey-puts-the-focused-window-in-a-zone.md` is open, including whether the MacBook keyboard needs fn for F1 to F9.

### Cycling the windows stacked in a zone

`core` · `tested`

Several windows can share a zone: the front one shows and the others hide behind it. ⌃⌥⌘C brings forward the next one. The front window is the most recently focused member of the workspace shown on the focused display, as for a send, and its zone is its placement for the current display configuration. The zone's other members that are shown and not left alone are taken in ascending window key, a fixed order that roughly follows the order the windows were first seen (members keep no order of entry), and the first one after the front window is focused, wrapping around to the lowest key. Focusing raises it and makes it the most recently focused member, so the next press goes on from there. A window of the zone that is left alone is skipped. Nothing happens when there is no front window, when it is not tracked, when it is free, or when it is alone in its zone, nor before the first launch.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Cycle.swift:1-29`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:56-57`, `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:69-91`, `CycleZoneTests."on the AW2724HF it cycles the AW2724HF workspace's zone and leaves the MacBook's windows alone"`, `CycleZoneTests."in a zone of three each press focuses the next window by key and wraps around"`, `CycleZoneTests."the next window is found from the front one, wherever it is in the order"`, `CycleZoneTests."a window of the zone that is left alone is skipped"`, `CycleZoneTests."with the front window alone in its zone, free, or none, nothing changes"`, `CycleZoneTests."before the first launch nothing changes"`, `HotkeyBindingTests."⌃⌥⌘C cycles the windows stacked in the front window's zone"`. Not pressed on the real Mac (Issue 07 Comments).

## Not covered

- Changing the hotkeys by hand in `settings.json` while koko runs. What happens instead: the file is read at launch only, so the edit applies after a relaunch. (Why: the owner chose launch-time reading, Issue 11; the Settings window is the live path.)
- Hotkey labels that follow the keyboard layout. The menu and the Settings rows print the US character of each key position; on another layout the key you press may print something else. (Why: key codes are US positions, `work/14/review.md` finding 6.)
- Binding a key that prints no character outside the zone family. F1 to F9 bind only on the zone family (the digit families take only the modifiers pressed with them); F10 and up, the arrows and non-US keys are refused on every row. (Why: only the US one-character keys and F1 to F9 have a key code; owner's decision, `work/14/review.md` finding 3, and Issue 06 of daily-workflow-gaps for F1 to F9.)
- Sending a window from the menu or by URL, to a workspace without a number (the tenth and later), or to a new workspace. There is only the send family with a digit; the `koko://switch` URL only switches. (Why: not built.)
- Send and follow: a send keeps you on the current workspace; there is no hotkey that sends the window and switches with it. (Why: out of MVP 02 scope.)
- Sending a window that is not managed, minimized, fullscreen or hidden. Nothing happens, with no message. (Why: only managed windows can be members; see [Eligibility](eligibility-and-first-launch.md).)
- Naming the app that holds a refused hotkey. The menu row and the Settings row name only the key combination. (Why: not built; `RegisterEventHotKey` reports only a status.)
- Picking up a refused hotkey once the other app frees it. That needs a revoke and re-grant, a change to the hotkeys, or a relaunch. (Why: not built.)
- Cycling in most-recently-used order. ⌃⌥⌘C goes by window key. (Why: the owner chose a fixed order, Issue 07; an order of entry would need a new persisted field.)
- Hand checks still open from MVP 02: pressing ⌃⌥⌘B and ⌃⌥⌘C on the real Mac (Issue 07); Issue 14's check (change the switch modifier and use it, record a duplicate, restore defaults); Issue 19's check (change the switch modifier, relaunch, and the new one is in use); `scripts/smoke.sh prompts` and `race` after install with a Finder window parked in workspace 2 (Issues 02, 16 and 20).

## Multiple displays

- Sending to the workspace another display shows moves the window there, restored at its mapped frame, and keeps the keyboard on the display you sent from (see above). Core- and Engine-tested on arrangement A; `scripts/smoke.sh displays` covers A and B; the owner's hand check (two sends from the MacBook in A) is still open (Issue 10).
- ⌃⌥⌘ and a digit and ⌃⌥⌘B act on the focused display, else the main one; the bindings send no display (`HotkeySettings.bindings`). Switching to the workspace the other display shows moves the keyboard there and moves no window. Core- and Engine-tested on arrangements A and B (`FocusedDisplaySwitchTests`, `EngineEveryDisplayTests` "a hotkey press after an activation on the other display switches that display alone"); not checked by hand yet. If the focused display drifts (a late activation, ⌘-Tab to a window koko does not track on the other display), the wrong display switches; see [Switching](switching-and-show-all.md#which-display-a-switch-acts-on).
- The hotkeys themselves are system-wide and do not depend on displays; neither do recording, validation or Restore defaults. No test uses more than one display for registration. No hand check with multiple displays recorded.
- Front window: send and cycle act on the focused display's workspace (`MainDisplayReadsTests` "with the focus on the AW2724HF, send and cycle act on its front window and leave the MacBook's alone"). Focusing a window on another display makes that display the focused one and that window its workspace's front window. If you move the front window itself to another display (by dragging it there or otherwise), it leaves its workspace and joins the one shown there, so the workspace it left has no front window and ⌃⌥⌘⇧n and ⌃⌥⌘C do nothing there until another of its members gets focus. When that window has the keyboard, it becomes the front window of the workspace it joins and its new display the focused one, so ⌃⌥⌘⇧n sends it from there (MVP 03 Issue 19; `CrossingDisplaysTests`, arrangements A and B, by a drag and by an observation). The window with the keyboard is also the frontmost window an observation reports, a just-launched one included, which no activation names (MVP 03 Issue 21; core-tested on A and B, Engine-tested on A in the platform's trigger order). After a send, focus moves only to a member of the workspace sent from. Core-tested on arrangement A, the crossing with the keyboard on A and B. Not checked by hand.
- A window sent to a hidden workspace is parked at its own display's parking corner, chosen so no other display touches it (see [Parking](parking-and-rescue.md)), and its free placement in the target names that display (`SendTests` "sending a window from the AW2724HF to a hidden workspace parks it at the AW2724HF's corner"). The core random-sequence test sends under one-, two- and three-display setups, to hidden workspaces and to those another display shows, and checks the invariants. Not checked by hand.
- The target gets a placement only for the current display configuration, while the window loses its placements in the source for every configuration. What the target then does with it under another display configuration is in [Displays](displays.md). No test uses more than one display configuration for sending. No hand check with multiple displays recorded.
- koko's activation: koko shows no window, so no window on any display takes the keyboard. The tests use one display and the fake window system. Hand-checked on 2026-11-21 with the MacBook main and the AW2724HF above: with koko active on an empty workspace, its main menu was in the main display's menu bar.
- Putting the front window in a zone acts on the focused display, else the main one, and resolves zone n in that display's visible frame. The front window is shown on that display (invariant 4), so nothing crosses and the other display gets no effect (`PutInZoneTests` "on fixture A with focus on the AW2724HF, F1 puts the AW's front window in zone 1 of the AW's visible frame and leaves the MacBook alone", both directions of focus). Core- and Engine-tested on arrangement A (`EngineHotkeyTests` "on arrangement A with focus on the AW2724HF, ⌃⌥⌘F1 restores the AW's front window alone"); arrangement B not tested; three displays and an unplug during a press not tested. The hand check on arrangement A (Issue 06's manual check) is still open.
- Cycling a zone acts on the focused display's workspace, with the zones of the current display configuration; members of the same zone stack whatever display their placement names (`CycleZoneTests` "on the AW2724HF it cycles the AW2724HF workspace's zone and leaves the MacBook's windows alone", "members of the same zone stack whatever display their placement names"). Core-tested on arrangement A. Not hand-checked.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:33-67`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:22-29`, `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:27-39`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:59-60`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:189-191`, `Sources/KokoCore/Parking/ParkingGeometry.swift:24-44`, `Sources/KokoCore/Workspace/WorkspaceState+Cycle.swift:14-15`, `Tests/KokoCoreTests/Support/RandomEvents.swift:79-102`, `Tests/KokoCoreTests/Support/RandomEvents.swift:145-172`

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| ⌃⌥⌘ (control, option, command) | Default modifiers of every table hotkey, the zone family's included; ⇧ added for sends | `Sources/KokoCore/Hotkeys/HotkeySettings.swift:21`, `:41-50` |
| N, M, 0, B, C | Default keys of new workspace, build mode, show all, back and cycle | `Sources/KokoCore/Hotkeys/HotkeySettings.swift:45-49` |
| Digits 1 to 9 | Workspace numbers reachable by hotkey; a family records only its modifiers | `Sources/KokoCore/Hotkeys/HotkeySettings.swift:64`, `Sources/KokoCore/Hotkeys/HotkeyRow.swift:20-31` |
| Letters, digits and `` -=[];',./\` `` | The keys a hotkey can use | `Sources/KokoCore/Hotkeys/KeyCombination.swift:40` |
| F1 to F9 (U+F704 to U+F70C) | The zone family's keys, zone 1 to 9; named "F1" … "F9" | `Sources/KokoCore/Hotkeys/KeyCombination.swift:42-55` |
| Esc (no modifier) | Leaves build mode; not a setting | `Sources/KokoCore/Hotkeys/HotkeyBinding.swift:14` |
| "No workspace n" | HUD text for a digit with no workspace | `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:78-81` |
| "No zone n" | HUD text for an F-key with no zone n in the layout | `Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:15` |
| "⌃⌥⌘⇧3 is unavailable" (key name + " is unavailable"); "unavailable" | Menu row and Settings row note for a refused hotkey | `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:140-143`, `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:45` |
| "Press keys…" | A row's button while it records | `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:47` |
| Refusal messages | "That key cannot be a hotkey.", "… cannot be a hotkey.", "A hotkey needs ⌃ or ⌥.", "A ⌘-only hotkey would take … from every app. Add ⌃ or ⌥.", "… is already used by …." | `Sources/KokoCore/Hotkeys/HotkeyRow.swift:42-68` |
| Key codes of the bindable keys, Esc (0x35) and F1 to F9 (0x7A, 0x78, 0x63, 0x76, 0x60, 0x61, 0x62, 0x64, 0x65) | Carbon key codes (US-layout key positions) | `Sources/KokoPlatform/Hotkeys/Hotkey.swift:31-41` |
| 'KOKO' (0x4B4F4B4F) | Signature on every registered hotkey; presses with another signature are passed on | `Sources/KokoPlatform/Hotkeys/CarbonHotkeyRegistry.swift:14` |

## Divergences

- Issue 13's summary (MVP 01) says the refused-hotkey row names "the conflict"; its notes, and the code, name the key combination.

## Open points

- The key codes are fixed positions (`kVK_ANSI_…`). On a non-US keyboard layout, the physical key behind a letter or a digit may differ from the printed one, and the labels show the US character; the code does not translate, and no check on another layout is recorded (letters sit in the same place on ABNT2, Issue 06 Notes).
- The Debug submenu's hotkey probe registers ⌃⌥⌘1 through the same registry while the hotkey service already holds it. Whether the probe then fails on the real Mac is not settled by the code; the platform check ran before the service existed. See [Menu bar](menu-bar-and-login.md).
