# Classification, group c: `.scratch/archived/cli-control/`

“Today” and the as-built descriptions refer to the November 20, 2026 triage. See the [current CLI spec](../../spec/cli.md) for the commands that shipped.

Units: the seven user stories in the [archived CLI spec](../../../.scratch/archived/cli-control/spec.md), then the requirements in its Implementation Decisions and Prerequisites that no story covers on its own, then the open questions as one batch. The [discovery notes](../../../.scratch/archived/cli-control/discovery.md) map the commands in AeroSpace, yabai and Plonk. The [checker’s corrections](../../../.scratch/archived/cli-control/discovery.md#corrections-from-the-checker) inform the cost estimates below.

Context that applies to every unit:

- Owner decisions: CLI right after MVP 02 and the preset slice (roadmap 9a, 9-order); no launches from the CLI (D2, roadmap 2); no command is serious enough for an `ask` rule (roadmap 11, which supersedes D4); no rule to keep the agent's terminal on screen (D5).
- What exists today: the bar bridge ([bar-bridge.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/bar-bridge.md)) gives a read model subset (`snapshot.json`: workspace id, number, name, apps, active, ready, pid), a push (`deskChanged`), and `koko://switch?number=N` for launchers. Hotkeys cover switch, send front window, new, build mode, show all ([send-and-hotkeys.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/send-and-hotkeys.md#the-bindings-table)). The core already has `switchTo(WorkspaceID)`, `setBuildMode(Bool)` and `delete(WorkspaceID)` for any workspace ([Event.swift](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/Sources/KokoCore/Events/Event.swift)), and every input, drag included (`pointer`), is already an `Event`.
- The real usage question: workspaces are live and persistent, and the preset slice (template with apps) comes first. So "ask an agent to arrange a workspace" is a setup-time task, not something done many times a day. That pulls the agent surface towards the minimum that lets one session do the job, and away from the guards a multi-client or high-frequency API would need.

---

### cli-control / US1: an agent arranges a workspace through commands

Class: `discuss` (bundled: core part `discuss`; the guard and transaction machinery listed in US3, US4, R-watch, R-apply is `corner case` / `too complex`)
What the user gets: asks a Claude Code session "arrange my coding workspace" and the agent reads koko's state and puts windows in zones, instead of the user dragging.
Today (as-built): no agent path. An agent can read `state.json` or `snapshot.json` and open `koko://switch?number=N` ([bar-bridge.md, What a bar can and cannot do](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/bar-bridge.md#what-a-bar-can-and-cannot-do-through-this-bridge)); it cannot place, send or address any window, and gets no reply. Synthetic keys and drags were shown fragile by the release gate (spec Problem Statement).
Cost signals: the whole spec: a socket listener, a bundled client binary, a read model, a request/reply path on the Engine (`perform`), a resolver with error codes, new events for addressing non-front windows (v3), a Claude Code skill and sandbox settings. Depends on MVP 02, the preset slice and the CLI-prerequisites batch.
Why this class: the owner asked for it explicitly and placed it right after MVP 02, and it replaces a fragile workaround. But as written it is a full control API (three phases, revision guard, dry-run, watch stream, all-or-nothing plans, exit-code table) for one user who arranges workspaces occasionally. The discussion should be about the smallest slice that lets one agent session arrange one workspace: `state`, `switch`, `template`/`save`, send a window by key, place a window in a zone, a plain reply.
Simpler alternative: a "v1-lite" that merges the useful parts of v1 to v3: `state` (US2), `switch <id|number|name>`, `template`, `save`, `send <window> <workspace>`, `place <window> <zone>`, each with ok / no-op / error-with-choices; no `watch`, no `--if-rev`, no `--dry-run`, no `apply`. The agent verifies by re-reading `state`.
Depends on: US2, US3 (core part), US7, R-transport, R-prereq (core part), R-v3-send.
Reviewer note: by the classifier's own context note, this is a setup-time task, not an everyday one, and the preset slice that ships first (save a template with apps, apply it) covers the repeatable case. Kept `discuss` because the owner asked for it and placed it explicitly, but the discussion should open with "after living with presets, how often would you still ask an agent to arrange?" If the answer is "rarely", the whole group drops to Tier 3.

### cli-control / US2: one call returns the whole state as JSON with stable ids

Class: `discuss`
What the user gets: the agent sees every workspace, window and zone with ids it can use in the next command, so it plans without guessing.
Today (as-built): `snapshot.json` already gives workspaces with stable `id`, `number`, `name`, distinct `apps`, `active` and `ready`, with JSON null and fixed arrays ([bar-bridge.md, exact contents](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/bar-bridge.md#the-snapshot-file-exact-contents)). It has no windows, window keys, zones, placements, frames, trust, build mode or show all ([bar-bridge.md, "A bar cannot"](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/bar-bridge.md#what-a-bar-can-and-cannot-do-through-this-bridge)). `state.json` has everything but is an internal schema with transient fields.
Cost signals: a pure Codable projection in KokoCore, extending `BarSnapshot` (ADR-0009 says the bar's projection is a subset of this read model). Pure and easy to test. Choices to make: titles opt-in or not, `windows[].workspace` singular vs MVP 04 sharing, a `ready` flag that does not suggest workspaces are gone on an untrusted cold start (discovery, checker correction on reads while untrusted). `--fields` projection with a validated field table is extra.
Why this class: an agent can do nothing without it, and most of the shape already exists and is tested in `BarSnapshot`. Cost is proportionate if it extends that projection. The `--fields` projection is not needed for one user; the whole state is small.
Simpler alternative: extend `BarSnapshot` with windows (key, app, workspace, frame, visibility) and the active configuration's zones; drop `--fields`. Interim even simpler: write the extended projection into `snapshot.json` and let the agent `cat` it before any socket exists.
Depends on: R-prereq (read-model projection).
Reviewer note: the interim "put it in `snapshot.json`" idea has a cost the classifier did not list. Today the file is rewritten, and `deskChanged` posted, only when workspaces, names, active or app sets change; moving a window writes nothing ([bar-bridge.md, "When the snapshot is written"](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/bar-bridge.md#when-the-snapshot-is-written)). Adding frames and visibility to that file would rewrite it and wake the bar on every window move and resize. If the interim is wanted, write the wider model to a second file and leave `snapshot.json` as it is.

### cli-control / US3: each command says whether it changed anything, what, the new revision, or why it was refused with the valid choices

Class: `discuss` (bundled: core part "ok / no-op / refused with a code and the valid choices" `discuss`; extra part "affected ids and revision in every reply" `corner case`)
What the user gets: when the agent does something wrong (unknown workspace, a prompt open), it learns why and what it could have said, and fixes it without the user's help.
Today (as-built): `Engine.send` returns nothing; the reducer returns `[]` alike for success, no-op and refusal (discovery, "What koko lacks"). Refusals that are silent today: an unknown number shows "No workspace N" in the HUD ([send-and-hotkeys.md, sending to a workspace that does not exist](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/send-and-hotkeys.md#sending-to-a-workspace-that-does-not-exist-or-to-the-active-one)); a second new while the prompt is open does nothing ([workspaces.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/workspaces.md#a-second-n-while-the-prompt-is-open-does-nothing)); delete is refused with one workspace left.
Cost signals: `perform(_:) async -> outcome` on the Engine loop; a pure resolver in KokoCore that checks up front what the reducer refuses silently (unknown workspace, refused delete, blank name, prompt open, unknown template, untrusted, drag, unobserved display; the checker found `prompt_pending` and `no_such_display` missing from the first list). "Changed" must be computed by comparing read-model projections, not `WorkspaceState`, whose transient fields change on every focus (checker correction). The revision needs a counter and the affected-ids list needs per-command bookkeeping.
Why this class: a reply with a reason is what makes an agent loop recoverable; without it the agent must diff `state` after every call to guess. The resolver is pure and testable. Affected ids and a revision are only needed for `--if-rev` and `watch`; the agent can re-read the state instead.
Simpler alternative: reply `{ok, changed, error?, choices?}`; "changed" from comparing two read-model projections; no revision, no affected ids.
Depends on: R-prereq (`perform`, read model), US2.

### cli-control / US4: dry-run of any command and a revision guard (`--if-rev`)

Class: `corner case`
What the user gets: the agent can check a plan before windows move, and will not act on a state that changed under it.
Today (as-built): nothing like it. There is no revision anywhere; the bar bridge's compare-before-post (`lastSnapshot`) is the closest thing ([bar-bridge.md, when the snapshot is written](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/bar-bridge.md#when-the-snapshot-is-written)).
Cost signals: dry-run = `handle()` on a copy of the state (cheap once the resolver exists, but every command must be pure up to effects). `--if-rev` needs a revision counter on the Engine, defined over the read model and bumped consistently, plus a "revision conflict" code and exit code 5. Both on every mutation, so every command's tests double.
Why this class: the race `--if-rev` guards needs the user to change the desk while the agent is mid-plan, on a desk with one user; the result is a visible, recoverable misplacement. The owner said none of these commands is serious (roadmap 11), and every action is reversible by another command or a drag, so a dry-run buys little over acting and re-reading. Both are API hygiene for a multi-client tool.
Simpler alternative: none needed: act, re-read `state`, correct. If a guard is wanted later, a dry-run is the cheaper of the two.
Depends on: US3, R-prereq (revision counter).

### cli-control / US5: delete from the CLI needs `--yes`; no Claude Code `ask` rule

Class: `corner case` (trivial; fold into the delete command if delete is in the slice)
What the user gets: an agent cannot delete a workspace by a slip of the argument list; nothing asks the user for permission.
Today (as-built): the menu's Delete workspace… asks for confirmation and acts on the active workspace only; it is unavailable with one workspace left ([workspaces.md, delete](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/workspaces.md#delete-workspace-deletes-the-active-workspace-after-a-confirmation)). The core can delete a non-active workspace but no UI sends it (divergence noted in that file).
Cost signals: one flag and one usage error. The "no ask rule" half is a decision, not work.
Why this class: deleting workspaces from an agent session is not an everyday need, and a delete is recoverable (windows move to another workspace; zones are lost, which is the same as the menu delete today). The flag costs nothing, so it should not be a discussion item; it rides with delete if delete is built at all.
Simpler alternative: leave delete out of the CLI entirely; the menu does it.
Depends on: R-v2 (delete).

### cli-control / US6: scripts and launchers call `koko switch 2` and other commands with text output and stable exit codes

Class: split: switch by number from a launcher `already covered`; other verbs and the exit-code table `corner case`
What the user gets: Raycast or Shortcuts run koko commands and can tell success from failure.
Today (as-built): `koko://switch?number=N` already does ⌃⌥⌘N from any launcher, without bringing koko forward, while trusted ([bar-bridge.md, the switch URL](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/bar-bridge.md#the-switch-url)). Hotkeys cover new, send, build mode and show all from anywhere ([send-and-hotkeys.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/send-and-hotkeys.md#the-bindings-table)). A launcher gets no reply from the URL.
Cost signals: a text renderer per reply, a fixed exit-code table (0, 2, 3, 4, 5, 69), argument parsing in a Foundation-only wire module so `--help` works without the app. Small once the transport exists; it is mostly surface to test.
Why this class: the launcher need the owner actually has (switching from the bar, and so from Raycast) is met by the URL. Other launcher verbs duplicate global hotkeys. Text output comes for free with a CLI; a six-value exit-code table matters only to scripts that branch on failure kinds, which a personal setup rarely has.
Simpler alternative: exit 0 on ok or no-op, 1 on any error with the message on stderr; `--json` for the agent. For launchers, keep the URL.
Depends on: R-transport.

### cli-control / US7: put a named window in a zone of a workspace, not only the front one

Class: `discuss`
What the user gets: the agent can say "Safari window X goes to the left zone of workspace 2" without the window being focused or the user dragging it. This is the arranging itself.
Today (as-built): only a drag snaps a window into a zone ([zones-drag-and-snap.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/zones-drag-and-snap.md)); only the front window can be sent, only to workspaces 1 to 9 ([send-and-hotkeys.md, sending the front window](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/send-and-hotkeys.md#sending-the-front-window)). No input addresses a window by key or a zone by id.
Cost signals: a new event (reuse of mvp-02-apps-come-back #05's place event, per the spec); window addressing by window key (stable within a run); zone ids that change after a template change (the skill must re-read). Open question OQ-12 ("only drops change a placement") needs an answer: is a `place` command a user intent like a drop? Placing into a non-active workspace means writing a placement without moving the window now.
Why this class: without it the agent can only switch and apply templates, which the hotkeys and build mode already do; this is the one capability the CLI adds that the user cannot get today without dragging. If mvp-02 #05 lands a place event, the CLI part is a resolver case plus addressing.
Simpler alternative: limit v-lite to the active workspace (place a window by key in a zone of the active workspace), which avoids writing placements for parked workspaces.
Depends on: mvp-02-apps-come-back #05 (place event), OQ-12 answer, US2 (window keys and zone ids), R-v3-send (to move the window into the workspace first).

---

### cli-control / R-transport: per-user Unix socket, bundled `koko` client, protocol version, ADR

Class: `discuss` (as the infrastructure of US1; the hardening details are cheap and not discussion items)
What the user gets: nothing visible; a `koko` command on `PATH` that works when koko runs and says "koko is not running" otherwise.
Today (as-built): no listener and no client; the only external inputs are hotkeys, the menu, drags and the switch URL.
Cost signals: an NWListener on a Unix socket in Application Support (0700 dir, 0600 socket, peer uid check, `sun_path` length check), newline-delimited JSON, protocol version and app build in every message; a second SwiftPM executable in `Contents/MacOS` and an install-script link; an ADR. AeroSpace's socket code can be ported under ADR-0008 (checker confirmed both MIT and the code paths). The listener must answer reads while untrusted and refuse mutations.
Why this class: any agent path with replies needs a transport, and a Unix socket owned by the app is the plain choice (no TCP port, no token file). The spec already avoids the bad options. Protocol version and build in replies are a few lines and save a "restart koko" confusion after every rebuild.
Simpler alternative: none for request/reply. (A file-drop or URL path has no reply, which the spec rightly rules out for agents.)
Depends on: nothing new; uses R-prereq for `perform`.

### cli-control / R-prereq: the CLI-prerequisites batch (one way in, `perform`, read-model projection, revision counter and observer, switch source)

Class: split: "one way in for every input" `already covered`; `perform` and the read-model projection `discuss`; revision counter and observer hook `corner case`; "a switch knows where it came from" see R-nolaunch (`corner case`)
What the user gets: nothing directly; the CLI's contracts.
Today (as-built): every input, drag included, is already an `Event` (`Event.swift` has `pointer`, `switchTo`, `switchToNumber`, `sendFrontWindow`, `setBuildMode`, `chooseTemplate`, `rename`, `delete`, `showAll`; hotkeys, menu, URL all send events, [bar-bridge.md, the switch URL](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/bar-bridge.md#the-switch-url)). `Engine.send` is fire-and-forget. The bar's compare-before-post already detects "the desk changed" ([bar-bridge.md, when the snapshot is written](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/bar-bridge.md#when-the-snapshot-is-written)).
Cost signals: `perform` on the same serial loop, answered after the state write (after audit A, D3 met per roadmap 10). The read model: see US2. The revision counter and observer hook are a new Engine concept that only `--if-rev` and `watch` use. A separate batch before the CLI's own Issues (E14).
Why this class: `perform` and the read model are the two things US2 and US3 cannot do without. "One way in" is already true and needs at most a check, not a batch item. The revision counter exists for US4 and R-watch, both of which this triage puts out of the first slice.
Simpler alternative: fold `perform` and the read model into the CLI's first Issues instead of a separate batch; drop the revision counter until a guard or stream is wanted.
Depends on: audit A (met).

### cli-control / R-watch: v1 `watch [--since REV]`, a JSON-lines stream of `{rev, what}`

Class: `too complex`
What the user gets: a long-lived process that prints each change.
Today (as-built): `deskChanged` is posted after each desk change and the bar already repaints on it ([bar-bridge.md, the change notification](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/bar-bridge.md#the-change-notification)); ADR-0009 notes the bar cannot use a long-lived stream anyway.
Cost signals: long-lived socket connections, a revision counter, a `--since` backlog (history kept in the app, or a "too old" error), `what` categories derived from projection diffs, connection cleanup on client death.
Why this class: no consumer named in the spec needs it: an agent session polls `state` between steps, and the bar uses the notification. The value is speculative, and it is the costliest read-side piece.
Simpler alternative: `deskChanged` (exists) plus `koko state`; extend the notification's trigger to the wider read model if a client ever needs window-level changes.
Depends on: R-prereq (revision counter).
Reviewer note: the "Why" says the value is speculative (no named consumer), which fits `corner case` (drop or postpone) better than `too complex` (real value, cost out of proportion). Kept `too complex` since both lead to the same outcome: not in the first slice.

### cli-control / R-v2: existing-event commands (`switch`, `new`, `rename`, `delete --yes`, `build on|off`, `template`, `save`, `show-all`, `send-front`)

Class: bundled: `switch <selector>`, `template` (with apps, D1) and `save` `discuss`; `new --name` without the prompt `discuss` (small, see below); `rename`, `delete`, `build on|off`, `show-all`, `send-front` `corner case`
What the user gets: the agent can switch to a workspace by id, number or name, apply a template (with its apps, by the preset slice's rules) and save the active workspace as a template; create a named workspace.
Today (as-built): all these exist as hotkeys or menu items for the user ([send-and-hotkeys.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/send-and-hotkeys.md#the-bindings-table), [workspaces.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/workspaces.md), [build-mode-and-templates.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/build-mode-and-templates.md)); saved user templates do not exist yet (they come with the preset slice). The core events exist, including `switchTo(WorkspaceID)` and `setBuildMode(Bool)`; `chooseTemplate` targets the active workspace only.
Cost signals: one resolver case and error codes per verb; a selector grammar (reserved words, all-digit names: open question). `new` today always opens the name prompt and build mode; a CLI that waits on a UI prompt would hang, so `new --name` must create directly (this is listed under v3 "create a workspace without the prompt", but v2 `new` is unusable without it). `template` and `save` depend on the preset slice.
Why this class: switch, template and save are what an agent needs to set a workspace up; they also follow directly from roadmap 9-order ("the CLI is born with save and preset apply"). The others duplicate one-key actions the user already has; `send-front` is unreliable for an agent whose own terminal is the front window, and `build on|off` is a visual mode for a human.
Simpler alternative: ship switch, template, save, `new --name` (no prompt); leave the rest to hotkeys and the menu.
Depends on: preset slice (`template` with apps, `save`), R-transport, US3.

### cli-control / R-v3-send: send a window by key to a workspace

Class: `discuss`
What the user gets: the agent moves a background window into the workspace it is arranging.
Today (as-built): only the front window, only to workspaces 1 to 9, by hotkey ([send-and-hotkeys.md, not covered](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/send-and-hotkeys.md#not-covered)).
Cost signals: a new event (`send(window, to: WorkspaceID)`), a generalisation of `sendFrontWindow` minus the front-window lookup; park or show depending on the target. Low.
Why this class: arranging a workspace usually means gathering windows from elsewhere; with only send-front the agent would have to focus each window first, which is the fragile path the spec wants to leave. The existing send logic does most of the work.
Simpler alternative: none; it is already the simple form.
Depends on: US2 (window keys).

### cli-control / R-v3-extras: swap two placements, focus a window, template for a non-active workspace

Class: `corner case`
What the user gets: a few convenience commands for an agent.
Today (as-built): none of the three exists; `chooseTemplate` is hard-wired to the active workspace ([build-mode-and-templates.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/build-mode-and-templates.md)).
Cost signals: swap = two places done atomically; focus = an AX raise, the kind of macOS action the release gate showed fragile; template for a non-active workspace = new event plus minting zone ids for a parked workspace.
Why this class: each has a two-step equivalent the agent can already do (two `place` calls; switch then `template`). Focus is not needed to arrange.
Simpler alternative: compose from `switch`, `template`, `place`.
Depends on: US7, R-v2.

### cli-control / R-apply: `apply plan.json` as one all-or-nothing transaction

Class: `too complex`
What the user gets: a whole arrangement applied at once or not at all.
Today (as-built): nothing similar.
Cost signals: a plan schema, validation of every step against the state the previous steps would produce (a fold of `handle()` over a copy), atomic commit of the state, then effects for many windows at once; failure codes per step; open question on items that name an app with no open window under D2.
Why this class: "all or nothing" protects against a half-arranged workspace, which is visible and fixed by running the rest of the steps or a drag. For one user, a sequence of commands with re-reads gives the same end state. The preset slice (template with apps) already gives one-shot application of a saved arrangement, which is the repeatable case.
Simpler alternative: sequential commands; for repeatable arrangements, `save` a template and `template` it.
Depends on: US7, R-v3-send, R-v2.

### cli-control / R-nolaunch: no command launches an app, including a `switch` or template apply into a reopen workspace (D2, roadmap 2)

Class: `corner case` (owner decision stands; the open point is its cost)
What the user gets: an agent never starts apps; a CLI `switch` into a reopen workspace leaves missing apps missing, where the hotkey switch would relaunch them.
Today (as-built): the closed-app policy is stored but never read; an app that quits is forgotten ([windows-come-and-go.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/windows-come-and-go.md)). Reopen arrives with MVP 02.
Cost signals: "a switch knows where it came from" (an origin on the switch and template events, threaded into the reopen effect), a second behaviour for the same switch, tests for both paths. Small but permanent.
Why this class: the case needs a CLI switch, into a workspace whose policy is reopen, while one of its apps is closed. The owner's concern behind D2 is an agent launching apps by name; a switch into the user's own reopen workspace relaunches only what the user already chose to have relaunched.
Simpler alternative: no CLI verb that launches by name (D2 holds), but a CLI `switch` does what the hotkey does, reopen included. No origin field. Worth putting to the owner once as a cost question, since roadmap 2 was answered without this cost in view.
Depends on: MVP 02 reopen policy; preset slice.
Reviewer note: "answered without this cost in view" is not supported. The owner's answer to roadmap 2 reads "Does not launch (D2 strict; differs from the hotkey switch by design)", and that survey offered trade-offs per option, so the owner chose the divergence knowingly. Class kept. If it is raised again, frame it as a cost reminder (an origin field threaded into the reopen effect, two tested paths), not as a decision made blind.

### cli-control / R-verify: verify gap (`--wait`, a stuck-window field, or the stated limit)

Class: `corner case`
What the user gets: an agent that knows when a window failed to move.
Today (as-built): failed moves are logged, never retried or shown ([parking-and-rescue.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/parking-and-rescue.md)); a reply would come after the state write, before the windows land.
Cost signals: `--wait` = wait for effects, but `waitForEffects` waits for every effect in the system, not one request's, and can be held up by other apps (checker correction); a stuck-window field needs per-window move results fed back into the state.
Why this class: a failed move is rare and visible on screen, and the user is watching the agent work. The same gap exists for hotkeys today and the owner lives with it.
Simpler alternative: the stated limit in the skill (already in the spec). If mvp-01-hardening #03 ever surfaces stuck windows, expose that field then.
Depends on: mvp-01-hardening #03.

### cli-control / R-skill: a Claude Code skill with the loop and its settings

Class: `discuss` (part of US1; cheap)
What the user gets: a Claude Code session that knows how to use `koko` without being taught each time.
Today (as-built): none.
Cost signals: a markdown skill plus two settings (`koko *` allowed, the socket path in `sandbox.network.allowUnixSockets`; the key is confirmed in Claude Code's settings reference per the checker, defaults not read). The loop shrinks with the slice (no dry-run or `--if-rev` steps).
Why this class: it is the cheapest part and the one that turns the CLI into the agent experience US1 asks for.
Simpler alternative: none.
Depends on: US1 slice.

### cli-control / R-retire-snapshot: once `koko state` serves the bar, remove `snapshot.json` and its writer

Class: `corner case`
What the user gets: nothing visible; one fewer file.
Today (as-built): `snapshot.json` plus `deskChanged` work and were hand-checked with the owner's sketchybar ([bar-bridge.md](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/bar-bridge.md)).
Cost signals: the bar would spawn `koko state` per event instead of reading a file; the contract is shared with the dotfiles' sketchybar spec (ADR-0009), so both change.
Why this class: removing a working, tested export to save a small writer is churn; reading a file is also faster than a socket round trip per bar event.
Simpler alternative: keep `snapshot.json`; let it be a projection of the read model so the two cannot drift.
Depends on: US2.

### cli-control / R-mcp: an MCP server later, as a thin client of the socket

Class: `corner case` (the spec already defers it)
What the user gets: the same commands from a client other than Claude Code.
Today (as-built): none.
Cost signals: a separate process and package (Plonk's is Node).
Why this class: the spec itself says "when a client other than Claude Code matters"; Claude Code runs shell commands, so the CLI already serves it.
Simpler alternative: none needed.
Depends on: US1.

### cli-control / Open questions (batch)

Class: per question, below
- OQ-12, is `koko place` a user intent like a drop: `discuss`, but only as part of US7 (it decides US7's semantics).
- Does CLI `new` keep the prompt and build mode: settled by R-v2: it must create directly (a CLI cannot answer a UI prompt). Not a discussion item.
- Titles in the read model: `discuss` briefly as part of US2 (privacy of what goes into the model's context); one-line decision.
- Commands during a drag or desk re-assert, refused or queued: `corner case`; refuse with `busy`, which the resolver already plans.
- Selector grammar, all-digit names and reserved words: `corner case`; resolve by id first, then number, then exact name, ambiguous → error with choices.
- HUD on CLI switches: `corner case`; do what the hotkey does.
- Exclusive-agent mode (Plonk): `too complex`; one user, one agent.
- `--wait` vs stuck-window field vs limit: see R-verify (`corner case`).
- `apply` item naming an app with no open window: moot if R-apply is dropped.
- `windows[].workspace` singular vs MVP 04 sharing: `corner case`; drop the field (members give it) or decide at MVP 04.

---

## Group summary

Counts (top-level units, splits counted by their main class; 20 units incl. the open-questions batch):

- `discuss`: 9 (US1 core, US2, US3 core, US7, R-transport, R-prereq core, R-v2 core, R-v3-send, R-skill; US1, US3, R-prereq and R-v2 are bundled)
- `corner case`: 8 (US4, US5, US6 extras, R-v3-extras, R-nolaunch, R-verify, R-retire-snapshot, R-mcp)
- `too complex`: 2 (R-watch, R-apply)
- `already covered`: no whole unit; two parts (US6 switch from a launcher via `koko://switch`; R-prereq "one way in for every input")
- Open questions: mostly `corner case`; OQ-12 and titles fold into US7 and US2.

Discuss first:

1. **US7 + R-v3-send (address and place windows by key)**: the only capability the CLI adds that the user cannot get without dragging; without it an agent can only switch and apply templates. Hinges on OQ-12 and mvp-02 #05's place event.
2. **US2 (read model extending `BarSnapshot`)**: the cheapest, most testable piece, partly built; could even ship early as a richer `snapshot.json`.
3. **The slice itself (US1)**: whether the first CLI is the v1-lite above (state, switch, template, save, send, place, plain replies, a skill) rather than v1 → v3 with revision, dry-run, watch and apply. Also put the R-nolaunch cost to the owner once.
