# Sending windows and the global hotkeys

koko is driven from the keyboard through system-wide hotkeys. By default ⌃⌥⌘ and a digit switches workspaces, ⌃⌥⌘⇧ and a digit sends the front window to another workspace, and five more keys create a workspace, toggle build mode, show all, go back to the previous workspace and cycle the windows stacked in a zone. The hotkeys are read from `settings.json` and can be recorded in the Settings window. This file covers the bindings table, where it comes from and how it changes, how the hotkeys come and go, what sending does, and what cycling a zone does. What a switch, a new workspace, build mode and show all then do is described in their own files.

## Behaviors

### The bindings table

`core` · `tested` · `hand-checked`

The default hotkeys:

| Keys | What it does | Described in |
| --- | --- | --- |
| ⌃⌥⌘1 … ⌃⌥⌘9 | Switch to the workspace with that number | [Switching](switching-and-show-all.md) |
| ⌃⌥⌘⇧1 … ⌃⌥⌘⇧9 | Send the front window to the workspace with that number | this file |
| ⌃⌥⌘N | Create a new workspace (name prompt, then build mode) | [Workspaces](workspaces.md) |
| ⌃⌥⌘M | Enter build mode, or leave it while building | [Build mode](build-mode-and-templates.md) |
| ⌃⌥⌘0 | Show all | [Switching](switching-and-show-all.md) |
| ⌃⌥⌘B | Switch back to the previous workspace; again to come back | [Switching](switching-and-show-all.md) |
| ⌃⌥⌘C | Bring forward the next window stacked in the front window's zone | this file |
| Esc (no modifier) | Leave build mode; registered only while building and no name prompt is open | below, and [Build mode](build-mode-and-templates.md) |

Every row but Esc comes from the hotkey settings (next behaviors), so the keys can differ; the digits 1 to 9 of the switch and send families cannot. Return is never registered. No two bindings share a key combination: a set where two would is not used (next behavior). The release gate exercised ⌃⌥⌘N, ⌃⌥⌘M and Esc (item 3), ⌃⌥⌘ digits (item 4), ⌃⌥⌘⇧2 (item 7) and ⌃⌥⌘0 (item 10), and the ledger records it as passed. ⌃⌥⌘B and ⌃⌥⌘C have not been pressed on the real Mac (Issue 07 Comments).

Evidence: `Sources/KokoCore/Hotkeys/HotkeySettings.swift:35-73`, `Sources/KokoCore/Hotkeys/HotkeyBinding.swift:11-14`, `HotkeySettingsTests."the default bindings are today's table"`, `HotkeyBindingTests."⌃⌥⌘0 shows all"`, `HotkeyBindingTests."⌃⌥⌘B switches to the previous workspace"`, `HotkeyBindingTests."⌃⌥⌘C cycles the windows stacked in the front window's zone"`, `HotkeyBindingTests."⌃⌥⌘M toggles build mode"`, `HotkeyBindingTests."no two bindings share a key combination"`, `HotkeyBindingTests."while building only Esc is bound, to leave build mode, and Return is not"`, `EngineHotkeyTests."Esc is registered while building, pressing it leaves build mode, and Return is never registered"`, `.scratch/mvp-01-one-display/spec.md:399-406`, `.scratch/mvp-01-one-display/ledger.md:131`

### The hotkeys come from settings.json

`core` · `tested`

At launch koko reads the hotkeys from the `hotkeys` entry of `settings.json` (see [Persistence](persistence-and-recovery.md)): a modifier set for the switch family and one for the send family, each pressed with the digits 1 to 9, and a whole key combination for each of new workspace, build mode, show all, back and cycle. Modifiers are written as the names `control`, `option`, `command` and `shift`; a key is one character, and a letter written in lowercase is read as its key. A missing entry, or a missing field in it, takes its default. Only the keys that print one character on a US layout can be bound: the letters, the digits and the punctuation keys `` -=[];',./\` ``.

A set of hotkeys is used whole or not at all. When the entry does not decode (an unknown modifier name, a key that is not one character), or the set cannot be used, koko uses the default hotkeys, all of them, and writes a log line saying why (category `settings`). The rest of the file is still read, and the file keeps the hand edit so it can be fixed. A set cannot be used when, in table order, a combination uses a key koko cannot bind, has no modifier but ⇧, has no modifier but ⌘ (with or without ⇧, such as ⌘C or ⇧⌘C, which would take an app shortcut from every app), or is bound twice. A family that collides with the other family or with a single binding counts as one of its digits bound twice. ⌘ with ⌃ or ⌥ is allowed. A change made to the file while koko runs takes effect at the next launch.

Evidence: `Sources/KokoCore/Hotkeys/HotkeySettings.swift:1-33`, `:75-87`, `Sources/KokoCore/Hotkeys/HotkeySettings+Codable.swift:3-24`, `Sources/KokoCore/Hotkeys/KeyCombination+Codable.swift:3-19`, `Sources/KokoCore/Hotkeys/KeyCombination+Modifiers+Codable.swift:3-20`, `Sources/KokoCore/Hotkeys/KeyCombination.swift:36-39`, `Sources/KokoCore/Settings/SettingsCodec.swift:32-68`, `Sources/KokoPlatform/Settings/LiveSettingsFile.swift:50-74`, `HotkeySettingsTests."a family's modifiers apply to all nine digits and each single binding keeps its own combination"`, `HotkeySettingsTests."a combination used twice, an unbindable key, no modifier but shift or only command makes the set invalid"`, `HotkeySettingsTests."command with control or option is a usable hotkey"`, `HotkeySettingsTests."a family on modifiers no other binding uses leaves the digits free for a single binding"`, `HotkeySettingsTests."the bindable keys are the letters, the digits and the US punctuation keys"`, `SettingsCodecTests."the hotkeys are written as modifier names for each family and a key with modifiers for each single"`, `SettingsCodecTests."a hotkey missing from the file takes its default and the others are read as written"`, `SettingsCodecTests."a letter written in lowercase is read as its key"`, `SettingsCodecTests."a hotkey that is not a one-character key with modifier names is the default hotkeys, the rest read"`, `LiveSettingsFileTests."hotkeys written in the file are the ones read at launch"`, `LiveSettingsFileTests."an invalid set of hotkeys is read as the default hotkeys, and the file keeps it"`, `LiveSettingsFileTests."a hand-edited command-only hotkey is read as the default hotkeys, and the rest of the file is kept"`, `LiveSettingsFileTests."a hotkey that does not decode is read as the default hotkeys, and the rest of the file is kept"`, `HotkeyTests."every key a binding can use has a key code"`

### Recording a hotkey in the Settings window

`core` · `tested`

The Settings window lists the hotkeys in table order, one row each: Switch to workspace and Send window to workspace (the families, shown as "⌃⌥⌘ 1–9"), then New workspace, Build mode, Show all windows, Previous workspace and Cycle stacked windows. Clicking a row's button shows "Press keys…" and records the next key press; clicking it again stops. A family row keeps only the modifiers pressed, and the change moves all nine digits; a single row takes the whole combination. Esc alone cancels and keeps the old hotkey. A press is refused, with a red message under the row until the next recording, when:

- the key prints no character, such as an arrow or a function key: "That key cannot be a hotkey."; on a family row too, where the modifiers are recorded by pressing them with a letter;
- the key is not one koko can bind: "… cannot be a hotkey.";
- the combination has no modifier but ⇧: "A hotkey needs ⌃ or ⌥.";
- its only modifier is ⌘, with or without ⇧: "A ⌘-only hotkey would take ⌘C from every app. Add ⌃ or ⌥." (with the combination pressed), on a family row too;
- another row holds it: "⌃⌥⌘N is already used by New workspace."

Recording a row's own combination again is accepted unchanged. While a row records, every koko hotkey, Esc included, is unregistered, so the press reaches the row and switches nothing; key presses that reach the Settings window are swallowed, so ⌘W or ⌘Q are recorded, not acted on. Recording also stops when the window stops being the key window or closes, and when Restore defaults is clicked, and the hotkeys register again.

Evidence: `Sources/KokoCore/Hotkeys/HotkeyRow.swift:1-66`, `Sources/KokoCore/Hotkeys/HotkeyRecording.swift:1-9`, `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:16-30`, `:44-49`, `:72-82`, `Sources/KokoSpaces/SettingsWindowView.swift:69-74`, `:97-149`, `Sources/KokoSpaces/HotkeyRecorder.swift:4-20`, `Sources/KokoPlatform/Hotkeys/Hotkey.swift:57-74`, `Sources/KokoPlatform/Engine/Engine+Settings.swift:46-54`, `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:14-17`, `:79-90`, `HotkeyRowTests."a combination recorded on a single row becomes its binding"`, `HotkeyRowTests."a family keeps only the recorded modifiers and moves all nine bindings"`, `HotkeyRowTests."a combination another binding holds is refused with a message naming it"`, `HotkeyRowTests."a family whose digit a single binding holds is refused naming the single"`, `HotkeyRowTests."recording a row's own combination again is accepted unchanged"`, `HotkeyRowTests."a combination that cannot be registered is refused with why"`, `HotkeyRowTests."a family with no modifier is refused"`, `HotkeyRowTests."a family with command as its only modifier is refused"`, `HotkeyRowTests."command with option is accepted"`, `HotkeyRowTests."a key with no character is refused"`, `HotkeyRowTests."Esc alone cancels the recording"`, `HotkeyRowTests."the rows are listed in table order with their titles"`, `HotkeyRowTests."the rows' combinations together are the bindings table"`, `SettingsWindowModelTests."each hotkey row shows its combination, a family with the digits"`, `SettingsWindowModelTests."the hotkey and restore texts"`, `HotkeyTests."a key event's modifier flags become the hotkey's modifiers and other flags are ignored"`, `EngineHotkeyTests."while a row records every hotkey is released, Esc too, and ending it registers them again"`. The button, the key monitor and the stop on resigning key are SwiftUI and AppKit code no test drives; Issue 14's manual check is still open.

### A recorded hotkey applies at once

`core` · `tested`

An accepted press changes koko's hotkeys at once, without a relaunch: the old table is unregistered and the new one registered, the same path as a grant, and the menu's shortcut texts and the Settings rows follow. Settings that change nothing in the table (a border colour, the inset) register nothing again. Hotkeys changed while koko is untrusted are the ones the next grant registers. Restore defaults (see [Menu bar](menu-bar-and-login.md)) brings back the default table the same way. A set the Engine would refuse (any of the problems above) changes nothing. koko then hands the new settings to `settings.json`, but the file keeps the hotkeys it already holds, so after a relaunch the old ones are back (see "Divergences").

Evidence: `Sources/KokoPlatform/Engine/Engine+Settings.swift:29-44`, `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:79-110`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:155-157`, `:176-178`, `Sources/KokoSpaces/StatusMenu.swift:18-20`, `:84-92`, `EngineHotkeyTests."new hotkeys re-register at once and the old ones are released, without a relaunch"`, `EngineHotkeyTests."a settings change other than hotkeys and a build-mode toggle register the table only once"`, `EngineHotkeyTests."hotkeys changed while untrusted are the ones the next grant registers"`, `EngineHotkeyTests."restoring defaults registers today's table again"`, `EngineSettingsTests."new hotkeys are written, keeping the other settings"`, `EngineSettingsTests."hotkeys that cannot all be registered change and write nothing"`, `StatusMenuModelTests."the shortcut texts follow the hotkeys in the settings"`, `HotkeySettingsTests."a menu takes a letter in lowercase, since an uppercase one adds shift"`

### Hotkeys work from any app and the key never reaches it

`core` · `hand-checked`

The hotkeys are system-wide: they fire whatever app is in front. koko takes the key press, so the focused app never sees it. A press is queued for the Engine behind every event sent before it. The unit tests use a fake registry, so swallowing the key is checked only by hand: the platform check (⌃⌥⌘1 and bare Esc did not reach the focused app) and release-gate item 4 ("the digit never reaches the focused app").

Evidence: `Sources/KokoPlatform/Hotkeys/CarbonHotkeyRegistry.swift:53-63`, `Sources/KokoPlatform/Hotkeys/CarbonHotkeyRegistry.swift:97-101`, `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:130-137`, `Sources/KokoPlatform/Engine/Engine.swift:191-193`, `EngineHotkeyTests.a pressed hotkey becomes its event in the stream`, `.scratch/mvp-01-one-display/issues/07-platform-check-on-this-mac.md:38`, `.scratch/mvp-01-one-display/spec.md:400`

### Hotkeys exist only while koko holds the Accessibility permission

`core` · `tested`

Every binding registers when the permission is granted and unregisters when it is revoked; a new grant registers them again. While koko is untrusted the keys belong to whatever app is in front. If the permission is revoked while building, Esc is unregistered too and comes back with the next grant if build mode is still on. See [Permissions](permissions-and-setup.md).

Evidence: `Sources/KokoPlatform/Engine/Engine+Trust.swift:18-31`, `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:57-77`, `:92-116`, `EngineHotkeyTests.the hotkeys register on the grant edge and unregister on revocation`, `EngineHotkeyTests.a revocation while building unregisters Esc and the next grant registers it again`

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

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:37-48`, `SendTests.sending moves the front window to the workspace at its frame, parks it and focuses the next most recently focused member`, `SendTests.two windows of one app sent to different workspaces stay apart and each comes back at its own frame`, `SwitchTests.after two windows are sent to a workspace, a switch to it focuses the last one sent`

### Which window counts as the front window

`core` · `tested`

The front window is the active workspace's most recently focused member, not whatever macOS has in front. koko updates it when a member window gets focus (⌘Tab, a click, the Dock), when a switch focuses a member, and when a send moves focus on. Focusing a window koko does not manage (a dialog, a panel, koko's own name prompt, or a window on another display) leaves it unchanged, so ⌃⌥⌘⇧n then sends the managed window you focused before. The most recently focused member is saved with the workspace and survives a relaunch.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:25-31`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:25-41`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:64-72`, `Sources/KokoCore/Workspace/Workspace.swift:11`, `ActivatedTests.activated for a shown member only makes it its workspace's most recently focused member`, `ActivatedTests.activated for a window koko does not track changes nothing but the focused window`, `SendTests.two windows of one app sent to different workspaces stay apart and each comes back at its own frame`, `SendTests.after a relaunch, which forgets the focus order, sending focuses the shown member with the lowest key`, `RuntimeStateCodecTests.a state with two workspaces, both placement kinds, two configurations and a parked window round-trips`

### Where focus goes after a send

`core` · `tested`

After the window is parked, koko focuses the member of the active workspace that had focus most recently before it, among the members that are on screen and not left alone. Pressing ⌃⌥⌘⇧n again then sends that one, so repeated presses send windows one after another. When none of the shown members has had focus since koko started, koko focuses the shown member with the lowest window key instead. The focus order is not saved, so this is what happens after a relaunch. With no other shown member, koko gives the keyboard to the desktop (next behavior), so it never stays with the window just parked; the next ⌃⌥⌘⇧n then does nothing until a member of this workspace gets focus.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:49-51`, `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:54-76`, `Sources/KokoCore/Workspace/WorkspaceState.swift:21-24`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:31`, `SendTests."sending moves the front window to the workspace at its frame, parks it and focuses the next most recently focused member"`, `SendTests."after a relaunch, which forgets the focus order, sending focuses the shown member with the lowest key"`, `SendTests."sending the active workspace's last shown member parks it and focuses the desktop"`, `SwitchTests."after two windows are sent to a workspace, a switch to it focuses the last one sent"`

### The desktop takes the keyboard when no shown window is left

`safety` · `tested`

When the last send leaves the active workspace with no shown member, and when a switch lands on a workspace with no shown member (see [Switching](switching-and-show-all.md)), koko focuses the desktop: through Accessibility it makes Finder's desktop Finder's focused element, then activates Finder, so the window Finder makes key is the desktop and no Finder window, parked or not, comes forward. When the desktop refuses, Finder is activated anyway, so the keyboard at least leaves the app whose window was parked, and the refusal is logged as a failed `focusDesktop`. When Finder is not running, nothing happens. The desktop focus runs on its own lane and counts as a focus: it replaces a pending focus of any app, and a newer focus replaces it.

When the window that had focus was not Finder's, koko expects Finder's next activation to be the one its desktop focus causes. That activation switches nothing and focuses nothing, even when it names a Finder window parked in another workspace, so the desk does not jump there. Another app's activation in between leaves the expectation pending. When the window that had focus was Finder's own (or koko does not know which had focus after a switch, for example an untracked window), nothing is expected, since Finder may already be active and no activation would follow; the next activation then switches as usual. During show all nothing is focused.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:78-88`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:173-184`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:19-28`, `:50-53`, `Sources/KokoCore/Workspace/WorkspaceState.swift:38-44`, `Sources/KokoCore/Events/Effect.swift:14-15`, `Sources/KokoPlatform/Engine/EffectDispatcher.swift:15-17`, `:46-47`, `Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:86-90`, `Sources/KokoPlatform/Accessibility/AccessibilityWorker+Windows.swift:53-71`, `Sources/KokoPlatform/Accessibility/AccessibilityElement.swift:109-126`, `SendTests."sending the active workspace's last shown member parks it and focuses the desktop"`, `SendTests."with a Finder window parked in another workspace, the last send focuses the desktop, and Finder's activation naming the desktop focuses and switches to nothing"`, `SendTests."the activation that follows Finder's, of a Finder window parked in another workspace, switches nothing and focuses nothing"`, `SendTests."another app's activation before Finder's leaves the Finder activation pending"`, `SendTests."sending a Finder window as the last shown member leaves the next activation free to switch"`, `EngineEffectsTests."sending the last shown window away parks it and focuses the desktop"`, `EngineEffectsTests."with a Finder window parked in another workspace, the last send focuses the desktop and never that window"`, `EngineDispatchTests."a desktop focus drops the pending focus of another app"`, `EngineDispatchTests."a newer focus drops the pending desktop focus"`. The Accessibility writes run only on the real Mac (the tests use the fake window system); `scripts/smoke.sh prompts` checks the window holding the keyboard, but its run after install, with a Finder window parked in workspace 2, is still open (Issues 02 and 16).

### Sending to a workspace that does not exist, or to the active one

`corner case` · `tested`

With a front window, a digit no workspace has shows "No workspace n" and changes nothing. The digit of the active workspace changes nothing and shows nothing. A workspace without a number cannot be a target.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:32-35`, `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:91-93`, `SendTests.sending to a number no workspace has announces it and changes nothing`, `SendTests.sending to the active workspace changes nothing`

### No front window, or a front window that is left alone

`corner case` · `tested`

A send does nothing, silently, when the active workspace has no most recently focused member, or that member's window is minimized, in native fullscreen or its app hidden (left alone), or is not on screen. The workspace has no most recently focused member right after its front window closed or moved to another display, until another member gets focus; a send then does nothing even though other members are on screen. This check comes before the target check, so in these cases a digit with no workspace behind it shows no "No workspace n" either. Only the "no most recently focused member" case is tested; the left-alone case and the missing announcement are read from the code.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:25-34`, `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:27-39`, `SendTests.with no tracked front window sending changes nothing`

### Sending during show all

`corner case` · `tested`

During show all the membership moves at once, but the window stays on screen and koko focuses nothing. When show all ends with a switch, it is parked unless the switch goes to the workspace it was sent to; the test ends show all with a switch to the workspace you were on, which parks it. See [Show all](switching-and-show-all.md).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:46`, `ShowAllTests.sending the front window during show all moves its membership and parks it only when show all ends`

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

When a binding cannot be registered (for example because another app holds that key combination), the other hotkeys still register, the menu shows a disabled row naming the key, such as "⌃⌥⌘⇧3 is unavailable", and the Settings window shows "unavailable" in red on the row that binds it (a family row when any of its nine digits failed). The failure is also logged with its status code. The rows disappear when the hotkeys stop on revocation, and they are kept while a Settings row records. koko tries again on the next grant and whenever the table changes (a recorded hotkey, Restore defaults); it does not notice when the other app lets the key go.

Evidence: `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:34-37`, `:71-77`, `:92-110`, `Sources/KokoPlatform/Hotkeys/CarbonHotkeyRegistry.swift:56-60`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:140-143`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:190`, `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:21-23`, `:80-81`, `Sources/KokoSpaces/SettingsWindowView.swift:105-108`, `EngineHotkeyTests."a hotkey that fails to register is listed as unavailable until the service stops"`, `EngineHotkeyTests."a recorded hotkey the system refuses is listed as unavailable until defaults are restored"`, `StatusMenuModelTests."a hotkey that failed to register shows as a disabled row naming its key combination"`, `SettingsWindowModelTests."a row is unavailable when any of its combinations failed to register"`

### Esc that cannot be registered

`corner case` · `untested`

If Esc fails to register on the way into build mode, nothing tells you: it gets no menu row (the menu lists only the table's bindings that failed at the grant). Done and ⌃⌥⌘M still leave build mode.

Evidence: `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:118-128`

### Cycling the windows stacked in a zone

`core` · `tested`

Several windows can share a zone: the front one shows and the others hide behind it. ⌃⌥⌘C brings forward the next one. The front window is the active workspace's most recently focused member, as for a send, and its zone is its placement for the current display configuration. The zone's other members that are shown and not left alone are taken in ascending window key, a fixed order that roughly follows the order the windows were first seen (members keep no order of entry), and the first one after the front window is focused, wrapping around to the lowest key. Focusing raises it and makes it the most recently focused member, so the next press goes on from there. A window of the zone that is left alone is skipped. Nothing happens when there is no front window, when it is not tracked, when it is free, or when it is alone in its zone, nor before the first launch.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Cycle.swift:1-29`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:53-54`, `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:54-76`, `CycleZoneTests."in a zone of three each press focuses the next window by key and wraps around"`, `CycleZoneTests."the next window is found from the front one, wherever it is in the order"`, `CycleZoneTests."a window of the zone that is left alone is skipped"`, `CycleZoneTests."with the front window alone in its zone, free, or none, nothing changes"`, `CycleZoneTests."before the first launch nothing changes"`, `HotkeyBindingTests."⌃⌥⌘C cycles the windows stacked in the front window's zone"`. Not pressed on the real Mac (Issue 07 Comments).

## Not covered

- Changing the hotkeys by hand in `settings.json` while koko runs. What happens instead: the file is read at launch only, so the edit applies after a relaunch. (Why: the owner chose launch-time reading, Issue 11; the Settings window is the live path.)
- Keeping hotkeys recorded in the Settings window after a relaunch. What happens instead: they apply at once, but `settings.json` keeps the hotkeys it held, so the next launch has the old ones (see "Divergences").
- Hotkey labels that follow the keyboard layout. The menu and the Settings rows print the US character of each key position; on another layout the key you press may print something else. (Why: key codes are US positions, `work/14/review.md` finding 6.)
- Binding a key that prints no character, such as F1 or an arrow, or a non-US key. Refused on every row. (Why: only the US one-character keys have a key code; owner's decision, `work/14/review.md` finding 3.)
- Sending a window from the menu or by URL, to a workspace without a number (the tenth and later), or to a new workspace. There is only the send family with a digit; the `koko://switch` URL only switches. (Why: not built.)
- Send and follow: a send keeps you on the current workspace; there is no hotkey that sends the window and switches with it. (Why: out of MVP 02 scope.)
- Sending a window that is not managed, minimized, fullscreen or hidden. Nothing happens, with no message. (Why: only managed windows can be members; see [Eligibility](eligibility-and-first-launch.md).)
- Naming the app that holds a refused hotkey. The menu row and the Settings row name only the key combination. (Why: not built; `RegisterEventHotKey` reports only a status.)
- Picking up a refused hotkey once the other app frees it. That needs a revoke and re-grant, a change to the hotkeys, or a relaunch. (Why: not built.)
- Hotkeys to put a window in a zone. (Why: not built. The UX decisions drop Plonk's ⌃⌥ and ⌃⌥⇧ zone hotkeys; `docs/decisions/ux-decisions.md:12`.)
- Cycling in most-recently-used order. ⌃⌥⌘C goes by window key. (Why: the owner chose a fixed order, Issue 07; an order of entry would need a new persisted field.)
- Hand checks still open from MVP 02: pressing ⌃⌥⌘B and ⌃⌥⌘C on the real Mac (Issue 07); Issue 14's check (change the switch modifier and use it, record a duplicate, restore defaults); `scripts/smoke.sh prompts` after install with a Finder window parked in workspace 2 (Issues 02 and 16).

## Multiple displays

- The hotkeys themselves are system-wide and do not depend on displays; neither do recording, validation or Restore defaults. No test uses more than one display for registration. No hand check with multiple displays recorded.
- Front window: only windows on the main display are tracked, so a window on another display can never be the front window. Focusing one leaves the previous main-display member as the front window, and ⌃⌥⌘⇧n sends that one. If you move the front window itself to another display (by dragging it there or otherwise), koko stops tracking it and the workspace has no front window, so ⌃⌥⌘⇧n and ⌃⌥⌘C do nothing until another main-display member gets focus. After a send, focus moves only to a main-display member. No test uses more than one display for this. No hand check with multiple displays recorded.
- The sent window is parked at the main display's parking corner, chosen so no other display touches it (see [Parking](parking-and-rescue.md)). Its free placement in the target names the main display. No test uses more than one display for sending; the core random-sequence test sends under one-, two- and three-display setups but checks only the invariants. No hand check with multiple displays recorded.
- The target gets a placement only for the current display configuration, while the window loses its placements in the source for every configuration. What the target then does with it under another display configuration is in [Displays](displays.md). No test uses more than one display configuration for sending. No hand check with multiple displays recorded.
- Desktop focus: there is a desktop on every display, and which display's desktop takes the keyboard is not known; the tests use one display and the fake window system. Not hand-checked (Issue 16 Notes).
- Cycling a zone uses the zones of the current display configuration on the main display only. The cycle tests use one display. Not hand-checked.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:38-48`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:29-36`, `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:27-39`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:59-60`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:189-191`, `Sources/KokoCore/Parking/ParkingGeometry.swift:24-44`, `Sources/KokoCore/Workspace/WorkspaceState+Cycle.swift:14-15`, `Tests/KokoCoreTests/Support/RandomEvents.swift:79-102`, `Tests/KokoCoreTests/Support/RandomEvents.swift:145-172`

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| ⌃⌥⌘ (control, option, command) | Default modifiers of every table hotkey; ⇧ added for sends | `Sources/KokoCore/Hotkeys/HotkeySettings.swift:20`, `:37-44` |
| N, M, 0, B, C | Default keys of new workspace, build mode, show all, back and cycle | `Sources/KokoCore/Hotkeys/HotkeySettings.swift:40-44` |
| Digits 1 to 9 | Workspace numbers reachable by hotkey; a family records only its modifiers | `Sources/KokoCore/Hotkeys/HotkeySettings.swift:58`, `Sources/KokoCore/Hotkeys/HotkeyRow.swift:21-24` |
| Letters, digits and `` -=[];',./\` `` | The keys a hotkey can use | `Sources/KokoCore/Hotkeys/KeyCombination.swift:39` |
| Esc (no modifier) | Leaves build mode; not a setting | `Sources/KokoCore/Hotkeys/HotkeyBinding.swift:14` |
| "No workspace n" | HUD text for a digit with no workspace | `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:90-93` |
| "⌃⌥⌘⇧3 is unavailable" (key name + " is unavailable"); "unavailable" | Menu row and Settings row note for a refused hotkey | `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:140-143`, `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:45` |
| "Press keys…" | A row's button while it records | `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:47` |
| Refusal messages | "That key cannot be a hotkey.", "… cannot be a hotkey.", "A hotkey needs ⌃ or ⌥.", "A ⌘-only hotkey would take … from every app. Add ⌃ or ⌥.", "… is already used by …." | `Sources/KokoCore/Hotkeys/HotkeyRow.swift:41-64` |
| Key codes of the bindable keys and Esc (0x35) | Carbon key codes (US-layout key positions) | `Sources/KokoPlatform/Hotkeys/Hotkey.swift:31-41` |
| 'KOKO' (0x4B4F4B4F) | Signature on every registered hotkey; presses with another signature are passed on | `Sources/KokoPlatform/Hotkeys/CarbonHotkeyRegistry.swift:14` |

## Divergences

- Issue 11 reads the hotkeys from `settings.json` at launch, and the MVP 02 spec puts the Settings window's values, recorded hotkeys included, in that file (`.scratch/mvp-02-daily-polish/spec.md:13`); Issue 13 says its values are saved there. The Engine hands them to `LiveSettingsFile.save`, which writes only the templates over what the file holds (it was built for Issue 09, so a hand edit survives a template save). The file is readable after the first launch, so recorded hotkeys, and Restore defaults, are lost at the next launch. `EngineSettingsTests` record the settings handed to a fake save, so no test catches it. Once the file decodes, `onDisk.templates = settings.templates` is the only value taken from the settings given (`Sources/KokoPlatform/Settings/LiveSettingsFile.swift:83-89`, `Sources/KokoSpaces/KokoSpacesApp.swift:57`, `Sources/KokoPlatform/Engine/Engine+Settings.swift:56-64`).
- Issue 13's summary (MVP 01) says the refused-hotkey row names "the conflict"; its notes, and the code, name the key combination.

## Open points

- Whether Finder accepts its desktop as the focused element on the real Mac is not settled: both attributes read as not settable while the desktop already has focus, so only a run tells (`Sources/KokoPlatform/Accessibility/AccessibilityElement.swift:109-117`). The smoke check that would show it is still open (Issue 16).
- The key codes are fixed positions (`kVK_ANSI_…`). On a non-US keyboard layout, the physical key behind a letter or a digit may differ from the printed one, and the labels show the US character; the code does not translate, and no check on another layout is recorded (letters sit in the same place on ABNT2, Issue 06 Notes).
- The Debug submenu's hotkey probe registers ⌃⌥⌘1 through the same registry while the hotkey service already holds it. Whether the probe then fails on the real Mac is not settled by the code; the platform check ran before the service existed. See [Menu bar](menu-bar-and-login.md).
