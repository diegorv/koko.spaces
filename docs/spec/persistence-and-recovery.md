# Persistence, relaunch and recovery

koko keeps the whole workspace state in one file on disk and writes it before it moves any window, so quitting koko, a crash, a logout or a reboot never leaves a window stranded off-screen and never loses your workspaces. This file covers that runtime state file, what happens when you quit koko, what the next launch does after a quit, a crash or a reboot, and what happens when the file is damaged. It also covers the user's settings file, `settings.json`, which sits next to it. Reading the runtime state from a script is in [koko state](koko-state.md). Apps quitting or relaunching while koko runs is in [Windows come and go](windows-come-and-go.md).

## Behaviors

### The runtime state file

`core` · `tested`

koko keeps its state in `~/Library/Application Support/dev.diegorv.koko-spaces/state.json` (the folder is named after the bundle id; the same id is used when koko runs outside its bundle). It is pretty-printed JSON with sorted keys and a top-level `schemaVersion`. It holds every workspace (number, name, members, its `variants`, each a name with the zone layout (each zone with its id, its rect and, for an accordion zone, `accordion`: `"horizontal"` or `"vertical"`, left out for an ordinary zone) and placements of each display configuration, with `seats`, the apps seated in each zone as `{"<zone id>": ["<bundle id>", …]}` in seat order, always written (`{}` when nothing is seated), and `activeVariant`, the index of the one it is arranged by now, closed-app policy, most recently focused member), the desk (`shown`, `previous`, `returning` and `held`: the workspace each display shows, the one it showed before its last switch, the one each gone display gets back and the returning one each display took by itself at an unplug and still holds, each keyed by display id; plus the view: normal, build mode or show all, and the build display while building, as a display id; a file without it, written before MVP 03 Issue 14, decodes with none), every tracked window (window key, live binding, bundle id and last title, display, shown frame or parked with its last shown frame, left alone, the top-left macOS reported for it when parked), the displays, the id counters, the boot session and a clean-shutdown flag. The drag in progress, eligibility decisions, the focus order, the focused window, the focused display, an open name prompt and the accordion padding (a setting, sent at each launch) are not saved.

Evidence: `Sources/KokoPlatform/RuntimeState/LiveRuntimeStateFile.swift:12`, `:17`, `Sources/KokoSpaces/KokoSpacesMain.swift:12`, `Sources/KokoCore/Workspace/WorkspaceState.swift:4-43`, `:91-95`, `Sources/KokoCore/Workspace/Desk.swift:3-31`, `Sources/KokoCore/Workspace/TrackedWindow.swift:5-20`, `Sources/KokoCore/RuntimeState/RuntimeStateCodec.swift:24-28`, `LiveRuntimeStateFileTests.the file is state.json in the folder named after the bundle id in Application Support`, `RuntimeStateCodecTests.a state with two workspaces, both placement kinds, two configurations and a parked window round-trips`, `RuntimeStateCodecTests.a schema 2 desk round-trips with shown, previous and returning keyed by display id`, `RuntimeStateCodecTests."a schema 6 state round-trips with one zone layout per arrangement"`, `RuntimeStateCodecTests."seats are written as zone id to bundle ids, an empty object when nothing is seated"`, `RuntimeStateCodecTests.a parked window's reported top-left round-trips, and a state saved before it was kept loads without one`, `RuntimeStateCodecTests.the JSON has a top-level schema version, sorted keys and pretty printing`, `RuntimeStateCodecTests.the drag state and the eligibility decisions are not in the JSON`, `RuntimeStateCodecTests.the focused window is not in the JSON and a decoded state has none`, `RuntimeStateCodecTests.the focused display is not in the JSON and a decoded state has none`

### Written after every change, before any window moves

`safety` · `tested` · `hand-checked`

After each event that changes what the file holds (a switch, a send, a window joining or leaving, a drop, a rename…), koko writes the file and waits for the write to finish before it parks, restores or focuses any window. Writes go one after another, so an older state never lands after a newer one, and each write replaces the file atomically. An event that changes only the focused window, the focused display or the eligibility decisions writes nothing. (The comparison does not leave out the focus order or the name prompt, so an event that changes only those rewrites the file with the same content; nothing visible follows.) Because of this order, a crash at any moment leaves a file that records every parked window.

Evidence: `Sources/KokoPlatform/Engine/Engine.swift:272-282`, `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:37-41`, `:65-82`, `Sources/KokoPlatform/RuntimeState/LiveRuntimeStateFile.swift:28-31`, `Sources/KokoCore/RuntimeState/RuntimeStateChange.swift:16-30`, `EngineRuntimeStateTests.a membership change is written once per event`, `EngineRuntimeStateTests.an observation that changes only the eligibility decisions is not written`, `RuntimeStateCodecTests.a change to the focused window alone is no runtime state change`, `RuntimeStateCodecTests.a change to the focused display alone is no runtime state change`, `EngineRandomSequenceTests.a thousand random steps keep the invariants, touch no window untrusted and write the state before its effects`. Hand check: release gate item 10 (`kill -9`, nothing stranded), `.scratch/mvp-01-one-display/spec.md:405`, passed per `.scratch/mvp-01-one-display/ledger.md:131`.

### Title changes are written a few seconds later

`core` · `tested`

When only window titles change (a terminal running a new command, a browser tab changing), koko writes once, 3 seconds after the first title change, however many titles changed in between (a later title change does not push the write back). The pending title write is done at once when another write comes first, when the screen locks, or when you quit. A crash within those 3 seconds loses only the newest titles; titles play no part in re-matching windows in MVP 01.

Evidence: `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:8`, `:42-52`, `:65-66`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:37-42`, `EngineRuntimeStateTests.a title-only change is written once, after the debounce`, `EngineRuntimeStateTests.a pending title change is written at once when the session locks`, `EngineRuntimeStateTests.a locked session with nothing pending writes nothing`, `EngineRuntimeStateTests.a pending title change is written at once on quit, with the clean-shutdown flag set`

### A write that fails

`corner case` · `tested`

If the file cannot be written (disk full, permissions), koko logs it and keeps running; the next change tries again and catches up. The windows of that event still move, so until the next successful write the file on disk is one step behind.

Evidence: `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:71-78`, `Sources/KokoPlatform/Engine/Engine.swift:272-282`, `EngineBarSnapshotTests.a failed state write is followed by no snapshot, and the next change catches up` (asserts the catch-up; no test asserts that the effects still run after a failed write)

### Quitting koko brings every window back

`core` · `tested` · `hand-checked`

When you choose Quit, koko first restores every parked window to its last shown frame (left-alone windows included), waits for those moves to finish, and only then writes the file with the clean-shutdown flag set. The desk is kept in the file, so the next launch can resume the workspace you were on. A pending title write is cancelled first and folded into that last write. Quitting during show all moves nothing, since nothing is parked. Quit from the menu goes through the same termination path as a logout (below), so the 3-second limit for a hung app applies to it too.

Evidence: `Sources/KokoSpaces/KokoSpacesApp.swift:95-99`, `Sources/KokoSpaces/AppDelegate.swift:16-20`, `Sources/KokoPlatform/Engine/Engine.swift:205-212`, `:265-271`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:141-145`, `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift:18-26`, `RelaunchTests.quit restores every parked window to its last shown frame, sets the clean-shutdown flag and keeps the desk`, `EngineDispatchTests.on quit every restore reaches the window system before the clean-shutdown write`, `EngineRuntimeStateTests.quit handles every queued event, then writes the clean-shutdown flag as true`, `ShowAllTests.quitting during show all keeps every window on screen`. Hand check: release gate item 11, `.scratch/mvp-01-one-display/spec.md:406`.

### Logging out, restarting or shutting down

`core` · `tested` · `hand-checked`

macOS asks koko to quit at logout, and koko handles that exactly like Quit from the menu: it holds termination back until every parked window is restored and the file is written, then lets macOS continue. If an app hangs and its windows cannot be moved, koko gives up after 3 seconds and lets macOS end koko anyway. In that case the clean-shutdown write has not happened, so the file still records the parked windows as parked for the next launch. A title write that was pending at that moment cannot write the quit's state early either.

Evidence: `Sources/KokoSpaces/AppDelegate.swift:16-20`, `Sources/KokoPlatform/Engine/Engine+Termination.swift:6`, `:15-33`, `Sources/KokoPlatform/Engine/Engine.swift:265-271`, `EngineDispatchTests.at logout termination is answered only once the quit restores have completed`, `EngineDispatchTests.at logout with one app hung, termination is answered at the timeout`, `EngineDispatchTests.a title write pending at a quit cut short by a hung app does not write the quit's state`. Hand check: release gate item 12 (logout and reboot with windows parked: none at the park point after login), `.scratch/mvp-01-one-display/spec.md:407`.

### Quitting before koko has launched

`corner case` · `tested`

If you quit before koko has finished its first launch (for example while it still waits for the Accessibility permission), nothing moves and the file is left as it was.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:142`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:8-10`, `RelaunchTests.quit before the first launch changes nothing`

### Quitting while the permission is revoked

`corner case` · `untested`

If you revoke the Accessibility permission and then quit, koko cannot move windows: the restores are dropped, so windows parked at that moment stay parked after koko exits. The file is still written with every window marked as shown and the clean-shutdown flag set. The next launch in the same boot session sees those windows off the main display, counts them as parked again, and resumes the desk from there.

Evidence: `Sources/KokoPlatform/Engine/EffectDispatcher.swift:78-91`, `Sources/KokoPlatform/Engine/Engine+Trust.swift:26-30`, `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift:18-26`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:62-80`

### Relaunching koko in the same boot: windows are re-matched

`core` · `tested` · `hand-checked`

At launch koko reads the file and pairs each recorded window with the windows that exist now, by live binding: the same process id, a process start time within 0.5 s, and the same CoreGraphics window id listed for that process. A matched window keeps its window key, workspace and placement, and its title and frame are refreshed. The windows of an app that is not answering are matched through the CoreGraphics window list alone. A record whose window is gone, or whose app was restarted, is forgotten; any managed window on the main display that koko does not know (including the restarted app's windows) joins the active workspace; if the left mouse button is down when koko launches, these windows join on the first observation after you release it. Workspaces, numbers, names, zone layouts and the desk come back as they were, and the menu shows the same window counts.

Evidence: `Sources/KokoPlatform/Engine/Engine+Launch.swift:19-28`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:4`, `:22-54`, `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:27-39`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:216-219` (mouse button; untested at launch), `RelaunchTests.in the same boot a window whose pid, window id and process start match keeps its membership and placement`, `RelaunchTests.in the same boot a window whose process start differs by more than half a second is dropped`, `RelaunchTests.in the same boot a record whose window is gone is dropped and an unknown managed window joins the active workspace`, `RelaunchTests.in the same boot the windows of an app that is not answering are matched through the window list`, `RelaunchTests.a matched window's title and frame are refreshed from the observation`, `EngineRuntimeStateTests.a relaunch in the same boot reads the runtime state, keeps every window's key and membership, and the menu shows the same counts`. Hand check: release gate items 10 and 11.

### The desk resumes after a quit or a crash

`core` · `tested` · `hand-checked`

After matching, koko looks at where each matched window really is: centred on the main display counts as shown, anywhere else as parked. It then puts only the out-of-place windows right: members of the active workspace found parked are restored to their placement, and other windows found on screen are parked. Windows already where they belong get no move, and left-alone windows keep their state. This is the same whether the last run quit cleanly or crashed: the clean-shutdown flag is cleared at launch but does not change what happens. A relaunch from show all comes back in the normal view of the active workspace; no window or display is focused.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:25-35`, `:50-80`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:120-145`, `RelaunchTests.in the same boot after a crash only out-of-place windows move: active members are restored, others parked`, `RelaunchTests.a launch after a clean quit resumes the same active workspace and parks every non-member`, `RelaunchTests.a relaunch is running again, so the clean-shutdown flag is cleared`, `RelaunchTests.a relaunch starts with no focused window`, `FocusedDisplayTests.a relaunch starts with no focused display`, `ShowAllTests.a relaunch from show all resumes the active workspace in the normal view`. Hand check: release gate items 10 and 11.

### Stray off-screen windows are pulled back at launch

`safety` · `tested` · `hand-checked`

At every launch (after a quit, a crash, a logout or a reboot), a managed window koko does not track whose centre is on no display, for example one an app reopened at the coordinates where koko had parked it, is centred on the main display's visible frame and joins the active workspace there. Windows on a display and left-alone windows are not moved. See [Parking and rescue](parking-and-rescue.md) for the rescue rule while koko runs.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:82-123`, `RelaunchTests.in the same boot an unknown managed window centred on no display is rescued and nothing else moves`, `RelaunchTests.after a reboot a managed window centred on no display is rescued and nothing on screen moves`. Hand check: release gate item 12.

### After the Mac restarts

`core` · `tested` · `hand-checked`

koko reads the boot session from the kernel's boot session uuid, which changes only on a real boot. When the file comes from another boot session, no live binding is trusted: every window record and every member is dropped, along with their placements and each workspace's most recently focused member. Workspaces, their numbers, names and zone layouts, and the desk (which workspace is active) are kept. Every managed window open on the main display then joins the active workspace with a free placement where it is, and nothing is parked or moved, except windows centred on no display, which are rescued. The other workspaces come back empty.

Evidence: `Sources/KokoPlatform/BootSession/BootSessionReader.swift:14-37`, `Sources/KokoSpaces/KokoSpacesApp.swift:51`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:25`, `:43-46`, `RelaunchTests.after a reboot workspaces, numbers, names and zone layouts are kept, every window joins the active workspace, and nothing is returned`, `RelaunchTests.after a reboot a managed window centred on no display is rescued and nothing on screen moves`, `BootSessionReaderTests.the current boot session comes from kern.bootsessionuuid`, `BootSessionReaderTests.the current boot session is the same non-zero id on two calls`, `RandomSequenceTests.random events make windows join, leave, swap tabs, get focus, switch workspaces, by number too, get sent, escape, come back after a crash, a quit or a reboot, drop where they are dragged and follow a new template` (asserts no window record survives a reboot relaunch). Hand check: release gate item 12 (reboot part).

### Logging back in is like a restart for window membership

`corner case` · `untested`

A logout quits every app, so after you log back in the apps run under new processes, even though the boot session is the same. No recorded live binding matches, so every window record is dropped and every window open on the main display joins the active workspace, as after a reboot. Workspaces, names, numbers, zone layouts and the active workspace are kept.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:37-46` (the mechanism is tested by `RelaunchTests.in the same boot a window whose process start differs by more than half a second is dropped`; no test or hand check names the logout-and-login case)

### When the boot session cannot be read

`corner case` · `untested`

If the kernel does not answer or its answer is not a uuid, koko logs an error and uses boot session 0, which no real boot gives. That launch then treats every recorded window as from another boot (the restart behaviour above) and saves boot session 0. If the read fails again at the following launch, 0 matches 0 and the recorded live bindings are trusted as in the same boot.

Evidence: `Sources/KokoPlatform/BootSession/BootSessionReader.swift:17-26`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:25-27`. `BootSessionReaderTests.a malformed string gives nil` covers only the parse; no test drives the fallback to 0.

### A missing, damaged or newer-version file

`safety` · `tested`

With no file, koko starts as on first launch. A file that cannot be read or decoded, including one written by a newer koko with a schema version this build does not know, is moved aside to `state.json.bad` (replacing an older `.bad` copy), and koko starts as on first launch instead of crashing. A file that decodes but has no workspace shown on its main display also starts as a first launch; it is not moved aside, so the first write replaces it. Unknown extra fields are ignored and a missing optional field gets its default; a missing `desk.previous`, `desk.returning` or `desk.held` is an empty map.

This build writes and reads schema version 6, in which each arrangement keeps `seats`, a zone may carry `accordion`, each workspace keeps `variants` and `activeVariant` in place of one set of `arrangements`, and each arrangement holds one zone layout (`zoneLayout`). An older version goes through migration steps in order, and no step converts anything: by owner decision (ADR-0010; owner, 2026-11-21 and 2026-11-22, no compatibility), a version 1 file (what MVP 02 wrote), a version 2 file (what MVP 03 Issues 02 to 11 wrote, with a zone layout per display), a version 3 file (what came before variants, with `arrangements` and no `variants`), a version 4 file (what came before accordion zones) and a version 5 file (what came before seats) are undecodable, so each is set aside as `state.json.bad` and koko starts as on first launch, with every open window in Workspace 1. `settings.json` is a separate file and stays as it is. There is no backup. Rolling back works the same way: an older build cannot read schema 6, so it sets the file aside as `state.json.bad` and starts from zero, and the workspaces built since are lost.

Evidence: `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:16-29`, `Sources/KokoPlatform/RuntimeState/LiveRuntimeStateFile.swift:20-26`, `:33-37`, `Sources/KokoCore/RuntimeState/RuntimeStateCodec.swift:11-22`, `:30-55`, `Sources/KokoCore/Workspace/Desk.swift:23-31`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:13-17`, `EngineRuntimeStateTests.a runtime state that cannot be decoded is set aside under the bad name and koko launches as on first launch`, `EngineRuntimeStateTests.an MVP 02 runtime state, schema 1, is set aside and koko starts from zero with every window in Workspace 1`, `EngineRuntimeStateTests.an Issue 02 to 11 runtime state, schema 2, is set aside and koko runs a first launch`, `EngineRuntimeStateTests."a runtime state from before accordion zones, schema 4, is set aside and koko runs a first launch"`, `EngineRuntimeStateTests."a runtime state from before seats, schema 5, is set aside and koko runs a first launch"`, `RuntimeStateCodecTests."this build writes schema 6, and a schema 5 file, from before seats, is undecodable"`, `RuntimeStateCodecTests."a schema 4 file, from before accordion zones, is undecodable"`, `RuntimeStateCodecTests."an accordion zone writes its direction and an ordinary zone has no accordion key"`, `RuntimeStateCodecTests.a schema 1 file, an MVP 02 state, is undecodable`, `RuntimeStateCodecTests.this build writes schema 3, and a schema 2 file, an Issue 02 to 11 state, is undecodable`, `RuntimeStateCodecTests.a schema 2 desk with no previous or returning decodes them as empty maps`, `LiveRuntimeStateFileTests.before the first write there is nothing to read`, `LiveRuntimeStateFileTests.setting the file aside keeps its bytes under the bad name, replacing an older copy`, `RelaunchTests.a persisted state without its active workspace launches as a first launch`, `RuntimeStateCodecTests.a schema version other than the current one, with no migration to it, is undecodable`, `RuntimeStateCodecTests.content that is not a runtime state is undecodable`, `RuntimeStateCodecTests.an unknown extra field is ignored`, `RuntimeStateCodecTests.a missing optional field decodes to its default`, `RuntimeStateCodecTests.an older file goes through each migration step in order before it is decoded`

### The settings file

`core` · `tested`

koko keeps the user's settings in `settings.json`, next to `state.json` in `~/Library/Application Support/dev.diegorv.koko-spaces/`. It is pretty-printed JSON with sorted keys: a top-level `schemaVersion`, then `focusBorderColor` (a hex string, left out when there is no border), `focusBorderWidth`, `barTopInset`, `accordionPadding` (points; a missing, negative or non-finite value reads as 30), `templates` (each a name, its zones as fractions, in the order saved, and `accordions` when a zone is marked: `[{"zone": 2, "direction": "vertical"}]`, the zone by its number from 1; an entry that does not decode, names no zone or repeats one is dropped and the template keeps its zones), `hotkeys` (see [Send and hotkeys](send-and-hotkeys.md)), `variants` (next behavior), `appRules` (the app rules in the order added, each `{"app": "com.google.Chrome", "workspace": 2}`, with `"switch": true` only for a switch rule, a missing key reading false; see [Windows come and go](windows-come-and-go.md#a-ruled-apps-new-window-opens-in-its-workspace)) and `preferredDisplays` (an object from a workspace number as a string to a display's `<uuid>#<index>` key, e.g. `{"4": "D4E2A7C9-…#0"}`; see [Displays](displays.md#a-hidden-workspace-may-prefer-a-display)). Every entry but `schemaVersion` may be missing and then takes its built-in value: no border, a width of 3, no inset, a padding of 30, no templates, the default hotkeys, no variants, no app rules, no preferred displays. These two are added keys, so the schema version stays 1, and koko hands them to the core right after each launch and on every change; a hand edit while koko runs applies at the next launch. Unknown entries are ignored. The version is read first; an older one would go through migration steps in order, but this build has none and reads and writes only version 1. koko reads the file once, at launch, before it builds anything else, so a hand edit made while koko runs applies at the next launch. Writes are atomic.

Evidence: `Sources/KokoPlatform/Settings/LiveSettingsFile.swift:5-23`, `:36-75`, `:110-120`, `Sources/KokoCore/Settings/SettingsCodec.swift:3-68`, `Sources/KokoCore/Settings/UserSettings.swift:3-31`, `Sources/KokoCore/Settings/UserSettings+Codable.swift:1-46`, `Sources/KokoSpaces/KokoSpacesApp.swift:30-37`, `LiveSettingsFileTests.the file is settings.json next to state.json`, `SettingsCodecTests.settings round-trip`, `SettingsCodecTests.the built-in settings are no border, a width of 3 and no inset`, `SettingsCodecTests.the file holds the schema version and the colour as a hex string, opaque without the alpha pair`, `SettingsCodecTests.each template is written as its name and its zones as fractions, in order`, `SettingsCodecTests."a template's accordions are written as zone numbers and directions, and none leaves the key out"`, `SettingsCodecTests."an accordion entry that does not decode, names no zone or repeats one is dropped, the rest read"`, `SettingsCodecTests."an accordion padding that is missing, negative or not finite reads as 30"`, `SettingsCodecTests."the accordion padding is written and read back, and the schema version stays 1"`, `SettingsCodecTests.the hotkeys are written as modifier names for each family and a key with modifiers for each single`, `SettingsCodecTests.a file with only the schema version decodes to the built-in settings`, `SettingsCodecTests.an older file goes through each migration step in order before it is decoded`, `SettingsCodecTests.a file at a later version goes only through the steps after it`, `LiveSettingsFileTests.saved settings, templates included, are what the next launch reads`

### The first launch without settings.json copies the defaults keys

`core` · `tested`

When koko starts and finds no `settings.json`, it reads the `focusBorderColor`, `focusBorderWidth` and `barTopInset` defaults keys of its own domain once, under the rules they always had (see [Focus border](focus-border.md) and [Bar bridge](bar-bridge.md)), writes them into a new `settings.json`, and never reads them again: once the file exists, a `defaults write` has no effect. With none of the keys set, the built-in settings are written with the focus border on in the default colour `#C4A7E7`; without the `focusBorderColor` key alone, the same colour is written. If the folder cannot be written, koko still runs with the copied values and the next launch tries again.

Evidence: `Sources/KokoPlatform/Settings/LiveSettingsFile.swift:25-46`, `Sources/KokoCore/Settings/UserSettings.swift:43-51`, `Sources/KokoSpaces/KokoSpacesApp.swift:30-37`, `LiveSettingsFileTests.with no file the defaults keys are copied into a new file`, `LiveSettingsFileTests.with no file and no defaults keys the built-in settings are written with the border on`, `LiveSettingsFileTests.once the file exists the defaults keys are not read`, `LiveSettingsFileTests.with no file and a folder that cannot be written the copied settings are still returned`, `UserSettingsTests.no defaults values give the built-in settings with the border on in the default colour`, `UserSettingsTests.the defaults values become the settings`, `UserSettingsTests.values the defaults keys rejected are rejected the same way`

### A damaged settings file

`safety` · `tested`

A `settings.json` that cannot be read or decoded, including one at a schema version this build does not know, is moved aside to `settings.json.bad` (replacing an older copy), and the built-in settings are written in its place, without reading the defaults keys again. If it cannot be moved aside, it is left untouched, koko runs with the built-in settings, and the next launch tries again. A `hotkeys` entry that does not decode, or a set of hotkeys that cannot be used, costs only the hotkeys: koko uses the default hotkeys, logs why, reads the rest of the file, and leaves the file as it is. `appRules` and `preferredDisplays` drop what cannot be used entry by entry: a rule that does not decode, names a workspace outside 1 to 9 or no app, or names an app ruled already (the first wins), and a preferred display whose key is not a number from 1 to 9 or whose value is not a display key. Either entry of the wrong type (not a list, not an object of strings) is read as empty, with no log line (the Settings window shows the rules left), and the rest of the file is read; the file keeps it until the Settings window writes that entry. Each failure is logged (category `settings`) with the error's type and code public and its text private.

Evidence: `Sources/KokoPlatform/Settings/LiveSettingsFile.swift:47-75`, `:92-108`, `:122-129`, `Sources/KokoCore/Settings/SettingsCodec.swift:24-68`, `LiveSettingsFileTests.a corrupt file is set aside as bad and the built-in settings replace it, without the defaults keys`, `LiveSettingsFileTests.a corrupt file that cannot be set aside is left as it is`, `LiveSettingsFileTests.an invalid set of hotkeys is read as the default hotkeys, and the file keeps it`, `LiveSettingsFileTests.a hand-edited command-only hotkey is read as the default hotkeys, and the rest of the file is kept`, `LiveSettingsFileTests.a hotkey that does not decode is read as the default hotkeys, and the rest of the file is kept`, `SettingsCodecTests.a schema version other than the current one, with no migration to it, is undecodable`, `SettingsCodecTests.content that is not settings is undecodable`, `SettingsCodecTests.a hotkey that is not a one-character key with modifier names is the default hotkeys, the rest read`, `SettingsCodecTests.hotkeys that decode report no error`

### When koko writes settings.json

`core` · `tested`

koko writes `settings.json` after saving, renaming or overwriting one of your templates, after every change in the Settings window (border, width, inset, accordion padding, hotkeys, an app rule, a workspace's display, Restore defaults), and after every change to the variants copy (next behavior). Writes run one after another, off the main thread. Each write reads what the file holds now and replaces only the entries the change touched with koko's values (a template change the templates; a colour, width, inset or hotkey change its own entry; an app rule the whole `appRules` entry and a workspace's display the whole `preferredDisplays` entry; Restore defaults the width, the accordion padding and the hotkeys, never the border colour, the inset, the templates, the variants, the app rules or the preferred displays; a variants change the whole `variants` entry), so a hand edit made since launch to any other entry survives. The hotkeys are one entry, so recording one hotkey writes koko's whole set; entries koko does not know are dropped, and hotkeys in the file that do not decode are written as the default hotkeys. A file that cannot be read or decoded gets koko's settings whole. A failed write is logged and koko runs on with its settings.

Evidence: `Sources/KokoPlatform/Settings/LiveSettingsFile.swift:78-91`, `Sources/KokoPlatform/Settings/SettingsField.swift:1-28`, `Sources/KokoPlatform/Engine/Engine+Settings.swift:4-45`, `:57-67`, `Sources/KokoPlatform/Engine/Engine+Templates.swift:18-23`, `:46-50`, `:62-67`, `Sources/KokoSpaces/KokoSpacesApp.swift:57`, `LiveSettingsFileTests.a hand edit made after launch survives saving a template`, `LiveSettingsFileTests.saving a template over a hotkey that does not decode writes the default hotkeys`, `LiveSettingsFileTests.saving over an unreadable file writes the settings koko has`, `LiveSettingsFileTests.saved settings, templates included, are what the next launch reads`, `LiveSettingsFileTests.a save writes koko's values of the fields it names and keeps a hand edit to the others`, `EngineSettingsTests.each change is written to settings.json, keeping a hand edit made after launch to the other fields` (each Settings window change through the real file). Hand check still open: Issue 19 (change the width, the inset and the switch modifier, relaunch, and see the new values in the window and in `settings.json`).

### The variants copy in settings.json

`core` · `tested`

`state.json` holds the variants and is the truth while koko runs. `settings.json` holds a copy of each numbered workspace's variants under `variants`, an object keyed by the workspace number as a string, each variant a name and its zones as fractions of the visible frame in the current display configuration, in order (`[]` for a variant with no zones), and `accordions` when a zone is marked, the same shape and drop rules as a template's, and `seats` when a zone seats apps: each entry the zone's number from 1, as build mode draws it, and its apps' bundle ids in seat order, from the current display configuration:

`"variants": {"3": [{"name": "side by side", "zones": [{"x": 0, "y": 0, "w": 0.5, "h": 1}, {"x": 0.5, "y": 0, "w": 0.5, "h": 1}], "seats": [{"zone": 1, "apps": ["com.google.Chrome"]}]}, {"name": "stacked", "zones": [{"x": 0, "y": 0, "w": 1, "h": 1}], "accordions": [{"zone": 1, "direction": "vertical"}]}]}`

A missing `seats` key is no seats. A seat entry with a zone number past the variant's zones, one with no apps, or one that does not decode is dropped, and an app named twice is seated once, where the first entry names it. `seats` is an added key: `settings.json` stays at version 1.

Unnumbered workspaces keep their variants in `state.json` only. A `variants` entry that does not decode is logged and ignored, the rest of the file is read, and koko's next variants write replaces it. That write comes right after the launch, since the variants koko then has differ from none, so the hand edit is gone at launch: keep a copy of it to fix and put back while koko is quit. A `hotkeys` entry that does not decode, by contrast, stays in the file.

**Writing.** Once launched, after each event that changes the copy (New, Rename and Delete of a variant, a template choice, a divider move, a seat recorded or removed (`koko seat`, `koko unseat`, `koko zone --seat`, a snap or free drop in build mode), a display change that changes the current zones, a workspace created or deleted), koko writes the whole `variants` entry; an event that changes nothing in it writes nothing. Nothing is written before the launch, so the copy is read back before koko ever replaces it. A first launch writes the copy at once.

**Reading back.** At launch koko reads the copy into the runtime state, after a first launch's workspaces exist or right after a relaunch reads `state.json`. For each numbered workspace with an entry: definitions with a blank name, a name already seen (ignoring case), past the ninth, or a zone not inside the unit square with a positive size are dropped, and an entry left with none is ignored. The entry then gives the variants, their names (trimmed) and their order. A variant with the same name, ignoring case, keeps its memory (zones, dividers and placements); when the entry's zones or accordion marks differ from its own in the configuration the copy was written in, they were edited by hand and replace its layout and marks in every display configuration it has, by the overlap rule (a variant with no zones then places its windows when it is activated); its seats follow the overlap rule too. When the entry's seats differ from its own in that configuration, they were edited by hand and replace its seats in every display configuration, zone n being that configuration's n-th zone (a number past its zones is dropped there). A definition no variant matches is a new variant, with its zones and no placements, so on its first visit its windows are placed as a variant change places a window it has no place for (see [Build mode and templates](build-mode-and-templates.md), "The memory"): each zoned window takes the empty zone that overlaps its old zone most; a variant renamed by hand is such a new variant. A variant missing from the entry is removed; when it was the active one, its placements are what the first variant's windows are mapped from. A key outside 1 to 9, or with no workspace of that number, is ignored and dropped at the next write. A workspace with no entry keeps its variants.

**Edit it while koko is quit.** A hand edit made while koko runs is read only at the next launch, and koko's next variants write replaces the whole entry first, as a template write replaces `templates`.

**The relaunch starts on the first variant.** After the windows are matched, every workspace not on its first variant, and every one the copy changed, is arranged by its first variant (see [Build mode](build-mode-and-templates.md), "Variants"), which places the windows it has no place for by the same rule as any variant change (the empty zone that overlaps their old zone most): a shown workspace's windows are restored to its placements before any park, and a hidden one's are restored there at its next switch.

Evidence: `Sources/KokoCore/Settings/VariantDefinition.swift`, `Sources/KokoCore/Settings/UserSettings+Codable.swift`, `Sources/KokoCore/Settings/SettingsCodec.swift`, `Sources/KokoCore/Workspace/WorkspaceState+VariantDefinitions.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift`, `Sources/KokoPlatform/Engine/Engine+Variants.swift`, `Sources/KokoPlatform/Engine/Engine+Launch.swift`, `SettingsCodecTests."the variants are written by workspace number, each a name and its zones as fractions, in order"`, `SettingsCodecTests."variants that do not decode are none, the rest of the file read and the error reported"`, `VariantDefinitionsTests` (every case), `SettingsCodecTests."a variant definition's accordions round-trip, and one without the key has none"`, `SettingsCodecTests."a variant definition's seats round-trip as zone numbers and apps in order, and none leaves the key out"`, `SettingsCodecTests."a seat past the variant's zones, one with no apps and an app named twice are dropped, the first naming winning"`, `Sources/KokoCore/Settings/VariantSeat.swift`, `RelaunchTests."a relaunch starts every workspace on its first variant"`, `EngineVariantsTests."New, Rename and Delete, a template choice and a divider move each write exactly the variants"`, `EngineVariantsTests."nothing is written before the launch"`, `EngineVariantsTests."restoring defaults keeps the variants and does not write them"`, `LiveSettingsFileTests."a hand edit to another field made after launch survives a variants write"`, `EngineRuntimeStateTests."a runtime state with no variants, schema 3, is set aside and koko runs a first launch"`. The manual check after install (daily-workflow-gaps Issue 01, steps 5 to 7) is still open.

### Recovering a variant mirror after an interrupted write

Owner-approved contract for audit-hardening Issues 09 and 12. The runtime file records, by workspace identity and number, the last confirmed settings definitions and the latest intended definitions. Definitions include variant order, names, zones, accordion marks and seats. Compare decoded definitions so formatting and unrelated preferences cannot turn a stale mirror into an offline edit. On relaunch, keep first-variant selection.

| Entry found in settings | Recovery |
|---|---|
| Matches the intended definition | Confirm it and retain all runtime arrangements. |
| Matches the last confirmed definition, with a newer intent pending | Retain the runtime arrangement and repair the settings copy. |
| Differs independently, with the same workspace holding the number | Archive both originals, then apply that entry using the supported offline-edit rules. Unedited entries keep their runtime memory. |
| Differs independently and the number changed owners during the pending write | Archive both originals, retain each workspace's runtime arrangements, and report the number and recovery copies for manual reapplication. |

If Dev was renamed Code and the settings write failed, a settings copy still named Dev is stale. Code keeps its placements on the disconnected ultrawide. If the owner independently changed Dev to Design with koko closed, Design wins for that same workspace after both files have been preserved. Use the whole edited entry for a deletion, reordered list, zone, accordion or seat edit. On an exchange of numbers 1 and 2, rewrite stale copies to match the new owners. Runtime arrangements follow workspace identity, including a workspace that loses its number.

For existing files without reconciliation evidence, matching definitions establish a baseline. On disagreement preserve byte-for-byte copies of both originals in a new recovery location, report that location and apply the supported offline-edit behavior. If preservation fails, report the failure and leave both originals intact, including during delayed saves and quit. A first launch with settings alone uses those settings.

Serialize mirror-changing runtime and settings writes. Persist the intent in runtime before writing its settings mirror. If A was confirmed, B was issued and C arrives, settle B before replacing its durable evidence with C. After confirmed B, C uses B as its base. After a definite failure without a write, C uses A. For an uncertain outcome, compare disk against the recorded definitions before advancing. Every settings write path, including retry and quit, observes this ordering and preserves unrelated fields.

A failed mirror receives one coalesced delayed retry. Subsequent opportunities are the next settings save, next launch and one final attempt within the existing quit deadline. Repeated failure leaves durable pending evidence and reports the affected mirror. Normal write-before-window-effects ordering continues to apply.

### A second copy of koko never touches the file

`safety` · `tested`

If koko is already running, a second copy asks the running one to show itself and exits before it reads the file. See [Menu bar and login](menu-bar-and-login.md).

Evidence: `Sources/KokoSpaces/KokoSpacesMain.swift:14-18`, `SingleInstanceTests.with another instance running, the running one is asked to show itself, nothing is read and the launch ends`

### Quitting in build mode

`corner case` · `tested`

The desk's build-mode view and its build display are saved and a relaunch keeps them (show all is reset), so if koko quits or crashes while you arrange a workspace, it comes back in build mode on that workspace, on the same display. Build mode ends at the relaunch, in the normal view, when the file names no build display (one written before MVP 03 Issue 14) or the build display is not connected (unplugged while koko was stopped). The name prompt is not saved: if koko stops while the prompt for a new workspace is open, it comes back in build mode on that new workspace under its default name, with the build-mode panel and no prompt, so the new workspace can no longer be cancelled by the prompt. See [Build mode and templates](build-mode-and-templates.md).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:44-48`, `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:75-77`, `Sources/KokoCore/Workspace/Desk.swift:12-15`, `:28-38`, `Sources/KokoCore/BuildMode/BuildModePanelModel.swift:28-31`, `RuntimeStateCodecTests.ids encode as plain values and enum cases with their labels`, `RuntimeStateCodecTests.the build display round-trips as a display id and a desk without one decodes with none`, `RuntimeStateCodecTests.the desk view still encodes as its raw value`, `RelaunchTests.a relaunch resumes building on the build display when it is connected`, `RelaunchTests.a relaunch of a building desk saved with no build display ends build mode`, `RelaunchTests.a relaunch with the build display gone ends build mode`

### A cancelled timer never fires

`safety` · `tested`

koko's timers (the 3-second title write, the 3-second quit timeout, and others) can be cancelled, and a cancelled timer never runs, even when its wake-up was already queued behind other work. This is what keeps a title write from firing after a quit has cancelled it, and a quit timeout from replying twice.

Evidence: `Sources/KokoPlatform/Scheduling/LiveScheduler.swift:17-33`, `Sources/KokoPlatform/Engine/Engine+Termination.swift:27-33`, `LiveSchedulerTests.a call cancelled after its wake-up is queued never runs`, `EngineDispatchTests.at logout termination is answered only once the quit restores have completed` (asserts a single reply after the timeout passes)

The bar's `snapshot.json` is written right after each successful state write; see [Bar bridge](bar-bridge.md).

### Event log

`corner case` · `tested`

koko writes one log line at each step a switch passes through, so a switch that is lost can be traced to where it stops. The lines are `.info` in subsystem `dev.diegorv.koko-spaces`, category `events`; `.info` is not kept by default, so they show only while streaming or with `log show --info`. Read them with `log stream --level info --predicate 'subsystem == "dev.diegorv.koko-spaces" AND category == "events"'`. The lines:

- A switch URL that is sent: `url switchToNumber 9 display <uuid>#0` (the number and the display key it names, not the URL). A dropped URL keeps its own private line in category `url`.
- A hotkey press: `hotkey switchToNumber 3`, the binding's event.
- Every event the Engine handles, numbered from 0 since launch, with the number of events sent and not yet done (this one included, so an event alone in the queue gives `queued 1`) and the number of effects: `#12 switchToNumber 3 queued 1 shown [<uuid>#0:1 <uuid>#0:2] -> [<uuid>#0:1 <uuid>#0:3] effects 4`. A switch (`switchToNumber`, `switchTo`, `switchToPrevious`) always gives `desk.shown` before and after, each display's key and the number of the workspace it shows; any other event gives them only when `shown` changed, so the event that puts a switch back is named. An observation says whether its displays differ from the state's: `#7 observed queued 2 displays changed effects 6`.
- A HUD announcement and the screen it is placed on, the one under the pointer: `announce on AW2724HF: <private>`. The text itself is written private, joined with ` / ` when it has several lines, so `log stream` shows `<private>` unless private data is enabled on the Mac.
- A re-park the dispatcher drops because the window already has a move pending, or its last move landed after the observation was taken: `dropped park of window 7: move pending`.

Every line is public and holds only event kinds, workspace numbers, display and window keys, and a screen name: no window title or frame. The HUD text is the one private part, because a text can name an app (the zone-size report) or a workspace. A lost switch still shows: after `koko://switch?number=9` a working Engine writes its `#n switchToNumber 9` line and an `announce` line. The failed-move lines are in category `effects`; see [A failed move is logged and not retried](parking-and-rescue.md#a-failed-move-is-logged-and-not-retried).

Evidence: `Sources/KokoPlatform/Engine/EventLogLine.swift:10-120`, `Sources/KokoSpaces/AppDelegate.swift:37-39`, `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:136-137`, `Sources/KokoPlatform/Engine/Engine.swift:311-316`, `Sources/KokoPlatform/HUD/LiveHUD.swift:35-37`, `Sources/KokoPlatform/Engine/EffectDispatcher.swift:119-128`, `EventLogLineTests` (every case; the text of each line, no test reads the log itself). The manual check after install (daily-workflow-gaps Issue 23) is still open.

## Not covered

- Windows going back to their own workspaces after the Mac restarts, after logging out and in, or after one of their apps restarts while koko is stopped. Every such window joins the active workspace and the other workspaces come back empty. (Why: not built. koko re-matches by live binding only; re-match by fingerprint is left to a later MVP, GLOSSARY "Re-match", Issue 09. The bundle id and title saved in the file play no part in matching, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:37-42`.)
- A window's zone or free placement surviving a restart of its app or of the Mac. The window comes back with a free placement where the app put it. (Why: same as above.)
- Recovery while koko is not running. After a crash, parked windows stay off-screen until koko is started again. (Why: ADR-0005, Consequences.)
- Keeping more than one damaged copy or any history of the file. Only the latest undecodable file is kept as `state.json.bad`; an older `.bad` is replaced. (Why: not built.)
- Restoring windows when quitting without the Accessibility permission. They stay parked until koko runs again with the permission. (Why: koko cannot move windows without it; not handled otherwise.)
- Coming back to the exact focused window after a relaunch. No window is focused at launch, and the focus order is forgotten. (Why: focus is transient state, `Sources/KokoCore/Workspace/WorkspaceState.swift:21-28`.)
- Reading a hand edit of `settings.json`, or a `defaults write` once the file exists, while koko runs. The file is read at launch only, and the defaults keys only on the first launch without it. (Why: Issue 08.)
- Keeping more than one damaged `settings.json`. Only the latest is kept as `settings.json.bad`. (Why: not built.)

## Multiple displays

- **Shown or parked at relaunch.** koko decides from the main display alone: a matched window centred on the main display counts as shown, centred anywhere else (another display included) as parked, except that a window the file records as shown and that is found on another display with unchanged displays is forgotten first (see Open points). No relaunch test uses more than one display (every `RelaunchTests` case uses the main display only). No hand check with multiple displays recorded.
- **Relaunch with different displays than at quit.** The launch observation is a display change and follows the same rule as one while koko runs ([Displays](displays.md#plugging-in-unplugging-closing-and-opening-the-lid)): frames follow their own display, and a display gone while koko was stopped keeps its workspace as its `returning` one. `returning` is saved in `state.json`, so that display gets its workspace back when it is plugged in, at this run or a later one. A relaunch clears the preferred displays until the Engine sends the settings, after the launch observation: a display plugged back in while koko was stopped whose returning workspace another display shows is filled as if no workspace preferred a display. No window changes workspace at a relaunch (owner answer 10, 2026-11-21): the windows of a display unplugged while koko was stopped, which `quit` put back on screen and macOS moved onto the remaining display, stay members of their workspace and are parked at that display's corner; plugging the display in shows them there again. Then the desk is resumed from where each window is listed, and every connected display is re-asserted. Code: `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:28-68`, `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift`. Core-tested with the AW2724HF unplugged while koko was stopped (`DisplayChangeKeepsWorkspacesTests."a relaunch with the AW2724HF unplugged while koko was stopped parks its workspace's windows on the MacBook, and plugging it in gives them back"`) and with the lid closed (`OwnerDisplayChangeTests`). No hand check with multiple displays recorded.
- **Rescue at launch** centres stray windows on the main display only, and leaves any window whose centre is on a secondary display where it is (it joins the workspace shown there, see [Displays](displays.md)); the rescue while koko runs is in [Parking and rescue](parking-and-rescue.md). No relaunch rescue test uses more than one display. No hand check with multiple displays recorded.
- **Quit** restores parked windows to their last shown frames, which koko recorded on the main display. No quit test uses more than one display. No hand check with multiple displays recorded.
- **The file** keeps one arrangement per display configuration, each with one zone layout that serves whichever display shows the workspace. `RuntimeStateCodecTests.a state with two workspaces, both placement kinds, two configurations and a parked window round-trips` uses two displays and two configurations. Hand check after MVP 03 Issue 12 (owner, arrangement A): install over the Issue 11 state, which is set aside; not yet recorded.
- **Build display at relaunch** (MVP 03 Issue 14): saved with the desk; a relaunch on arrangement A resumes building on the AW2724HF, and one with the AW2724HF gone ends build mode. Core-tested on fixture A (`RelaunchTests`); no hand check.
- `RandomSequenceTests` mixes relaunches (same boot, other boot, no file) with several display setups and checks only the invariants.
- **The variants copy** in `settings.json` holds each variant's zones in the current display configuration only; a hand-edited variant's zones replace its layout in every configuration (`VariantDefinitionsTests."hand-edited zones replace the variant's layout in every configuration, by the overlap rule"`). Core-tested with one display; no hand check with multiple displays recorded.
- **The settings file** holds nothing else per display: one border, one inset and one accordion padding for every display, and templates (with their accordion marks) as fractions that fit any display. The settings tests use no display at all. No hand check with multiple displays recorded.
- **Accordion marks and the padding** (daily-workflow-gaps Issue 05): `Zone.accordion` is saved per zone of each arrangement, so it follows the layout through display changes; a relaunch keeps the marks and lays each shown stack out with the padding of `settings.json` (`AccordionZoneTests."a relaunch keeps the vertical mark and restores the stack to its accordion frames"`, `EngineTests."an Engine launched with a 20-pt accordion padding on a state with an accordion zone restores its stack at 20 pt"`). Multiple displays: core-tested on fixture A (the AW2724HF and the MacBook both, a switch across, the AW2724HF unplugged) and Engine-tested on fixture A; to be hand-checked on arrangement A by the daily-workflow-gaps Issue 05 manual check, not recorded yet; arrangement B, the lid closed and three displays not checked by hand.

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| 3 s | Delay before a title-only change is written | `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:8` |
| 3 s | How long Quit or logout waits for the restores before terminating anyway | `Sources/KokoPlatform/Engine/Engine+Termination.swift:6` |
| 0.5 s | How far a process start may drift for a live binding to still match | `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:4` |
| 5 | Schema version this build writes (four migration steps, from versions 1 to 4, each refusing the file) | `Sources/KokoCore/RuntimeState/RuntimeStateCodec.swift:11-36` |
| `state.json` in `Application Support/<bundle id>/` | Where the runtime state lives | `Sources/KokoPlatform/RuntimeState/LiveRuntimeStateFile.swift:12`, `:17` |
| `dev.diegorv.koko-spaces` | Bundle id fallback when running outside the bundle | `Sources/KokoSpaces/KokoSpacesMain.swift:12` |
| `state.json.bad` | Where an undecodable file is kept | `Sources/KokoPlatform/RuntimeState/LiveRuntimeStateFile.swift:9` |
| `settings.json` in `Application Support/<bundle id>/`, `settings.json.bad` | Where the settings live, and where an undecodable settings file is kept | `Sources/KokoPlatform/Settings/LiveSettingsFile.swift:14-23` |
| 1 | Settings schema version this build writes (no migration steps) | `Sources/KokoCore/Settings/SettingsCodec.swift:11-16` |
| `settings` | Log category of the settings file | `Sources/KokoPlatform/Settings/LiveSettingsFile.swift:10` |
| 0 | Boot session used when the kernel's boot session uuid cannot be read | `Sources/KokoPlatform/BootSession/BootSessionReader.swift:19`, `:24` |

## Divergences

- ADR-0005 and the GLOSSARY ("Crash recovery") say recovery runs at launch when the clean-shutdown flag says the last run did not quit cleanly. The code never reads the flag at launch: re-matching, resuming the desk and rescue run the same way on every launch, after a clean quit too (`Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:22-54`). Issue 12 (resolved) asks for this every-launch behaviour, so the code follows the Issue and the ADR wording is out of date. The flag is used only to relax an invariant check (`Sources/KokoCore/Workspace/WorkspaceState+Invariants.swift:54`).

## Open points

- A matched window found centred on a secondary display at launch: if the file records it as shown and the displays are unchanged, the launch's observation forgets it (it left for another display). If the file records it as parked, or the displays changed, it is kept as parked; an active member is then restored, but a window of another workspace gets no move, so it may stay visible on the secondary display while koko counts it as parked. This follows from `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:297-330`, `WorkspaceState+Relaunch.swift:62-80` and `WorkspaceState+Switch.swift:132`, but no test covers it.
- If moving the damaged file aside fails, koko logs it and launches fresh; its first write then overwrites the damaged `state.json`, so no `.bad` copy is kept (`Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:22-26`). Untested.
- Restart and shutdown are assumed to reach koko through the same terminate request as logout (AppKit's `applicationShouldTerminate`); the code does not tell them apart, the tests only drive `terminate(reply:)`, and the release gate checks the reboot outcome, not the path.
- A failed write does not hold back the event's window moves, so a crash right after a failed write can leave a file that does not record the latest parks. Whether that is acceptable is not stated in ADR-0005.
