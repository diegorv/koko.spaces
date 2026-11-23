# A koko-only fork of aeroespace-space

**Status:** resolved: option C (owner, 2026-11-23). No fork. aeroespace-space is archived as a requirements record, and every use case is built in koko.

## Decision, 2026-11-23

The owner chose option C after a hand test of koko on their Mac (`hand-test.md`):

- The owner's real `~/.config/aeroespace-spaces/presets.toml` holds one preset: workspace 2, `h_tiles`, GitHub Desktop 51.6% and Herdr 48.4%. It uses no modes, `title`/`which`, never-move, `pull`, `others`, nesting or gaps (answers question 13). koko's settings.json already holds that preset as workspace 2's Variant 1.
- The owner already uses koko daily, and AeroSpace was not running (answers questions 1 and 4).
- The hand test found three koko gaps and no reason for a fork. They are daily-workflow-gaps Issues 17 (an app that refuses its zone size), 18 (a seated app that opens elsewhere) and 19 (a variant without seats).
- No visual editor is planned. If one is missed later, the path is the archived Swift zone editor (`.scratch/archive/mvp-04-edit-and-share/issues/01-zone-layout-editor.md`), not a fork.

The questions at the end of this spec assumed the fork kept running. With option C they need no answer.

Correction (owner, later on 2026-11-23). Two of the bullets above are wrong. Option C itself stands.
- Line 9: presets.toml holds one preset only because the owner is not yet using koko for real. It is not evidence of which features the owner needs.
- Line 10: the owner does not use koko daily yet.
- Line 12: the owner wants a visual zone editor. It is planned in `.scratch/zone-layout-editor/`, with its decisions in ADR-0012, as native Swift in koko, not a fork.

The owner plans to fork aeroespace-space (github.com/diegorv/aeroespace-space) so that the fork works only with koko.spaces and drops AeroSpace support. This spec records what koko lacks to cover aeroespace-space's use cases, what happens to the app's UI (the Tauri + Svelte editor "AeroSpace Presets") and to its integration interface (how it talks to the window manager), and how koko and the fork could be shaped. It starts from `.scratch/daily-workflow-gaps/` and completes it.

The analysis ran on 2026-11-22 against aeroespace-space at `333d47a` and koko main. 30 Sonnet agents surveyed 10 areas of each repo and mapped 10 use-case groups. 12 Opus agents synthesized the gaps, the UI and three architecture options, and 3 Opus agents that had designed none of them evaluated the result: an architecture judge, an adversarial gap verifier and a completeness critic. The raw results, with path:line evidence for every claim, are in `work/` (`gaps.json`, `verifier.json`, `judge.json`, `critic.json`, `ui.json`, `arch.json`, `mappings.json`, `survey_open_questions.json`). Every agent was read-only: nothing was built, run or tested.

## Sizes

| Part | Size |
|---|---|
| aeroespace-space engine, CLI and daemon (`src/*.ts`) | about 4.1k lines, most of it AeroSpace-shaped: tree eval, resize passes, config check, screens helper |
| aeroespace-space editor (`app/src`, TS and Svelte, no tests) | about 8.4k lines, built on the tree model (`PresetNode`, `Group`, `Orientation`) |
| aeroespace-space app backend (`app/src-tauri/src/*.rs`) | about 1.2k lines |
| koko (`Sources` / `Tests`) | about 11.2k / 24.4k lines of Swift |

## What the six daily-workflow-gaps Issues already cover

All six Issues are `ready-for-agent` with test-first criteria and the owner's answers (spec.md's opening paragraph still says `needs-triage`). The verifier refuted or downgraded 35 of the 75 gaps the synthesis found, almost always because one of these Issues already settles them:

| aeroespace-space use case | Where koko covers it | Notes |
|---|---|---|
| Named variants of a workspace, switched back and forth | 01 | The first variant is the default, and a relaunch starts on it (answer 6). Variants are made in build mode and kept live, with no Save (answers 5 and 7). |
| App X goes in zone Y (slots, `app`) | 04 (seats) | A seat is per app (bundle id). It is recorded by a drop or by ⌃⌥⌘F1–F9 and lives in the variant (answer 1). |
| Several windows of one app, `which` and `title` | 04, as a default it takes | Every window of a seated app goes to its seat. Gather takes the lowest window key. There is no title matching. |
| Gather from other workspaces | 04 | Only from hidden workspaces, and only on a variant change. |
| Re-apply as windows open, keep hand moves | 04 | `seatNewcomer` acts only on the window that joined. A second apply changes nothing. |
| New window goes to its workspace (`on-window-detected`) | 03 | A rule picks the workspace, then 04 seats the window. |
| Accordion group, `accordion-padding` | 05 | A flat accordion zone. Stack order is ascending window key. |
| Workspace kept on a monitor (force assignment) | 03 (preferred display) | Used only when a ruled window opens. |
| Move the workspace to the other monitor | 02 | ⌃⌥⌘←/→ swap. |
| Keyboard placement | 06 | No equivalent in aeroespace-space. |
| Capture the current layout, Read Sizes from Screen | 01 (by construction) | A variant always holds the live state, and a divider drag is saved when it happens. |
| Per-monitor presets | per display configuration (MVP 03 answer 6) | The owner rejected a separate layout per showing display. Reopening that is a decision, not a gap. |

## What none of the six Issues covers

The verifier confirmed these. Each needs an owner decision before it becomes an Issue, and several matter only if the fork keeps running.

The model:
- Arbitrary zone shapes: top/bottom splits, a column inside a column, custom percentages (g-model-05, g-model-09, g-delta-12). koko offers only templates plus divider drags. A tiles group inside an accordion cannot be represented in koko's flat `ZoneLayout` under any option.
- A slot whose app has no window drops out, and its siblings take the room (g-model-06, g-delta-05). In koko the zone stays empty.
- The "stack" variant, `slots = []` with `v_accordion`, which arranges every window of the workspace in one stack (g-model-07).
- Modes: one action sets the variants of several workspaces at once (g-model-11, g-variants-monitors-07, g-delta-13). No koko plan has them.
- `others` on a variant switch: keep, minimize or send away the windows the new variant does not use (g-variants-monitors-13). Issue 04 always keeps them.

Upkeep:
- Pause automatic placement on one workspace (g-apply-auto-07, g-surface-08). Once 04 seats automatically, a pause has to live in koko, because a file the fork writes would not reach koko's engine.
- Never-move apps and `pull = false` (g-apply-auto-08, g-delta-14).
- Keep proportions after plug, unplug, lid or Dock changes (g-apply-auto-10).
- Tell the user when a seat or apply fails, for example an app that refuses its zone size (g-delta-15). Today koko only logs failed moves.
- Inner and outer gaps (g-delta-16). `ZoneGeometry.frame` already takes a gap parameter that every caller passes as 0, so this is settings and wiring work.

Outside control, needed only if the fork keeps running:
- A command channel into a running koko: switch a variant, apply, place, send, pause, save variants (g-surface-01, g-surface-03, g-surface-10, g-delta-09). Today the only inbound command is `koko://switch?number=N`. The archived `.scratch/archive/cli-control/` already designs a per-user Unix socket. future-candidates.md trimmed that design, and mvp-02-scope.md:52 put "a CLI that changes anything" out of scope.
- A live read model: window keys, focus, trust, build mode and show-all flags, variants and the active variant, display names (g-surface-02, g-delta-10). `koko state` reads state.json, can lag by up to 3 s, and has none of these (docs/spec/koko-state.md, "Not covered").
- Change events beyond `deskChanged`, so the editor refreshes (g-surface-05).
- An edit from outside reaches koko without a relaunch (g-surface-06). settings.json is read once at launch (`Sources/KokoPlatform/Settings/LiveSettingsFile.swift:5-9`). On save koko re-reads the file and replaces the fields it touched, and keys it does not know are dropped (`:77-91`). A file that does not decode is moved to `.bad` and replaced with defaults.
- A version and liveness check in place of `aerospace --version` (g-surface-11, g-health-capture-07, g-health-capture-08).
- Preview at the real display size and accordion padding (g-surface-12).

Checks:
- A routing check, warning when an app a variant seats has an app rule to another workspace (g-health-capture-04).
- One-click Fix from a Health finding (g-health-capture-09).
- Capture of the focused workspace from outside (g-health-capture-02).

The completeness critic added use cases nobody had mapped:
- koko would manage the fork's own editor window. AeroSpace floats it with an `on-window-detected` rule, but koko manages every regular app's standard window and has no override.
- Keys the fork owns cannot live in koko's settings.json, because koko drops unknown keys on its next save.
- Editing a display configuration that is not connected now, such as the laptop-alone layout while docked. Neither `koko state` nor settings.json carries it.
- Copying a preset from another workspace, apps included. koko's "New variant…" copies only the same workspace's active variant.
- Unnumbered workspaces: settings.json variants accept keys 1 to 9 only.
- Drift reporting, planned in aeroespace-space's `window-events`, has no meaning in koko, where a drag rewrites the variant.
- A test strategy for the fork without AeroSpace: a fake koko, a live koko, or recorded `koko state` fixtures.
- The dotfiles symlink. aeroespace-space keeps the link a link. koko writes settings.json with `Data.write(options: .atomic)`, which may replace a symlink with a file. Not checked.
- The fate of aeroespace-space's open Issues (window-events 01–20, app-visual 01–03, e2e 19/20, presets 22/23/37/39/41, variants 18/19).

## What a koko-only fork drops

Everything that exists only because AeroSpace is a separate process with a limited CLI: the tree eval and the three-pass resizes, `layout check`, the screens helper, gaps and `accordion-padding` read from aerospace.toml, `presets check` against aerospace.toml (persistent workspaces, `on-window-detected`, force assignment, `reload-config --dry-run`), the Monitor dialog (now Issues 02 and 03), Read Sizes from Screen, the osascript `pick` dialog bound through `exec-and-forget`, the launchd daemon with its status and Copy Command, the AeroSpace version guard, and the 3 s screen polling. The analysis found no evidence that the owner uses `title`/`which`, never-move, `pull`, `others` or modes daily. Nobody could read the owner's real presets.toml.

## The UI

The three UI agents and the critic agree on one point: decide who owns writes before any UI work. Issues 01, 04 and 05 put variants, seats and accordion marks in koko, edited live in build mode with no Save. The fork's editor would then edit the same data as a draft, which means two editors of one variant list.

| Screen | For a koko-only fork |
|---|---|
| Preview | Adapt: draw display `visibleFrame` × zone fractions. |
| Tile drawing | Adapt: a zone with its number and the stack of apps seated in it. |
| Structure outline (tree) | Replace with a flat zone list. A tree cannot be rebuilt from koko's rectangles. |
| Dividers | Adapt, porting koko's rules: a whole-line divider, a 0.1 minimum, and the 1/4–3/4 magnet within 0.02 (`ZoneGeometry+Divider.swift:11,14`). |
| Size field (percent, Auto) | Replace: koko has no shares, only absolute fractions. |
| Inspector, root / group / app | Adapt: Default becomes list position. `pull`, never-move, `title` and `which` stay hidden until the owner confirms they are used. |
| App picker | Keep. Only the source of running apps changes. |
| New Preset | Adapt into New Variant, listed by workspace number. |
| Capture current layout, Read Sizes from Screen | Drop: koko has them by construction. |
| Undo / redo | Keep: `history.ts` is generic over the value. It makes sense only while edits are a fork-side draft. |
| Save, Discard, on-disk banner, quit prompt | Replace or drop. They conflict with koko's live, no-Save model. |
| Sidebar of presets and variants | Adapt into a read view keyed by koko workspace id, since names repeat and numbers stop at 9. Its thumbnails conflict with the "too complex" rating in future-candidates.md. |
| Variant row Apply, Make Default, Rename, Delete | Needs a koko command channel. Overlaps with Issue 01's build-panel actions. |
| Modes | Drop, unless the owner says they are part of the day. |
| Pause / Resume | Move into koko if it is kept. |
| Health | Drop the AeroSpace checks. What is left (app installed, routing conflicts) is small. |
| Monitor dialog | Drop: Issues 02 and 03. |
| AeroSpace notice, daemon status | Replace with "koko running / trusted" and a schema check. A dead pid and an untrusted koko look alike today. |
| Live warnings (minimum width) | Keep, evaluated per display. |

The editor's "adapt" screens import the tree types and `build.ts` / `capture.ts` directly, so moving them to flat zones is closer to a rewrite than an adaptation (critic, citing `app/src/lib/edit.ts:4-6`).

Where the UI lives (u-placement):
1. Native only: retire the Tauri editor and finish the native surfaces the Issues already plan.
2. Companion that sends commands to koko: keep the Svelte editor and rewire `backend.ts`. Needs a mutating channel with replies.
3. The editor owns a separate presets file that koko watches. Reverses Issue 01 answers 5 and 7.
4. A SwiftUI "Layouts" window inside koko: one writer, fits ADR-0001, but means rewriting about 8.4k lines of UI.

A cheap hole to fill under any option: there is no place to see or edit the variants and seats of a workspace that is not shown. A small native list in Settings or in a status-menu submenu would cover it.

## The integration interface

aeroespace-space has one seam, `aerospaceClient(run)` in `src/aerospace.ts:18-49`. It runs queries and `aerospace eval` batches, reads `aerospace subscribe` events, and the screens helper gives it the geometry. koko today offers `snapshot.json`, the `dev.diegorv.koko-spaces.deskChanged` notification, `koko://switch?number=N` and a read-only `koko state` (`Sources/KokoCLI/KokoCLI.swift:5-29`).

| Option | Interface | koko work beyond the six Issues | Total cost |
|---|---|---|---|
| A, external fork through a koko API | The fork spawns `koko <cmd> --json`, which talks NDJSON to a per-user Unix socket. `Engine.perform(_:) async -> Outcome` replies after the state write. `koko state --live` carries window keys, focus, trust and display names, and `koko watch` follows a `stateChanged` notification. | About 9 Issues: the ADR, the socket, `perform` plus revision, the live read model, `version`, `watch`, and `placeWindow`, `sendWindow`, `setZoneLayout`, `focusWindow` | About 18–22 Issues, three runtimes |
| B, engine in koko and editor in the fork | Files. The fork reads `koko state` (extended) and writes a defined subset of settings.json keys, then signals koko to reload (`reloadSettings` notification). | About 4–5 Issues: runtime reload of settings without setting the file aside, the accordion in `VariantDefinition`, a read model with variants and display names, the ADR and spec edits, optionally a variant URL | About 10–11 Issues |
| C, everything native | None. The fork is frozen as a requirements source and archived. | 0–5 optional small Issues: a variant chooser, modes, more zone shapes or the archived zone editor, gaps, a settings error row | The six Issues plus 0–5 |

B has a real two-writer race. `save(fields:)` re-reads settings.json and replaces only the changed fields, so a koko variant write that lands between the fork's rename and koko's reload loses the fork's save. A single-writer inbox file that koko consumes avoids it.

## The judge's verdict

The judge's recommendation is option C now, with a decision on the fork (B-lite or archive) after Issues 01, 04 and 05 land. A is rejected.

- B and C share the same first four Issues in the owner's order (06, 01, 05, 04), and B's editor has nothing to edit until 01, 04 and 05 exist. So deferring the fork decision costs nothing today.
- A is the only option that changes koko's plan now. It replaces 01 and 04 with an API, reverses answers 01 #5 and #7 and 04 #1, reopens the CLI that mvp-02-scope.md:52 cut, and puts a second automation process beside the reducer, where windows visibly move twice. Its claim that the fork's code survives is overstated: the 4.1k-line engine is mostly AeroSpace-shaped, and what survives is the Svelte editor, which B keeps too.
- C fits ADR-0001, 0002, 0005 and 0009 best. It is the cheapest and the most testable (pure reducer tests), and it gives the owner the most Swift to learn.
- If visual authoring is still missed after 01, 04 and 05, the choice is between (a) reviving the archived Swift zone editor (`.scratch/archive/mvp-04-edit-and-share/issues/01-zone-layout-editor.md`) and (b) a B-lite editor-only fork through a single-writer inbox. The judge leans toward (a) and leaves the choice to the owner.
- If agents, Raycast or scripts later need to drive koko, build the cli-control socket as a koko feature on its own merits, without the fork's TS engine.

What would flip it:
- The owner uses the visual editor daily and wants to author arbitrary shapes or preview a variant that is not active. That leads to C plus an editor, still not A.
- The owner wants presets as a declarative file in dotfiles that is the source of truth. That reverses 01 answer 7 and 04 answer 1, and justifies B, or A.
- The owner's real presets.toml depends on modes, `title`/`which`, nested trees, never-move/`pull` or monitor patterns, and the owner will not drop them.
- The owner wants an outside control surface for agents or scripts.
- The owner wants to stop maintaining TS, Svelte and Rust. That leads to pure C.

This verdict goes against the plan as stated: the owner asked for a fork, and C archives the repo. It is recorded here as the evaluators' recommendation, not as a decision.

## Corrections found on the way

- `.scratch/daily-workflow-gaps/spec.md`'s opening paragraph says every Issue starts as `needs-triage`, but all six Issue files say `ready-for-agent`.
- The judge reports that `docs/spec/koko-state.md` says schemaVersion 2 while `ReadModel.swift` has `currentSchemaVersion = 3`. Not re-checked.
- Several synthesis rows presented planned behaviour as built: the accordion attribute on `Zone`, the ⌃⌥⌘L variant cycle, seats, and the preferred display. `Sources` has none of them yet. Rows marked `refuted` or `overstated` in `work/verifier.json` must not be quoted without that verdict.
- ADR-0001 calls "a TypeScript/Tauri app that drove AeroSpace from outside" the PoC, while ADR-0002 calls the PoC Plonk-based. aeroespace-space's first commit is 2026-11-16, a day before the brief's PoC date. Whether aeroespace-space is the PoC ADR-0001 means is the owner's to say.
- aeroespace-space has no LICENSE file. The owner owns both repos, so it does not block anything, but the fork should state one.

## Questions for the owner

Architecture and scope:
1. What do you actually want to keep from aeroespace-space: the visual editor, the engine and daemon behaviour, or the TOML file as a source of truth? Which of them do you open or rely on daily?
2. Would you accept option C (archive aeroespace-space as a requirements record) instead of a koko-only fork? If not, is the fork's only job editing zones and seats, with nothing that moves windows (B)?
3. Is aeroespace-space the PoC that ADR-0001 means? If so, does a Tauri fork reopen ADR-0001 ("no web view and no second runtime")?
4. Can the fork decision wait until Issues 06, 01, 05 and 04 land, while you keep AeroSpace plus aeroespace-space for daily use?
5. Do you want an outside control surface for agents, Raycast or scripts to place and send windows? That revives the cli-control socket MVP 02 cut.

Data and ownership, only if the fork keeps running:
6. May the fork write settings.json while koko runs, or must every write go through a live command channel?
7. When you drag a window to another zone, should it overwrite a seat set in the editor, or should the editor's seat win?
8. Should koko leave the fork's editor window alone (visible on every workspace), or manage it like any other window?
9. Do you need to edit the laptop-alone layout while docked, or only the configuration that is connected now?
10. Must the fork handle unnumbered workspaces?
11. Does the fork's config need to live in dotfiles through a symlink?
12. What are the fork's name, bundle id and config folder? `window-events-ax` spec:362 says "renamed kokospace". Does the fork keep a `presets` CLI?

Features no Issue covers:
13. Does your real presets.toml use `[[mode]]`, `title`/`which`, never-move, `pull = false`, `others`, nesting deeper than one level, a tiles group under an accordion, monitor patterns or gaps?
14. Do you need zone shapes beyond the seven built-in templates? Should they come from more built-ins, the archived Swift zone editor, or the fork's editor?
15. Once Issue 04 seats automatically, do you still want a per-workspace pause?
16. After a relaunch, should a workspace come back on its first variant (Issue 01 answer 6) or on the last one used (aeroespace-space's behaviour)?
17. Gaps between zoned windows: wanted?
18. Should each open aeroespace-space Issue be carried over, cancelled or redone against koko?
19. Neither repo records a two-display hand check. Which per-monitor behaviours do you rely on daily with the MacBook Air and the AW2724HF, so they are specified and checked first?

## Not checked

- The owner's real `~/.config/aeroespace-spaces/presets.toml` and `aerospace.toml` were outside the allowed paths, so actual feature use is unknown.
- Spawn latency per command for option A, and how `adoptVariantDefinitions` behaves at runtime for option B.
- Whether `Data.write(options: .atomic)` replaces a symlink.
- Multi-display: every two-display claim here comes from code and core tests, not from a hand check.
