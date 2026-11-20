# Persistence, relaunch and recovery

koko keeps the whole workspace state in one file on disk and writes it before it moves any window, so quitting koko, a crash, a logout or a reboot never leaves a window stranded off-screen and never loses your workspaces. This file covers that runtime state file, what happens when you quit koko, what the next launch does after a quit, a crash or a reboot, and what happens when the file is damaged. Apps quitting or relaunching while koko runs is in [Windows come and go](windows-come-and-go.md).

## Behaviors

### The runtime state file

`core` · `tested`

koko keeps its state in `~/Library/Application Support/dev.diegorv.koko-spaces/state.json` (the folder is named after the bundle id; the same id is used when koko runs outside its bundle). It is pretty-printed JSON with sorted keys and a top-level `schemaVersion`. It holds every workspace (number, name, members, the zone layouts and placements of each display configuration, closed-app policy, most recently focused member), the desk (active and previous workspace, and the view: normal, build mode or show all), every tracked window (window key, live binding, bundle id and last title, display, shown frame or parked with its last shown frame, left alone, the top-left macOS reported for it when parked), the displays, the id counters, the boot session and a clean-shutdown flag. The drag in progress, eligibility decisions, the focus order, the focused window and an open name prompt are not saved.

Evidence: `Sources/KokoPlatform/RuntimeState/LiveRuntimeStateFile.swift:12`, `:17`, `Sources/KokoSpaces/KokoSpacesMain.swift:12`, `Sources/KokoCore/Workspace/WorkspaceState.swift:4-37`, `:65-69`, `Sources/KokoCore/Workspace/TrackedWindow.swift:5-20`, `Sources/KokoCore/RuntimeState/RuntimeStateCodec.swift:18-22`, `LiveRuntimeStateFileTests.the file is state.json in the folder named after the bundle id in Application Support`, `RuntimeStateCodecTests.a state with two workspaces, both placement kinds, two configurations and a parked window round-trips`, `RuntimeStateCodecTests.a parked window's reported top-left round-trips, and a state saved before it was kept loads without one`, `RuntimeStateCodecTests.the JSON has a top-level schema version, sorted keys and pretty printing`, `RuntimeStateCodecTests.the drag state and the eligibility decisions are not in the JSON`, `RuntimeStateCodecTests.the focused window is not in the JSON and a decoded state has none`

### Written after every change, before any window moves

`safety` · `tested` · `hand-checked`

After each event that changes what the file holds (a switch, a send, a window joining or leaving, a drop, a rename…), koko writes the file and waits for the write to finish before it parks, restores or focuses any window. Writes go one after another, so an older state never lands after a newer one, and each write replaces the file atomically. An event that changes only the focused window or the eligibility decisions writes nothing. (The comparison does not leave out the focus order or the name prompt, so an event that changes only those rewrites the file with the same content; nothing visible follows.) Because of this order, a crash at any moment leaves a file that records every parked window.

Evidence: `Sources/KokoPlatform/Engine/Engine.swift:236-246`, `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:37-41`, `:65-82`, `Sources/KokoPlatform/RuntimeState/LiveRuntimeStateFile.swift:28-31`, `Sources/KokoCore/RuntimeState/RuntimeStateChange.swift:15-28`, `EngineRuntimeStateTests.a membership change is written once per event`, `EngineRuntimeStateTests.an observation that changes only the eligibility decisions is not written`, `RuntimeStateCodecTests.a change to the focused window alone is no runtime state change`, `EngineRandomSequenceTests.a thousand random steps keep the invariants, touch no window untrusted and write the state before its effects`. Hand check: release gate item 10 (`kill -9`, nothing stranded), `.scratch/mvp-01-one-display/spec.md:405`, passed per `.scratch/mvp-01-one-display/ledger.md:131`.

### Title changes are written a few seconds later

`core` · `tested`

When only window titles change (a terminal running a new command, a browser tab changing), koko writes once, 3 seconds after the first title change, however many titles changed in between (a later title change does not push the write back). The pending title write is done at once when another write comes first, when the screen locks, or when you quit. A crash within those 3 seconds loses only the newest titles; titles play no part in re-matching windows in MVP 01.

Evidence: `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:8`, `:42-52`, `:65-66`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:37-42`, `EngineRuntimeStateTests.a title-only change is written once, after the debounce`, `EngineRuntimeStateTests.a pending title change is written at once when the session locks`, `EngineRuntimeStateTests.a locked session with nothing pending writes nothing`, `EngineRuntimeStateTests.a pending title change is written at once on quit, with the clean-shutdown flag set`

### A write that fails

`corner case` · `tested`

If the file cannot be written (disk full, permissions), koko logs it and keeps running; the next change tries again and catches up. The windows of that event still move, so until the next successful write the file on disk is one step behind.

Evidence: `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:71-78`, `Sources/KokoPlatform/Engine/Engine.swift:236-246`, `EngineBarSnapshotTests.a failed state write is followed by no snapshot, and the next change catches up` (asserts the catch-up; no test asserts that the effects still run after a failed write)

### Quitting koko brings every window back

`core` · `tested` · `hand-checked`

When you choose Quit, koko first restores every parked window to its last shown frame (left-alone windows included), waits for those moves to finish, and only then writes the file with the clean-shutdown flag set. The desk is kept in the file, so the next launch can resume the workspace you were on. A pending title write is cancelled first and folded into that last write. Quitting during show all moves nothing, since nothing is parked. Quit from the menu goes through the same termination path as a logout (below), so the 3-second limit for a hung app applies to it too.

Evidence: `Sources/KokoSpaces/KokoSpacesApp.swift:113-117`, `Sources/KokoSpaces/AppDelegate.swift:16-20`, `Sources/KokoPlatform/Engine/Engine.swift:177-183`, `:229-235`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:123-127`, `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift:18-26`, `RelaunchTests.quit restores every parked window to its last shown frame, sets the clean-shutdown flag and keeps the desk`, `EngineDispatchTests.on quit every restore reaches the window system before the clean-shutdown write`, `EngineRuntimeStateTests.quit handles every queued event, then writes the clean-shutdown flag as true`, `ShowAllTests.quitting during show all keeps every window on screen`. Hand check: release gate item 11, `.scratch/mvp-01-one-display/spec.md:406`.

### Logging out, restarting or shutting down

`core` · `tested` · `hand-checked`

macOS asks koko to quit at logout, and koko handles that exactly like Quit from the menu: it holds termination back until every parked window is restored and the file is written, then lets macOS continue. If an app hangs and its windows cannot be moved, koko gives up after 3 seconds and lets macOS end koko anyway. In that case the clean-shutdown write has not happened, so the file still records the parked windows as parked for the next launch. A title write that was pending at that moment cannot write the quit's state early either.

Evidence: `Sources/KokoSpaces/AppDelegate.swift:16-20`, `Sources/KokoPlatform/Engine/Engine+Termination.swift:6`, `:15-33`, `Sources/KokoPlatform/Engine/Engine.swift:229-235`, `EngineDispatchTests.at logout termination is answered only once the quit restores have completed`, `EngineDispatchTests.at logout with one app hung, termination is answered at the timeout`, `EngineDispatchTests.a title write pending at a quit cut short by a hung app does not write the quit's state`. Hand check: release gate item 12 (logout and reboot with windows parked: none at the park point after login), `.scratch/mvp-01-one-display/spec.md:407`.

### Quitting before koko has launched

`corner case` · `tested`

If you quit before koko has finished its first launch (for example while it still waits for the Accessibility permission), nothing moves and the file is left as it was.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:124`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:8-10`, `RelaunchTests.quit before the first launch changes nothing`

### Quitting while the permission is revoked

`corner case` · `untested`

If you revoke the Accessibility permission and then quit, koko cannot move windows: the restores are dropped, so windows parked at that moment stay parked after koko exits. The file is still written with every window marked as shown and the clean-shutdown flag set. The next launch in the same boot session sees those windows off the main display, counts them as parked again, and resumes the desk from there.

Evidence: `Sources/KokoPlatform/Engine/EffectDispatcher.swift:75-88`, `Sources/KokoPlatform/Engine/Engine+Trust.swift:26-30`, `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift:18-26`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:62-80`

### Relaunching koko in the same boot: windows are re-matched

`core` · `tested` · `hand-checked`

At launch koko reads the file and pairs each recorded window with the windows that exist now, by live binding: the same process id, a process start time within 0.5 s, and the same CoreGraphics window id listed for that process. A matched window keeps its window key, workspace and placement, and its title and frame are refreshed. The windows of an app that is not answering are matched through the CoreGraphics window list alone. A record whose window is gone, or whose app was restarted, is forgotten; any managed window on the main display that koko does not know (including the restarted app's windows) joins the active workspace; if the left mouse button is down when koko launches, these windows join on the first observation after you release it. Workspaces, numbers, names, zone layouts and the desk come back as they were, and the menu shows the same window counts.

Evidence: `Sources/KokoPlatform/Engine/Engine+Launch.swift:19-28`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:4`, `:22-54`, `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:27-39`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:185-188` (mouse button; untested at launch), `RelaunchTests.in the same boot a window whose pid, window id and process start match keeps its membership and placement`, `RelaunchTests.in the same boot a window whose process start differs by more than half a second is dropped`, `RelaunchTests.in the same boot a record whose window is gone is dropped and an unknown managed window joins the active workspace`, `RelaunchTests.in the same boot the windows of an app that is not answering are matched through the window list`, `RelaunchTests.a matched window's title and frame are refreshed from the observation`, `EngineRuntimeStateTests.a relaunch in the same boot reads the runtime state, keeps every window's key and membership, and the menu shows the same counts`. Hand check: release gate items 10 and 11.

### The desk resumes after a quit or a crash

`core` · `tested` · `hand-checked`

After matching, koko looks at where each matched window really is: centred on the main display counts as shown, anywhere else as parked. It then puts only the out-of-place windows right: members of the active workspace found parked are restored to their placement, and other windows found on screen are parked. Windows already where they belong get no move, and left-alone windows keep their state. This is the same whether the last run quit cleanly or crashed: the clean-shutdown flag is cleared at launch but does not change what happens. A relaunch from show all comes back in the normal view of the active workspace; no window is focused.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:25-35`, `:50-80`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:112-137`, `RelaunchTests.in the same boot after a crash only out-of-place windows move: active members are restored, others parked`, `RelaunchTests.a launch after a clean quit resumes the same active workspace and parks every non-member`, `RelaunchTests.a relaunch is running again, so the clean-shutdown flag is cleared`, `RelaunchTests.a relaunch starts with no focused window`, `ShowAllTests.a relaunch from show all resumes the active workspace in the normal view`. Hand check: release gate items 10 and 11.

### Stray off-screen windows are pulled back at launch

`safety` · `tested` · `hand-checked`

At every launch (after a quit, a crash, a logout or a reboot), a managed window koko does not track whose centre is on no display, for example one an app reopened at the coordinates where koko had parked it, is centred on the main display's visible frame and joins the active workspace there. Windows on a display and left-alone windows are not moved. See [Parking and rescue](parking-and-rescue.md) for the rescue rule while koko runs.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:89-116`, `RelaunchTests.in the same boot an unknown managed window centred on no display is rescued and nothing else moves`, `RelaunchTests.after a reboot a managed window centred on no display is rescued and nothing on screen moves`. Hand check: release gate item 12.

### After the Mac restarts

`core` · `tested` · `hand-checked`

koko reads the boot session from the kernel's boot session uuid, which changes only on a real boot. When the file comes from another boot session, no live binding is trusted: every window record and every member is dropped, along with their placements and each workspace's most recently focused member. Workspaces, their numbers, names and zone layouts, and the desk (which workspace is active) are kept. Every managed window open on the main display then joins the active workspace with a free placement where it is, and nothing is parked or moved, except windows centred on no display, which are rescued. The other workspaces come back empty.

Evidence: `Sources/KokoPlatform/BootSession/BootSessionReader.swift:14-37`, `Sources/KokoSpaces/KokoSpacesApp.swift:56`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:25`, `:43-46`, `RelaunchTests.after a reboot workspaces, numbers, names and zone layouts are kept, every window joins the active workspace, and nothing is returned`, `RelaunchTests.after a reboot a managed window centred on no display is rescued and nothing on screen moves`, `BootSessionReaderTests.the current boot session comes from kern.bootsessionuuid`, `BootSessionReaderTests.the current boot session is the same non-zero id on two calls`, `RandomSequenceTests.random events make windows join, leave, swap tabs, get focus, switch workspaces, by number too, get sent, escape, come back after a crash, a quit or a reboot, drop where they are dragged and follow a new template` (asserts no window record survives a reboot relaunch). Hand check: release gate item 12 (reboot part).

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

With no file, koko starts as on first launch. A file that cannot be read or decoded, including one written by a newer koko with a schema version this build does not know, is moved aside to `state.json.bad` (replacing an older `.bad` copy), and koko starts as on first launch instead of crashing. A file that decodes but has no active workspace also starts as a first launch; it is not moved aside, so the first write replaces it. Unknown extra fields are ignored and a missing optional field gets its default. An older schema version would go through migration steps in order, but this build has none: it writes and reads only version 1.

Evidence: `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:16-29`, `Sources/KokoPlatform/RuntimeState/LiveRuntimeStateFile.swift:20-26`, `:33-37`, `Sources/KokoCore/RuntimeState/RuntimeStateCodec.swift:13-16`, `:28-48`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:13-17`, `EngineRuntimeStateTests.a runtime state that cannot be decoded is set aside under the bad name and koko launches as on first launch`, `LiveRuntimeStateFileTests.before the first write there is nothing to read`, `LiveRuntimeStateFileTests.setting the file aside keeps its bytes under the bad name, replacing an older copy`, `RelaunchTests.a persisted state without its active workspace launches as a first launch`, `RuntimeStateCodecTests.a schema version other than the current one, with no migration to it, is undecodable`, `RuntimeStateCodecTests.content that is not a runtime state is undecodable`, `RuntimeStateCodecTests.an unknown extra field is ignored`, `RuntimeStateCodecTests.a missing optional field decodes to its default`, `RuntimeStateCodecTests.an older file goes through each migration step in order before it is decoded`

### A second copy of koko never touches the file

`safety` · `tested`

If koko is already running, a second copy asks the running one to show itself and exits before it reads the file. See [Menu bar and login](menu-bar-and-login.md).

Evidence: `Sources/KokoSpaces/KokoSpacesMain.swift:14-18`, `SingleInstanceTests.with another instance running, the running one is asked to show itself, nothing is read and the launch ends`

### Quitting in build mode

`corner case` · `untested`

The desk's build-mode view is saved and a relaunch keeps it (only show all is reset), so if koko quits or crashes while you arrange a workspace, it comes back in build mode on that workspace. The name prompt is not saved: if koko stops while the prompt for a new workspace is open, it comes back in build mode on that new workspace under its default name, with the build-mode panel and no prompt, so the new workspace can no longer be cancelled by the prompt. See [Build mode and templates](build-mode-and-templates.md).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:33-35`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:49-50`, `:62-63`, `Sources/KokoCore/BuildMode/BuildModePanelModel.swift:21`, `RuntimeStateCodecTests.ids encode as plain values and enum cases with their labels` (shows `building` is saved; no test relaunches from build mode)

### A cancelled timer never fires

`safety` · `tested`

koko's timers (the 3-second title write, the 3-second quit timeout, and others) can be cancelled, and a cancelled timer never runs, even when its wake-up was already queued behind other work. This is what keeps a title write from firing after a quit has cancelled it, and a quit timeout from replying twice.

Evidence: `Sources/KokoPlatform/Scheduling/LiveScheduler.swift:17-33`, `Sources/KokoPlatform/Engine/Engine+Termination.swift:27-33`, `LiveSchedulerTests.a call cancelled after its wake-up is queued never runs`, `EngineDispatchTests.at logout termination is answered only once the quit restores have completed` (asserts a single reply after the timeout passes)

The bar's `snapshot.json` is written right after each successful state write; see [Bar bridge](bar-bridge.md).

## Not covered

- Windows going back to their own workspaces after the Mac restarts, after logging out and in, or after one of their apps restarts while koko is stopped. Every such window joins the active workspace and the other workspaces come back empty. (Why: not built. koko re-matches by live binding only; re-match by fingerprint is left to a later MVP, GLOSSARY "Re-match", Issue 09. The bundle id and title saved in the file play no part in matching, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:37-42`.)
- A window's zone or free placement surviving a restart of its app or of the Mac. The window comes back with a free placement where the app put it. (Why: same as above.)
- Recovery while koko is not running. After a crash, parked windows stay off-screen until koko is started again. (Why: ADR-0005, Consequences.)
- Keeping more than one damaged copy or any history of the file. Only the latest undecodable file is kept as `state.json.bad`; an older `.bad` is replaced. (Why: not built.)
- Restoring windows when quitting without the Accessibility permission. They stay parked until koko runs again with the permission. (Why: koko cannot move windows without it; not handled otherwise.)
- Coming back to the exact focused window after a relaunch. No window is focused at launch, and the focus order is forgotten. (Why: focus is transient state, `Sources/KokoCore/Workspace/WorkspaceState.swift:21-28`.)

## Multiple displays

- **Shown or parked at relaunch.** koko decides from the main display alone: a matched window centred on the main display counts as shown, centred anywhere else (another display included) as parked, except that a window the file records as shown and that is found on another display with unchanged displays is forgotten first (see Open points). No relaunch test uses more than one display (every `RelaunchTests` case uses the main display only). No hand check with multiple displays recorded.
- **Relaunch with different displays than at quit.** The frames are remapped onto the new main display, but the desk is resumed from where each window is listed, not by the desk re-assert that runs on a display change while koko runs: an active member listed on the main display is taken as shown at its placement although nothing moved it there, and a parked window of another workspace is not re-parked at the new park point. The next switch puts both in place. This is a known limitation stated in `.scratch/mvp-01-one-display/spec.md:298`. Code: `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:47-53`. No test covers it. No hand check with multiple displays recorded.
- **Rescue at launch** centres stray windows on the main display only, and leaves any window whose centre is on a secondary display alone (in MVP 01 such a window is not tracked, see [Displays](displays.md)). No relaunch rescue test uses more than one display. No hand check with multiple displays recorded.
- **Quit** restores parked windows to their last shown frames, which are on the main display in MVP 01. No quit test uses more than one display. No hand check with multiple displays recorded.
- **The file** keeps one arrangement per display configuration. `RuntimeStateCodecTests.a state with two workspaces, both placement kinds, two configurations and a parked window round-trips` uses two displays and two configurations.
- `RandomSequenceTests` mixes relaunches (same boot, other boot, no file) with several display setups and checks only the invariants.

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| 3 s | Delay before a title-only change is written | `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:8` |
| 3 s | How long Quit or logout waits for the restores before terminating anyway | `Sources/KokoPlatform/Engine/Engine+Termination.swift:6` |
| 0.5 s | How far a process start may drift for a live binding to still match | `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:4` |
| 1 | Schema version this build writes (no migration steps) | `Sources/KokoCore/RuntimeState/RuntimeStateCodec.swift:13-16` |
| `state.json` in `Application Support/<bundle id>/` | Where the runtime state lives | `Sources/KokoPlatform/RuntimeState/LiveRuntimeStateFile.swift:12`, `:17` |
| `dev.diegorv.koko-spaces` | Bundle id fallback when running outside the bundle | `Sources/KokoSpaces/KokoSpacesMain.swift:12` |
| `state.json.bad` | Where an undecodable file is kept | `Sources/KokoPlatform/RuntimeState/LiveRuntimeStateFile.swift:9` |
| 0 | Boot session used when the kernel's boot session uuid cannot be read | `Sources/KokoPlatform/BootSession/BootSessionReader.swift:19`, `:24` |

## Divergences

- ADR-0005 and the GLOSSARY ("Crash recovery") say recovery runs at launch when the clean-shutdown flag says the last run did not quit cleanly. The code never reads the flag at launch: re-matching, resuming the desk and rescue run the same way on every launch, after a clean quit too (`Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:22-54`). Issue 12 (resolved) asks for this every-launch behaviour, so the code follows the Issue and the ADR wording is out of date. The flag is used only to relax an invariant check (`Sources/KokoCore/Workspace/WorkspaceState+Invariants.swift:54`).

## Open points

- A matched window found centred on a secondary display at launch: if the file records it as shown and the displays are unchanged, the launch's observation forgets it (it left for another display). If the file records it as parked, or the displays changed, it is kept as parked; an active member is then restored, but a window of another workspace gets no move, so it may stay visible on the secondary display while koko counts it as parked. This follows from `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:264-293`, `WorkspaceState+Relaunch.swift:62-80` and `WorkspaceState+Switch.swift:132`, but no test covers it.
- If moving the damaged file aside fails, koko logs it and launches fresh; its first write then overwrites the damaged `state.json`, so no `.bad` copy is kept (`Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:22-26`). Untested.
- Restart and shutdown are assumed to reach koko through the same terminate request as logout (AppKit's `applicationShouldTerminate`); the code does not tell them apart, the tests only drive `terminate(reply:)`, and the release gate checks the reboot outcome, not the path.
- A failed write does not hold back the event's window moves, so a crash right after a failed write can leave a file that does not record the latest parks. Whether that is acceptable is not stated in ADR-0005.
