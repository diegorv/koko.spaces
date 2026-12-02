# Classification: group e2 (mvp-04-edit-and-share, Issues 03 and 04)

This classification records the November 20, 2026 review against the [as-built MVP 01 spec](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/README.md). “Today,” the workarounds and the dependency estimates refer to that build. The [archived MVP 04 plan](../../../.scratch/archived/mvp-04-edit-and-share/spec.md) and its issues on [shared windows](../../../.scratch/archived/mvp-04-edit-and-share/issues/03-shared-windows.md) and [cycling windows in a zone](../../../.scratch/archived/mvp-04-edit-and-share/issues/04-cycle-windows-in-a-zone.md) describe the proposals. The review also consulted the planning ledger, [UX decisions 3, 7 and 13](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/decisions/ux-decisions.md), [open questions 9, 11 and 14](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/decisions/open-questions.md) and the owner answers cited in the [plan notes](../../../.scratch/archived/mvp-04-edit-and-share/spec.md#further-notes) (roadmap decision 3, E15 and E16).

Spec user stories 7 to 9 and the "⌘Tab prefers the most recently active workspace" Implementation Decision are covered by Issue 03; story 10 by Issue 04. No story in my scope is left without an Issue.

---

### mvp-04-edit-and-share / 03-shared-windows.md: Shared windows

Class: bundled.
- Core part (one window, such as a chat app or music player, shown in several workspaces; added with "Share" in the "+" menu, unshared with ✕): `discuss`, but the discussion should start with the simpler alternative below.
- Extra part A (per-workspace placement, plus a new switch rule that refits a shared window already shown in the source workspace to the target's placement, A4): `too complex` next to the alternative. Needed only if the owner really wants the window in a different spot in each workspace.
- Extra part B (share-on-drop with a modifier, OQ-14): `too complex`. ⌥ fights macOS tiling, and a window of another workspace is parked, so as the rules stand there is nothing to drag (B16). "Share" in "+" covers it.

Reviewer note: part B is less "too complex" than not possible as specified: with no drag source (B16), the only drop is in show all or after a build-mode ⌘Tab, which already moves the window. Dropping it costs nothing.
- Extra part C (⌘Tab to a parked shared window goes to its most recently active workspace, with per-workspace recency stored apart from `lastFocused`, C15): `corner case`. A fixed rule (lowest workspace number, or first holder) gives a visible, recoverable result.
- Extra part D (template apply shares a listed app's window that is open in another workspace, roadmap decision 3): `corner case`. The template plan already specifies an interim behavior (leave the window where it is and report it).
- Extra part E (shared member goes missing, re-match across two holders (E16), shared window dropped on another display (E15), the remaining one-owner paths: `delete`, `cancelNewWorkspace`, `followComebacks`, `sendFrontWindow`, `bringIntoActiveWorkspace`, R6/B15): `corner case`. Each one needs a decision and a test, and none is an everyday path.

Reviewer: Extra part E split. The missing, re-match and other-display rows (E15, E16, `followComebacks`) stay `corner case`. The one-owner paths that exist today (activation, `markFocused`, `delete`, `cancelNewWorkspace`, `sendFrontWindow`, `bringIntoActiveWorkspace`) go from `corner case` → core cost, because they cannot be dropped: once a window has two holders, deleting a workspace, sending, or ⌘Tab each run through code that assumes one owner, and leaving them undecided gives wrong memberships, not a rare glitch. They make the core part itself expensive (see the note below).

Reviewer note: given that, the core part is close to `too complex`: even "Share" in "+" with one placement keeps the invariant change, those six paths, and the generator and checker changes, plus a dependency on MVP 02 #13. Kept `discuss` because the need is everyday and the discussion is really a choice between this and the "always visible" app list. That list is in no Issue (this spec puts "pinned apps" out of scope), so it has to be raised as a new item. A free option to mention too: windows on a second display already stay visible in every workspace ([displays.md, "Windows on another display are left alone"](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/displays.md#windows-on-another-display-are-left-alone)), so a chat window parked there needs nothing built.

What the user gets: a window like Slack, Music or a reference browser stays on screen when switching between the workspaces that hold it, instead of being parked. Each workspace can place it differently.

Today (as-built): every tracked window belongs to exactly one workspace and is parked in every other one ([windows-come-and-go.md, invariants](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/windows-come-and-go.md#the-rules-that-guard-membership)). Workarounds that exist today: an app with one window per workspace works well, because ⌘Tab focuses that app's window in the current workspace and does not switch ([switching-and-show-all.md, "⌘-Tab to an app that also has a window here"](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/switching-and-show-all.md?plain=1#L101-L107)). Windows koko ignores (panels, always-on-top players, menu-bar apps) and windows on a second display stay visible in every workspace ([eligibility-and-first-launch.md, "Ignored windows stay visible in every workspace"](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/eligibility-and-first-launch.md#ignored-windows-stay-visible-in-every-workspace); [displays.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/displays.md#windows-on-another-display-are-left-alone)). There is no way to choose to keep an app visible everywhere ([eligibility-and-first-launch.md, Not covered](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/eligibility-and-first-launch.md#not-covered)). The "+" menu and ✕ are not built ([build-mode-and-templates.md, Not covered](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/build-mode-and-templates.md#not-covered)).

Cost signals: changes the core invariant from "exactly one" to "at least one", plus a new "no workspace holds two members of one window" invariant. The roadmap review lists about nine paths that assume one owner per window, each to decide and test (activation, `markFocused`, `bringIntoActiveWorkspace`, `sendFrontWindow`, `delete`, `cancelNewWorkspace`, `followComebacks`, drop on another display, re-match). The build-mode ⌘Tab move would also need a share variant. A new switch rule is needed for a shared window that is already shown (A4). ⌘Tab recency needs its own storage (C15). It interacts with MVP 02's missing members and re-match (E15, E16) and with MVP 03's second-display members. The random-sequence generator and the invariant checker change too. The roadmap review expects it to split into 2 to 5 Issues. Depends on MVP 02 #13 ("+" and ✕), #01, #09, #03, and MVP 01 #15.

Why this class: the need is real and everyday for one user: chat and music apps go with you across contexts, and the problem statement names them. The full design, though, rewrites the most basic rule of the domain model and touches nearly every reducer path. That is the most expensive item in MVP 04 for a personal tool. Most of that cost comes from per-workspace placement, the drop modifier, recency and the missing/re-match interplay, not from "visible in several workspaces" itself. If it is built, the "+" route alone with a fixed ⌘Tab rule cuts it to the essentials.

Simpler alternative: an "always visible" app list (the pinned apps that OQ-11 deferred and this spec puts out of scope). koko leaves windows of a listed app alone, like ignored windows: never parked, kept at their own frame, visible in every workspace. It is an eligibility rule plus a list in the settings file, and the "exactly one" invariant does not change. What it gives up: a different placement per workspace, and keeping the window out of the workspaces that should not show it. A middle step: sharing to *all* workspaces with one placement, which still needs the invariant change but no refit rule and no recency. Also worth asking: does the owner already get by with one window per workspace (the Chrome case that release gate item 6 checked)?

Depends on: mvp-02-apps-come-back #13 ("+" and ✕), #01 (missing members), #09 (re-match), #03 (re-match at relaunch); mvp-01-one-display #15. The template-apply share (roadmap decision 3, mvp-02-templates-with-apps) depends on this Issue, not the other way round.

---

### mvp-04-edit-and-share / 04-cycle-windows-in-a-zone.md: Cycle the windows that share a zone

Class: `discuss`
What the user gets: one hotkey brings the next window stacked in the front window's zone to the front, so windows hidden under each other in a zone can be reached without ⌘Tab or the mouse.

Today (as-built): any number of windows can be dropped on one zone. They overlap, macOS shows the front one, and koko offers no way to cycle them ([zones-drag-and-snap.md, "You can drop any number of windows on the same zone" and Not covered](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/zones-drag-and-snap.md#several-windows-in-one-zone); [send-and-hotkeys.md, Not covered](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/send-and-hotkeys.md#not-covered)). The bindings table it plugs into exists ([send-and-hotkeys.md, "The bindings table"](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/send-and-hotkeys.md#the-bindings-table)), so its "Also needs" (mvp-01 #13) is already met. Focusing a window already raises it and brings its app forward ([switching-and-show-all.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/switching-and-show-all.md#which-window-gets-focus-after-a-switch)).

Cost signals: one reducer event that reuses the existing focus effect, and one binding. It needs a new key code in `Hotkey.keyCodes`, which then held only 0-9, N, M and ⎋ ([November 20 key codes](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/Sources/KokoPlatform/Hotkeys/Hotkey.swift#L30-L34), C14), and a choice of cycle order. Member order is simple and predictable. Focus history makes "next" flip between the two most recent windows. No new state, no timers, no platform API beyond focus. Edge cases are trivial: the front window has a free placement or is untracked (no-op), or it is the only window in its zone (no-op, already in the acceptance list). Reducer tests are easy.

Why this class: it is cheap and fully inside the pure core plus one binding. It fixes a gap the as-built spec names in two places, on a path the app actively allows (stacking windows in a zone). Its value depends on how often the owner really stacks windows in one zone. That takes one question to settle, but at this cost it is worth discussing for the next MVP. It has no dependency on the editor or on sharing, so it can ship alone.

Simpler alternative: none in koko. macOS's ⌘` cycles windows of the same app only, and ⌘Tab works across apps, so the gap is apps stacked in one zone. Keep the cycle order to member order and do not add a reverse-direction binding.

Depends on: none open (the bindings table is built).

Reviewer note: `discuss` kept, but "everyday" is not shown. It depends on the owner stacking windows of different apps in one zone. Today ⌘Tab reaches each app and ⌘` reaches windows of one app, so the gap is only "I don't know or care which app is behind". The plan gives no evidence of stacking in daily use. One question to the owner settles it, and at this cost a "no" is cheap too.

---

## Group summary

- `discuss`: 2. Issue 04 in full; Issue 03 core part only ("visible in several workspaces" via "+" / ✕, to be weighed against an always-visible app list).
- `too complex`: 2 parts of Issue 03 (A: per-workspace placement with the refit rule; B: share-on-drop modifier).
- `corner case`: 3 parts of Issue 03 (C: ⌘Tab recency per workspace; D: template apply shares; E: missing/re-match/other-display interplay). Reviewer: the other one-owner paths moved out of E into the core part's cost.
- `already covered`: 0.

Discuss first:
1. **Issue 04, cycle windows in a zone**: smallest cost, no dependencies, fixes a named gap. Decide the key and member order.
2. **Issue 03 core, framed as a choice**: full sharing (invariant change, about nine paths, 2 to 5 Issues, depends on MVP 02) or an "always visible" app list (one eligibility rule and a settings list). Ask first whether a per-workspace placement for the chat or music window actually matters to the owner.
