# koko.spaces: drive surfaces and oracles for a real E2E suite

Source read at `main` 08f8a85. Read-only research; nothing was run against koko except `ls`, `cat`, `jq` on the Application Support folder.
Paths are relative to the repo root. "Folder" = `~/Library/Application Support/dev.diegorv.koko-spaces/` (named by bundle id `dev.diegorv.koko-spaces`, `Sources/KokoSpaces/KokoSpacesMain.swift:12`, `Sources/KokoPlatform/RuntimeState/LiveRuntimeStateFile.swift:16`).

Key facts first:
- There is exactly ONE URL route (`koko://switch`), NO AppleScript dictionary (no `.sdef`, no `NSAppleScriptEnabled` in `Bundle/Info.plist`), ONE CLI subcommand (`koko state`), and NO env var, flag or argument that moves the state folder or turns on a test mode (grep of `Sources/` for `environment[`, `CommandLine`, `KOKO_` finds only `KokoCLI` and `scripts/smoke`). A second copy with another bundle id would have its own folder, but `SingleInstance` keys on the bundle id, so one koko per bundle id.
- The events log is the unified log (`os.Logger`), NOT a file. Level `.info`: not persisted by default, visible only while `log stream --level info` runs (or `log show --info` shortly after).
- No accessibility identifiers anywhere in the UI (`grep accessibilityIdentifier Sources` is empty). Drivers target menu/button titles and window titles.
- koko needs Accessibility trust to do anything (URL and hotkeys are dropped while untrusted).

## 1. Drive surfaces

| Action | Mechanism | Needs keyboard focus? | file:line |
|---|---|---|---|
| Switch display D to workspace N (1..9) | `open "koko://switch?number=N&display=<key %-encoded>"` (display optional; `#` MUST be `%23`) | No (LaunchServices to koko; works with any app focused) | `Sources/KokoCore/Events/SwitchURL.swift:11-32`, `Sources/KokoSpaces/AppDelegate.swift:27-42`, `Bundle/Info.plist:21-30` |
| Switch (target display = focused display) | same URL without `display=` | No, but "target display" is state-dependent (last focused window/click), so always pass `display=` | `SwitchURL.swift:23-32`, `Sources/KokoCore/Workspace/WorkspaceState.swift:94` |
| Switch to N / back / send / zone / new workspace / build mode / show all / cycle zone / cycle variant / move workspace to next-prev display | Carbon global hotkeys, defaults hyper = control+option+command: +1..9 switch, +shift+1..9 send, +F1..F9 zone, +N new, +M build, +0 show all, +B back, +C cycle zone, +L cycle variant, +right/left move workspace | No window focus (global Carbon hotkeys), but needs synthesized key events (System Events `key code`, or CGEvent). Send/zone/cycle act on the FRONT window, so they depend on which window is focused | `Sources/KokoCore/Hotkeys/HotkeySettings.swift:78-101`; smoke precedent `scripts/smoke/kk.py:35,317` |
| Quit koko cleanly (unparks every window, then exits, 3 s timeout) | Apple Event `quit`: `osascript -e 'tell application id "dev.diegorv.koko-spaces" to quit'` (generic NSApplication quit, no sdef needed) or menu "Quit koko.spaces" | No | `Sources/KokoPlatform/Engine/Engine+Termination.swift:6`; `scripts/install.sh:52`; `scripts/smoke/kk.py:271-282` |
| Launch koko | `open ~/Applications/koko.spaces.app` (or `open -b dev.diegorv.koko-spaces`). LSUIElement app: no Dock icon, menu-bar only | No | `scripts/install.sh:76`, `Bundle/Info.plist:38-39` |
| Second launch while running | hands over via distributed notification `dev.diegorv.koko-spaces.show`; the new process exits (shows setup window only if untrusted) | No | `Sources/KokoPlatform/Launch/SingleInstance.swift`, `LiveInstanceDetector.swift:8,25` |
| Status menu rows: workspace rows ("<n> · <name> · <k> windows"), "New Workspace", "Arrange This Workspace", "Show All Windows", "Rename…", "Delete Workspace" submenu (row per workspace) then alert buttons "Delete"/"Cancel", "Settings…", "Quit koko.spaces", "Accessibility Permission Needed", "N Hotkeys Unavailable…" | System Events UI scripting: `tell process "KokoSpaces"`, `click menu bar item 1 of menu bar 2`, then `click menu item "<title>" of menu 1 of ...` (a real click, no key). Titles are constants | No keyboard; needs the Accessibility grant for the driving process (and Automation for System Events) | `Sources/KokoSpaces/StatusMenu.swift:23-90`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:100-114,226`; precedent `scripts/smoke/kk.py:686-700` |
| Debug submenu: "Register hotkeys" (registers ⌃⌥⌘1 and bare Esc for 10 s, HUD reports a press), "Listen to the mouse" (10 s, HUD reports counts), "Move the front window" (moves front tracked window +20 pt and back) | Menu click as above | No | `Sources/KokoSpaces/DebugMenu.swift:22-27`, `Sources/KokoPlatform/Debug/DebugProbes.swift:12-18,55-120`. Always compiled in (no `#if DEBUG`); enabled only when trusted |
| Build mode: enter/leave | menu "Arrange This Workspace", hotkey ⌃⌥⌘M, panel "Done" button | No for menu/button | `StatusMenu.swift:56-60`, `BuildModePanelView.swift:63` |
| Build panel: pick template (Full, Halves, Thirds, 60 / 40, 40 / 60, Quarters, Priority, plus user templates) | click the tile button; its AX name is the caption text (template name) | No (panel is non-activating) | `Sources/KokoCore/Zones/BuiltInTemplates.swift:10-24`, `Sources/KokoSpaces/BuildModePanelView.swift:158-170` |
| Build panel: variant chips, "New variant…", context menu Rename…/Delete… (right-click), template context menu Rename…/Overwrite with These Zones…, "Delete workspace…", "Save as template…", accordion segmented pickers per zone (labels "Zone N"; segments Off, ↔, ↕), "Name" text field | AX click/press; right-click for context menus | Clicking the Name field makes the panel key (typing needs it) | `BuildModePanelView.swift:41,63,75-98,102-136,138-156` |
| Name prompt (new workspace, Rename…, Save as template, Rename template, New variant, Rename variant) | NSPanel titled "New workspace" / "Rename workspace" / "Save as template" / "Rename template" / "New variant" / "Rename variant"; headline text e.g. "Name the new workspace"; TextField "Name"; buttons "Create"/"Rename"/"Save"/"Add" and "Cancel" (Esc = cancel action). AX `set value` on the text field then press the confirm button avoids typing | The panel makes itself key on open (Spotlight-style) so keystrokes reach it; with AX set-value + button press no keystrokes are needed | `Sources/KokoSpaces/NamePromptController.swift:70-87`, `NamePromptView.swift:41-69,93-111` |
| Delete a workspace | menu Delete Workspace > row, or panel "Delete workspace…", then NSAlert button "Delete" (alert at screen-saver+2 level, `NSApp.activate()`) | No (button press via AX) | `Sources/KokoSpaces/DeleteConfirmation.swift:11-21`; `kk.py:691-720` |
| Settings window pages General / Hotkeys / Apps / Displays / Appearance (launch at login checkbox, hotkey recorder, app rules, preferred display per workspace, focus border colour/width, bar inset, accordion padding, restore defaults) | menu "Settings…" (⌘,) then AX | Hotkey recorder needs real key presses; rest AX | `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:18-50`, `Sources/KokoSpaces/SettingsWindowView.swift:234` |
| Move a window to a display/place, focus, close, minimize | NOT koko: `scripts/smoke/ax.swift` (`ax window <CG id> move x y\|close\|focus\|minimize\|unminimize`) drives the apps under test via AX, bypassing the keyboard | No keyboard (AX), needs AX trust for the tool | `scripts/smoke/ax.swift` header; `kk.py:333-373` |
| Open test windows | `open -na`, `osascript` per app; recorded in `.build/smoke/owned.json` | No | `kk.py:404-470`; `scripts/smoke.sh` setup/teardown |
| Pre-seed configuration | edit `settings.json` / `state.json` while koko is QUIT, then launch (both read once at launch) | n/a | section 4 |

Existing in-repo harness to reuse or mimic: `scripts/smoke/kk.py` (`switch`, `relaunch`, `osa`, `menu_click`, `click_alert_button`, `wait`, `koko_state`, `snap`, `ax`), `scripts/smoke.sh`.

## 2. Oracles

| Question | Source | Latency / lag caveats | file:line |
|---|---|---|---|
| Which workspace does each display show? | `koko state` -> `displays[].activeWorkspace` (workspace id) joined to `workspaces[].number`; or `snapshot.json` `displays[].active` | State write is awaited before the event's effects (ADR-0005), so it lands at (or just before) the on-screen move; snapshot follows the state write and is skipped if unchanged. Poll with timeout (smoke uses 4 s / 50 ms) | `Sources/KokoCore/ReadModel/ReadModel.swift:156-163`; `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:38-42,95-110` |
| Which windows (app, bundle id, display, title) are in which workspace; zone vs free; zone id | `koko state` `workspaces[].windows[]` | Reads `state.json` only; works while koko is not running (then = last seen). Window TITLE-only changes are written ~3 s late (`titleWriteDelay`); everything else immediately | `ReadModel.swift:46-78,164-193`; `Engine+RuntimeState.swift:8,44-48`; `KokoCommand.swift:14-30` |
| Zone layout per workspace (fractions of visible frame, accordion mark, seated apps) | `koko state` `workspaces[].zones[]` | Layout of the current display configuration only; `display` is null for a hidden workspace | `ReadModel.swift:82-113` |
| Display list, frames, main flag | `koko state` `displays[]` (id `<uuid>#<index>`) | Order: main first, then by x, y | `ReadModel.swift:19-43` |
| Is koko running / ready / which pid? | `snapshot.json` `ready`, `pid` (check pid alive); `osascript 'application id "dev.diegorv.koko-spaces" is running'`; `pgrep -f koko.spaces.app/Contents/MacOS/KokoSpaces` | `ready` false until first `launched` event. `state.json.cleanShutdown` is false while running, true after a clean quit | `Sources/KokoCore/BarSnapshot/BarSnapshot.swift:112-137`; `Sources/KokoCore/Workspace/WorkspaceState.swift:6` |
| Which display has focus? | `snapshot.json` `focused` (workspace id the focused display shows) | Written only on snapshot-change; a click on the other display writes the snapshot alone | `BarSnapshot.swift:122-127`; `Engine+RuntimeState.swift:49-58` |
| Which apps are in each workspace (bundle id + name)? | `snapshot.json` `workspaces[].apps[]` | No titles, no zones; written only on non-title changes | `BarSnapshot.swift:150-160` |
| What did koko do for a switch/hotkey/event, in what order, was it dropped? | Events log (section 5) | `.info`: only while streaming. Start `log stream` BEFORE driving; stream startup takes a moment | `Sources/KokoPlatform/Engine/EventLogLine.swift`; spec `docs/spec/persistence-and-recovery.md:207-223` |
| Was a switch URL dropped (not a switch URL, or untrusted)? | `log stream --predicate 'subsystem == "dev.diegorv.koko-spaces" AND category == "url"'` (notice level, kept in the persisted log; includes the URL text, public) | notice level persists in `log show` | `AppDelegate.swift:30,34` |
| Did a hotkey fire? | events line `hotkey switchToNumber 3` then `#n switchToNumber 3 ...` | as above | `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:136-137` |
| Was a re-park dropped? | events line `dropped park of window 7: move pending` | as above | `Sources/KokoPlatform/Engine/EffectDispatcher.swift:119-128` |
| Did the HUD show, on which screen? | events line `announce on <screen localizedName>`; TEXT is `.private` (shows `<private>` unless private data is enabled on the Mac) | The text cannot be read from the log by default; see gaps | `Sources/KokoPlatform/HUD/LiveHUD.swift:36-37`, `EventLogLine.swift:49-58` |
| Why did settings/state fail to load? | log category `settings` (error, public type+code, hotkey/variant decode reasons), `runtime-state`, `trust`, `launch`, `app`, `login-item`, `bar-snapshot`, `effects` | error level persists | `Sources/KokoPlatform/Settings/LiveSettingsFile.swift:58-77,129-135`; `Engine+RuntimeState.swift:9-10`; `Engine+Trust.swift:5,19,31` |
| Was an unreadable `state.json`/`settings.json` set aside? | file `state.json.bad` / `settings.json.bad` appears; koko starts fresh | at launch | `Engine+RuntimeState.swift:15-29`, `LiveSettingsFile.swift:101-114` |
| Tracked windows (app · title · CG window id · workspace) | Debug submenu rows (menu read via AX) | Live in-memory state, no write lag | `Sources/KokoCore/Debug/DebugWindowList.swift:11-47`, `DebugMenu.swift:13-21` |
| Status-menu label (which workspaces shown, warning) | AX label of the menu bar item: `koko.spaces, <label>` (+ `Accessibility Permission Needed` when warning) | live | `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:129-132`, `StatusMenuLabel.swift:18-19` |
| Is the build panel / name prompt open, which kind, what text | AX: windows of process "KokoSpaces": titles "Build mode", "New workspace", "Rename workspace", etc.; headline Text; Done/Create buttons; text field "Name" value | live | `BuildModePanelController.swift:55`, `NamePromptController.swift:70-78` |
| Where is each window physically (parked vs visible, frame) | NOT koko: CoreGraphics window list / AX (`scripts/smoke/probe.swift`, `ax.swift`; `kk.py` `visible_on`, `parked_window_ids`) | live; the real ground truth for parking | `kk.py:494-600` |
| Which app/window has focus | NOT koko: `ax focused` (front app, bundle id, CG window id) | live | `ax.swift` header |
| Focus border / zone overlay on screen | NOT koko state: overlays are koko's own windows; `kk.py koko_overlays` lists them via CG | live | `kk.py:551` |
| CLI exit status | `koko state`: 0 ok, 1 no/undecodable state.json, 2 usage | n/a | `KokoCommand.swift:28,39-49` |

## 3. `koko state` read model (schemaVersion 5)

Invoke by the real path, bypassing the shell alias: `~/.local/bin/koko` (a symlink made by `scripts/install.sh:66-72` to `~/Applications/koko.spaces.app/Contents/MacOS/koko`; verified on this Mac: `lrwxr-xr-x ~/.local/bin/koko -> /Users/diegorv/Applications/koko.spaces.app/Contents/MacOS/koko`). Use that absolute path (or `command koko` / `\koko`) in scripts. The CLI hardcodes the bundle id folder, reads `state.json` (never writes, no socket), so it does not require koko to be running. Subcommands: only `state` (plus `help`, `--help`, `-h`, `state --help`). Anything else: stderr usage, exit 2. No arguments: usage on stderr, exit 2 (`KokoCommand.swift:39-49`).

Every key is always present; missing values are `null`; keys sorted; pretty-printed. Frames are points, top-left origin of the main display, y down. Zones are fractions of the display's visible frame.

```json
{
  "schemaVersion": 5,
  "displays": [
    { "id": "37D8832A-...#0", "isMain": true,
      "frame": {"x":0,"y":0,"width":1512,"height":982},
      "visibleFrame": {"x":0,"y":54,"width":1512,"height":900},
      "activeWorkspace": 1 }
  ],
  "workspaces": [
    { "id": 1, "number": 1, "name": "Workspace 1",
      "windows": [
        { "app": "Terminal", "bundleId": "com.apple.Terminal",
          "display": "37D8832A-...#0", "title": "~",
          "placement": "zone", "zone": 1 }
      ],
      "zones": [
        { "display": "37D8832A-...#0", "id": 1, "x":0,"y":0,"width":0.5,"height":1,
          "accordion": null, "apps": ["com.apple.Terminal"] }
      ] }
  ]
}
```

Notes: `workspaces[].id` is NOT the number (a test must join `displays[].activeWorkspace` to `workspaces[].id`, then read `.number`); `placement` is `"zone"|"free"|null`; `zone` null unless zone; `accordion` is `"horizontal"|"vertical"|null`; window order = join order; `windows` lists only members that have a tracked window; no CG window id and no frame in the read model. Titles are user data: do not log them in a suite report.

`snapshot.json` (bar contract, protocolVersion 1): `{protocolVersion, pid, ready, active, focused, workspaces:[{id,number,name,apps:[{bundleId,appName}]}], displays:[{id,frame,isMain,active}]}`; `active` = workspace id shown on the main display; `focused` = id shown on the focused display. Observed on this Mac: 7 workspaces, 2 displays.

## 4. Files: shape and what a test may pre-edit

All in the Folder. koko writes atomically. Edit ONLY while koko is quit; both files are read once at launch (a hand edit made while running is overwritten for the fields koko writes, `LiveSettingsFile.swift:83-96`).

`state.json` (runtime state, schemaVersion 6 now; keys: `bootSession, cleanShutdown, desk, displays, nextIDs, schemaVersion, windows, workspaces`; workspaces carry `id, number, name, members, variants, activeVariant, closedAppPolicy`; `desk` = `{shown:{<displayKey>:<wsId>}, previous, returning, view:"normal|building|showingAll"}`). Not a stable format: versions 1-5 are REFUSED (migrations throw), file moved to `state.json.bad`, koko starts fresh (`RuntimeStateCodec.swift:30-36`, `Engine+RuntimeState.swift:15-29`). `windows` records hold a pid/CG id; a record from another boot session or a dead pid is forgotten at launch (`WorkspaceState+Relaunch.swift:62-72`). So do not hand-write windows; delete the file for a deterministic start.

First launch (no `state.json`): koko creates "Workspace 1" (number 1) shown on the main display with a copy of the default template; every other connected display gets an empty workspace; every managed window centred on a display joins the workspace shown there as `free` where it is; nothing moves. Workspaces 2..9 do NOT exist yet (`WorkspaceState+Handle.swift:133-174`). `settings.json` entries `variants["N"]` for N>1 are ignored until workspace N exists (adopt loop only walks existing numbered workspaces, `WorkspaceState+VariantDefinitions.swift:55-70`). I did not verify this by running.
=> Fixture for multi-workspace tests: either create workspaces via ⌃⌥⌘N / menu "New Workspace" + name prompt, or ship a schema-6 `state.json` with workspaces and NO windows (window-less state is safe to hand-write; copy one koko produced).

`settings.json` (schemaVersion 1, `SettingsCodec.swift:13-16`; every key but `schemaVersion` optional, missing = built-in; unknown keys ignored (and dropped on next koko write); bad entries dropped individually):

| Key | Shape | Safe to pre-edit? |
|---|---|---|
| `focusBorderColor` | `"#RRGGBB"` or `#RRGGBBAA`; absent = no border | yes (absent file on first launch gives a default colour) |
| `focusBorderWidth`, `barTopInset`, `accordionPadding` | numbers (padding default 30, must be finite, >= 0) | yes. `barTopInset` shifts all zone math: pin it (this Mac has 54) |
| `templates` | `[{name, zones:[{x,y,w,h}], accordions?}]` | yes |
| `hotkeys` | `{switchModifiers:[...], sendModifiers, zoneModifiers, newWorkspace:{key,modifiers}, buildMode, showAll, back, cycle, cycleVariant, moveWorkspaceToNextDisplay, moveWorkspaceToPreviousDisplay}`; modifiers = `control, option, command, shift` | yes. Invalid/duplicate set falls back to defaults as a whole and logs in category `settings` |
| `variants` | `{"<n>": [{name, zones:[{x,y,w,h}], accordions?, seats?}]}` | yes, for numbers whose workspace exists |
| `appRules` | `[{app:"<bundle id>", workspace:1..9}]`, one per app, first wins | yes. Pushed to the core right after launch |
| `preferredDisplays` | `{"<n>": "<uuid>#<index>"}` | yes; display must be connected to apply |

Missing `settings.json`: koko writes a new one from built-in values; on that first launch it reads `focusBorderColor`/`focusBorderWidth`/`barTopInset` from the old `defaults` domain (a fresh install turns the border on) (`LiveSettingsFile.swift:38-50`, `UserSettings.swift:73-80`). A broken file is moved to `settings.json.bad` and replaced by defaults.

## 5. Events log (Issue 23)

Where: Apple unified logging, subsystem `dev.diegorv.koko-spaces`, category `events`, level `.info`, all fields `privacy: .public` except the HUD text (`EventLogLine.swift:12`; `Sources/KokoPlatform/HUD/LiveHUD.swift:37`; commit 3d31c55 made the HUD text private). Not a file; `.info` is memory-only by default.

Read live (start it before driving):

```
log stream --level info --style compact --predicate 'subsystem == "dev.diegorv.koko-spaces" AND category == "events"'
log show --info --last 1m --predicate 'subsystem == "dev.diegorv.koko-spaces" AND category == "events"'   # after the fact, may be incomplete
```

Line formats (from `EventLogLine.swift`; examples from the spec `docs/spec/persistence-and-recovery.md:215-219`, not captured from a live run):

```
url switchToNumber 9 display 48BEBDA8-...#0            AppDelegate, URL accepted (number + display key only)
hotkey switchToNumber 3                                HotkeyService, binding fired
#12 switchToNumber 3 queued 1 shown [<u1>#0:1 <u2>#0:2] -> [<u1>#0:1 <u2>#0:3] effects 4
#7 observed queued 2 displays changed effects 6        Engine, one per handled event
#8 observed queued 1 displays same effects 0
#13 activated queued 1 effects 0
announce on <screen name>: <private>                   HUD shown (text hidden)
dropped park of window 7: move pending
dropped park of window 7: landed after the observation
```

Semantics: `#n` counts handled events since launch from 0 (`launched` is `#0`); `queued` = events sent and not yet done, this one included (alone = `queued 1`); `shown [...]` is `<displayKey>:<workspace id>` sorted by display key (ids, not numbers!), always present for `switchTo`, `switchToNumber`, `switchToPrevious`, and for any other event only when `shown` changed; `effects` = number of effects the core returned. The kind names: launched, observed, parkLanded, activated, switchTo N, switchToNumber N [display K], switchToPrevious, cycleZone, putFrontWindowInZone N, sendFrontWindow N, newWorkspace, cancelNewWorkspace, setBuildMode true|false, toggleBuildMode, chooseTemplate, setAccordion, setAccordionPadding, appRulesChanged, cycleVariant, moveShownWorkspace, chooseVariant, addVariant, renameVariant, deleteVariant, rename, showAll, delete, pointer, quit. Payloads of rename/template/variant/delete (names, ids) and of observed/pointer are NOT in the line. Zone-size report HUD text, which may name an app, is the one text that can carry app names (private now).

Caveat: spec says the manual live check (Issue 23, with a real `log stream`) was still open when written; the later commit 08f8a85 ("results of the Mac session") may have closed it. No test reads the log itself (`EventLogLine` is tested as strings only).

Other categories: `url` (dropped URLs, notice), `app`, `launch`, `settings`, `runtime-state`, `bar-snapshot`, `trust`, `effects`, `login-item`.

## 6. Install, launch, quit, PATH

- `scripts/install.sh` (human only: keychain + Applications): `scripts/bundle.sh` builds the bundle, codesigns with `KOKO_SIGN_IDENTITY` or the first "Apple Development" identity (never ad hoc, so the Accessibility grant survives), quits a running installed copy with `osascript ... to quit` (waits up to 5 s), `ditto` to `~/Applications/koko.spaces.app`, `open`s it, symlinks `~/.local/bin/koko` -> `.../Contents/MacOS/koko`. Warns if `~/.local/bin` is not on PATH. Bundle id `dev.diegorv.koko-spaces`, executable `KokoSpaces`, version 0.1.0, min macOS 26, `LSUIElement` (`Bundle/Info.plist`).
- Process name for System Events: `KokoSpaces`; menu bar item is `menu bar item 1 of menu bar 2` (`kk.py:37,686`).
- Accessibility must be granted to the installed, signed app; until then the menu shows "Accessibility Permission Needed", URL/hotkeys are dropped, services and launch do not start (`Engine+Trust.swift:10-30`, `AppDelegate.swift:33-35`). A suite cannot grant it.
- Login item: Settings > General "Launch at login", `SMAppService.mainApp`; koko never registers by itself (`Sources/KokoPlatform/LoginItem/LaunchAtLogin.swift`). A test must not leave it toggled.
- Timers that bound latency: window-list check every 2 s (`Engine+Observing.swift:6`), title write delay 3 s, termination timeout 3 s, HUD visible 2.2 s then 0.35 s fade (`LiveHUD.swift:12-13`).
- Debug launch outside the bundle (`swift run`) uses the same bundle id and folder, and hands over to an installed copy if running. So a test build cannot run beside the installed one, nor use a throwaway folder, unless the suite backs up and restores the real Folder.

## 7. Gaps

Reachable only by synthesized keys:
- Hotkey-only actions with no menu/URL equivalent: send front window to workspace N (⌃⌥⌘⇧N), put front window in zone N (⌃⌥⌘F1-F9), back (⌃⌥⌘B), cycle zone (⌃⌥⌘C), cycle variant (⌃⌥⌘L), move workspace to next/previous display (⌃⌥⌘ arrows). (Zone put / send also have no AX path.) Build mode Esc (leave) is a fixed bare-Esc Carbon hotkey registered only while building (`HotkeyBinding.buildMode`). Hotkey Carbon registration of F-keys may need `fn`; unverified.
- "Switch back" via URL is impossible (only `switch?number=`).
- Hotkey recorder in Settings needs real key presses.

Reachable only by pointer drag:
- Snap a window into a zone by dragging (⇧ = free placement), resizing a zone divider, the zone overlay, free-placement drag. `PointerService` uses a listen-only mouse tap on real events (`scripts/smoke/drag.swift`, `pointer.swift` synthesize them). Moving a window into a zone has no AX or URL equivalent in koko; the oracle (`koko state` placement/zone) works though, so the suite can assert results of a drag.

No oracle can see (or only indirectly):
- HUD text (private in the log; the panel is a borderless non-activating NSPanel with no AX name/identifier: would need a screenshot/OCR or enabling private log data on the Mac). Existence and screen are visible, the words are not ("No workspace 9", zone-size report, grant tip).
- Focus border colour/geometry and zone overlay drawing (screenshots only).
- Parked vs visible window geometry: only via CoreGraphics/AX outside koko (parked windows are moved off-screen; read model has no frame or CG id).
- Build-mode panel state beyond what AX shows (selected template is a drawn Canvas, no AX state for "current").
- Window titles stale by up to ~3 s; also "last non-empty title" semantics.
- Per-display `visibleFrame` and the current `focusedDisplay` / target display: not in `koko state` (only `snapshot.focused`, a workspace id).
- Variant list and active variant: in state.json (`workspaces[].variants/activeVariant`) and `settings.json` `variants`, NOT in `koko state`.
- The 2 s window-list check means a window closed outside koko is noticed up to 2 s later; always poll with timeouts, never fixed sleeps.
- Hotkeys availability: only the menu row "N Hotkeys Unavailable…" (and `settings` log lines).
- No koko-side API to inject a fake display layout; multi-display cases need the real desk or `displayplacer` (as the smoke scripts do).
- `koko` CLI has no write command and no `--state-dir`; there is no socket. A test that needs a clean start must move aside the real Folder and restore it (and quit koko first).

Not verified here: nothing was executed (no `log stream`, no URL open, no AX). The `koko` zsh alias was not found in `~/.zshrc`, `~/.zprofile` or `~/.zshenv` (the owner said it exists; it may be in another sourced file); the real binary path above is confirmed via `ls -la`.
