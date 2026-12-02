# koko.spaces

koko.spaces is a macOS menu-bar app that groups windows into named workspaces and switches between them by parking the windows that are not in use just off-screen. This glossary fixes the words used in specs, tickets, code and tests.

Each connected display shows its own workspace (ADR-0010). The [as-built spec](docs/spec/README.md) describes how the desk behaves.

## Workspaces and windows

**Workspace**:
A named, numbered group of windows together with how they are arranged on each display, in each of its variants. A workspace is live state: changes take effect as the user makes them, with no save step. It is not a snapshot and not a macOS Space.
_Avoid_: space, desktop, profile, preset, snapshot

**Workspace number**:
The digit (1 to 9) a workspace gets when it is created: the lowest number that is free at that moment. It never changes because of a rename, only by a reorder or `koko renumber`, and decides which ⌃⌥⌘ digit switches to it. A workspace created when 1 to 9 are all taken has no number. The menu and `koko switch` by name or ID can still reach it, and `koko renumber` can give it a number.
_Avoid_: index, position, slot

**Reorder**:
⌃⌥⌘→/⌃⌥⌘←: the workspace the focused display shows takes the next workspace number up or down. The workspace that held that number takes the old one (an exchange); a free number is simply taken. A default name ("Workspace 2") follows the number, a name the owner gave is kept, and the app rules, preferred displays and variants kept by number follow the workspace. No window moves and no display changes what it shows. Nothing at 9 with →, at 1 with ←, or for a workspace with no number; no wrap.
_Avoid_: renumber (the CLI form, `koko renumber`, names the new number), move, swap

**Window**:
One top-level window of an app that koko manages. koko tracks windows one by one, never apps as a whole, so two windows of the same app can live in different workspaces.
_Avoid_: app (when one window is meant), item

**Managed window**:
A window that passes koko's eligibility rule (a regular app's standard, movable, normal-level window). A managed window that is minimized, hidden or in native fullscreen stays managed and is left alone. Only managed windows can be members, be parked or snap. Everything else is left alone and stays visible in every workspace.
_Avoid_: valid window, real window

**Tracked window**:
A managed window koko currently knows, with its window key, live binding, fingerprint, display and visibility. A shown window is on the display that shows its workspace; a parked window remembers the display it was last shown on. Every tracked window is a member of exactly one workspace.
_Avoid_: known window, registered window

**Most recently focused member**:
The member of a workspace that a switch to it focuses: the one that last had focus there, or the window last sent to it. A switch focuses it, and sending the front window away moves focus to the next one.
_Avoid_: last window, current window

**Left alone**:
The state of a managed window that is minimized, in native fullscreen, or whose app is hidden (⌘H). It keeps its membership, but switching neither parks nor restores it until the state ends.
_Avoid_: frozen, skipped, ignored (ignored windows are not managed at all)

**Member**:
A workspace's entry for one window: "this window belongs here, and here is where it goes". A member always has a window. When its app quits, the member leaves its workspace and a waiting place keeps its member id and placements until a window of the app's next process fills it, or it expires (ADR-0015).
_Avoid_: item, entry, slot

**Shared window**:
A proposed window with membership and a placement in more than one workspace. Today each tracked window belongs to exactly one workspace.
_Avoid_: pinned window, global window, sticky window

**Send**:
Moving a window's membership to another workspace (⌃⌥⌘⇧ + digit sends the front window). The window leaves its current workspace. It is parked when the target is hidden, and moves to the target's display when another display shows the target.
_Avoid_: assign, move to (when membership is meant), throw

## Zones and placement

**Zone**:
One rectangle of a zone layout, stored as fractions of a display's visible frame, with a stable id inside its layout. A zone may hold several windows that overlap; the front one shows. An accordion zone offsets them instead of overlapping them exactly.
_Avoid_: slot, cell, tile, area

**Accordion zone**:
A zone marked to offset the windows it holds by the accordion padding, horizontally or vertically, so the edges of the windows behind the front one show. The windows keep a fixed order, ascending window key; focus only raises one, and the stack is laid out again whenever a window joins or leaves it.
_Avoid_: tabbed zone, cascade, stack layout

**Zone layout**:
The set of zones a workspace uses, one per display configuration: it follows the workspace to whichever display shows it, and its fractions are resolved in that display's visible frame (ADR-0010). Each workspace owns its own copy, so editing it changes only that workspace.
_Avoid_: zone set, preset, grid, bare "layout"

**Template**:
A reusable zone layout the user picks from (Halves, Thirds, 60 / 40, Quarters…). Choosing a template copies it into the workspace; later edits never flow back to the template or to other workspaces. Built-in templates ship with the app; "Save as template…" adds the user's own, zones only (with their accordion marks: a template keeps its zones' marks), kept in `settings.json` and listed after the built-ins; each of them can be renamed or overwritten with the zones being built from its context menu in the build-mode panel. Built-in templates are never renamed or overwritten. Apps per zone are seats of a workspace's variant, not part of a template.
_Avoid_: preset, library layout, shared layout

**Seat**:
An app a variant names for one of its zones, per display configuration. In build mode, snapping a window to a zone on the build display seats its app there, even when the window comes from another display. A free drop within the build display can move or remove an existing seat. Sends, free crossings, and ordinary snaps or drops outside build mode preserve seats. `koko zone --seat` seats the window's app explicitly, `koko seat` can seat an app with no window, and `koko unseat` removes its seat. A seated app's window that opens in or is sent to the workspace goes to that zone (a fill wins over a seat: a window that fills a waiting place gets the place's placement back), and only an explicit gather (`koko variant --gather`, the build panel's Gather) takes one from a hidden workspace; no variant change gathers. A seated app's new window that opens on another display, whose workspace does not seat it, goes to its seat when this workspace is shown and has no window of the app yet. A seat never switches a display. A seat outlives its window.
_Avoid_: slot, pin, preset (alone)

**App rule**:
An app's bundle id and a workspace number, kept in `settings.json`: a new window of that app joins that workspace instead of the one shown where it opened, without switching any display or taking the keyboard (shown on another display, it moves there; hidden, it is parked). A rule with `switch` also switches a display to that workspace and gives the window the keyboard. It never moves a window koko already tracks. A rule wins over a seat: a ruled app's new window is never moved by a seat elsewhere. A fill wins over a rule: a window of the app's new process that fills a waiting place inside its restore burst ignores the rule, which routes the windows left over (ADR-0016). The owner can set a rule on the Workspaces page in Settings or with `koko rule-set`. An explicit save adds or updates a rule for an app with a nonempty bundle id and at least one tracked window when all its windows, waiting places and provisional places belong to the same numbered workspace. Other apps keep their rules.
_Avoid_: window rule, on-window-detected, home workspace

**Placement**:
Where a member goes when its workspace is shown: either in a zone (snapped) or at a free frame. Each member has one placement per variant and display configuration.
_Avoid_: saved frame, position, home

**Snap**:
Dropping a dragged window on a zone, or ⌃⌥⌘ and F1–F9 for the front window. koko asks for the zone's rectangle as the window's frame (an app with a larger minimum size keeps its own, and koko says so on the HUD), and its placement becomes that zone.
_Avoid_: tile, dock, apply

**Free placement**:
A placement at an exact frame instead of a zone. It comes from dragging with ⇧ held, from resizing a free window, from resizing a zoned window by an outer edge or with ⇧ held, or from a window that joined the workspace where macOS opened it. The frame is remembered like a zone, and follows any move or resize of the window by another app (never one of koko's own).
_Avoid_: floating, unsnapped, custom frame

**Divider**:
The run of zone edges on one line that overlap end to end. Resizing a zoned window by an edge it shares with another zone moves the whole divider, so every zone along it changes together and the layout stays a tiling.
_Avoid_: separator, gutter

**Zone overlay**:
The zones drawn on screen while a window is dragged (and persistently in build mode), with the zone under the cursor highlighted. It is a projection of the state drawn on click-through panels, not an effect.
_Avoid_: grid, highlight window

**Drag tracker**:
The pure part of the core that follows a drag from mouse-down to drop (idle, armed, moving, resizing) and decides the snap, the divider move or the free placement.
_Avoid_: drag manager

**Arrangement**:
Everything a variant remembers for one display configuration: its zone layout and the placement of each member. Kept live, with no save step; a saved arrangement is the owner's copy of a whole desk.
_Avoid_: layout (alone), setup, scene

**Saved arrangement**:
A record of the workspace each slot showed and every workspace's active variant and arrangement for one profile and display combination. An explicit save creates or replaces it and updates the **app rules**. Quitting also replaces an existing record for the connected combination in the active profile if there is at least one tracked window. Renaming a slot carries the record to the new combination name. Reconnecting that combination in the same profile applies it.
_Avoid_: snapshot, memory, preset

**Variant**:
One named way a workspace is arranged, such as "side by side" or "stacked": its own zones, dividers and the placement of each member, one arrangement per display configuration. A workspace has 1 to 9 variants; the first is the default, the one a new workspace and a relaunch start on, and a new workspace starts with one, "Variant 1". The active variant always holds the current state (no save step): template choices and divider moves change it. ⌃⌥⌘L cycles the variants of the focused display's workspace, and going back to a variant puts each window back in the zone it had there. A window the variant has no place for takes the zone that overlaps its old zone most among those that hold no window and seat no app, and the zone that overlaps most only when every zone is taken. Kept in `state.json`, with a copy of each numbered workspace's names and zones in `settings.json`.
_Avoid_: preset, profile, snapshot, layout (alone)

## Displays and the desk

**Display**:
A physical screen, identified by its display id: the CoreGraphics display UUID, which stays the same across replugs, plus an index among connected displays that report the same UUID (ordered by position), so two identical monitors stay apart. Its visible frame excludes the menu bar and the Dock.
_Avoid_: screen index, monitor (in code)

**Slot**:
The name a display has in a profile, such as `externo 01`, given by the first of the active profile's slot rules that matches it: by a UUID in the rule's list, else by text its name contains. Two displays matching one rule are `externo 01#0` and `externo 01#1`, by position. The Mac's own panel is always `built-in`; a display no rule matches is unclassified and keeps its display id. A slot is a layer over the display id, never a replacement for it.
_Avoid_: role, display key (for a slot), monitor name

**Profile**:
A named place the owner works in, such as `trabalho` or `casa`, owning its slot rules, its preferred displays and its saved arrangements; the active profile's rules give the slots, so a slot means the same thing inside a profile, not across profiles. Workspaces, app rules and everything else stay global. The connected displays choose the active one, at launch and on each display change: the one profile whose rules match a display other than the built-in panel; with none or more than one, the last active profile stays. `koko profile use` sets it by hand until the next display change.
_Avoid_: display configuration (the set of displays connected), environment, setup

**Combination**:
The connected displays named by slot, the key a saved arrangement is kept by with the profile: their slots sorted and joined by commas, an unclassified display by its display id, such as `built-in,externo 01`. The lid state is in it, since `built-in` is there exactly when the panel is. Unlike a display configuration it names slots, not devices, so another DELL in the same slot is the same combination.
_Avoid_: display configuration (which names devices), monitor setup

**Main display**:
The display macOS puts the menu bar on first. It is the origin of koko's coordinates and the fallback display.
_Avoid_: primary screen, built-in display (they are not always the same)

**Display configuration**:
The set of displays connected at one moment, for example "MacBook alone" or "MacBook + ultrawide", identified by a canonical string of the sorted display ids. A workspace keeps one arrangement per display configuration and picks it automatically when displays are plugged or unplugged.
_Avoid_: display profile, monitor setup, desk

**Desk**:
The workspace each connected display shows, the previous one per display, the workspace each gone display gets back (returning) and the returning workspace a connected display holds for it (held); plus the desk-wide view (normal, build mode or show all). It is keyed by display id, never by "main" (ADR-0010).
_Avoid_: screen, mode

**Shown workspace**:
The workspace a display shows. After launch each connected display shows one, and no workspace is shown on two displays. During show all it is the workspace the display returns to. "Active workspace of display D" means the same.
_Avoid_: current space, focused workspace, visible workspace, "the active workspace" with no display

**Focused display**:
The display hotkeys and menu actions act on: the display of the last activated tracked window, the last click or the last switch. It defaults to the main display and is never saved. A hidden workspace opens on its **own display** when selected by pill, number hotkey or `koko switch` without `--display` (ADR-0017).
_Avoid_: active display, current monitor

**Returning workspace**:
The workspace a display that is gone gets back when it is plugged in again: when no display shows it then, or when the display showing it holds it (it took that workspace by itself at the unplug, and nothing switched or moved a workspace on it since). One the owner switched or moved onto another display stays there (ADR-0010).
_Avoid_: saved workspace, lost workspace

**Preferred display**:
The slot a numbered workspace prefers in the active profile (`koko prefer <workspace> <slot>`), kept in that profile; another profile keeps its own. The display that has the slot is the workspace's preferred display while it is connected. A monitor that arrives with no returning workspace shows the lowest-numbered hidden workspace that prefers its slot, read only when the active profile has no saved arrangement for the new combination. A switch rule's new window shows its hidden workspace there; a rule without `switch` does not read it. A workspace move reads it too, to pick what the display a workspace left shows (ADR-0014), and so does a replug, for a display whose returning workspace stays on another display (ADR-0010). It is the first choice for a hidden workspace's **own display** (ADR-0017). Setting the preference leaves a shown workspace where it is. `koko state` prints the slot as `workspaces[].preferredDisplay`; it is part of the revision, so `--if-rev` guards it, while app rules are not.
_Avoid_: force assignment, assigned monitor

**Own display**:
The display where a hidden workspace opens when selected by pill, number hotkey (⌃⌥⌘1–9 by default) or `koko switch` without `--display`. koko uses its connected **preferred display**, then the parking display of its most recently focused member, then the main display (ADR-0017).

**Crossing**:
A shown window moving from its display to another. A free drop that crosses displays moves the window to the workspace shown where its centre lands and preserves both workspaces' seats. Dropping on a highlighted zone across displays moves the window to the workspace under the cursor and snaps it to that zone. If the destination is the build display, the snap also seats the app there. In both cases the window keeps its member id, and the workspace it left keeps its placements in the other variants and display configurations for its return. A send moves it to the workspace it names, on whatever display shows it. A crossing another app or macOS makes (Rectangle, Raycast, the app itself, a script) is put back: the window keeps its workspace and placements, is restored where its placement says on its own display, and the HUD says "<app> moved back to <display>". If it answers that restore still on the other display (its app refused the move or moved it back at once), it joins the workspace shown there instead, with no second restore. Two other crossings are kept: during show all a hidden workspace's window takes the other display and keeps its workspace, and a window left alone (minimized, its app hidden, native fullscreen), which koko never moves, joins the other display's workspace. A display change (unplug, replug, lid) is not a crossing.
_Avoid_: migration, display move (for another app's move)

## Switching

**Switch**:
Showing a workspace on one display: its members come back to their placements there, that display's previous workspace is parked, and its zone layout takes effect there. The other displays are untouched. A pill, number hotkey or `koko switch` without `--display` focuses a workspace where it is already shown, or opens a hidden one on its **own display**. With `--display`, koko refuses the switch when another display already shows the target (ADR-0010, ADR-0017).
_Avoid_: launch, load, restore (for the whole operation), apply

**Workspace move**:
`koko move-workspace` of a workspace another display shows, or ⌃⌥⌘⇧→/⌃⌥⌘⇧← for the focused display's: the workspace goes to the display, the workspace that display showed is hidden (⌃⌥⌘B there brings it back), and the display it left shows a hidden workspace that prefers it, else an empty one (no members and no waiting or provisional places), else a new one; the keyboard goes with the moved one. Never a swap (ADR-0014). Not a send, which moves one window's membership.
_Avoid_: move-workspace-to-monitor, summon

**Workspace swap**:
`koko swap`: the named workspace, shown on another display, goes to the named display, and the workspace that display showed goes to the display it left. Explicit only: no hotkey, and a move never ends as one (ADR-0014).
_Avoid_: exchange, flip

**Park / parked**:
Moving a window so that only a one-point sliver stays inside a corner of its display, which keeps it out of sight without minimizing or hiding it (AeroSpace's technique). A parked window remembers its last shown frame. "Unpark" means putting it back.
_Avoid_: hide (that is ⌘H), minimize, stash, off-screen (as a verb)

**Parking corner**:
The corner of the display a window was last shown on that the window parks at (the main display's when that display is gone): the first of bottom-right, bottom-left, top-right and top-left that no other display reaches into, so parked windows do not show on a neighbouring display (ADR-0003, ADR-0010). Another display reaches a right corner when any of it lies right of that display's right edge (a left corner: left of its left edge), from that display's top down for a bottom corner and beside it for a top corner. With every corner reached it is bottom-right.
_Avoid_: hide corner

**Park point**:
The point on the display the window was last shown on where a parked window's top-left corner goes, so that the window hangs off the parking corner's side edge with a one-point sliver inside it (Zoom gets no one-point offset): the visible frame's edge, with its top one point above the visible frame's bottom, for a bottom corner; the display's edge, with its top at the visible frame's top, for a top corner. For a left corner it depends on the window's width. macOS may refuse a park's y and leave the window higher; once a window's park has landed, or koko has seen it parked, the top-left macOS reported for it stands in as that window's park point until it is seen shown on a display again.
_Avoid_: hide point, off-screen position

**Last shown frame**:
The frame a parked window had the last time it was on screen. Show all and quitting use this frame as the target for restoring the window. A switch puts a member back at its placement and falls back to the last shown frame only when the placement cannot be resolved.
_Avoid_: saved frame, original frame

**Show all**:
A temporary view in which every parked window on every display comes back to the frame it last had on screen. Memberships stay the same. Pressing ⌃⌥⌘0 again, the menu row again or `koko show-all --off` ends it. So does any switch (hotkey, menu row or bar pill), a send, entering build mode, a delete confirmed in the status menu or a workspace move. The CLI refuses `koko switch` while it lasts, so run `koko show-all --off` first.
_Avoid_: reset, unpark all, overview

## Building

**Build mode**:
The state in which the workspace shown on the build display (the display build mode started on, fixed until it ends) is being arranged on the real desktop: its zones are drawn on screen and the build-mode panel holds the name, the zone layout picker and Done. Everything done in build mode is saved as it happens; leaving it (Done, Esc or ⌃⌥⌘M) only hides the panel and the zones.
_Avoid_: edit mode, settings, editor (reserved for the proposed zone layout editor), "modo montagem" in English text

**Build-mode panel**:
The floating panel for the workspace on the build display. It shows the name, variants, template picker and accordion controls, with Gather when there are windows to bring in. Its actions include “Delete workspace…”, “Save as template…” and “Done”. Each user template has Rename… and Overwrite with These Zones… in its context menu.
_Avoid_: settings window, inspector

**Name prompt**:
The small panel that asks for a new workspace's name right after ⌃⌥⌘N (and for a new name on Rename…, a template's name on Save as template…, or a template's new name on its Rename…), with the current name pre-filled and selected.
_Avoid_: dialog, alert

**Zone layout editor**:
A proposed full-screen tool for splitting zones, dragging dividers and deleting zones. The existing build-mode panel offers templates for choosing a zone layout.
_Avoid_: build mode, designer

## Apps that come back

**Waiting place**:
Where a window was when its app's process ended, kept beside the members (not as a member) so that a window of the app's next process can fill it: the member id, the app, the workspace, the process that owned the window, its last shown frame and display, and its last title. Its placements stay in the workspace's `remembered`. It is left when the process ends with the window open (a quit, a crash, an update relaunch), when a provisional place's process ends within 30 s (by default, `provisionalPlaceSeconds` in `settings.json`), and at koko's launch for each window record that cannot be re-matched because the Mac restarted, the session was logged out or the app was restarted while koko was stopped. It is valid for 10 minutes by default (`waitingPlaceSeconds` in `settings.json`) after the quit, or after koko's launch for one known then, and then deleted; deleting its workspace, or cancelling a new workspace's name prompt, deletes it too. A workspace with a place is not empty. `koko state` lists it under `workspaces[].waiting` and the Settings window's Workspaces page counts it as "N waiting" (ADR-0015).
_Avoid_: missing app, missing member, ghost, placeholder, slot

**Provisional place**:
The place a window leaves when it is closed while its app keeps running. It becomes a waiting place if the app's process ends within 30 s of the close, by default (`provisionalPlaceSeconds` in `settings.json`) (apps that quit close their windows a few milliseconds before the process ends), and is deleted otherwise, so a window closed on purpose does not come back. It never fills.
_Avoid_: closing place, pending close

**Restore burst**:
The time in which an app's new process may fill waiting places: the first 60 s after koko first sees a new window of the process, extended for as long as new windows of that process arrive less than 10 s apart (by default, `restoreBurstSeconds` and `restoreBurstGapSeconds` in `settings.json`). A first window 3 min or more after koko first saw the process answer starts none (`restoreBurstStartSeconds`). It also stays open while a window of the process that filled a place in it is still tracked, until that place's validity would have passed, and ends no earlier than that gap after such a window goes, so a profile picker that waits for a click keeps the burst open for the windows the app restores after it. At koko's launch a running process with a window starts its burst then, unless koko re-matched one of its windows by live binding: koko knew that process already, and it gets none. Once it ends it never reopens for that process, so a later ⌘N or torn-off tab routes as any new window does.
_Avoid_: grace period, gate (alone), launch window

**Fill**:
A window taking a waiting place: the window comes from a process of the place's app other than the one that left the place, inside that process's restore burst, while the place is valid. Among the windows of one observation and the places of their app, pairs are taken best first by frame within 8 pt (by default, `fillFrameTolerance` in `settings.json`) of the place's last shown frame, then the same size, then the exact title, then the lowest member id. The window joins the place's workspace with the place's member id and placements, before any app rule or seat (ADR-0016); it is restored to its placement when a display shows that workspace and parked otherwise, and one HUD line says where each went ("Chrome → Workspace 3"). It switches no display. A window is a candidate only on the first observation that would join it (the mouse button up), and never when first seen with the button down (a torn-off tab); a window that joined elsewhere is moved into a place later only once, by a **Give-back**.
_Avoid_: re-match (that is by live binding), restore (that moves a window to a frame), claim

**Give-back**:
A filled window that disappears while its process runs and that process's restore burst is still open gives its place back: the place is waiting again exactly as it was before the fill, with its old process, frame, title and validity, so a window of the same new process can still fill it. It covers windows an app shows only while it starts (Chrome's profile picker, a splash screen, a launch panel). In the same observation, a window of that process that joined elsewhere in the burst without a place moves into it once, as a fill (a frame match first, then a size match, then one that arrived at most 10 s before): Chrome's window restored while the picker still held the place.
_Avoid_: undo, release

**Fingerprint**:
The app (bundle id) and last non-empty title koko keeps for a tracked window. A window that leaves a waiting place copies them onto it, and the title is the fill's third tier. It is never used while the live binding still works.
_Avoid_: key, signature, window id

**Re-match**:
Pairing a window record with a window that exists now by its live binding, at a koko relaunch in the same boot session. A record that cannot be re-matched because its process is gone or the boot session changed becomes a waiting place; a window of a new process comes back by a fill, not by a re-match.
_Avoid_: restore (for the matching step), reconcile, fill

## Identity and runtime

**Window key**:
koko's own id for a window, the only window id the core knows. It survives a native-tab swap that changes the window's CoreGraphics id.
_Avoid_: window id (ambiguous), handle

**Live binding**:
The link between a window key and the window as macOS sees it right now: app process id, process start time and CoreGraphics window id (read with the private `_AXUIElementGetWindow`). Valid only within one boot session.
_Avoid_: AX element (never stored), handle

**Boot session**:
One run of macOS from boot to shutdown, identified by the boot session uuid (`kern.bootsessionuuid`), which changes only on a real boot. Live bindings are valid only within the boot session that recorded them.
_Avoid_: session (alone), uptime

**Runtime state**:
The file in Application Support that holds the whole workspace state (workspaces, members, placements, parked windows, the desk). During normal operation koko attempts to record changes before moving windows. If the write fails, the moves can still proceed and recovery has only the last successful write. On quit, koko attempts to restore parked windows before its final write. If Accessibility permission has been revoked, parked windows can remain off-screen.
_Avoid_: config, settings, cache

**Crash recovery**:
What koko does at every launch, whether or not the last run quit cleanly: re-match windows by live binding, turn the records it cannot re-match into waiting places (a record whose window closed while its process kept running is forgotten), fill the places the open windows match, resume the desk, and pull any other stray off-screen window back onto a display.
_Avoid_: restore, repair

**Rescue**:
Moving a managed window that sits off-screen but is not known to be parked back onto the main display (centred), where it joins the workspace shown there. This happens, for example, when an app reopens a window at the coordinates where koko had parked it. A window that fills a waiting place is not rescued: the fill comes first.
_Avoid_: recover (for one window), fix

## Architecture

**Event**:
An input to the core: something the user asked for (switch, send, new workspace) or something macOS reported (an observation, an app activation, a pointer event).
_Avoid_: action, command, message

**Observation**:
A snapshot of what macOS shows right now (displays, the CoreGraphics window list, each app's window candidates or the fact that it is not answering, the frontmost window, whether the session is locked and the mouse button is down), taken off the main thread and handed to the core as an event.
_Avoid_: scan result, refresh

**Effect**:
An instruction the core returns for the shell to carry out: restore a window to a frame, park it, focus it, ask macOS to activate koko when an action leaves the display no shown window to focus, move the pointer onto another display, or show a HUD message. Window effects name the window key and the live binding. The zone overlay and the menu are projections of the state, not effects.
_Avoid_: side effect (in prose), command

**Invariant**:
A rule about the state that must hold after every event (for example "no workspace is shown on two displays"). Core tests check every invariant after every step.
_Avoid_: assertion (in prose), constraint

**Status menu model**:
The pure projection of the state that the menu bar label and the menu are drawn from. The zone overlay model, the build-mode panel model, the setup window model and the Settings window model are its siblings.
_Avoid_: view state, menu controller

**Read model**:
What `koko state` prints for agents and scripts: a pure projection of the runtime state with a `schemaVersion` of its own (the workspace each display shows, with its number, and, per workspace, its number, preferred display, windows with app, title, visibility and placement, its zones, its variants and its waiting places), so the runtime state's shape can change without breaking readers. When koko runs, the model comes from the running app, with the revision, trust, readiness and the focused display. Otherwise the `koko` tool reads `state.json` and never writes it, and takes the preferred displays from `settings.json`: koko need not be running, and that data can lag the live desk by one delayed title write.
_Avoid_: state dump, snapshot (that is the bar's)

**Revision**:
An opaque token, `<pid>:<n>`, that counts changes of the read model the CLI sees, leaving out titles, app names, window ids, app rules and the live-only values (the focused display, trust, pid and display names). Preferred displays are in it. It is per app run and is never written to disk. An `--if-rev` that koko accepts means "the same desk": the desk the token saw is the desk now, though it may have changed and changed back in between (an app hidden and shown, a switch there and back). koko remembers the desk of its last 32 revisions; a token from another run or older than that is refused.
_Avoid_: version, generation, rev number

**Dry run**:
A mutation checked as a real one is, and its events handled on a copy of the state. It replies whether the desk would change, and writes, moves and focuses nothing.
_Avoid_: simulation, preview

**Command socket**:
The private channel through which the `koko` command asks the running app, open only to the user koko runs as: one request and one reply per connection. It answers whether or not koko is trusted; when nothing answers on it, koko is not running as far as the command is concerned.
_Avoid_: IPC, server, port, API

**Reply**:
The running app's one answer to one `koko` request over the command socket: a success, or an error with a code, a message and the valid choices. Every reply names the app build and the protocol that wrote it.
_Avoid_: response, result, output (that is what `koko` prints)

**Window system**:
The protocol through which the Engine reads observations and carries out window effects. The live implementation talks to Accessibility and the CoreGraphics window list; a fake keeps an in-memory window table for tests.
_Avoid_: AX layer, window manager

**Trust source**:
What tells the Engine whether koko holds the Accessibility permission, re-read on the system notification, on activation and by a poll while untrusted.
_Avoid_: permission manager

**Service**:
A part of the shell that exists only while koko is trusted (AX observers, the mouse tap, hotkeys, effect dispatch). Services start on the grant and stop on revocation.
_Avoid_: daemon, worker (a worker is the per-app AX thread)

**Bindings table**:
The data that maps each hotkey to the event it sends, built from the hotkeys in `settings.json`: three families, switch, send and zone (the switch and send families a modifier set pressed with the digits 1–9, by default ⌃⌥⌘ and ⌃⌥⌘⇧; the zone family one pressed with F1–F9, by default ⌃⌥⌘, kept as `zoneModifiers`) and the single bindings (new workspace, build mode, show all, back, cycle, cycle variants, move workspace to the next and previous display, reorder workspace right and left; by default ⌃⌥⌘N, ⌃⌥⌘M, ⌃⌥⌘0, ⌃⌥⌘B, ⌃⌥⌘C, ⌃⌥⌘L, ⌃⌥⌘⇧→, ⌃⌥⌘⇧←, ⌃⌥⌘→, ⌃⌥⌘←). Read at launch and registered again at once when the Settings window records new ones; Esc while building is fixed and not in it.
_Avoid_: keymap, shortcuts config

**Engine**:
The shell that feeds events to the core one at a time, records **runtime state** and carries out the resulting **effects** through the window system.
_Avoid_: manager, controller, daemon

**Setup window**:
The small window that explains the Accessibility permission and, when macOS's own window tiling is on, where to turn it off. It is shown at launch while koko is untrusted and from the menu.
_Avoid_: onboarding wizard, settings window

**Settings window**:
The window with koko's settings, opened by "Settings…" (⌘,) in the menu. One window, brought to the front and reopened rather than duplicated. A sidebar picks one page at a time: General, Workspaces, Displays, Hotkeys and Appearance. Workspaces shows a box per workspace with the display showing it, and the selected one's name, number, preferred display, windows, app rules and variants, each changed as its `koko` command changes it. Displays is scoped by the active profile: its picker and why it is active, the connected displays drawn where macOS places them with the selected one's name (a slot rule, renamed or added there), the connected combination's saved arrangement, the other saved arrangements and the profiles, each changed as its `koko profile`, `display-rule` or `arrangement` command changes it. Its hotkey rows record a family's modifiers or a single binding's whole combination and apply at once; a combination another binding holds is refused with a message. The focus border's colour and width apply at once (no colour, no border); the bar top inset applies after a relaunch, as the window says. Each of two pages restores its own settings behind a confirmation: Restore Default Hotkeys… on Hotkeys resets only the hotkeys, and Restore Defaults… on Appearance resets the border width and the accordion padding and keeps the border colour. Neither touches the inset.
_Avoid_: preferences, setup window

**Native tiling**:
macOS's own window tiling (macOS 15 and later): dragging a window to a screen edge, or holding ⌥ while dragging, tiles it. It races koko's zones, so koko detects it and tells the user where to turn it off; koko never changes the setting.
_Avoid_: snapping (that is koko's), macOS zones

**Platform check**:
The early hand check, on the user's Mac, of the macOS facts later tickets rely on, done with the Debug submenu's probes. It is a `ready-for-human` Issue; the end-of-MVP hand check is the spec's release gate.
_Avoid_: smoke test, spike

**HUD**:
A small, transient on-screen message that fades by itself ("No workspace 4", "GitHub Desktop doesn't fit its zone: 960 × 803 pt in 735 × 803", "Chrome → Workspace 3, Slack → Workspace 4").
_Avoid_: toast, notification (that is macOS Notification Center), alert
