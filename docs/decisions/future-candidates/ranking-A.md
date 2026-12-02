# Ranking A

Lens: everyday value to one owner using koko daily on one Mac. Setup-time features (building a workspace, arranging it, renumbering) count for less, and so does anything that rests on platform behavior nobody has checked on the Mac. Inputs: the twelve reviewed `classify-*.md` files and the [as-built spec at triage](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/README.md). “Today” and the costs below refer to that November 20, 2026 baseline; see the [current spec](../../spec/README.md) for later changes. Reviewer changes are applied, and reviewer notes are weighed where they change a position.

This order differs from the owner's roadmap order (MVP 02, then templates with apps, then CLI, then MVP 03) in two places: the parking corner from MVP 03 moves up, and templates and the CLI move down. Both moves come from the lens, and both are listed under Disagreements.

## Owner decisions that several units hinge on

Settle these before building. Each one changes the size of several units at once.

- **D-A. Fill rule for a returning window: exact title only (owner Q5), or match by app.** By app means: when one missing member and one newcomer share an app, pair them whatever the titles, and use the exact title only to break ties. This decides:
  - how often 02 does anything on kitty, Chrome and Terminal;
  - whether missing members pile up after every quit and reopen (a1 reviewer);
  - whether Q-G (an app that is already running gets offered or relaunched) is the normal case or goes away;
  - whether 04's launch claims, and with them 10, 11 and 14, are needed at all;
  - whether 03 needs 08 and 09;
  - whether a template member stored by bundle id can be filled without a launch claim (templates 01a).

  The real choice is "match by app alone" against "exact title, plus launch claims, plus scored matching".
- **D-B. How hard a reboot should match.** Option 1 is 03's simple form: dead records become missing members and 02's rule fills them. Option 2 is 03 with 08 and 09: frame, document, normalized title, creation order and a persisted `guessed` flag, with guessed windows parked (Q9). Option 1 needs D-A settled first.
- **D-C. Should koko launch apps for you at all?** This covers 04's Open and reopen, the 10 and 11 launch chain, 12's Open button, 14, and D5's focus hand-back. The alternative is a reminder only, where the user reopens the app and 02 fills its zone.
- **D-D. Is "laptop lid open plus an external display" daily use?** This decides MVP 03 Issue 01 (and 03 and 04 with it), and B10: whether MVP 02 #06 and #15 are worth building. Cheap evidence:
  - the display configuration ids already stored in the runtime state file;
  - hardening #05 criteria 2 and 3, which have not been run.
- **D-E. Sharing a window across workspaces: full sharing (MVP 04 #03), or an "always visible" app list?** The app list is in no Issue. It is one eligibility rule plus a list, and it gives up a different placement per workspace.
- **D-F. Once apps come back, how often do you create a workspace from scratch, or ask an agent to arrange one?** This decides:
  - templates with apps (01a);
  - "apply to an empty workspace" or "merge" against the owner's replace (decision 4b);
  - the CLI slice;
  - the MVP 04 editor.
- **D-G. The closed-app policy picker: now, or only together with reopen?** The alternative is a fixed "show missing" plus 13's ✕.
- Smaller yes/no questions:
  - Do you stack windows of different apps in one zone? (MVP 04 #04)
  - Has a zone shape been missing since MVP 01? (MVP 04 #01)
  - Has a hotkey ever clashed? (MVP 05 #01)

Hand checks to run before building (about an hour each):

- the ⌘Q probe (one log line per observation during a quit);
- hardening #05 criteria 2 and 3 (parking with an external display);
- whether koko sees apps quit before it during logout (this gates 08's frame snapshot).

## 1. Ordered `discuss` units

### Tier 1: next MVP

1. **mvp-02-apps-come-back / ⌘Q probe** (hand check, not code)
   - Value: confirms that a real ⌘Q makes a missing app, not a forgotten one. Without that, stories 1 and 6 silently fail for some apps.
   - Position: this is the platform behavior the whole MVP rests on, and nobody has checked it. It costs an hour. Note that swapping the read order does not fix the race (a1 reviewer). If the probe fails, the fix is a pending close until the next scan.
2. **mvp-02-apps-come-back / 01 core**: an app that quits stays as a missing member. Fixed "show missing", no picker. The display-change frame rides along.
   - Value: quit Chrome and the workspace still knows "Chrome goes left".
   - Position: everything below builds on it. It needs no new platform API and no timer, but it is invisible on its own, so it ships only together with 02.
3. **mvp-02-apps-come-back / 02**: a new window fills its waiting zone, under the rule chosen in D-A.
   - Value: reopen Slack and its window goes back to its zone and workspace, instead of landing on the current desk.
   - Position: the everyday payoff of 01. It is all pure core, with a clear test seam. Its hit rate depends on D-A.
4. **mvp-02-apps-come-back / 13 core**: the build-mode panel lists each zone's members, missing ones marked, and ✕ forgets a missing member.
   - Value: see what a zone is waiting for, and drop an app you stopped using.
   - Position: it must ship in the same slice as 01. Otherwise missing members pile up, the "N windows" count drifts, and a later HUD nags. It is one pure model and one event. A fill-by-app rule (D-A) lowers the urgency but does not remove the need.
5. **mvp-02-apps-come-back / 03 core, simple form**: after a reboot, dead records become missing members and 02 fills them as apps restore their windows. Q6 is folded in.
   - Value: after a reboot or a macOS update, workspace 2 comes back with its windows, instead of everything piled onto one desk.
   - Position: this happens weekly rather than daily, but after 01 and 02 it is nearly free. It needs no 08, no 09 and no new persisted field, and it handles windows that apps restore after koko started at login, which the scored plan does not. It depends on 01 and 02.
6. **mvp-02-apps-come-back / 07**: the bar snapshot lists missing apps.
   - Value: the bar, which the owner looks at all day, shows a quit app dimmed in its workspace.
   - Position: tiny, and the owner already chose it. It rides along with 01 once the dotfiles reader is checked. It is not a discussion item.
7. **mvp-03-several-displays / 02 core, main display only**: a parking corner that stays clear of neighbour displays. Conditional.
   - Value: parked windows stop showing on the external monitor in two arrangements the owner says he uses (E1).
   - Position: one pure function with table tests, and it does not need MVP 03 Issue 01. Two things are unproven, so run hardening #05 criteria 2 and 3 first: whether this is everyday, and whether macOS accepts bottom-left parking. If the spill shows, it is a defect on every switch. Fold release-gate scoping in here: drop gate 3 unless the owner owns two identical monitors.

### Tier 2: after that

8. **mvp-02-apps-come-back / 04 core**: offer missing apps on entering a workspace (show policy only, no claims), then **12** as a plain "Chrome and Slack missing" HUD.
   - Value: on entering a workspace, a reminder of what is not open.
   - Position: it depends on 01, and it reuses today's click-through HUD. It needs a rule against nagging (once per quit, or rely on ✕), or it fires on every switch. Under exact-title fill (D-A) it also offers apps that are already running (Q-G).
9. **mvp-02-apps-come-back / 10 + 11 slimmed core, plus 12's Open button**: launch in the background, restore on bind, one give-up timer per app, no queue, no settle or re-check.
   - Value: one click reopens the missing apps straight into their zones.
   - Position: it hinges on D-C and depends on platform behavior nobody has checked: whether `activates = false` is honored, apps that bring themselves forward (Obsidian, Chrome), and whether koko can take focus back (release gate item 6). It needs 04 and 02.
10. **mvp-04-edit-and-share / 04**: cycle the windows that share a zone.
    - Value: one key brings the next window stacked in the zone to the front.
    - Position: cheap, with no dependencies and no platform risk. It sits here only because nobody has shown stacking in daily use. Move it into Tier 1 if the owner says yes.
11. **mvp-04-edit-and-share / 03 core, in its "always visible app list" form** (new item, D-E)
    - Value: Slack or Music stays on screen in every workspace.
    - Position: an everyday need. As an eligibility rule plus a settings list it is cheap. Full sharing (the "exactly one" invariant change and about nine one-owner paths) is not, so it goes to "too complex". Mention also the free workaround: a window on a second display already stays visible everywhere.

### Tier 3: only if a need shows up

12. **mvp-02-apps-come-back / 08 core** (subrole guard; the frame snapshot only if the logout-order check shows it matters), then **09 core** (exact title → only window of its app → frame within 3 % → guess).
    - Value: better matching after a reboot for windows that are untitled or retitled.
    - Position: build it only if 03's simple form gets windows wrong on real reboots (D-B). Two assumptions under it are unchecked: display ids staying stable across a reboot, and window-id order. 08 comes before 09.
13. **mvp-03-several-displays / 01 core, cheap version (a)**: members on every display, free placements, per-display frame mapping, seeding and re-assert, and A10. The random-sequence generator gets one acceptance line.
    - Value: one switch changes the whole desk, the external monitor included.
    - Position: it has the highest cost of any MVP 03 item. It removes an invariant, carries real platform uncertainty and has never been hand-checked with two displays. It moves to Tier 2 if D-D says daily. B10 (#06 and #15) gets decided at the same time.
14. **mvp-03-several-displays / 01 drag-zones part**, with the per-display bar inset (alternative b) riding along
    - Value: zones on the second display.
    - Position: it needs item 13.
15. **mvp-03-several-displays / 03 core**: the picker targets the display under the cursor.
    - Value: Thirds on the ultrawide, Halves on the MacBook.
    - Position: it needs item 13 or 14. Today's core is already aware of displays, so most of the cost is panel UI.
16. **mvp-02-templates-with-apps / 01a**: one entry, apply to an empty workspace, show policy only, windows in other workspaces left where they are (01c and 01e folded in).
    - Value: rebuild a known setup in one click.
    - Position: setup-time (D-F). Once apps come back, workspaces already keep their apps. On apply, running apps sit in other workspaces, so most zones stay empty. It needs 01, 02 and 05. A cheaper first step: a user template of the zone layout only.
17. **cli-control / v1-lite**, in dependency order:
    1. R-prereq core (`perform` and the read model);
    2. R-transport;
    3. US2 (extending `BarSnapshot`; any interim version goes in a second file);
    4. US3 core (ok, no-op, or error with choices);
    5. R-v3-send;
    6. US7 with OQ-12 (needs 05's place event);
    7. R-v2 core (switch, template, save, `new --name`; template and save need item 16);
    8. R-skill;
    9. US1.
    - Value: a Claude Code session arranges a workspace.
    - Position: arranging is a setup task, and presets cover the repeatable case. Open with "after living with presets, how often would you still ask?"
18. **mvp-04-edit-and-share / 01 core**: split and delete zones. The first step is more built-in templates (no new UI).
    - Value: zone shapes that no template has.
    - Position: setup-time. It needs a clickable surface over real windows. Ask whether a shape has ever been missing.
19. **mvp-05-polish / 02 core**: swap the numbers of two numbered workspaces, from the menu.
    - Value: ⌃⌥⌘1 means "mail" without rebuilding the workspace.
    - Position: tiny and pure, but needed once after setup, and a rename plus send workaround exists.

## 2. Corner cases worth knowing

Each line says what happens if it is never built.

- **mvp-02 #06 + #15** (one decision with B10): a window dragged to a second display leaves its workspace and rejoins the active one as a free member when dragged back. Visible, and fixed with one send or drag. MVP 03 #01 would replace it anyway.
- **mvp-02 #01 policy picker**: every workspace uses "show missing", and ✕ handles unwanted members.
- **mvp-02 #01 display-change frame for missing members**: tagged corner case, but invariant 3 needs it, so it ships with 01 core.
- **mvp-02 same-boot restart or logout**: after a logout, every window joins the active workspace, as today. Nearly free once 03 lands (drop the boot-session gate).
- **mvp-02 ~2 s quit grace**: only if the ⌘Q probe shows the race. Otherwise nothing changes.
- **mvp-02 #03 `guessed` flag**: no record of which windows were guessed. Debug shows nothing extra.
- **mvp-02 #04 Q-G** (running app offered or relaunched): a stale offer, plus ⌘Tab bouncing for about 20 s under claims. It goes away with fill-by-app (D-A).
- **mvp-02 #04 reopen-on-enter**: the user clicks Open instead.
- **mvp-02 #08 document, title normalization and creation order; #09 document level and fill, normalized-title level, tie-break cascade**: rare ties after a reboot fall back to a simpler guess or to the active workspace.
- **mvp-02 #10 D5 focus hand-back, park for an inactive workspace, several processes, claim kept past a title fill**: a rare desk switch while an app launches. Visible and recoverable.
- **mvp-02 #11 launch queue, revocation handling, logs, "could not be opened" HUD**: overlapping launches run in parallel, and a failure only shows in the log.
- **mvp-02 #13 left-alone and same-workspace entries in "+"**: those windows are reached by ⌘Tab and a drag.
- **mvp-02 #14 already-running pick, forget-policy pick**: these never occur if #14 is not built.
- **cli US4 dry-run and `--if-rev`; US5 `--yes`; US6 exit-code table; R-v3-extras; R-verify; R-retire-snapshot; R-mcp; most open questions**: the agent acts, re-reads the state and corrects itself.
- **cli R-nolaunch**: a CLI switch never relaunches. The owner chose this knowingly. It costs an origin field and two tested paths.
- **mvp-03 #01 per-display bar inset**: a 54 pt gap on displays without the bar. It becomes daily once zones exist there, so it ships with the zones part.
- **mvp-03 C6**: members of a removed display map onto the main display (today's mapping).
- **mvp-03 #03 drawing every display's zones at once**: zones show only on the display being edited.
- **mvp-03 #04 Arrange HUD, settle steps, re-park cap when docking**: a new setup is seeded silently. When the dock sends several changes in a row, parked windows may stay at the old corner, only logged. Take a docking log before building.
- **mvp-04 decision 3 (template apply shares), A5 with E15 and E16, #03 recency (C)**: these exist only if full sharing is built.
- **mvp-04 #01 Esc revert snapshot and Done; snap to neighbouring edges**: re-picking a template is the way back.
- **mvp-05 #01 core (bindings as data)**: change the constant in code when a clash appears. The "unavailable" menu row already shows a refused key.
- **mvp-05 #02 unnumbered workspace taking a number; panel entry point**: only matters past nine workspaces.
- **mvp-05 #03 keyboard switcher**: the digit hotkeys do the same.
- **mvp-05 C21**: a cut-off menu row until the next time the menu opens. Shorter titles fix it with a string change.
- **templates `barTopInset` move**: nothing changes, and `defaults` keeps working.
- **templates trust check on the template button**: with the permission revoked in build mode, a click records frames that never land. A one-line fix whenever that view is touched.
- **templates 01c report surface; 01e forget-policy question**: an empty zone, visible on screen.

## 3. Too complex

Each line gives the simpler alternative.

- **mvp-02 #03 scored assignment** (08 + 09 machinery): 03's simple form, with dead records refilled by 02.
- **mvp-02 #04 launch-claim layer** (transient claims, a new invariant, give-up across workspaces): fill by app plus `NSWorkspace.open`.
- **mvp-02 #10 settle and re-check round trips**: restore on bind. Hardening #06 found no app moving its window late.
- **mvp-02 #11 settle and re-check timers that survive scan cancellation**: independent `openApplication` calls plus a give-up timer.
- **mvp-02 #13 searchable "+" window picker**: today's ⌘Tab bring-in plus a drag, or a plain `NSMenu`.
- **mvp-02 #14 "+" with an app**: launch the app yourself and drag its window. If it is kept, list only apps that are not running.
- **cli R-watch**: `deskChanged` plus `koko state`.
- **cli R-apply**: run the commands in sequence, or save and apply a template.
- **cli exclusive-agent mode**: none needed (one user, one agent).
- **templates 01b** (an entry per display configuration): one entry, with a schema bump at MVP 03.
- **templates 01d** (replace removes members): apply only to an empty workspace, or merge.
- **mvp-04 #03 full sharing**: one placement per workspace with a refit (A4), share-on-drop (B, which cannot work as specified), and the R6/B15 one-owner paths as its required cost. The alternative is the always-visible app list.
- **mvp-05 #01 settings window, key recorder, conflict warnings, live rebinding**: bindings read from data at launch.
- **mvp-05 #03 zone-layout and snapshot thumbnails**: the bar already shows workspaces and their apps. Snapshot thumbnails would also need a second permission.

## 4. Already covered

- **mvp-02 #05 place event**: build mode's ⌘Tab bring-in plus a drag gives the outcome. Outside build mode it takes three steps (send, switch, drag). The event is ranked with its callers (US7, templates 01a, 13's "+").
- **mvp-04 #02 save a layout as a template**: moved to templates 01a, not built in the app. The ledger row is stale.
- **mvp-05 #03 seeing workspaces with their apps and clicking to switch**: the owner's bar does it, via the bar bridge.
- **cli US6 switching from a launcher**: `koko://switch?number=N`.
- **cli R-prereq "one way in"**: every input is already an `Event`.
- **mvp-03 #02 re-park when a display disappears**: covered for today's single managed display only.
- **mvp-03 random-sequence plug and unplug**: already in `RandomSequenceTests`.
- **mvp-03 C7, a new main display matching no id**: the old main display's layout is copied. The known external display becoming main is Issue 01 work.
- **mvp-03 #04 identical monitors told apart**: `DisplayIDTests`. Switching per configuration is covered for the main display only.
- **mvp-04 #01 divider drag with the magnet**: covered enough, by resizing a zoned window.

## 5. Disagreements with the reviewed classes

- **mvp-02 #04 Q-G, `corner case`**: under exact-title fill it is the normal case, not a corner (a2 reviewer). It is not a class of its own. It disappears under D-A's fill by app, or it has to be in scope if exact title stays.
- **mvp-02 #04 reopen-on-enter, `discuss`**: I would call it `corner case`. Offer plus Open covers the need, and reopen rests on launch behavior nobody has checked, on every switch.
- **mvp-02 #01 display-change frame, `corner case`**: invariant 3 needs it, so it is core cost, not something that can be dropped.
- **mvp-02 #07, `discuss`**: already decided by the owner. It is a rider on 01, not a discussion item.
- **templates 01a, `discuss`**: under this lens it is closer to `corner case`. It is setup-time, and with 01c most zones stay empty on apply. It stays `discuss` only because the owner placed it explicitly (D1, 9b). D-F decides it.
- **cli US1, US2, US3, US7, R-transport, R-prereq, R-v2, R-v3-send, R-skill, `discuss`**: as a group these are setup-time and come after presets. They rank as Tier 3, not as "right after MVP 02" as the owner ordered.
- **mvp-04 #03 core, `discuss`**: full sharing is `too complex` (the e2 reviewer said it is close). Only the always-visible list form is `discuss`.
- **mvp-05 #02 core, `discuss`**: setup-time, done once, with a workaround. It is borderline `corner case`, so I kept it at the bottom of Tier 3.
- **mvp-02 #12, `discuss`**: the plain reminder belongs in Tier 2. The Open button inherits D-C's platform risk, so it should not count as "cheap and visible" until launching has been checked.
- **mvp-03 #02 core**: I agree with `discuss`, but "everyday" is inferred, not observed, so it is Tier 1 only after hardening #05 criteria 2 and 3 are run.
