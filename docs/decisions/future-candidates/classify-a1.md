# Classification, group a1

This classification records the November 20, 2026 review of MVP 02 against the implementation at [`5e6579f7`](https://github.com/diegorv/koko.spaces/commit/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f). “Today” and the estimates below refer to that baseline.

The review covers archived Issues [01](../../../.scratch/archived/mvp-02-apps-come-back/issues/01-closed-apps-stay-as-missing-members.md), [02](../../../.scratch/archived/mvp-02-apps-come-back/issues/02-new-window-fills-its-waiting-zone.md), [03](../../../.scratch/archived/mvp-02-apps-come-back/issues/03-relaunch-re-matches-instead-of-forgetting.md) and the parts of the [MVP 02 spec](../../../.scratch/archived/mvp-02-apps-come-back/spec.md) without an Issue.

Context in one paragraph: the MVP 02 chain is long. To get from "today" to "Chrome comes back to its zone after a reboot", the plan runs 01 → 02 → 08 → 09 → 03. Issue 01 can't be seen on its own: a missing member does nothing for the user until 02 (refill on reopen), 03 (reboot) or 04/12 (HUD) reads it. The one thing the user would see from 01 alone is the menu's "N windows" count, which goes up by one for each missing app ([menu-bar-and-login.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/menu-bar-and-login.md#the-menu-lists-the-workspaces-by-number-unnumbered-ones-last), "Name · N windows" counts members; Issue 01 owner answer (f) keeps that).

---

### mvp-02-apps-come-back / 01-closed-apps-stay-as-missing-members.md: Closed apps stay in the workspace as missing apps

Class: `discuss` (bundled; split below)
- core part (an app quit keeps its member as a missing app, under the default policy): `discuss`
- extra part A (the three-option closed-app policy picker in the build-mode panel, offered now, with "reopen" behaving like "show" until 04/10/11 land; switching to forget purges missing members): `corner case` (postpone until reopen exists)
- extra part B (on a display change into a stored configuration, a missing member gets a free frame centred on the main display, sized from the outgoing placement): `corner case`, but cheap and needed for invariant 3. Keep it, don't discuss it.

What the user gets: once Chrome quits, the workspace still knows "Chrome goes in the left zone". On its own that is invisible; it is the base that 02 (refill on reopen), 03 (reboot) and 04/12 (HUD) build on. The picker lets each workspace choose show / reopen / forget.

Today (as-built): an app quit forgets every one of its windows: member and placements leave every workspace, the zones stay empty, and no "missing" entry exists. `closedAppPolicy` is stored ("show missing") but nothing reads it and nothing in the UI shows it ([windows-come-and-go.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/windows-come-and-go.md#an-app-that-quits-every-window-is-forgotten), "An app that quits: every window is forgotten" and Not covered; [build-mode-and-templates.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/build-mode-and-templates.md#not-covered), Not covered: "a closed-app setting in the panel").

Cost signals: invariant 2 changes ("every member *with a window* points at a tracked window"), which every reader of `members` must now respect (the Issue lists the call sites already checked). New event (policy). Panel model and view change. A display-change rule for windowless members. One existing test changes, with owner approval. No new platform API and no timers. **Unchecked platform risk**: an observation reads running apps before the CoreGraphics list, so a real ⌘Q may be seen as "window gone, app still running", which forgets the member instead. No probe has been done, and the ~2 s quit grace is not built (Issue 01 Known risk, Comments 2026-11-19). If that race is common, the core part gives nothing.

Why this class: "quit Chrome, the workspace keeps its shape" is the base of the whole MVP and part of an everyday pain (story 1, release gate item 1), and the core reducer change is moderate. It only pays off together with 02 (or 03), so discuss it as the slice "01 core + 02". The picker is real configuration for one user. Two of its three options do something before the launch Issues exist, and a single default ("show missing") plus Issue 13's per-member ✕ would cover "I don't want this one remembered" without a per-workspace setting.

Simpler alternative: build the core with a fixed "show missing" behaviour and no picker. Add the picker in the same MVP as reopen (04/10/11), if reopen is wanted at all. Run the ⌘Q probe on the Mac before building (one log line per observation during a quit).

Depends on: nothing for the code. Its value depends on 02 or 03. The [⌘Q probe](#quit-probe) should come first.

Reviewer note: class kept. Two things the cost signals miss. (1) Missing members pile up. A missing member leaves only when a window fills it (02's exact title), by a ✕ (Issue 13, build mode) or when the policy is switched to forget. When an app reopens with new titles (kitty, Chrome without session restore, Terminal), its window joins as a new member and the old one stays missing (Issue 04, Q-G). So every quit and reopen of such an app adds one more missing member, and nothing removes it until 13 exists. The "N windows" count grows, and later 04's HUD offers apps that are already open. "01 core + 02" therefore needs a cleanup path in the same slice: a looser fill rule (see 02) or 13's ✕. (2) The ⌘Q race is checked against the code below, under "Issue 01 known risk". The claim is right, but the read order is the smaller part of it.

Reviewer note on the context paragraph: the "N windows" count does not go up when an app quits. It stops going down, since the missing member still counts ([`StatusMenuModel.swift:171`](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/Sources/KokoCore/StatusMenu/StatusMenuModel.swift#L171)). It goes up only when the reopened app's window joins as a new member beside the missing one.

---

### mvp-02-apps-come-back / 02-new-window-fills-its-waiting-zone.md: A new window fills its waiting zone

Class: `discuss`

What the user gets: quit Slack, reopen it later, and its window goes back into its old zone in the right workspace. If the user is in that workspace the window is restored there; if not, it is parked there quietly. Instead of landing where macOS put it in whatever workspace is active.

Today (as-built): a relaunched app's windows are new windows. They join the **active** workspace as free members at the frame the app chose, so windows from other workspaces pile up on the current desk ([windows-come-and-go.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/windows-come-and-go.md#an-app-that-relaunches-while-koko-runs-new-windows-nothing-re-matched), "An app that relaunches while koko runs: new windows, nothing re-matched").

Cost signals: one pure matcher (app + exact non-empty title, one to one, active workspace first). A new path that makes a newcomer a member of a non-active workspace and parks it (no such path exists today). Restore and park effect ordering in `apply` changes. Table tests plus reducer tests, all in the core with fakes. No new platform API, no timers, no persisted fields. Blocked by 01. Issue 09 later rewrites the matcher. Limits the owner accepted: generic titles collide (Chrome "New Tab", Terminal "~"), a window whose title arrives after it joins never fills, and an app that reopens with new titles fills nothing.

Why this class: this is the payoff of 01 and the everyday half of "apps come back" (story 6, release gate item 1). It is all in the core, it has a clear test seam, and it adds no timers. The one open question is how often an exact-title match hits on the owner's real apps: kitty, Chrome and Terminal change titles often. That should be discussed with a few real examples before building.

Simpler alternative: a looser and perhaps more useful rule. When exactly one missing member and exactly one newcomer share an app in an observation, pair them whatever the titles (unique-app match), and use the exact title only to break a tie between several. That covers "quit Slack, reopen Slack" even when the title changed. The plan rules this out (exact title only, owner Q5), so it is a discussion point, not a free swap.

Depends on: 01.

Reviewer note: class kept. The fill rule is one decision across three units. The unique-app match here, a2's "fill by app" for Issue 04, and stopping missing members from piling up (see 01) are the same question. Discuss them together: they decide whether 04's launch claims (and 10, 11) and 03's scored assignment (08, 09) are needed at all. Release gate item 1 ("quit Chrome and reopen it") passes under exact title only when Chrome restores its session with the same titles.

---

### mvp-02-apps-come-back / 03-relaunch-re-matches-instead-of-forgetting.md: Relaunch re-matches instead of forgetting

Class: `discuss` (bundled; split below)
- core part (after a reboot, remembered windows go back to their workspaces instead of all joining the active one, and records that can't be matched become missing members): `discuss`
- extra part A (the scored assignment by document, normalized title, frame within 3 % and creation order, which needs 08 and 09): `too complex` for this step. It is 09's machinery; see the simpler alternative.
- extra part B (the persisted `guessed` flag on `Member`, shown in Debug and cleared by the next drop or send): `corner case`

What the user gets: after a reboot, workspace 2 comes back with its windows in it, parked, rather than empty, with every window piled onto the active workspace.

Today (as-built): after a reboot every window record and member is dropped. Workspaces, names, numbers, zone layouts and the active workspace are kept. Every window on the main display joins the active workspace as a free member, and the other workspaces come back empty ([persistence-and-recovery.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/persistence-and-recovery.md#after-the-mac-restarts), "After the Mac restarts", and Not covered, first item).

Cost signals: it rewrites `relaunch` in five steps. It is blocked by 01 **and** 09, so in practice by 01, 02, 08 and 09 (four Issues before it). A new optional persisted field (`guessed`), a Debug list change, and drop and send paths that clear the flag. Two existing relaunch tests and the `RandomSequenceTests` reboot check change (approved). Parks at login are new: a wrong guess hides a window off screen. **Timing risk the owner accepted**: with launch at login, koko usually starts before apps restore their windows. Then the relaunch assignment sees few windows, and the late windows are filled only by Issue 02's exact-title or document rule, so the scored frame and creation-order step never sees them (Issue 03 Notes, owner Q6: "release gate item 2 can fail"). Same-boot cases (an app restarted while koko was stopped, logout and login) still forget everything (owner Q2 (b)).

Why this class: "a reboot scrambles my workspaces" is the second half of the MVP's problem statement, and it comes back with every macOS update. Real value, but weekly rather than daily. The full plan pays a lot (08 + 09 + guessed flag) for frame and creation-order guesses. Q6 suggests those guesses rarely run in the everyday login sequence, because windows arrive after koko's relaunch. The cheap version gets most of the value.

Simpler alternative: after a reboot, turn every record whose live binding is dead into a missing member (Issue 01's mutator, under show and reopen), before `relaunch` calls `observe`. Issue 02's exact-title fill then pairs the windows that are already open in that same observation, and the ones apps restore later as they appear. No 08 and no 09, no guessed flag, no new persisted field, and it handles the login-before-apps timing the same way. Untitled or retitled windows join the active workspace (as today), which is a visible, fixable glitch. Dependency becomes 01 + 02 instead of 01 + 09.

Depends on: 01 and 09 as planned; 01 and 02 under the simpler alternative.

Reviewer note: class kept, and the simpler alternative holds up against the code. After a reboot no binding is live, so every window in relaunch's `observe` is a newcomer, and 02's matcher sees them all. One limit applies to the plan as well: relaunch drops `observe`'s effects ([`WorkspaceState+Relaunch.swift:50`](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift#L47-L53)). A filled member of the active workspace is not moved into its zone (the glitch the owner accepted in 02 Q4), while `assertDesk` parks fills of other workspaces. Apps usually reopen windows at their old frame anyway. "Today" also leaves out one detail: a window centred on no display is rescued after a reboot ([persistence-and-recovery.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/persistence-and-recovery.md#after-the-mac-restarts), "After the Mac restarts").

---

## Spec items with no Issue

All 12 user stories in `spec.md` map to at least one Issue: 1-2 → 01; 3-5 → 04, 10, 11, 12; 6 → 02; 7-9 → 05, 13, 14; 10-11 → 03, 08, 09; 12 → 10, 11. The Implementation Decisions map too: fingerprint growth and its debounce → 08; claims and the activation rule → 10; launcher and timers → 11; display-move missing members → 06 and 15; bar snapshot → 07. The release gate is a hand checklist, not a requirement. The gaps below are parts of a story, or risks the spec and Issues explicitly leave without an Issue.

### mvp-02-apps-come-back / spec story 10 (part): an app restarted while koko was stopped, and logout then login

Class: `corner case`

What the user gets: after a logout and login (or after quitting koko, restarting an app, and starting koko again), windows go back to their workspaces as they would after a reboot.

Today (as-built): logout and login is "like a restart for window membership". Every record is dropped and every window joins the active workspace, because the boot session is the same while the processes are new ([persistence-and-recovery.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/persistence-and-recovery.md#logging-back-in-is-like-a-restart-for-window-membership), "Logging back in is like a restart for window membership", `untested`). After Issue 03 this stays the same: in the same boot, dead records are forgotten (owner Q2 (b)). The spec's story says "after an app restarts or the Mac reboots", and no Issue covers the same-boot restart with koko stopped.

Cost signals: almost none once 03 (or its simpler alternative) exists. The change is to apply the "dead record becomes a missing member" step in the same boot too, instead of gating it on the boot session. The [relaunch test for process start drift](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/Tests/KokoCoreTests/RelaunchTests.swift#L70-L92) would change.

Why this class: koko runs all the time, so an app restarting while koko is stopped is rare. Logout and login is uncommon on a personal Mac. It is worth knowing because it is nearly free once 03 lands, and because the owner may not know that logout behaves like today's reboot.

Simpler alternative: drop the boot-session gate for records whose live binding is dead (same-boot and other-boot follow one rule).

Depends on: 03 (or its simpler alternative).

<a id="quit-probe"></a>

### mvp-02-apps-come-back / Issue 01 known risk: the ⌘Q probe and the ~2 s quit grace

Class: probe `discuss` (cheap, gates the value of 01); quit grace `corner case` until the probe shows it is needed

What the user gets: confidence that a real ⌘Q makes a missing app rather than a forgotten one. Without that, story 1 silently fails for some apps.

Today (as-built): moot, since every quit and every close forgets ([windows-come-and-go.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/windows-come-and-go.md#when-koko-notices-a-new-or-closed-window), "When koko notices a new or closed window" and "An app that quits"). The plan says the probe "is not part of any Issue" and the grace "is built only if a probe on the Mac shows" the race (Issue 01 Comments, 2026-11-19).

Cost signals: the probe is a hand check with a log line, about an hour. The grace would add a timer and a "pending close" state in the Engine or the core (states plus a timer).

Why this class: the whole MVP rests on telling "app quit" from "last window closed while the app runs". If the order of reads makes a real ⌘Q look like a close, 01 and 02 do nothing for those apps. A cheap check before building is proportionate. The timer is not, unless the check fails.

Simpler alternative: if the probe shows the race, re-read the running-apps list after the CoreGraphics read (or read them in the other order) instead of adding a grace timer.

Depends on: none. Should run before 01.

Reviewer note: class kept. The claim is right, but the simpler alternative above does not fix it. Checked in the code. [`LiveWindowSystem.observe`](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift#L21-L27) reads `NSWorkspace.shared.runningApplications` before it awaits the CoreGraphics window list. `decide` counts a window as gone when either read says so ([`WorkspaceState+Observed.swift:91-96`](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/Sources/KokoCore/Workspace/WorkspaceState+Observed.swift#L90-L96)), and that is the spot where Issue 01 would tell a close from a quit. The read order is the smaller gap: a scan still in flight when the terminate notification arrives is cancelled, and the new scan replaces it ([`Engine+Observing.swift:17-35`](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/Sources/KokoPlatform/Engine/Engine+Observing.swift#L17-L35)). The larger gap is a scan that has already landed. An app that closes its windows during quit sends AX "destroyed" (and the 2 s id check sees the ids leave), each of which asks for a scan. That scan can finish while the process is still alive, or while `runningApplications` still lists it. `runningApplications` changes only when the main run loop runs (Apple's NSWorkspace docs, from memory, not re-checked), so it can trail CoreGraphics no matter which is read first. Issue 01's own Known risk names this AX route. Swapping the reads does not close it. The cheap fixes that would: delay the forget of "gone while its app runs" until the next scan (a pending close, cleared when that scan still shows the pid alive), or check the process directly. Either one is the quit grace in a smaller form, so the probe still decides. How many apps close their windows before exiting was not checked. That is what the probe is for.

### mvp-02-apps-come-back / Issue 03 owner Q6: windows that apps restore after koko launched at login

Class: `discuss` (fold it into the 03 discussion, not a separate unit)

What the user gets: after a reboot with launch at login, windows that apps reopen a few seconds after koko started still go back to their workspaces.

Today (as-built): every window open after a reboot joins the active workspace ([persistence-and-recovery.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/persistence-and-recovery.md#after-the-mac-restarts), "After the Mac restarts"). Windows that open later join the active workspace too ([windows-come-and-go.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/windows-come-and-go.md#a-window-you-open-joins-the-active-workspace-where-it-opened), "A window you open joins the active workspace"). The plan accepts that late untitled windows still join the active workspace and that release gate item 2 can fail ("No new Issue", Issue 03 Notes and Comments 2026-11-20).

Cost signals: under the plan, nothing extra, but 03's scored assignment never sees these windows. Under 03's simpler alternative they are handled by 02's fill with no extra cost.

Why this class: on a Mac with launch at login, this is probably the normal reboot path, not an edge. It decides whether 03 as planned pays off, so it belongs in the same discussion.

Simpler alternative: 03's simpler alternative (unmatched records become missing members, and 02 fills them as windows appear).

Depends on: 01, 02.

---

## Group summary

Counts (units: 3 Issues + 3 spec items = 6):
- `discuss`: 4 (01 core, 02, 03 core, Q6 folded into 03), plus the ⌘Q probe as a cheap pre-check
- `corner case`: 1 whole unit (same-boot restart and logout), plus extra parts: 01 policy picker, 01 display-change frame, 03 guessed flag, quit grace timer
- `too complex`: 0 whole units; extra part: 03's scored frame and creation-order assignment (via 08 and 09)
- `already covered`: 0

Discuss first:
1. **01 core + 02 as one slice**: quit an app, reopen it, and its window goes back to its zone and workspace. The ⌘Q probe comes first, and the slice includes whether exact title or a unique-app match is the right fill rule on the owner's real apps.
2. **03 in its simple form**: after a reboot, unmatched records become missing members and are refilled by 02's rule as apps restore their windows. That puts 08, 09 and the guessed flag in question.
3. **Whether the per-workspace policy picker is needed now**, or only together with reopen.
