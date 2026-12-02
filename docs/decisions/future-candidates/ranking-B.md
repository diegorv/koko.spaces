# Ranking B: smallest shippable slices

Lens: each slice is the smallest build that gives a visible change on its own, so the owner can ship it, live with it for a while, and then pick the next one. Each entry names the cheapest version, what it needs first, and the owner decision it waits on. Sources: the twelve reviewed `classify-*.md` files and the [as-built spec at triage](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/README.md). “Today” and the costs below refer to that November 20, 2026 baseline; see the [current spec](../../spec/README.md) for later changes.

## 0. Before any code

### Evidence to collect (hand checks, no code)

| # | Check | Cost | Decides |
| --- | --- | --- | --- |
| E-a | **⌘Q probe**: log each observation while quitting Chrome, Slack, kitty and Terminal, to see whether the quit shows up as "app quit" or as "window gone, app still running" (classify-a1, Issue 01 known risk) | about an hour | Whether Slice A works at all. If the race shows up, Slice A needs the small pending-close step |
| E-b | **Hardening #05 criteria 2 and 3**: park windows with the external display to the right and below (classify-d1) | under an hour, needs the desk | Whether Slice D (park corner) is Tier 1 or can wait |
| E-c | **Read the display-configuration ids in `state.json`** to see which setups have been used since MVP 01 shipped (classify-d2) | minutes | Owner decision D-2 (is a second display in daily use?) |

### Owner decisions that gate several units

| # | Decision | Units that hinge on it |
| --- | --- | --- |
| D-1 | **Fill rule**: exact title only (owner Q5 as it stands), or unique-app / fill-by-app with the title used only to break a tie | apps-come-back 01 (whether missing members pile up), 02, 03 (simple form), 04 (whether launch claims are needed), 10, 11, 12 (nagging under Q-G), 14; templates 01a (whether a member stored by app ever fills). Fill-by-app is the decision that most shrinks MVP 02 |
| D-2 | **Is a lid-open laptop plus an external display daily use?** | MVP 03 01, 03, 04 (Tier 2 vs Tier 3); apps-come-back 06 and 15 (and B10: build them or skip them); templates 01b |
| D-3 | **Should koko launch apps at all** (an Open button, a reopen policy)? | apps-come-back 04 (reopen), 10, 11, 12 (button), 14; templates 01e; CLI R-nolaunch |
| D-4 | **How hard should a reboot re-match guess?** Simple (unmatched records become missing members and D-1's rule fills them) or the scored assignment. Also: may a guessed window be parked out of sight (Q9)? | apps-come-back 03, 08, 09, the guessed flag |
| D-5 | **Templates: how often is a workspace built from scratch?** And: apply only to an empty workspace or merge, vs decision 4b's replace | templates 01a, 01d; CLI `template`/`save`; MVP 04 02 (moved) |
| D-6 | **After living with templates, how often would you still ask an agent to arrange a workspace?** | the whole CLI group (Tier 2 vs Tier 3) |
| D-7 | **Shared windows: is one frame shown in every workspace enough** (an "always visible" app list), or must each workspace place it differently? | MVP 04 03 and its parts, roadmap decision 3, A5/E15/E16 rows |
| D-8 | **Has a zone shape been missing since MVP 01?** | MVP 04 01 (editor vs more built-in templates) |
| D-9 | **Do you stack windows of different apps in one zone?** | MVP 04 04 (cycle) |
| D-10 | **Missing-app offer: show it on every entry, or once per quit / with a dismiss?** | apps-come-back 04, 12, 13's ✕ urgency |

## 1. Ordered `discuss` slices

### Tier 1: next MVP

**1. Slice A: a quit app comes back to its zone** (apps-come-back 01 core + 02, plus a cleanup path)
- Value: quit Slack, reopen it, and its window goes back to its zone in its own workspace (parked if that workspace isn't active), instead of landing on whatever desk is active.
- Position: the everyday pain that MVP 02 exists for. All of it sits in the core with fakes, with no timers and no new platform API. 01 is invisible on its own, so the smallest visible slice is 01 + 02 shipped together.
- Cheapest version: fixed "show missing" behaviour with no policy picker. The fill rule is D-1's choice. Build 01's display-change frame for missing members with it (it is needed for invariant 3).
- Cleanup comes in the same slice: under exact-title fill, kitty, Terminal and Chrome leave a new missing member on every reopen. So either D-1 = fill-by-app (most pile-up goes away), or ship Slice C's ✕ inside this slice.
- Needs: E-a, D-1.

**2. Slice B: after a reboot, windows go back to their workspaces** (apps-come-back 03 simple form, with Q6 folded in)
- Value: after a reboot or a macOS update, workspace 2 comes back populated (parked) instead of empty, with nothing dumped on the active desk.
- Position: the second half of MVP 02's problem. Once A exists the extra cost is small: before relaunch observes, turn records with dead bindings into missing members and let Slice A's rule fill them, including the windows apps restore late after a launch at login.
- Cheapest version: no 08, no 09, no guessed flag, no new persisted field. Optional and nearly free: drop the boot-session gate so logout and login (same boot) behave the same way.
- Needs: Slice A, D-4. Afterwards, do a real reboot test. Only a miss in that test justifies 08/09 (item 19).

**3. Slice C: see and clear what's missing** (apps-come-back 13 core + 07)
- Value: in build mode each zone lists its members, missing ones marked, and ✕ forgets a missing app. The bar shows missing apps dimmed.
- Position: you can't live with Slice A for long without a way to drop an app you no longer use, and the "N windows" count keeps counting missing members. Both pieces are cheap: one pure panel model and one event that mirrors `forgetWindow`, plus one `Bool` in the snapshot. The bar flag is the cheapest way to see missing apps, so try it before any HUD.
- Cheapest version: rows + ✕ only (no "+" picker). 07 is already decided by the owner and only waits on the dotfiles reader check, so it doesn't need a discussion slot.
- Needs: Slice A. Can be merged into A under exact-title fill.

**4. Slice D: parked windows stop showing on the external display** (MVP 03 02 core, main display only)
- Value: in the two arrangements the owner reports using (external to the right reaching below, external below), parked windows stop showing as slivers on the other monitor.
- Position: independent of everything else. One pure function (`ParkingGeometry.corner` already receives every display frame) plus table tests. It fixes a visible defect whether or not MVP 03 01 is ever built. It sits after A–C only because "everyday" here is inferred, not seen on the real desk.
- Cheapest version: AeroSpace's probe rule (bottom-right, else bottom-left) on the main display only. Accept B12 (a wide display below touches both corners).
- Needs: E-b showing the spill. Hand-check that macOS accepts the bottom-left park position.

### Tier 2: after that

**5. Missing-apps reminder HUD, no button** (apps-come-back 04 offer core + 12 as a plain message)
- Value: entering a workspace shows "Chrome and Slack missing". You reopen them yourself and Slice A fills their zones.
- Position: uses today's click-through HUD, so there is no new seam and no launch. Only worth it if the bar flag (Slice C) turns out to be too easy to miss. It can nag, so it needs D-10.
- Needs: Slices A and C, D-10. Works only with D-1 = fill-by-app, because a freshly opened Chrome rarely matches an exact title.

**6. Open button launches the missing apps** (apps-come-back 04 + 10 core + 11 core + 12 button)
- Value: one click relaunches the missing apps in the background, and their windows land in their zones.
- Position: the costliest MVP 02 slice even when slimmed. It adds the first platform launch API, a give-up timer, and a clickable non-activating HUD. Only worth it once item 5 shows the reminder is useful and you still want koko to do the reopening.
- Cheapest version: fill-by-app instead of launch claims. `openApplication` with `activates = false`, one call per app, no queue. Restore on bind, with no settle, no re-check and no D5 hand-back. Keep a per-app give-up timer. On permission revocation, cancel the timers.
- Needs: item 5, D-1, D-3.

**7. Save a zone layout as your own template** (templates spec B14 step, no Issue; MVP 04 02's need)
- Value: a layout shaped by divider moves can be saved and picked again in another workspace.
- Position: the smallest visible step of the templates slice. It adds the settings file and a named entry in the picker, with no apps, no missing members and no launch, and no dependency on MVP 02.
- Cheapest version: one layout per template (no per-configuration key), main display, a name prompt in the panel.
- Needs: D-5. It is not in any Issue yet, so it has to be written up.

**8. Templates with apps, applied to an empty workspace** (templates 01a core + 01c "leave the window" + 01e)
- Value: a new workspace from a template gets its zones, and listed apps that aren't running wait as missing members.
- Position: the owner asked for it (D1, 9b), but its value is weaker than it looks. Running apps already belong to other workspaces and are not stolen, so most zones stay empty on apply. Build it after living with item 7.
- Cheapest version: empty workspace only (this avoids the 4b replace question), one entry, missing members offered on the next entry by the existing logic. The place event (apps-come-back 05) comes with this slice.
- Needs: Slice A, item 7, D-5. Item 6 only if apps should be launched on apply.

**9. CLI-1: an agent can arrange the active workspace** (cli US2, US3 core, US7 limited to the active workspace, R-v3-send, R-transport, R-prereq core, R-skill, `switch`)
- Value: a Claude Code session reads the state, sends windows into the workspace and places them in zones, getting back ok, no-op, or an error with the valid choices.
- Position: the owner placed the CLI right after MVP 02 and the templates. CLI-1 is the smallest slice that adds something the user can't do today without dragging. `switch` alone duplicates the hotkeys. Interim preview at almost no cost: write the wider read model to a second file (not `snapshot.json`, which would wake the bar on every move).
- Cheapest version: Unix socket + client, `perform`, `state` (a `BarSnapshot` extension), `switch`, `send <window> <ws>`, `place <window> <zone>` in the active workspace, replies `{ok, changed, error?, choices?}`, exit codes 0/1, a skill. No revision, dry-run, watch or apply.
- Needs: apps-come-back 05 (place event), the OQ-12 answer (is `place` a user intent like a drop?), D-6.

**10. CLI-2: `template`, `save`, `new --name`** (cli R-v2 core)
- Value: the agent creates a named workspace and applies or saves a template.
- Position: one resolver case per verb on top of CLI-1. `new` has to skip the prompt, because a CLI can't answer a UI dialog.
- Needs: CLI-1, items 7 and 8.

**11. Swap two workspace numbers** (MVP 05 02 core)
- Value: ⌃⌥⌘1 can mean "mail" even when mail was created third, without rebuilding its layouts.
- Position: one pure event under the existing invariant, plus a menu submenu, and no dependencies, so it can slot in between any two slices. Setup-time rather than daily, which keeps it low.
- Cheapest version: numbered workspaces only, menu only.

### Tier 3: only if a need shows up

**12. Every display's windows become members, cheap form** (MVP 03 01 core, option (a), with A10 and the random-test lines)
- Value: one switch changes the whole desk, the external monitor included.
- Position: the largest item in any plan. It drops invariant 8 and needs per-display mapping, seeding and re-assert. It has never been hand-checked on two displays. It moves to Tier 2 only if D-2 = daily.
- Cheapest version: free placements only, parking at the main display's corner (Slice D), no zones on the second display.
- Needs: D-2, Slice D. It also settles B10: if this is coming soon, skip apps-come-back 06/15.

**13. A template per display** (MVP 03 03 core)
- Cheapest version: the existing picker targets the display under the cursor, with no overlay on every display.
- Needs: item 12.

**14. Zones on the second display while dragging, plus a bar inset per display** (MVP 03 01 drag part + inset option (b))
- Needs: items 12 and 13.

**15. Cycle the windows in a zone** (MVP 04 04)
- Value: one key brings the next window stacked in the zone to the front.
- Position: one event and one key code, no dependencies. Placement depends only on D-9: if the answer is "yes, I stack", it can ship as early as Tier 1.

**16. "Always visible" app list instead of sharing** (MVP 04 03 core need, through its simpler alternative. A new item: no Issue holds it)
- Value: Slack or Music is never parked and stays on screen in every workspace.
- Position: one eligibility rule plus a list in the settings file, and the "exactly one workspace" invariant stays. Full sharing costs about nine one-owner paths. Free stopgap today: keep that window on the second display.
- Needs: D-7, the settings file (item 7).

**17. Missing zone shapes as built-in templates** (MVP 04 01 core need, through its cheapest alternative)
- Value: a shape the seven templates lack (a mirrored Priority, a 2×3 grid).
- Position: one table entry in `BuiltInTemplates.swift`, no UI. Split and delete in build mode come only if many custom shapes are wanted.
- Needs: D-8.

**18. Reopen-on-enter policy and the per-workspace picker** (apps-come-back 04 reopen + 01 part A)
- Needs: item 6, D-3.

**19. Scored reboot re-match** (apps-come-back 08 core: frame snapshot + subrole; 09 core: title → unique app → frame → guess)
- Build only if the real reboot test after Slice B shows windows going to the wrong place. If it is built, use 09's simpler four-step version.

## 2. Corner cases worth knowing

- **apps-come-back 01 policy picker**: every workspace behaves as "show missing", and there is no per-workspace choice.
- **Quit grace timer**: only needed if E-a shows the race. Without it, some ⌘Qs forget the app as they do today.
- **Same-boot restart and logout** (story 10 part): every window joins the active workspace, as today. It is nearly free with Slice B.
- **03 guessed flag**: guessed placements aren't marked in Debug.
- **04 Q-G**: an app that is already running is offered again. Mostly goes away with fill-by-app.
- **04 reopen on enter**: you click Open yourself (see Disagreements).
- **06 + 15** (window moved to another display): it leaves its workspace and rejoins the active one, free, when dragged back. Decide both together. Skip them if item 12 is likely.
- **08 document / title normalization / creation order; 09 document level, normalized title, tie-break cascade**: rare ties after a reboot go to the active workspace or are paired in window-id order.
- **10 D5 hand-back, inactive-workspace park, multi-process pid, claim past a title fill**: a self-activating app can switch the desk once during a launch. Visible and recoverable.
- **11 queue, revocation path, logs, failure HUD**: overlapping launches run independently. A broken app fails silently, with a log line.
- **13 "+" entries for left-alone and same-workspace windows**: use a drag after they come back.
- **14 picking a running app; pick under forget**: not offered, if 14 is built at all.
- **CLI US4 dry-run / `--if-rev`, US5 `--yes`, US6 exit-code table and extra verbs, R-v3-extras, R-nolaunch origin field, R-verify, R-retire-snapshot, R-mcp, revision counter, US3 affected ids, selector grammar, HUD on CLI switch**: the agent acts, re-reads `state` and corrects. `snapshot.json` stays.
- **MVP 03 01 per-display inset** (under option (a) only): a 54 pt band on a display without the bar.
- **MVP 03 C6** (placements kept for a removed display): mapped onto the main display, as today.
- **MVP 03 04 Arrange HUD**: a new setup is seeded silently, and ⌃⌥⌘M enters build mode.
- **MVP 03 04 settle steps, placeholder displays, unplug residual (re-park cap)**: on a messy dock, parked windows may stay at the old corner until the next change. Add a docking log first.
- **MVP 03 03 drawing every display's zones at once**: zones show on one display at a time.
- **MVP 04 01 Esc-revert snapshot, Done, snap to neighbour edges**: re-pick a template to undo.
- **MVP 04 03 ⌘Tab recency, template-apply share, E15/E16 rows; roadmap decision 3; A5 rows**: exist only if real sharing is built.
- **MVP 05 01 bindings as data at launch**: hotkeys stay fixed. Change the constant the day a clash appears.
- **MVP 05 02 unnumbered workspace taking a number, panel entry point**: menu only, numbered only.
- **MVP 05 03 keyboard-only switcher**: digits and the menu already do it.
- **MVP 05 C21 menu rows cut off**: cosmetic until the menu is next opened. Shorter strings would fix it.
- **templates `barTopInset` move**: stays in `defaults`, which works.
- **templates trust-check bug on template buttons**: with permission revoked in build mode, a click records frames the windows never reach. A one-line `isTrusted` fix: do it whenever the panel is touched, no discussion needed.
- **templates 01c report surface, 01e forget case**: the empty zone is the report. Under forget, no member.

## 3. Too complex

- **03 scored assignment via 08 + 09**: use Slice B (missing members + D-1 fill).
- **04 launch-claim machinery** (claims state, one-launch rule, cross-workspace claims): use fill-by-app.
- **10 settle + re-check, 11 settle/re-check timers**: restore on bind. Hardening #06 found no app moving its window late.
- **13 searchable "+" window picker**: use the ⌘Tab bring-in plus a drag, or a plain `NSMenu` of other workspaces' windows.
- **14 "+" with an app**: launch the app yourself and drag. If kept, offer only installed apps that aren't running.
- **CLI R-watch**: `deskChanged` + `koko state`.
- **CLI R-apply**: run the commands in sequence, or `save`/`template`.
- **CLI exclusive-agent mode**: none needed.
- **MVP 04 03 per-workspace placement + refit (A4), share-on-drop (B, not possible as specified), the one-owner-path rework (R6/B15) as the price of sharing**: the always-visible app list (item 16).
- **MVP 05 01 settings window, recorder, conflict warnings, live rebinding**: bindings read at launch, or edit the constant.
- **MVP 05 03 zone-layout and snapshot thumbnails**: the bar already shows each workspace's number and apps.
- **templates 01b entries per display configuration**: one entry. Bump the schema at MVP 03.
- **templates 01d replace semantics**: apply to empty workspaces only, or merge.

## 4. Already covered

- **apps-come-back 05 place event**: in build mode, bring-in plus a drag does it. Outside build mode it takes send, switch, then drag. As plumbing it rides with item 8 or 9.
- **MVP 03 04 per-configuration arrangements**: covered for the main display only. The every-display part is item 12.
- **MVP 03 04 identical monitors told apart**: covered (`DisplayIDTests`).
- **MVP 03 02 re-park when a display disappears**: covered while only the main display is managed.
- **MVP 03 random sequences with plug and unplug**: covered. The second-display windows half belongs to item 12.
- **MVP 03 C7 unmatched new main display**: the old main display's layout is copied. Covered.
- **MVP 04 01 divider drag with magnet**: covered enough by zone resize.
- **MVP 04 02 save layout as template**: moved to templates (`wontfix` here), not built. See item 7. Housekeeping: its ledger row is stale.
- **MVP 05 03 seeing workspaces and clicking to switch**: covered by the bar bridge.
- **CLI US6 switching from a launcher**: `koko://switch?number=N`.
- **CLI R-prereq "one way in for every input"**: covered (every input is an `Event`).

## 5. Disagreements with the reviewed classes

- **apps-come-back 01 part B** (frame for a missing member on a display change), `corner case` → core cost of 01. The classifier says it's needed for invariant 3, and leaving out something an invariant needs isn't an option. Build it inside Slice A.
- **apps-come-back 04 reopen on enter**, `discuss` (optional) → `corner case`. Same view as the reviewer: the Open button covers the need, and reopen launches apps on every switch.
- **apps-come-back 08 core and 09 core**, `discuss` → `corner case` for the next MVPs. The simple form of 03 (classifier and reviewer both confirm it against the code) needs neither. Keep them as a fallback that a real reboot test either justifies or retires.
- **apps-come-back 12**, whole `discuss` → split. The plain reminder is its own small slice (item 5). The Open button only makes sense inside the launch slice (item 6).
- **MVP 04 03 sharing core**, `discuss` → `too complex`. With the reviewers' own split, the core keeps the invariant change and about nine one-owner paths that can't be dropped. What deserves discussion is the always-visible app list, which isn't in any Issue (item 16).
- **MVP 04 04 cycle**, `discuss` kept, but placed in Tier 3 until D-9 is answered. Nothing shows the owner stacks windows of different apps in one zone.
- **Units that are evidence or decisions, not slices**: ⌘Q probe, MVP 03 release-gate scoping, MVP 03 B10. These are listed in section 0, not ranked, because none of them ships anything.
- **apps-come-back 07** stays `discuss` in name only. The owner already chose it, so it rides with Slice C and takes no discussion time.
