# Audit findings: explicit-seats
Generated from `.scratch/workspace-move-swap/work/audit-implicit-effects.raw.json` (2026-11-24: 20 Sonnet finders, each checked by an Opus verifier; refuted findings dropped, verdict shown). Grouped by keyword, so a few findings may belong to a neighbouring feature. 5 high, 19 medium, 14 low.

## [high] Putting a window in a zone also records a persistent seat for its whole app (hotkey spec and CLI help do not say so)

- Slice: zone; verdict: confirmed
- Today: 
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:12-33, 69-77, Sources/KokoCore/Workspace/WorkspaceState+Seats.swift:7-12, 98-114, 122-135, 146-175, Sources/KokoCore/Workspace/Workspace.swift:26-28, Sources/KokoCore/ReadModel/KokoCommand.swift:82-92, docs/spec/send-and-hotkeys.md:220-224, docs/spec/build-mode-and-templates.md:135-139
- Proposed: Plain place by default, with seating opt-in: `koko zone <n> --window k --seat`, or `koko seat` as a second step. Or, if the owner keeps seat-on-snap, name it everywhere: the Settings row says 'Put window in zone and seat its app', the help says it, and the reply has a messages line ('seated com.apple.Safari in zone 2, removed from zone 1'). Fix the state.json sentence either way.

## [high] Applying a variant also pulls windows out of other, hidden workspaces (gather), and `koko variant`, `variant-delete` and the help text do not say so

- Slice: variants; verdict: confirmed
- Today: Every variant change ends with `gatherSeatedApps`. For each app the incoming variant seats and the workspace has no window of, it takes one parked window (lowest window key) from any hidden workspace and moves it into this workspace (`moveMember`), places it in the seat's zone and snaps it. The move is permanent. Cycling back to the old variant does not return the window, because the seat only decides where it goes. Nothing in the reply says it happened: `koko variant` replies only 'Zone ids changed'. Which hidden workspace loses a window is picked by lowest window key, so the user cannot predict it.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Variants.swift:102-103,126,136,147,259, Sources/KokoCore/Workspace/WorkspaceState+Seats.swift:139-185, Sources/KokoCore/Workspace/WorkspaceState+DisplayAssignment.swift:39-41, Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:96, Sources/KokoCore/Command/CommandResolver.swift:370-372, Sources/KokoCore/ReadModel/KokoCommand.swift:135-146
- Proposed: Pick one of the finder's two options. Option one: a separate `koko gather` or a `--gather` flag, with ⌃⌥⌘L only arranging this workspace. Option two, at least: a reply line per window pulled ('moved window <key> of <app> from workspace N'), shown in the dry run too, and the gather stated in the `variant` and `variant-delete` help and in SKILL.md:38. Also decide whether a `returning` workspace may be a gather source.

## [high] A free drop, send, crossing or gather silently deletes or rewrites a seat, including one the owner set explicitly with `koko seat`

- Slice: seats; verdict: confirmed
- Today: It acts on the active variant's arrangement for the current display configuration of the workspace the window was in (the source for a send, crossing, gather or bring-in). Other variants and configurations keep their seats. Triggers: free drop or resize, send, crossing, variant-change gather, and ⌘Tab bring-in while building.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Seats.swift:59-78, Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:111, Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:44-56, Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:78-83, Sources/KokoCore/Workspace/WorkspaceState+Seats.swift:156-169, Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:126-136
- Proposed: Use the finder's proposal: mark CLI and settings.json seats as pinned so reseat skips them, or stop reseating altogether. At minimum, report a removed or moved seat in the reply and HUD of the command that caused it, and never reseat a workspace other than the one the user acted on (gather and bring-in sources).

## [high] Every snap (drop on a zone, ⌃⌥⌘F1-F9, `koko zone`) silently records a seat for the whole app

- Slice: seats; verdict: confirmed
- Today: `snap` defaults to `recordsSeat: true`. It calls `seatApp`, which takes the app out of its other zone and puts it last in the zone's list. It acts on the active variant for the current display configuration, then writes settings.json. Afterwards every new window of that app, in that workspace and variant, is moved into that zone, and in some cases it comes from the other display (see the next finding). There is no flag or hotkey to snap without seating, and `koko zone`'s reply does not mention the seat. The SKILL.md and spec text says 'which also records the seat'. The CLI help for `koko zone` does not say it.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:61-87, Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:29-33, Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:91-96, Sources/KokoCore/Workspace/Arrangement.swift:22-25, Sources/KokoCore/ReadModel/KokoCommand.swift:84-92, skills/koko/SKILL.md:70
- Proposed: Same as the finder's proposal. The cheapest step is a `messages` line on `koko zone` ('seated <bundle-id> in zone n of <variant>; it left zone m'), plus a sentence in the `koko zone` help.

## [high] Snapping, free-dropping or crossing a window silently writes and rewrites per-app seats, which are durable rules for future windows

- Slice: drag-crossing; verdict: confirmed
- Today: A snap by drop calls `seatApp`. The app (by bundle id) now owns that zone in the active variant and configuration. Its next window that opens in or joins the workspace is moved into the zone. A variant change pulls a window of that app out of a hidden workspace into the zone. A free drop, an outer-edge resize or a crossing calls `reseat`. It removes the seat, or moves it to the zone of the app's lowest-member-id window that is still zoned. Example: Chrome has windows A in zone 1 and B in zone 2, and the seat is zone 2 (last snap wins). ⇧-drag B and the seat jumps to zone 1 with no feedback. Spec: 'There is no Save step and no UI that lists seats: koko records them from what you do'.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:17, Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:32, Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:69-77, Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:95, Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:111, Sources/KokoCore/Workspace/WorkspaceState+Seats.swift:59-78
- Proposed: Placement gestures change only placements. Seats come only from koko seat / koko unseat, or from one named gesture with a HUD confirmation. At least, announce each seat change on the HUD and list seats in `koko state`.

## [medium] send silently re-places the window into the target's seat zone and ends or moves the source's seat

- Slice: send; verdict: confirmed
- Today: As the finder says. Also: sending a free (unzoned) window of an app removes that app's seat from the source when no other window of the app is zoned there, and the seat can silently move to another zone.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Send.swift:105-113, Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:44-56, Sources/KokoCore/Workspace/WorkspaceState+Seats.swift:59-85, Sources/KokoCore/Workspace/WorkspaceState+Seats.swift:21-26 (koko seat moves no window), skills/koko/SKILL.md:71
- Proposed: Send never touches seats in the source. Taking the target's seat zone needs an opt-in flag (--to-seat), and the reply names any seat change.

## [medium] With an untracked window in front (koko's own Settings, Raycast, a dialog, an ignored app), the F-key snaps and then focuses a different window, the previously focused tracked one, possibly on the other display

- Slice: zone; verdict: missed
- Today: activate() for an untracked window only clears focusedWindow (and resets focusedDisplay only after a desktop click). It leaves the workspace's lastFocused and focusedDisplay as they were (WorkspaceState+Activated.swift:30-37). frontWindow(on:) reads lastFocused and never checks focusedWindow (Send.swift:132-141). So F2 pressed while the keyboard is in an untracked window snaps the last tracked window of the last focused display into zone 2. focusShownMember (Zone.swift:18) then emits .focus, which raises that window over the app the user was in and takes the keyboard from it.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:30-37, Sources/KokoCore/Workspace/WorkspaceState+Send.swift:132-141, Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:13-18, Tests/KokoCoreTests/PutInZoneTests.swift:256-272 (covers no front, left alone and show all, not an untracked front)
- Proposed: Require that the front window is the focused window (state.focusedWindow == front key) for the hotkey and the plain CLI form. Otherwise refuse with 'No front window' (HUD/CLI). Optionally clear lastFocused's role as 'front' when an untracked window activates.

## [medium] template and save act on the workspace's active variant, which the caller cannot name, while seat and unseat already take --variant

- Slice: template-save; verdict: confirmed
- Today: `Workspace.arrangements` is computed from `variants[activeVariant]`, so `applyTemplate` rewrites only the active variant's layout, placements and seats. `activeZones(on:)` and `activeAccordions(on:)` make `save` read only the active variant. The other variants of the workspace keep their old layouts. The command has no variant argument, and the reply and the messages do not say which variant changed (messages holds only 'Zone ids changed; read koko state again.'). `koko seat` and `koko unseat` take `--variant <name|n>`, so the CLI already treats the variant as something to name.
- Evidence: Sources/KokoCore/Workspace/Workspace.swift:33-36, Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:24-34,89-98, Sources/KokoCore/ReadModel/KokoCommand.swift:28-35, docs/spec/cli.md:354,440
- Proposed: At minimum, name the variant (number and name) in the template/save reply and help. Optionally add `--variant` as seat has: for save it is a pure read of another variant, which is cheap; for template on an inactive variant, remap placements and seats without restores.

## [medium] Applying a template silently remaps placements and rewrites seats with a lossy overlap rule, and re-applying the current template resets dividers and snaps windows

- Slice: template-save; verdict: partly
- Today: `Arrangement.replaceZones` mints new ids for every zone, even when the new layout equals the old one. It moves every zone-placed member to the new zone that overlaps its old zone most (the first one on a tie), and rebuilds `seats`. Seats from old zones that land on one new zone are merged into one list, and a seat in a zone that has no counterpart moves to the nearest one. The mapping is many-to-one and cannot be undone: Thirds to Full to Thirds leaves every window and every seat in the first third. The same call replaces the layout's accordion marks, throws away any divider the user moved, and then restores every shown, zoned window to the new zone's frame. Applying the template that is already current is not a no-op: all zone ids change, windows snap back, dividers reset. The reply says only 'Zone ids changed; read koko state again.' and never says which windows were moved or which seats were merged. `--dry-run` shows no window list either.
- Evidence: Sources/KokoCore/Workspace/Arrangement.swift:45-66, Sources/KokoCore/Zones/ZoneLayout.swift:19-33, Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:89-115, Sources/KokoCore/ReadModel/KokoCommand.swift:123-127, docs/spec/build-mode-and-templates.md:87
- Proposed: Keep the window moves (that is the command). Say in the help text and SKILL.md that seats are remapped and merged. Have the reply (and --dry-run) list the seats that moved or merged. Make re-applying a template identical to the current zones and marks reply `changed: false` with a 'layout unchanged' message, or keep the snap-back but say so in the reply.

## [medium] Deleting the active variant silently switches to variant 1, rearranges every window and gathers

- Slice: variants; verdict: confirmed
- Today: If the deleted variant is active, `deleteVariant` sets `activeVariant = 0` (always the first remaining variant, not the neighbour) and calls `activateVariant(0, outgoing: deleted.arrangements)`. That re-places members, restores every shown window, and runs the gather, so a window can move in from a hidden workspace. The reply only adds 'Zone ids changed; read koko state again'. The `--yes` stands for the confirmation of the delete only.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Variants.swift:248-260, Sources/KokoCore/Command/CommandResolver.swift:430-453, Sources/KokoCore/ReadModel/KokoCommand.swift:140-143, docs/spec/cli.md:409, docs/spec/build-mode-and-templates.md:121
- Proposed: Refuse a delete of the active variant: `refused: variant <name> is active; run koko variant <other> first`, with the other variants as choices. Alternative: a required `--then <name|n>` naming the successor. At minimum, give the help the gather that cli.md already states.

## [medium] A seated app's new window teleports to the other display's workspace and takes the keyboard when it opens

- Slice: seats; verdict: confirmed
- Today: A new window opens on display B. If B's workspace does not seat the app, and the workspace shown on display A seats it and has no window of the app yet, the window joins A's workspace and is restored into the seat's zone on A. A becomes the focused display and the window takes the keyboard. If A's workspace already has a window of the app, the same ⌘N opens a free window on B instead. With three displays the first candidate in workspace order wins. A seat in a hidden workspace does nothing. The rule is `seatingWorkspace`, called from `Observed.apply`. `koko seat` never says that it can arm this.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Seats.swift:98-114, Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:294-301, Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:44-82, Sources/KokoCore/ReadModel/KokoCommand.swift:148-156, docs/spec/windows-come-and-go.md
- Proposed: As proposed: make it opt-in per seat, or at least state it in the `koko seat` help and reply. This reopens an owner decision, so put it to the owner.

## [medium] `koko send` and the send hotkeys do two different things depending on whether the target workspace seats the app

- Slice: seats; verdict: confirmed
- Today: `move()` chooses the placement with `seatedZone(of:inWorkspaceAt: target)`. If the target's active variant seats the window's app, the window gets that zone and is restored at the zone frame, or restored by the next switch. Otherwise it keeps its frame, mapped onto the target display, as a free placement. The reply and the HUD do not say which one happened. The same send also removes or moves the app's seat in the source workspace (see the first finding).
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Send.swift:95-125, Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:132-139, Sources/KokoCore/Command/CommandResolver.swift:115-200, docs/spec/send-and-hotkeys.md:104
- Proposed: As proposed. The minimum is a `messages` and HUD line 'placed in <bundle-id>'s seat, zone n of <variant>'.

## [medium] `koko seat` and `koko unseat` default to the focused display's workspace and the active variant, and the reply does not say which one changed

- Slice: seats; verdict: confirmed
- Today: `seatTarget` uses `display(nil)`, which is the focused display. It then takes that display's shown workspace and `workspace.activeVariant`. The reply carries `display` only, with `workspace: null` and no variant name. `messages` is empty for `unseat` and for `seat` with no open window. A seat can also only be set on a workspace a display shows. `--display` is the only way to pick the workspace, even though the spec says a seat belongs to the workspace and not to a display. For an unnumbered workspace, the seat lives only in state.json.
- Evidence: Sources/KokoCore/Command/CommandResolver.swift:460-525, Sources/KokoCore/Command/CommandResolver.swift:4-26, Sources/KokoCore/Workspace/WorkspaceState.swift:115, Sources/KokoCore/ReadModel/ReadModel.swift:276, Sources/KokoCore/ReadModel/ReadModel.swift:334-341, skills/koko/SKILL.md:55
- Proposed: Echo the workspace number and name, the variant name and the zone (and, for seat, the zone the app left) in `messages`. Optionally require `--display` or add `--workspace <n>`.

## [medium] A variant change gathers windows out of hidden workspaces to fulfil a seat

- Slice: seats; verdict: confirmed
- Today: After placing windows, `activateVariant` runs `gatherSeatedApps`. For each app that the incoming variant seats and that has no window in this workspace, it takes one parked window of the app (lowest window key, not left alone) from any hidden workspace, moves it into this workspace in the seat's zone, and snaps it. It never takes from a workspace another display shows. Nothing is focused. The reply to `koko variant` does not list gathered windows. The window leaves a workspace the user did not name.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Variants.swift:102-103, Sources/KokoCore/Workspace/WorkspaceState+Variants.swift:120-147, Sources/KokoCore/Workspace/WorkspaceState+Seats.swift:146-175, Sources/KokoCore/Command/CommandResolver.swift:371, Sources/KokoCore/ReadModel/KokoCommand.swift:125-133, docs/spec/build-mode-and-templates.md:139
- Proposed: As proposed (`--gather`, or a message per gathered window with its source workspace). Note that `activateVariant` already has a `gathers:` parameter (a relaunch passes false), so arrange-only costs little in code.

## [medium] `koko variant-delete --yes` of the active variant pulls windows out of hidden workspaces (and can drop their seats there)

- Slice: seats; verdict: missed
- Today: Deleting the active variant calls `activateVariant(0, ..., outgoing: deleted)` with the default `gathers: true`. After arranging, the workspace gathers, for each app variant 1 seats and the workspace has no window of, the lowest-keyed parked window of that app from any hidden workspace. It moves the window in with `moveMember`, which also reseats the app in the source workspace and can delete its seat there. The reply carries only 'Zone ids changed; read koko state again.' The `koko variant-delete` help says only 'Deleting the active variant arranges the windows by the first one left'. cli.md:409 documents the gather. SKILL.md says nothing.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Variants.swift:247-260, Sources/KokoCore/Workspace/WorkspaceState+Variants.swift:102-103, Sources/KokoCore/Workspace/WorkspaceState+Seats.swift:146-175, Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:51, Sources/KokoCore/Command/CommandResolver.swift:449, Sources/KokoCore/ReadModel/KokoCommand.swift:142-143
- Proposed: A delete arranges only: pass `gathers: false`, as a relaunch already does (Relaunch.swift:96). If gathering stays, list each gathered window and its source workspace in `messages`, and say so in the help.

## [medium] Seats are per display configuration, but `koko seat`/`unseat` do not say so, and a settings.json edit applies to every configuration

- Slice: seats; verdict: missed
- Today: The `seatApp` and `unseatApp` events change only `arrangements[currentConfiguration]` of the variant (Seats.swift:21-39), so a seat set while docked does nothing on the MacBook alone when koko has seen that configuration before, and `koko unseat` on the MacBook leaves the docked seat in place. settings.json shows only the current configuration's seats (VariantDefinitions.swift:10-24) and is rewritten after any event that changes them, including a display change (Engine.swift:403). At launch, seats edited by hand in settings.json replace the seats of EVERY configuration of that variant (VariantDefinitions.swift:112-117). The persistence spec says this (persistence-and-recovery.md:175). The `koko seat` help, the reply and SKILL.md:68-72 never mention display configurations.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Seats.swift:21-39, Sources/KokoCore/Workspace/WorkspaceState+VariantDefinitions.swift:10-24, Sources/KokoCore/Workspace/WorkspaceState+VariantDefinitions.swift:112-117, Sources/KokoPlatform/Engine/Engine.swift:403, Sources/KokoCore/ReadModel/KokoCommand.swift:148-156, skills/koko/SKILL.md:68-72
- Proposed: Pick one scope for both channels. Either `koko seat` and `unseat` act on every configuration of the variant, as a settings.json edit does, or a settings.json edit applies only to the configuration it was written in. Until then, the reply should say 'for this display configuration only (<displays>)', and the help and SKILL.md should say the same.

## [medium] Crossing a hidden workspace's window to another display during show all rewrites that workspace's zone placement and can unseat its app

- Slice: show-all; verdict: missed
- Today: For a member of a hidden workspace, cross() overwrites its placement in the source workspace with `.free(frame:display:)` and calls reseat(app, ofWorkspaceAt: source). When this was the app's last zoned window there, reseat removes the app's seat from that hidden workspace's arrangement. In the normal view a hidden workspace's windows are parked and cannot cross, so only show all makes this possible. A move on the same display records nothing during show all (followMove guard). So a cross-display nudge edits a hidden workspace's layout and seats, and a same-display nudge does not. The spec says that during show all a drag 'changes no placement'.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:76-82, Sources/KokoCore/Workspace/WorkspaceState+Seats.swift:59-78, Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:541 (followMove skips show all), docs/spec/switching-and-show-all.md:199
- Proposed: During show all, a crossing updates only the window's display (and visibility), not placements or seats, as followMove does. Or document it as a placement change in the show-all section.

## [medium] Choosing a variant in the panel (or ⌃⌥⌘L) gathers a window out of a hidden workspace into the one being built

- Slice: build-mode; verdict: missed
- Today: activateVariant runs gatherSeatedApps by default (gathers: true). For each app the incoming variant seats and this workspace has no window of, it takes the lowest-key parked window of that app from any hidden workspace, moves the member and its placement into this workspace (moveMember), and snaps it into the zone. Clicking a variant button to see a layout can silently empty a Safari window out of workspace 4 into the workspace being built.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Variants.swift:33-36 (step 5 gathers), Sources/KokoCore/Workspace/WorkspaceState+Variants.swift:102-103, Sources/KokoCore/Workspace/WorkspaceState+Variants.swift:134-137 (chooseVariant), Sources/KokoCore/Workspace/WorkspaceState+Seats.swift:146-175 (gatherSeatedApps moves members between workspaces), docs/spec/build-mode-and-templates.md (Seats, 'A variant change' bullet)
- Proposed: A variant change arranges only this workspace's windows. Pulling seated apps from other workspaces becomes an explicit action ('Gather seated apps' in the panel / `koko variant --gather`), or at least an announcement names each window taken and where from.

## [medium] Every snap while building (a drop or ⌃⌥⌘F-n) records a seat for the app, a persistent rule the user never set

- Slice: build-mode; verdict: missed
- Today: snap() calls seatApp with recordsSeat defaulting to true, so any snap seats the app in that zone of the active variant (moving it from its other zone). Build mode is where the owner tries arrangements, and each try leaves a seat. Seats then route the app's future windows into that zone, pull its parked windows in from hidden workspaces on a variant change (gather), and move with template choices. No UI lists them (spec: 'There is no Save step and no UI that lists seats').
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:61-77 (snap, recordsSeat: true by default), Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:12-19, docs/spec/build-mode-and-templates.md (Seats, 'Recording' bullet and 'There is no Save step and no UI that lists seats')
- Proposed: A snap places the window only. Seating becomes explicit (`koko seat`, a panel action 'Seat <app> here', or a modifier on drop), or the panel lists the seats with a remove button so the by-product is at least visible.

## [medium] Snapping a window into a zone silently records a seat, which later pulls that app's new windows across displays and takes the keyboard

- Slice: app-rules; verdict: missed
- Today: snap() defaults to recordsSeat: true and calls seatApp (Zone.swift:71-76). From then on, seatingWorkspace (Seats.swift:98-113) sends a new window of that app that opens on another display (whose workspace does not seat the app) to the seated workspace on the other display. followAppRules treats it as the decider: it restores the window there, calls markFocused, focuses it, and makes that display the focused one (AppRules.swift:19-22,45,74-78; Switch.swift:44-46).
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:66-76, Sources/KokoCore/Workspace/WorkspaceState+Seats.swift:87-113, Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:296-300, Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:19-22,45,74-78, docs/spec/windows-come-and-go.md:38, Sources/KokoCore/ReadModel/KokoCommand.swift:148-155
- Proposed: Keep the record (owner decision) but separate the two effects: a seat only places windows that open in its own workspace, and cross-display routing becomes an explicit opt-in (for example 'koko seat ... --route' or an app rule). At minimum, the seat and zone help says that a new window of the app opening on another display is moved here and takes the keyboard.

## [medium] Dragging a window across displays is also a workspace move, decided by two different criteria, and it changes seats on both sides

- Slice: drag-crossing; verdict: confirmed
- Today: The in-between tall-window free drop records nothing at drop time. The next settled observation adopts the frame as the free placement through followMove, when the placement is free.
- Evidence: Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:88-102, Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:69-77, Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:44-56, Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:491-499
- Proposed: Use one criterion (the cursor) for both branches. The overlay labels the destination workspace while the cursor is on another display, for example 'Workspace 2'. Or a drag never changes workspace, and koko send is the move.

## [medium] A window dropped by a drag (a torn-out browser tab) is moved away from the drop point by seats, and can be sent to another display's workspace and focused

- Slice: drag-crossing; verdict: missed
- Today: While the button is down the new window does not join. On the first observation after the drop it joins (Observed.swift:285-306). The seat rules run on it. If the app is seated in the workspace shown on the drop display, seatNewcomer snaps it into the seat's zone (Seats.swift:122-135), and the frame the user dropped is discarded. If the app is not seated there but is seated in the workspace another display shows, which has no window of the app, seatingWorkspace makes it a member of that other workspace (Seats.swift:98-114). followAppRules then restores it into the zone on the other display and gives it the keyboard (AppRules.swift:44-79). The user drops a tab on the MacBook, and it jumps to the external monitor and takes the focus.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:285-307, Sources/KokoCore/Workspace/WorkspaceState+Seats.swift:98-135, Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:44-79, docs/spec/windows-come-and-go.md:48, docs/spec/windows-come-and-go.md:65
- Proposed: A window created under a drag keeps its drop frame and joins the workspace shown where it was dropped, with no seat or rule redirection. Or koko announces the redirect: 'Chrome tab sent to zone 2 on Dell (seat)'.

## [medium] `koko zone` records a seat for the window's app as a by-product, and neither the --help line nor the reply says so

- Slice: cli-contract; verdict: partly
- Today: `snap(... recordsSeat: true)` calls `seatApp`, so putting one window in zone n seats its whole app in that zone of the active variant. Later new windows of that app go there, and re-applying a variant gathers parked windows into it. The reply has `messages: []`. --help says 'puts that window in zone n'. SKILL.md mentions the seat only in a later bullet about `seat` ('which also records the seat'). `koko send` explicitly records no seat.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:21-33,61-77, Sources/KokoCore/Command/CommandResolver.swift:188-204, Sources/KokoCore/ReadModel/KokoCommand.swift:82-92, skills/koko/SKILL.md:36,70
- Proposed: At least add a `messages` line ('seated <bundle-id> in zone n of variant X') and name the seat in --help and in the zone bullet. An opt-in `--seat` flag is a design decision against OQ-12.

## [medium] `koko send` silently drops or moves the app's seat in the source workspace, even a seat set explicitly with `koko seat`

- Slice: cli-contract; verdict: missed
- Today: move() → moveMember → `forgetPlacements` and `reseat(app, ofWorkspaceAt: source)` (WorkspaceState+Membership.swift:44-56). reseat (WorkspaceState+Seats.swift:59-78) unseats the app in the source's active arrangement whenever no remaining window of that app sits in a zone there. So `koko seat com.apple.Safari 2` followed by `koko send 3 --window <a free Safari window>` deletes the seat the agent just recorded. In the other direction, a send into a workspace that seats the app snaps the window into that zone, not free (Send.swift:100-103). The reply has `messages: []`.
- Evidence: Sources/KokoCore/Workspace/WorkspaceState+Send.swift:72-121, Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:44-56, Sources/KokoCore/Workspace/WorkspaceState+Seats.swift:59-78, Sources/KokoCore/Command/CommandResolver.swift:150-182, skills/koko/SKILL.md:35,71
- Proposed: At minimum, add reply messages: 'unseated <bundle-id> in <source>' and 'placed in seat zone n of <target>'. Better: a send never removes a seat recorded by `koko seat` (only snaps record or drop seats), or the send needs `--keep-seat` / `--drop-seat`.

## Low

- A first snap of an app rewrites the `variants` key of settings.json, overwriting hand edits made since launch (zone; Sources/KokoPlatform/Engine/Engine.swift:403, Sources/KokoPlatform/Engine/Engine+Variants.swift:4-17)
- Snapping a window out of an accordion zone re-lays out the stack it leaves, moving windows the user did not name (zone; Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:24-26, Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:73-86)
- `koko seat` does not warn when an app rule makes the seat unreachable, and `koko rule-set` does not warn about seats (seats; Sources/KokoCore/Command/CommandResolver.swift:460-492, Sources/KokoCore/Command/CommandResolver.swift:608-621)
- A new display configuration, a new variant and a template change copy or remap seats without being asked (seats; Sources/KokoCore/Workspace/WorkspaceState+Variants.swift:226-235, Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:105-120)
- A seat reserves its zone on a variant change even when the seated app has no window to bring, pushing other apps' windows elsewhere (seats; Sources/KokoCore/Workspace/WorkspaceState+Variants.swift:18-26, Sources/KokoCore/Workspace/WorkspaceState+Variants.swift:57-73)
- `koko rule-remove` silently re-arms the cross-display seat teleport, and a dangling rule silently disables it (seats; Sources/KokoCore/Workspace/WorkspaceState+Seats.swift:98-114, Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:8-14)
- App rules and seat routing are skipped during show all, and the window is never re-routed (show-all; Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:8-15, docs/spec/windows-come-and-go.md:28)
- A panel template tile or variant button rewrites the active variant's layout and the windows' recorded placements at once, with no undo; clicking the current one again snaps windows back (build-mode; Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:68-115, Sources/KokoCore/Workspace/WorkspaceState+Variants.swift:129-137)
- Setting a rule silently turns off seat routing for that app (app-rules; Sources/KokoCore/Workspace/WorkspaceState+Seats.swift:87-113, docs/spec/windows-come-and-go.md:23)
- koko zone (and ⌃⌥⌘F-n) record a seat for the whole app in the active variant as a by-product (implicit-targets; Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:60-76, Sources/KokoCore/Workspace/WorkspaceState+Seats.swift:1-12)
- seat/unseat default to the active variant when --variant is omitted (implicit-targets; Sources/KokoCore/Command/CommandResolver.swift:514-525, Sources/KokoCore/Command/CommandResolver.swift:458-510)
- A plain drag is a snap, resize and seat; only ⇧ at the moment of release gives a plain move (drag-crossing; Sources/KokoCore/Drag/ZoneOverlayModel.swift:25-32, Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:24-37)
- A resize drop either moves a workspace divider, shifting other windows, or silently un-zones the window and unseats its app, depending on which edge was grabbed (drag-crossing; Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:103-112, Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:129-179)
- A template tile or variant button silently rewrites the active variant (zones, dividers, seats, window places) (menu-url-settings; Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:89-115, Sources/KokoCore/Workspace/Arrangement.swift:45-66)
