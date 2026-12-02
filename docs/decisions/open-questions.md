# Open questions: decision record

The original MVP plans tagged questions that needed an owner decision with `[OQ-n]`. Each question keeps its original answer and any later revisions. Later scope changes are noted alongside the affected answers. For current behavior, see the [as-built spec](../spec/README.md).

## Changes to the confirmed phasing

**OQ-1. Should MVP 01 choose the parking corner by looking at neighbour displays?**
The phase table puts "parking corner clear of neighbour displays" in MVP 03. MVP 01 is used with a second monitor connected, so a fixed bottom-right corner lets a monitor to the right of or below the MacBook show parked windows (the PoC bug). The recommendation was to pull AeroSpace's six-probe corner choice into MVP 01.
_Answer:_ **No.** The neighbour-aware corner stays in MVP 03. MVP 01 always parks at the bottom-right corner of the main display. This is a known, documented limitation: with a second display to the right of or below the main one, parked windows can show on it. The corner logic is still one pure, isolated function, so MVP 03 swaps the six-probe rule in.

_Revised 2026-11-20._ The MVP 02 scope brought neighbour-aware parking forward after parked windows showed on a second display. koko uses the neighbouring displays’ frames to choose a clear corner when one is available. [MVP 02 scope](mvp-02-scope.md) · [Parking and rescue](../spec/parking-and-rescue.md)

**OQ-3. What happens in MVP 01 when a display is plugged in or unplugged, or the main display changes?**
The model keys arrangements by display configuration from day one (UX-5), so MVP 01 needs a rule for a configuration it has not seen before. The alternative was one arrangement per workspace in MVP 01, which costs a migration in MVP 03.
_Answer:_ as recommended. The first time a configuration is seen, its arrangement is seeded from the workspace's most recently used one, remapping the main display onto the new main display (zone placements keep their zones, free frames are mapped proportionally). After that the desk is re-asserted. MVP 03 adds the other displays and the "arrange it the first time" prompt. The adversarial review added one rule: on a configuration change, every membership is kept and the desk is re-asserted on the new main display before any "other display" rule applies.

_Revised 2026-11-21._ Each connected display shows its own workspace. A new configuration inherits arrangements automatically from the one just left. Changing which display is main while the same displays are connected keeps each workspace on its display. [ADR-0010](../adr/0010-a-workspace-per-display.md) · [Displays](../spec/displays.md)

## Missing flows in MVP 01

**OQ-2. How does a window that already lives in another workspace get into the workspace being built?**
After ⌃⌥⌘N every window is parked, so it cannot be dragged; ⌘Tab or a Dock click would switch away (UX-19), and the "+" picker is MVP 02.
_Answer:_ as recommended. In build mode only, activating an app whose windows are all parked elsewhere moves the activated window into the workspace being built, at its last shown frame (UX-13's default "move"), instead of switching away. Outside build mode, UX-19 applies unchanged.

_Later build-mode behavior._ A parked window brought into the workspace being built takes its app’s seat there if it has one. Otherwise its last shown frame is mapped onto the build display. [Build mode and templates](../spec/build-mode-and-templates.md)

**OQ-4. What do drags do during show all?**
_Answer:_ as recommended. No zones are shown, drags change no placement, and windows opened during show all join the workspace show all returns to.

_With multiple displays._ During show all, an eligible new window normally joins the workspace shown on the display where it opens. [Switching and show all](../spec/switching-and-show-all.md)

**OQ-8. What does Cancel at the new-workspace name prompt do?**
_Answer:_ as recommended. It discards the new, empty workspace and switches back to the one the user came from.

_With multiple displays._ Cancel returns the build display to its previous workspace if that workspace is hidden. Otherwise it uses the lowest-numbered hidden workspace (unnumbered ones come last, in creation order). Any window that joined while the prompt was open moves to that workspace before koko discards the new one. If every workspace is shown, Cancel leaves the new workspace and its name prompt open. [Workspaces](../spec/workspaces.md)

**OQ-5. Can the last remaining workspace be deleted?**
_Answer:_ as recommended. No: the item is disabled, because every window must belong to a workspace and UX-20 says never strand a window.

_Revised for multiple displays._ Deleting a workspace requires more workspaces than connected displays so that each display can keep showing one. [Workspaces](../spec/workspaces.md)

**OQ-13. Should Esc and Return be global hotkeys while in build mode?**
UX-11 says build mode is left with Esc or Return. The build-mode panel is non-activating and other apps keep focus, so these keys reach koko only if they are registered globally, which swallows them from every app.
_Answer (revised in round 3):_ only Esc is a global hotkey while build mode is on. Return is **not** registered, because it would break opening an app through Spotlight during build mode. Done (and ⌃⌥⌘M) stay. The first answer ("both keys") was given before the Spotlight conflict was raised.

## Defaults

**OQ-6. Which zone layout does a new workspace (and Workspace 1) start with?**
_Answer:_ as recommended: Halves. Zones appear on every drag and every drop snaps, so "Full" would maximise every dragged window.

**OQ-7. What happens when workspaces 1 to 9 all exist?**
_Answer:_ as recommended. A tenth workspace can be created; it gets no number and is reached from the menu only.

_With the CLI._ An unnumbered workspace is also reachable with `koko switch id:<id>`. [CLI](../spec/cli.md#koko-switch)

**OQ-12. Which window moves update a placement?**
_Answer:_ as recommended. Only drops: a snap, a ⇧-drag, a resize by an edge, plus joining. Moves made by apps themselves or by keyboard window tools are not recorded, which keeps "koko never re-arranges what the user arranged" (UX-16) without echo loops.
_Revised (owner, 2026-11-19, [zone resize](../../.scratch/archived/zone-resize/spec.md)):_ a resize without ⇧ of a zoned window by an edge inside the zone layout changes the zone layout instead: the edge's divider moves to the dropped edge (with a magnet to halves, thirds and quarters), the window keeps its zone and the windows of the changed zones follow. A resize by an outer edge, with ⇧, or of a free window still records a free placement. Moves and resizes that do not come from a drag are unchanged.
_Revised (owner, 2026-11-23, [daily-workflow-gaps Issue 14](../../.scratch/archived/daily-workflow-gaps/issues/14-a-free-window-keeps-the-frame-another-app-gives-it.md)):_ a free window's placement follows any move or resize koko observes except its own (a keyboard window tool, the app itself, a script), on the window's own display, in the active variant and display configuration. koko's restores, macOS's answer to them, parking and the move below the bar do not count. A zoned window keeps its zone and goes back to it on the next restore.
_Revised (owner, 2026-11-23, [cli-evolution Issue 09](../../.scratch/archived/cli-evolution/issues/09-koko-send-and-koko-zone-move-a-window-by-its-key.md)):_ `koko zone <n> --window <key>` is a user intent like ⌃⌥⌘F-n: it records the zone placement and the app's seat. A send by key moves the membership and records no seat.
_Revised 2026-11-25._ Ordinary snaps record only the window’s placement. Explicit seat edits are available through `koko seat`, `koko unseat`, `koko zone --seat` and `settings.json`. Sending a window, crossing between displays, bringing a window in or gathering it preserves seats. [Owner decisions 1 and 2](../../.scratch/archived/explicit-seats/spec.md)

_Clarified by the owner the same day._ While building, snapping to a zone on the build display seats the app in that zone. A free drop within that display updates an existing seat to the zone of the app’s lowest-ID member that still occupies a zone in the workspace. If none remains zoned, koko removes the seat. An unseated app stays unseated on a free drop. Moving a divider keeps every seat. [Seat editing in build mode](../../.scratch/archived/explicit-seats/issues/01-seats-change-only-when-asked.md) · [Build mode and templates](../spec/build-mode-and-templates.md)

## Phase placement of confirmed features

**OQ-9. When does the ✕ remove button (UX-14) ship, and what does it do to a window whose only workspace is this one?**
_Answer:_ as recommended. MVP 02, together with "+" and missing apps, where ✕ also forgets a missing member. Removing a window from its only workspace is not allowed: the ✕ is disabled, with the hint "Send it with ⌃⌥⌘⇧n". In MVP 01, removing means sending with ⌃⌥⌘⇧n. In MVP 04 the ✕ unshares a shared window.

_Revised 2026-11-20._ The revised MVP 02 scope deferred the build-panel ✕ and missing-app members. Later work added waiting places for the windows of an app that quits. [MVP 02 scope](mvp-02-scope.md) · [ADR-0015](../adr/0015-waiting-places-live-beside-members.md)

**OQ-10. When can the user reorder (renumber) workspaces?**
_Answer:_ as recommended. Rename in MVP 01; reorder (swapping numbers) in MVP 05, together with configurable hotkeys.

_Later implementation._ The app supports assigning and swapping workspace numbers, including moving one number up or down with a hotkey. [Workspaces](../spec/workspaces.md)

## Not covered by the confirmed decisions

**OQ-11. Apps visible in every workspace (Slack, Spotify, ChatGPT), apps koko should never touch (DaisyDisk), and per-app home workspaces.**
_Answer:_ as recommended. Nothing in MVP 01. Shared windows (MVP 04) cover "visible in several workspaces". An ignore list and per-app home workspaces are revisited after a week of daily use, as a candidate for MVP 02 or 03.

_Later implementation._ An app rule can send a new window to a numbered workspace. A reopening window that fills a waiting place returns to its saved workspace and placement first. [Windows that come and go](../spec/windows-come-and-go.md) · [ADR-0016](../adr/0016-a-waiting-place-beats-an-app-rule.md)

## Round 3 decisions (after the adversarial review)

**OQ-14. How does koko deal with macOS's own window tiling (macOS 15 and later: dragging to a screen edge, ⌥-dragging)?**
It races koko's drops near an edge, and ⌥ is also the share-on-drop modifier UX-13 chose for MVP 04.
_Answer:_ onboarding detects the tiling settings and tells the user where to turn them off in System Settings > Desktop & Dock; nothing is forced, and koko never changes the setting. MVP 04's share-on-drop modifier stays an open item in that spec, because ⌥ conflicts with native tiling.

**OQ-15. Should the platform facts be checked before the MVP 01 release checklist?**
The first real-window check used to come after every other ticket, while whole tickets depend on unverified facts.
_Answer:_ yes. A short `ready-for-human` platform check follows the first platform slices (onboarding and the first window scan), using a Debug submenu with probes. The user confirms: the mouse tap working after the grant with no restart, Carbon hotkeys on macOS 26 including bare Esc, `_AXUIElementGetWindow` on macOS 26, AX position writes, whether an Input Monitoring prompt appears, and how macOS's native tiling interacts. The Issues that depend on those facts are blocked by it.

**OQ-16. Where does each MVP's release checklist live?**
_Answer:_ in the spec, under `## Release gate`, as relay-lite's format describes, recorded by the main session as a ledger Log line, instead of an Issue an agent could be launched on. The platform check (OQ-15) stays an Issue, because it must gate later Issues.

Also decided in round 3: the oversized MVP 01 tickets (scan, switch, drag) are split now, each into a pure, tested part first and a platform part second.

## Confirmed for the reviewers (low risk)

- The menu is SwiftUI `MenuBarExtra` (SW-17) rather than `NSStatusItem`. AeroSpace proves `MenuBarExtra` can show the workspace name in the bar, and nothing in MVP 01 needs `NSStatusItem`'s extras.
- No third-party dependencies in MVP 01, including for Carbon hotkeys (a small in-repo wrapper, SW-8).
- The runtime state lives in a single file (workspaces included, because they are live state). A separate settings file appears only when user settings exist (MVP 04 templates, MVP 05 hotkeys).
- Swift tools version 6.4 in the manifest, the compiler the code is written against. 6.2 (the lowest with `defaultIsolation`) was tried first, but the Swift 6.2 and 6.3 compilers do not build the code, so the lower version only turned an older Xcode into confusing compile errors instead of a clear version error.
- Test seams as proposed: the reducer and the Engine with fakes. The hand checks are the platform check (OQ-15) and one release gate per MVP (OQ-16).

## Note on the ground truth

The original UX heading placed configurable hotkeys in MVP 02, while the phase table and the first specs placed them in MVP 05. On 2026-11-20 the owner brought configurable hotkeys and user templates into MVP 02, with both stored in `settings.json`. [MVP 02 scope](mvp-02-scope.md) · [Send and hotkeys](../spec/send-and-hotkeys.md)
