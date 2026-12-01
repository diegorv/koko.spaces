# Apps come back

koko keeps a window in its workspace only while it can reach it by its live binding (pid, process start, CoreGraphics window id). When an app quits, each of its windows leaves every workspace with its placements (`WorkspaceState+Observed.swift:284-286` calls `forgetWindow`, `WorkspaceState+Membership.swift:115-125`). After a reboot or a logout no binding is valid, so every record is dropped at launch (`WorkspaceState+Relaunch.swift:75-78`). koko keeps the workspaces, their names and zones, but every window the apps restore is routed as a new window: to its app rule's workspace when koko already runs and the app has a rule (Chrome→1), else to the workspace shown on the display where it opened. The other workspaces come back empty. The same happens when an app is quit with ⌘Q and reopened, crashes, relaunches for an update, or is restarted while koko is stopped.

The owner's example: three Chrome windows, one snapped in a zone of workspace 1, one in workspace 3 and one in workspace 5 on the built-in display. The simulated reboot on 2026-11-30 (Chrome quit while koko ran, koko quit, Chrome opened, then koko opened) shows what happens today. The two windows of hidden workspaces joined workspace 2, the one the AW2724HF showed. The workspace 5 window stayed in workspace 5 only because the built-in display still showed it. Workspaces 1 and 3 came back empty, and the zone was lost.

App rules and seats cannot do this. An app rule is one bundle id and one workspace number (`Sources/KokoCore/Settings/AppRule.swift`). A seat is one app in one zone of an arrangement (invariant 12). Both work per app, so neither can say "this Chrome window goes to 1 and that one to 3". On 2026-11-30 the owner closed arrangement-app-rules Issue 02 as wontfix (`.scratch/archived/arrangement-app-rules/issues/02-an-app-in-several-workspaces-and-its-rule.md`). Any single rule for a split app would send new windows, torn-off tabs included, away from the workspace the owner is in. What the owner asked for instead was "a place that waits for its app's window after a quit and a reopen". This spec builds that place.

## Decisions

Settled with the owner on 2026-11-30, in a grill on the recommended design. The probe logs (`probes/p3.log`, `probes/p5sim.log`) and the design notes are in the owner's checkout under `tmp/apps-come-back/`, which is not committed. The facts the decisions rest on are quoted here.

Probe facts:
- **⌘Q (P3).** Terminal and kitty lose their windows and their pid in the same 100 ms poll. Slack's windows go about 70 ms before its pid leaves the running apps, and Chrome's about 31 ms before. `didTerminate` arrives within 13 ms of the pid going.
- **Reopen (P7).** Terminal restores the exact frame. Chrome restores koko's zone frames for shown windows about 3 s after launch, but only after a transient 1024 × 822 window that lives 2 to 4 s. kitty restores its own frame: y 44 where koko had moved it to 75, below the bar. Slack restores its frame from before the snap. All of them come back free, with no zone.
- **Simulated reboot (P5).** Chrome clamped both parked windows on screen to the same frame (960, 75, 960 × 939) and kept their size. The zone frame of the workspace 1 window was not restored. The transient window came and went before koko started. state.json at koko's quit already held no Chrome member, which is what a shutdown's quit wave does when apps quit before koko.
- **Settings.** At the last restart "Reopen windows when logging back in" was unticked (`TALLogoutSavesState = 0`). Chrome's `restore_on_startup` is unset in every profile, and Chrome restored its windows after ⌘Q anyway. Whether Chrome restores after a real reboot with these settings is not measured yet (Release gate).
- **AXDocument (P1, P2).** Chrome reports the active tab's URL, Terminal reports a `file://` cwd, kitty and Slack report nothing.

The decisions:
- **D1, which windows fill.** A window fills a place of its app only when it comes from a **new process** of the app, inside that process's **restore burst**. The burst is the first 60 s after koko first sees a new window of the process, extended for as long as new windows of the process arrive less than 10 s apart; a first window 3 min or more after koko first saw the process answer starts no burst. ⌘N and torn-off tabs come from the running process, so they never fill, with one exception (owner, 2026-12-01): while a window that filled a place in the burst is still alive the burst stays open, so a ⌘N then can fill a place of its app that no restored window took (The fill gate). This reverses the old plan's Q5 (exact title only), which would fill almost nothing for Chrome or the terminals, since their titles change. Gives up: an app that restores a window after a long quiet gap, or whose first window comes 3 min or more after it answered, and a deliberate reopen of an app after its places expired, route as today. Accepted cost (owner, 2026-12-01): an app that starts with no window (Finder, a start-minimized app) and whose first window the owner opens within 3 min of its start fills its place, which may be in a hidden workspace.
- **D2, which place a window fills.** Simple tiers: frame within 8 pt, then same size, then exact title, then lowest member id. No scoring, no `guessed` flag, no AXDocument tier in v1. Gives up: two windows of one app with equal frames in two workspaces can swap. The swap is visible and a send fixes it.
- **N6, hidden places.** A place in a hidden workspace fills by app like a shown one, with no frame requirement, because P5 showed Chrome clamping parked windows away from their park points. The window is parked, and the HUD says where it went, as a quiet app rule's HUD does today. Gives up: a wrong match can hide a window, and the HUD line is the only sign.
- **N5, validity.** Places captured at koko launch (reboot, logout, koko relaunch) are valid for 10 min after koko starts. Places captured while koko runs (⌘Q, crash, update) are valid for 10 min after the quit. D1's burst gate still applies within those windows. Gives up: a reopen more than 10 min after a quit routes as today. Keeping places until they fill would bring back "kitty reopened hours later vanishes into a hidden workspace".
- **D4, no launching.** koko launches no app and opens no window in v1. Chrome and macOS already reopen apps. Launching is a later feature, after probe P8 (AXPress on New Window) and some weeks of use. Gives up: a window the app does not restore never comes back.
- **N2, precedence.** A waiting place beats an app rule, inside the burst. The rule handles the extras (ADR-0016).
- **N4, closing on purpose.** A window closed while its app keeps running leaves a provisional place. It becomes waiting only if the process ends within 30 s, which covers Slack's and Chrome's windows going a few ms before the pid. Otherwise it is deleted. The 30 s instead of a few ms keeps a slow logout wave from deleting places. Gives up: Slack's red button, or closing Chrome's last window, leaves nothing to come back to.
- **N3, restarted while koko was stopped.** An app restarted while koko was stopped, in the same boot, fills its places at koko's launch. This reverses the old plan's Q2(b), which forgot those records.
- **N1, where places live.** A list of waiting places beside the members, at the top level of the state and decoded leniently. Their placements stay in the owner workspace's existing `remembered` (ADR-0015).
- **D7, one HUD line.** One HUD line per fill batch ("Chrome → Workspace 3, Slack → Workspace 4"). No offer and no button.
- **Visibility.** `koko state` lists the waiting places. The Settings window's Workspaces page shows "N waiting" per app, which replaces the "missing" count that is always 0 today.
- **Give-back, in v1.** If a window that filled a place disappears inside its process's burst while the process still runs, the place goes back to waiting. That covers Chrome's 1024 × 822 profile picker (the 2026-12-01 probe, Give-back), splash screens and other startup windows.
- **Conditional items.** Each is built only on evidence. Out of scope lists each one with the observation that would justify it.
- **D8, the dead skeleton goes.** This feature removes `ClosedAppPolicy`, the optional `Member.window`, `Member.fingerprint` and the old "missing app" wording.

Assumed while writing this spec, then confirmed by the owner on 2026-12-01, except the constants, which the owner made settings:
- **Validity across a koko restart.** Places on disk when koko starts get the launch rule: valid for 10 min after the launch observation. Places captured during a run keep "10 min after the quit" only within that run. Nothing time-based is persisted, because observation time restarts with every Engine run (`Sources/KokoPlatform/Scheduling/LiveScheduler.swift:11`). Read literally, N5 would expire the places a shutdown's quit wave leaves (Chrome quitting before koko, P5) long before the next morning's boot. The cost is at a dev relaunch of koko: the places still on disk are revived for 10 min. A process with a window record re-matched by live binding gets no burst at launch (The fill gate), so the exposure left is a process of the app that had no tracked window when koko quit. Example: Chrome quit with ⌘Q and reopened with no window while koko ran, then koko relaunched; a ⌘N in that Chrome within 3 min of the relaunch (`restoreBurstStartSeconds`) starts its burst and fills a place still waiting, and so can its other new windows in the 60 s after it.
- **HUD format.** Each filled window adds `<app> → <workspace name>` to the line, with ` (hidden)` when no display shows the workspace, as the quiet rule's line does (`WorkspaceState+AppRules.swift:127-133`). Identical entries appear once, and entries are joined by ", ".
- **Settings, not constants** (owner, 2026-12-01). The 10 min, 30 s, 60 s, 10 s and 8 pt are the defaults of flat top-level `settings.json` keys, with no Settings window row: `waitingPlaceSeconds` (600), `provisionalPlaceSeconds` (30), `restoreBurstSeconds` (60), `restoreBurstGapSeconds` (10), `restoreBurstStartSeconds` (180, added on 2026-12-01 after the owner's reboot test) and `fillFrameTolerance` (8, points). They follow `accordionPadding`: a field on `UserSettings`, decoded leniently in `UserSettings+Codable.swift` (a value that does not decode, is negative, is not finite or is above its cap is the default: 86 400 s for a time, since `Duration.seconds(1e300)` traps, and 1 000 pt for the tolerance) and always encoded; the core reads them from a transient `WorkspaceState.waitingPlaceSettings`, set by a `.setWaitingPlaceSettings` event the Engine sends before `.launched` (`Engine+Launch.swift:37`), because `relaunch` needs the validity. settings.json is read once at launch, so a hand edit applies at the next launch. Each key comes with the first Issue that reads it: 01 the first two, 03 `fillFrameTolerance`, 04 the burst keys. Issue 10 would have added `activationGuardSeconds` (10) the same way; it was closed `wontfix` (Activation guard).
- **Workspace delete and a cancelled new workspace.** Deleting a workspace, or cancelling the name prompt of a new one, drops its places instead of moving them to the workspace that takes its members. The delete alert (`DeleteConfirmationModel.swift:40-41`) does not mention them.
- **Read model shape.** `koko state` lists waiting places only, not provisional ones, as `workspaces[].waiting`.

## Behaviour

### The model

- **Waiting place.** A record kept beside the members in `WorkspaceState.waitingPlaces`. It holds:
  - the member id the window had;
  - the app's bundle id;
  - the owner workspace;
  - the process that owned the window, as its pid and process start;
  - the window's last shown frame and its display;
  - its last non-empty title;
  - whether it is still provisional.
- **Its placements.** The record holds no placement. At capture, `Workspace.remember(member)` with no exception moves every placement of every variant and display configuration into the owner workspace's `remembered` (`Workspace.swift:70-78`). At a fill, `recall(member)` gives them back (`Workspace.swift:85-100`). Display changes remap `remembered` (`WorkspaceState+DisplayChange.swift:153,162`), and so do zone edits (`Arrangement.swift:86-89`), variants matched by name and saved-arrangement restores (`WorkspaceState+SavedArrangements.swift:178`). The places get all of that with no new code. Update the `remembered` doc comment (`Arrangement.swift:13-16`) and invariant 11's doc (`Invariant.swift:32-35`) to say it also holds the placements of waiting places.
- **What the record does not keep.** The window's crossing memories in other workspaces (their `remembered` entries) are dropped at capture, as `forgetWindow` drops them today.
- **The last shown frame.** It is a match key only. It is not remapped on a display change and is not under invariant 6.
- **A process** is a pid and a process start. A window's process differs from a place's when the pids differ, or when they are equal and the starts differ by more than `processStartTolerance` (0.5 s, `WorkspaceState+Relaunch.swift:6`): pids repeat across boots. A process is **gone** when no app in the observation has that pid with a start within the tolerance. A start of 0 means the kernel no longer knows the pid (`LiveWindowSystem.swift:170-179`), so that process has ended.
- **Transient state.** It stays out of `CodingKeys` and is zeroed in `persistedPart` (`RuntimeStateChange.swift:23-33`), so it never causes a write:
  - each process's restore burst, by pid and process start: when it started, when the last window arrived in it and when the last window that filled a place in it went, the windows that joined in it without a place (for the extended give-back), or that it gets none;
  - the windows first seen with the left mouse button down;
  - when each provisional place was closed;
  - each place's end of validity;
  - the places filled in this run, each with the place's whole record and validity, for give-back;
  - the settings above (`waitingPlaceSettings`), which a launch keeps, as it keeps `accordionPadding`.
- **Codec.** `waitingPlaces` is decoded with `decodeIfPresent`, as `savedArrangements` is (`WorkspaceState.swift:207-209`), and element by element: a place that fails to decode is dropped and the others are kept, so one malformed place never sends state.json to `.bad`. A schema-6 state.json without the key decodes with no places. No schema bump. An older koko build ignores the key and drops it when it writes; it can still read the file because `Workspace` keeps writing `closedAppPolicy` (see "The dead skeleton goes").
- **Invariant 13** (`Invariant.swift`, checked in `WorkspaceState+Invariants.swift`):
  - every place, waiting or provisional, names an existing workspace;
  - its member id is no workspace's member and no other place's;
  - every id in the `remembered` of a workspace's arrangements (every variant, every configuration) is a member or a place's member somewhere. `savedArrangements` is not checked: a saved workspace keeps ids that have left, by design (`WorkspaceState+SavedArrangements.swift:177-178`).

  Every path that drops a place also calls `forgetPlacements(of:)` in every workspace: expiry, a provisional place's deletion, a workspace delete and a cancelled new workspace.

### Capture

**While koko runs**, at the gone loop (`WorkspaceState+Observed.swift:284-286`), each gone window that no native-tab swap explains is handled by these rules. The tab-swap re-bind (`:184-220`) runs first, so a swap never becomes a place.
- **Its app has no bundle id** (an empty `BundleID` raw value, `LiveWindowSystem.swift:54`): it is forgotten, as today.
- **Its process is gone:** it becomes a waiting place, valid for 10 min.
- **Its process still runs:** it becomes a provisional place, unless give-back applies (below).

Capture does everything `forgetWindow` does (`WorkspaceState+Membership.swift:115-125`): the window is no longer tracked, the member leaves its workspace, `lastFocused` and `focusHistory` drop it, and other workspaces forget their crossing memories of it. The one difference is the owner workspace's placements, which `remember(member)` moves into `remembered` instead of forgetting them. Capture at launch (below) does the same.

The place is written in the same reducer step that removes the window, so it is on disk before any effect (ADR-0005).

**A locked session.** `observe` ignores locked observations (`:42`). A quit seen while the screen is locked is captured at the first unlocked observation when koko keeps running, and at the next launch when koko quit while locked (a logout).

**At koko's launch**, at the drop (`WorkspaceState+Relaunch.swift:75-78`), each record that does not re-match by live binding is handled before `observe` runs. That way the launch observation's windows can fill.
- **No bundle id:** forgotten.
- **From another boot session:** a waiting place.
- **Same boot, process gone:** a waiting place (N3).
- **Same boot, process alive, window gone:** forgotten, as today. It was closed, or swapped for a tab, while koko was stopped.

Places already on disk are kept, except provisional ones. In another boot session every provisional place becomes waiting, with no process check, since a pid check could match an unrelated process of the new boot. In the same boot, a provisional place whose process is gone becomes waiting, and one whose process still runs is deleted. Every place known at launch is valid until 10 min after the launch observation's `time`.

### Provisional places

- **Never fill.** A provisional place cannot be filled.
- **Settled lazily,** at each observation `observe` handles, with no timer and no platform code:
  - an observation that sees the process still running more than 30 s after the close deletes the place;
  - otherwise, the first observation that sees the process gone makes the place waiting, valid for 10 min from that observation.

  The next observation can come long after the close, after a sleep or a locked stretch (`ContinuousClock` counts sleep). The place still becomes waiting when no observation saw its process running more than 30 s after the close.

### Order inside one observation

Provisional places are settled first, then expired places are deleted, then gone windows are captured, then newcomers and strays are matched. A quit and the new process's windows seen in the same observation are captured, then filled: for example, Chrome updated while the screen was locked, both seen at unlock. All of this runs only in observations `observe` handles (not locked, at least one display).

### The fill gate

A managed window that has not joined is a fill candidate on the first observation that would join it, the first with the left mouse button up: newcomers are not handled while it is down (`WorkspaceState+Observed.swift:314`). This covers a newcomer on a display and a stray, on both paths. All of these must hold:
- the desk is in the normal view and no name prompt is open (invariant 5: nothing parks during show all);
- its app has a bundle id and the window is not left alone;
- it was not first seen with the left mouse button down. That is a torn-off tab. `decide` records such sightings while `isLeftMouseDown`;
- its process differs from the place's (The model);
- its process is inside its restore burst:
  - a window **arrives** at the first observation where it is untracked and passes `Eligibility.isManaged`, whatever then routes it (fill, rule, seat, join, stray, rescue). A native-tab swap is not an arrival;
  - the burst starts at the first observation where a window of the process arrives, not where its app first answers (owner, 2026-12-01): after a reboot under load WhatsApp answered at koko's launch and showed its window more than a minute later, past a burst counted from the answer. A window arrives only from an app that answers, so a trust revocation during the launch scan (`Engine+Launch.swift:8-10`) still starts nothing. The first window must arrive less than 3 min (`restoreBurstStartSeconds`) after koko first saw the process answer, or the process gets no burst at all: a window the owner opens minutes after login is no restore, and a process koko adopted at a first launch never gets one hours later;
  - at launch, a process with a window record re-matched by live binding gets no burst, since koko knew it before the relaunch. Every other process running then starts its burst at the launch observation when it has a window there, or at the first one after it where a window of it arrives: after a reboot or a logout, or when the app was restarted while koko was stopped;
  - it ends 60 s after it started or 10 s after the last window that arrived in it, whichever is later. Every arrival inside it extends it;
  - it does not end while a window of the process that filled a place in this burst is still tracked, and once the last such window goes, it ends no earlier than 10 s after that departure (owner, 2026-12-01, Issue 06). A profile picker can wait any length of time for a click, and Chrome restores its windows only after it (Give-back). Accepted cost: while such a window lives, a ⌘N of that process can fill a place still waiting. A restored window that filled a place counts too, so for an app whose restored windows stay open the burst lasts until its places have filled or expired. Bound (owner, 2026-12-01): a filled window holds the burst open, and its departure counts, only until its place's validity before the fill passes, so no burst outlives the places it filled;
  - once it ends, it never reopens for that process;
- the place is waiting, not provisional, and still valid.

The fill is not gated on `isSettled`. App rules and seats wait for a settled observation (`WorkspaceState+Observed.swift:325,333`), but a fill does not, so a display arriving late at login drops no fill. A window is a candidate on that one observation only: if no place takes it then, it routes as today. This feature never moves a window that has already joined, except once by the extended give-back (Give-back).

### The match

Among the candidates of one observation and the valid places of their apps, pairs are taken greedily, best first. Pairs are ordered by these keys, in turn:
1. **Frame.** The candidate's frame is within 8 pt of the place's last shown frame: each of x, y, width and height.
2. **Size.** Width and height are each within 8 pt.
3. **Title.** The candidate's title is non-empty and equal to the place's.
4. **Member id.** Lower first.

Remaining ties go by observation order. A pair whose window or place is already taken is skipped. An app with one place fills it whatever the frame, which is the Slack and kitty case from P7.

### Where a filled window goes

The fill runs first in the newcomer loop (`WorkspaceState+Observed.swift:322-343`), before `ruledWorkspace` (`:325`). The order is: **place, then app rule, then seat, then join where it opened.**
1. **Join.** The window joins the place's workspace with the place's member id and a **new** window key. `joinWorkspace(at:on:_:of:)` mints a member id today (`WorkspaceState+Membership.swift:27`), so it gains a reused-id form. The new key is the highest, so in an accordion zone the window takes the last edge (`WorkspaceState+Accordion.swift:18-24`), not its old position.
2. **Placements.** `recall(member)` gives back the placements. A configuration it has none for keeps the free placement the join gave, at the window's frame. A zone that is gone is dropped by `recall`.
3. **Strays.** A stray is a window `rescue` would move. While koko runs that is a window that lies on no display (`liesOnNoDisplay`, `WorkspaceState+Observed.swift:177`). At launch it is one whose centre is on no display, rescue's own test (`WorkspaceState+Relaunch.swift:173-176`), so a window whose centre is off every display but that still overlaps one is filled, not rescued. Before it joins, a stray takes the frame of its placement for the current configuration in the owner's active variant, read from `remembered[member]` before `recall`:
   - a free placement's frame;
   - for a zone, the zone's frame on the display the placement names when it is connected, else on the main display.

   That display is the one passed to `joinWorkspace(at:on:)`. With no placement for the configuration, the stray takes the centred frame `rescue` gives (`:180-185`). That keeps invariant 6.
4. **Place it.** Every display is re-asserted with the filled windows in `restoringShown` (`assertDesk`, `WorkspaceState+Switch.swift:238`). A shown place's window goes to its placement on the display that shows its workspace, even the display it opened on. A hidden place's window is parked.
   - The fill never goes through `followAppRules` or `seatNewcomerAway` (`WorkspaceState+AppRules.swift:82`, `WorkspaceState+Seats.swift:146`). They would switch a display for a `switch` rule and overwrite the recalled placement with a seat.
   - A fill switches no display and focuses nothing.
5. **The park guard.** The new window key puts a fill's park in `parkedByEvent` (`Engine.swift:437-444`), so that scan's activation of the app does not undo it (`Engine.swift:568-576`). An activation that arrives in a later notice for a parked filled window with no shown sibling still switches `targetDisplay` (the focused display, else the main one) to that workspace (`WorkspaceState+Activated.swift:52-58`), as it does for a quiet rule's window today, unless the activation guard ignores it (Activation guard, Issue 10).

**Running path.** The fill's effects go with the seat restores, before the re-parks (`WorkspaceState+Observed.swift:356-358`). Strays fill inside `observe`, before `handle` rescues the rest (`WorkspaceState+Handle.swift:70-74`).

**Launch path.**
- **Before the rescue.** Records become places before `observe` (above). Launch-observation windows fill inside `observe` (`WorkspaceState+Relaunch.swift:82`), and strays fill before `rescue` (`:104`). The rules are cleared at launch (`:60`) and sent after `.launched` (`Sources/KokoPlatform/Engine/Engine+Launch.swift:31-37`), so in both start orders the rules see only the extras.
- **Restores.** `assertDesk` restores, as `restoringShown`, the filled windows the first-variant activations did not already restore: `(resized ? remaining : []) ∪ (filled − activation restores)` (`:102-110`). A window is never restored twice.
- **HUD.** `relaunch` returns its own HUD line, since it drops `observe`'s effects (`:82`).

### Give-back

When a window that filled a place in this run is gone while its process still runs, that process's burst is still open, and the window is still a member of the place's workspace, its member does not become a provisional place. The place comes back exactly as it was before the fill, from the copy kept in "the places filled in this run": the old process (pid and process start), the last shown frame, the display, the title and the validity. It does not take the gone window's process or frame. With the new process, the "process differs" check would block every window of that process, and nothing would ever fill the place. `remember(member)` in that workspace moves the placements back to `remembered`.
- A window that changed workspace since the fill (a drag, a send) gets no give-back: Capture handles it.
- The window's arrival counts toward the burst. While it is tracked, and until its place's validity before the fill passes, the burst stays open, and its departure ends the burst no earlier than the gap after it (The fill gate). A gone window outside the burst follows Capture.

**Chrome's profile picker takes the place first.** The main session's probe on 2026-12-01 (Issue 04's Comments; Chrome quit with koko running, then reopened, CG windows and `koko state` polled every 100 ms) settled the open question. The 1024 × 822 window of the new pid appeared 0.8 s after Chrome reopened, and koko tracked it (managed) 0.2 s later. It is Chrome's profile picker, not a window that vanishes on its own: it stayed about 21 s, until the owner clicked a profile, and only then did Chrome restore its window (1920 × 939, the original's size) and close the picker. P5 and P7 saw a window of the same size live 2 to 4 s. The picker arrives alone, inside the burst, and takes a place by size or by the lowest member id. The restored window that needs that place finds it taken, so Chrome's rule sends it to workspace 1 (or it joins where it opened), and its zone is lost. With a single place the restored window always lands wrong. A tie-hold of about 5 s would not have helped: the restored window came about 20 s after the picker.

**Extended give-back** (owner, 2026-12-01, option (a); Issue 06). When a place comes back inside the burst, a window of the same process that joined in this burst without a place (by rule, seat or join) moves into it, once: a frame match first, then a size match, then a window that arrived at most 10 s (`restoreBurstGapSeconds`) before the place came back, then the lowest window key (owner, 2026-12-01: Chrome restored its window 31 pt narrower than the zone as it closed the picker, and a size gate left it out; a window the owner opened minutes earlier is not the one the place waited for). Accepted cost: a window of the process that matches the place's size and joined in the burst moves into it when the owner closes the window that filled it, while the burst is held open. The move is a fill: the window leaves the workspace it joined, keeps its window key, takes the place's member id and placements (`recall`) in the place's workspace, is restored or parked as any fill, and the fill line names it on the HUD. This relaxes "never moves a joined window" for that case only; Issue 06 amends ADR-0016's Match bullet and the glossary's **Fill** entry. When the picker and the restored window change in one observation, give-back runs in capture before the match, so the restored window simply fills the returned place.

### Activation guard

Not built: Issue 10 was closed `wontfix` on 2026-12-01 (owner). A probe that day (Issue 10's Comments) reproduced no unasked switch, so nothing here is planned until one is seen again, with a recording.

As planned for Issue 10 (owner, 2026-12-01). An activation of a window that koko parked on its arrival less than 10 s ago is ignored, whatever scan asked for it: the desk does not switch to that window's workspace. The 10 s is the `settings.json` key `activationGuardSeconds` (default 10), with the same pattern and cap as the other keys. An arrival park is one the Engine already records for the scan guard (`Engine.swift:437-444`): on an observation, the park of a window the state did not hold before it (a fill while running, a quiet rule's newcomer), and the park of a window the extended give-back moved into a returned place (its member id changes in that observation); on `.launched`, the park of a window the persisted state did not hold (a launch fill). So it changes the quiet rule's behaviour too. A switch's or a send's parks are not guarded, so ⌘-Tab back to an app right after hiding its workspace still follows it. The probe on 2026-12-01 saw the trigger: about 24 s after the ⌘Q, the activation of Chrome's restored window, which its quiet rule had just parked in workspace 1, switched the AW2724HF to workspace 1 unasked (`WorkspaceState+Activated.swift:52-58`). Cost: ⌘-Tab or a Dock click to such an app within 10 s of the park shows nothing; after that it switches as today. The guard lives in the Engine beside the scan guard, because an `.activated` event carries no time.

### Validity and expiry

- **While koko runs:** a place captured then is valid until 10 min after its quit, the observation that saw its process gone.
- **At launch:** a place captured then, or loaded from disk, is valid until 10 min after the launch observation's `time`. The launch waits for Accessibility trust (`Engine+Launch.swift:24-27`), which a re-signed dev build often loses, so the clock cannot start with the Engine (`LiveScheduler.swift:11`). The bursts that start at launch start at that same observation.
- **Expiry deletes.** At each observation an expired place is deleted, and its member id is dropped from every `remembered`. An expired place is never kept as stale.

### Places elsewhere in koko

- **Empty workspaces.** A workspace with a place, waiting or provisional, is not empty. This applies wherever a workspace's emptiness decides what a display shows: `WorkspaceState+DisplayChange.swift:73` and `WorkspaceState+DisplayAssignment.swift:63,84`. After a reboot capture empties every workspace before the first observation, and a display late at login would otherwise give away a workspace whose windows are about to come back. Provisional places count because during a logout windows go about 31 ms before their pid, so state.json at koko's quit can still hold them. This amends the "empty" of ADR-0010 (a survivor takes the lost display's workspace when its own has no members; a display gets the lowest-numbered empty hidden workspace), of ADR-0011's 2026-11-28 amendment and of ADR-0014 (the display a move leaves). ADR-0015 records it.
- **Workspace delete.** It drops the workspace's places (`WorkspaceState+Delete.swift:63-76`) and their entries in every `remembered`. Cancelling a new workspace's name prompt also removes a workspace (`WorkspaceState+Switch.swift:198`, `workspaces.remove(at:)`) and does the same: capture still runs while the prompt is open, though no fill does.
- **Saved arrangements.** `saveArrangement` (`WorkspaceState+SavedArrangements.swift:26-45`), the quit's save included, copies into the saved workspace's placements each place's placement (waiting or provisional) for the current configuration in the active variant. Without that, a logout's quit-save would record a desk depleted by the quit wave. The restore already skips ids that are not members (`:177`) and keeps the live `remembered` (`:178`). Until a fill brings the member back, `koko arrangement show` lists such a row with `app` and `bundleId` null (`SavedArrangementDetail.swift:215-229`), as it lists a saved member that has left today.
- **App rules from the desk.** `appRulesFromDesk` runs at every `koko arrangement save` (`CommandResolver.swift:962-963`). A place adds its workspace to its app's set of workspaces, so it can block a rule but never creates one: an app with a live window in workspace 2 and a place in workspace 4 is split and gets no rule, and an app with only places gets none.
- **The status menu and the bar** are unchanged. A workspace with only places still reads `empty` (`StatusMenuModel.swift:279-280`), and the bar lists apps with windows only (`BarSnapshot.swift:136`, ADR-0009).

### What the owner sees

- **HUD.** One line per fill batch, for example `Chrome → Workspace 1, Chrome → Workspace 3 (hidden)`. At launch, `relaunch` returns it. While running, `observe` returns one announcement (`WorkspaceState+Observed.swift:45-53`) and moves into it every `.announce` text from `seated` and `rule.moves`, in this order: the fill line, the rule and seat lines, the put-back lines, the misfit lines, the arrangement line. Each announcement replaces the one before it on the HUD (`WorkspaceState+Handle.swift:222-226`), so without that merge the fill line would hide a quiet rule's "(hidden)" line, the only sign of where an extra window went.
- **`koko state`.** Each workspace gains `waiting`: one entry per waiting place, as `app` (the name macOS shows, else `null`), `bundleId` and `title`, in member-id order.
  - Provisional places are not listed.
  - The read model's `schemaVersion` becomes 11 (`ReadModel.swift:307`). `docs/spec/koko-state.md` says `10` in its text and `9` in its Fixed values table; both become 11.
  - `changedParts` gains `<workspace>.waiting` (`ReadModel.swift:438-455`). `revisionKey` (`ReadModel.swift:420-427`) clears place titles as it clears window titles, so neither the key nor `changedParts` depends on a title.
  - The revision moves while an app comes back.
  - With `source: "file"`, `waiting` lists the places on disk, which may be past their validity. `koko-state.md` says so.
- **Settings window, Workspaces page.** A workspace's rows are its members and its places, grouped by app. Each row shows the live window count and "N waiting" when it has places; a row with only places shows "N waiting" alone (`SettingsWindowModel.swift:108-128,720-724`, `Sources/KokoSpaces/WorkspacesPageView.swift:183`). The row's waiting count replaces `missing`. `appNames` (`Sources/KokoSpaces/SettingsWindowView.swift:31-34`) adds the places' apps, so a row with only places shows the app's name, not its bundle id. Provisional places are not counted, as in `koko state`.

### The dead skeleton goes

- `ClosedAppPolicy` (`Sources/KokoCore/Workspace/ClosedAppPolicy.swift`) and `Workspace.closedAppPolicy` (`Workspace.swift:22,28,42,51`) are removed.
  - An older file's key is ignored when decoding.
  - `Workspace` still writes the constant `"closedAppPolicy": "showMissing"`, from a hand-written `encode(to:)`. An older build requires the key, because its `CodingKeys` are explicit (`Workspace.swift:27-29`), and without it would set state.json aside as `.bad`, losing workspaces, zones, variants and saved arrangements. Older builds run here often: worktree builds of other branches, an old installed copy, e2e runs. The key can go in a later release.
- `Member.window` becomes a `WindowKey` and `Member.fingerprint` goes (`Member.swift:6-9`). The `member … has no window` branch of invariant 2 goes with them (`WorkspaceState+Invariants.swift:39-42`), along with `compactMap(\.window)`-style unwrapping where it only served the optional. Invariant 2's rule and doc are unchanged.
- `TrackedWindow.fingerprint` and `Fingerprint` stay: they hold the app and the last title. Update the comment in `Fingerprint.swift:1-2`.
- The "missing app" wording goes from the code (`WorkspaceState+Membership.swift:114`, `SettingsWindowModel.swift:114-127`, `WorkspaceState+Accordion.swift:24` "A missing app takes no place", the MVP 02 comment at `LiveWindowSystem.swift:50-52`), the glossary and the docs listed under "Docs this changes".

### Cases

- **Three Chromes (1 zoned, 3, 5 on the built-in) after a reboot.**
  - If koko quit before Chrome, Chrome saved the parked windows at their last shown frames. All three match by frame: the workspace 5 window stays on the built-in display, the workspace 1 window goes back to its zone (shown), and the workspace 3 window is parked.
  - If Chrome quit first (P5), the parked pair come back clamped to one frame. Size matches both, so title and then the lower member id decide. They may swap, visibly.
- **Reboot, koko before the apps.** The apps' restored windows arrive as newcomers inside their bursts and fill. Rules see only the extras.
- **Reboot, koko after the apps.** Their windows are in the launch observation, inside the burst that starts at launch, and fill before the rescue.
- **Logout.** Same boot, new pids. Places come from the quit wave, or from the drop at launch. The instance check passes, and it runs as a reboot does.
- **⌘Q and reopen within 10 min.** The place is captured when the pid goes, and the reopened process's windows fill inside its burst. Slack's and Chrome's windows go a few ms before the pid and pass through a provisional place.
- **An app crash, or an update relaunch.** Same as ⌘Q.
- **App restarted while koko was stopped (same boot).** Its records become places at launch, and its windows fill there (N3).
- **⌘N or a torn-off tab.** It comes from a process whose restore burst has ended, so it never fills, and a rule, a seat or the join routes it as today. A torn-off tab never fills even inside a burst, since it is first seen with the mouse button down. The exception is a ⌘N in the first seconds after the app restarted, inside its burst, which can fill a place still waiting, and the first window of a process that started with none, opened within 3 min of its start. The burst also stays open while a window that filled a place in it lives (The fill gate), so a ⌘N then can fill a place still waiting too.
- **koko relaunched, same boot.** Processes whose windows re-match get no burst, so their ⌘N never fills. An app restarted while koko was stopped gets one (N3).
- **Closing a window on purpose, app still running.** A provisional place, deleted after 30 s.
- **Display change.** Placements follow in `remembered`. A workspace with places is not empty, and a fill is not held back by an unsettled observation.
- **Workspace delete, or a new workspace's name prompt cancelled.** Its places go.
- **Saved arrangements.** A save copies place placements, the member id is reused at the fill, and a later restore puts the window back in its zone.

### Docs this changes

- `docs/spec/windows-come-and-go.md`:
  - W:4 ("There is no 'remember the app' today") is rewritten: the quit half in 01, the reopen half in 04;
  - W:12 ("Unless an app rule names its app … it always joins the workspace that is active"), "A ruled app's new window opens in its workspace" (W:16), "A seated app's new window goes to its seat on the other display" (W:45) and the Multiple displays seat and rule bullets (W:180-182) gain the order place, rule, seat, join;
  - "New windows wait for the mouse button" (W:73) says a window first seen with the button down never fills;
  - "Closing a window drops it from its workspace" (W:89-95) gains the provisional place;
  - "An app that quits: every window is forgotten" (W:97-103) is rewritten under the heading "An app that quits leaves a waiting place", and "An app that relaunches while koko runs" (W:105-111) is rewritten, give-back included;
  - "Title changes" (W:141) gains that the title is the match's third tier;
  - the membership invariant text (W:165) is rewritten;
  - "Not covered" W:171-173 is rewritten;
  - the Multiple displays bullets on an app relaunching while koko runs (W:178, W:186);
  - the Open points W:207 (an app that reopens a window at the park point) and W:209 (the bundle id);
  - Fixed values gains rows for 10 min, 30 s, 60 s, 10 s and 8 pt, and, had Issue 10 been built, the activation guard's 10 s, each a default that names its `settings.json` key;
  - the quiet rule's "Its workspace is hidden" bullet (W:24) would have gained the activation guard (Issue 10, closed `wontfix`).
- `docs/spec/persistence-and-recovery.md`: the state.json contents (P:11); the settings.json keys and their defaults (P:135); "Relaunching koko in the same boot" (P:71-77); "Stray off-screen windows are pulled back at launch" (P:89-93); "After the Mac restarts" (P:97-103) and "Logging back in" (P:105-111) are rewritten, with their headings unchanged; "Not covered" P:253-254 goes; the Multiple displays "Rescue at launch" bullet (P:266).
- `docs/spec/parking-and-rescue.md`: "Rescue at launch" and "Rescue while koko runs" (:141-155) and the Multiple displays rescue bullet (:175): a window that fills a place is not rescued.
- `docs/spec/displays.md`: "empty" is defined once (:167-170) and :93, :105 and :228-230 match it; the save (:39) carries place placements.
- `docs/spec/cli.md`: the move filler's "empty" (:130, :928); a rule applies to new windows except those that fill a waiting place (:647, :665); `koko arrangement save` (:711) and `show` (:715); the `conflict.changed` labels gain `.waiting` (:828).
- `docs/spec/workspaces.md`: "Cancel or Esc at the prompt discards the new workspace" (:53) and "Delete ▸ deletes any workspace after a confirmation" (:129) delete the workspace's places.
- `docs/spec/switching-and-show-all.md:40`: a switch rule switches no display for a window that fills a place. "⌘-Tab to an app whose windows are all elsewhere: the desk follows" (:145-151) gains the activation guard's exception (Issue 10).
- `docs/spec/build-mode-and-templates.md`: Seating (:137), a filled window keeps its recalled placement, not the seat; "a closed-app setting" (:223, and :270 in the Evidence list) gets a pointer to ADR-0015.
- `docs/spec/koko-state.md:13,23,25,81` changes, and it says that `waiting` read from the file may list expired places.
- `docs/spec/README.md`: :54 and :60 (Biggest gaps, and the Untested and Hand-checked counts that follow the changed tags).
- `docs/spec/bar-bridge.md:186` changes ("missing apps are not built" becomes "waiting places are never listed").
- `docs/spec/menu-bar-and-login.md:114`: '"1 missing" in orange for windows whose app closed' becomes "N waiting".
- `docs/spec/zones-drag-and-snap.md:65`: "a missing app takes no edge" goes; a filled window takes the last edge.
- `docs/manual-checks.md`:
  - rule 7 (`koko state`'s schema) becomes 11;
  - check 1 gains a step with a waiting place on the MacBook's workspace at the unplug;
  - §8 "A reboot, and a logout" changes, plus a ⌘Q check;
  - §18 step 3 (Spotify quit and reopened with workspace 5 hidden) now fills Spotify's place: the expected HUD becomes "Spotify → <workspace 5 name> (hidden)". The rule's line shows only for a reopen after the place expired;
  - §22 gains a step for "N waiting" and `koko state`'s `waiting`.
- `GLOSSARY.md` changes, the **Workspace move** entry's "empty" included, and ADR-0015 and ADR-0016 are added. The **Read model** entry lists the workspace's waiting places (08).
- Status lines: ADR-0010's, ADR-0011's and ADR-0014's say they are amended by ADR-0015 (what an empty workspace is); ADR-0011's also by ADR-0016 (the rule's precedence).
- ADR-0004's sentence about the fingerprint (`docs/adr/0004-private-axuielementgetwindow-for-identity.md:11`) and ADR-0009's "missing-app members are built later" (`docs/adr/0009-bar-bridge-before-the-cli.md:25`) get a pointer to ADR-0015.

## Out of scope

- **Launching apps or opening windows (D4).** A later feature after probe P8 (AXPress on an app's New Window menu item) and some weeks of use show apps that fail to restore. It needs a launch effect, an app table and a reversal of `docs/spec/cli.md:917` ("no command launches an app").
- **Conditional items.** Each is built only when the named observation is made:
  - **Give the keyboard back:** when a fill parks the front window, focus the previous shown window. Trigger: an app relaunched while the owner types elsewhere (Slack's update) leaves the keyboard in a parked window, and a refocus is shown to stick.
  - **Tie-hold or an AXDocument tier:** hold a tied window up to about 5 s for its title, or match Chrome by the active tab's URL. Trigger: the identical-frame swap between two hidden places is seen after a real reboot. (Chrome's profile picker taking a place is handled by the extended give-back instead; see Give-back.)
  - **`willPowerOff` flag:** keeps provisional places through a shutdown. Trigger: a process seen lingering more than 30 s after its windows during a logout or a shutdown.
- **Not planned:** scored matching, a `guessed` flag, a per-workspace policy picker, an offer HUD or an Open button, a forget command, the bar or the status menu listing places.

## Testing

- **Core reducer tests, test first.** Most of the behaviour is core logic, tested in `Tests/KokoCoreTests` with fake observations and a fake clock (`Observation.time`). One test, or a small group, per behaviour:
  - capture on a pid gone and a provisional place on a window gone, both clearing `lastFocused` and `focusHistory`;
  - provisional settlement at 30 s, both ways, and a place that becomes waiting when the next observation comes long after the close;
  - capture at launch: other boot (provisional places become waiting), same boot with the process gone, same boot with the process alive, no bundle id;
  - the burst: start at the process's first window, the 10 s extension, closed for good, none at launch for a process with a re-matched record;
  - same process never fills, and a window first seen with the button down never fills;
  - each match tier and greedy assignment over one observation;
  - a quit and the new process's windows in one observation: captured, then filled;
  - shown fill restored to its zone, hidden fill parked;
  - the HUD line, while running and at launch, and its order with a quiet rule's line in the same observation;
  - place before rule, and rule for the extras;
  - give-back restores the original record, and a window of the same process fills the place afterwards; a filled window sent elsewhere gets no give-back;
  - validity at 10 min for both kinds, at launch counted from the launch observation;
  - stray filled before the rescue;
  - emptiness at a display change;
  - workspace delete and a cancelled new workspace;
  - the quit-save carrying place placements;
  - `appRulesFromDesk` with places;
  - `koko state`'s `waiting` and `changedParts`;
  - the Settings rows;
  - invariant 13.

  One test checks that both start orders (koko first, apps first) give the same desk.
- **Settings.** `SettingsCodecTests` checks each new key as `accordionPadding` is checked (`SettingsCodecTests.swift:211-213`): missing, negative, not finite or not a number reads as its default, and a valid value reads as given. A reducer test per key shows the rule uses the configured value, not the default. An Engine test shows the values reach the state before `.launched`.
- **Tests that pin today's behaviour** change with the Issue that changes it: `RelaunchTests` at `:70`, `:412` and `:435-437`, `RuntimeStateCodecTests.swift:156` (it expects `closedAppPolicy` "forget"; the constant is now "showMissing"), and the random sequences, which gain an app quit, a relaunch under a new pid and a cancelled name prompt, with invariant 13 checked at every step.
- **Codec.** `RuntimeStateCodecTests` gets a schema-6 state.json without `waitingPlaces`, with `closedAppPolicy` on its workspaces and `fingerprint: null` on its members. It decodes, keeps its workspaces and has no places. A list with one malformed place decodes with the others. Encoding writes no transient field, and writes `closedAppPolicy` on every workspace.
- **Engine.** `Tests/KokoPlatformTests` gets a test that a fill's park followed by the same scan's activation of the app does not switch the desk.
- **Activation guard (Issue 10, closed `wontfix`: not built).** Engine tests with the fake scheduler: an activation, from any scan, of a window parked on its arrival 9 s earlier switches nothing, and at 11 s it switches as today; a quiet rule's park and a launch fill's park are guarded, a switch's park is not; `activationGuardSeconds` decodes with the same fallbacks and cap as the other keys and sets the guard.
- **E2E.** The Issues that change what happens on the desk carry `E2E: day, day-02`: Claude quit and reopened (day02.c4, day02.c6) now passes through a waiting place.
  - c4 still passes: it reads `windows`, and places go to `waiting`. Its `asBuilt` anchor (`e2e/scenarios/day/day-02-a-focus-hour-and-a-second-chrome.scenario.ts:399`) points at the heading this feature rewrites, so the Issue lists that file and the new anchor, `docs/spec/windows-come-and-go.md#An app that quits leaves a waiting place`.
  - c6 should still hold: the zone survives through the `replaceZones` remap of `remembered`, and the fill line names no display.
  - The e2e oracle moves to read-model schema 11, with `waiting` on every workspace, and so do its fixtures, testdata and fakes (08).
  - apps-01 and koko-01 have no scenario file. A reboot is hands-only (`.scratch/archived/real-e2e/spec.md`, Out of Scope), and so is a logout (`docs/manual-checks.md` §8). So ⌘Q and reopen of the owner's apps, the simulated reboot, a real reboot and a logout are the Release gate.

## Release gate

The feature is released when the owner has worked through this list on an installed build, on the owner's Mac. The main session records the result as a feature-level Log line in the ledger. No Issue lists these items. Each item is written as a check in `docs/manual-checks.md` (§8 "A reboot, and a logout", rewritten, and a new ⌘Q check), which holds the steps and the snapshots to diff.

1. **⌘Q and reopen within 10 min.**
   - Chrome with three windows (workspace 1 in a zone, workspace 3 hidden, workspace 5 on the built-in display): each comes back to its workspace, the zoned one in its zone and the hidden one parked. One HUD line names them. Note whether Chrome's profile picker took a place and gave it back after the profile was picked (Give-back).
   - Then Slack, kitty and Terminal, one window each in a hidden workspace: each is parked back in its workspace.
   - A ⌘N in Chrome after it settles opens where it opens, or follows Chrome's rule.
2. **Simulated reboot, apps first.** Quit Chrome with koko running, quit koko, open Chrome, open koko: the three windows fill at launch, as in item 1.
3. **Simulated reboot, koko first.** Quit Chrome, quit koko, open koko, open Chrome: the same result. Note whether Chrome's profile picker took a place and gave it back after the profile was picked (Give-back).
4. **One real reboot** with the item 1 desk. Note whether Chrome restored its windows with "Reopen windows" unticked, the order koko and Chrome started in, and where each window went.
5. **One logout** with the same desk: the same result as item 4.
