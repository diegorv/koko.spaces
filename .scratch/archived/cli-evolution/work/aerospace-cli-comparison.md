# AeroSpace CLI compared with the koko CLI

Date: 2026-11-23. koko source and line references use commit `c9f5d313`. AeroSpace was cloned at commit `6ed6af6` into `tmp/AeroSpace` (ignored by git, `.gitignore:5`). This compares AeroSpace's 45 documented commands (`tmp/AeroSpace/docs/aerospace-*.adoc`) with what `koko` does today and with what [spec.md](https://github.com/diegorv/koko.spaces/blob/c9f5d31312a38ddaba093da11523c28c19a57afe/.scratch/cli-evolution/spec.md) and Issues 01-10 plan.

AeroSpace is a tiling window manager. koko parks windows off-screen, shows one workspace per display (ADR-0010) and arranges them with zones, templates and variants. So this is not a parity list. The question is narrower: once cli-evolution lands, can an AI agent such as Claude Code customize and automate koko's workspaces, variants, templates and arrangements from the command line, and which AeroSpace capabilities would help it?

"koko today" means the `koko` binary handles only `state` and help ([KokoCommand.swift:39-49](https://github.com/diegorv/koko.spaces/blob/c9f5d31312a38ddaba093da11523c28c19a57afe/Sources/KokoCore/ReadModel/KokoCommand.swift#L39-L49)), plus the `koko://switch` URL and the hotkeys. Everything in the "after cli-evolution" column is specced, not built.

## Summary

- **Operating the desk: ready.** After Issues 01-10 an agent can read the live desk, switch, send and snap windows by key, create, rename and delete workspaces, and apply templates and variants. Every mutation takes `--dry-run` and `--if-rev`, and errors carry `choices` (spec.md:72, :109, :134). On this axis koko will be ahead of AeroSpace.
- **Customizing the desk: not ready.** The agent can apply what a person built, but it cannot see or author it. `koko templates` returns names only (spec.md:154), variants appear as `{active,name,number}` with no seats (issues/03:11), and app rules, preferred displays, variant add/rename/delete and template edits are all out of scope (spec.md:260).
- **The biggest gap is reading.** Template zones, variant seats and settings cannot be read through koko. AeroSpace's `config --get --json` plays this role. Reading template and variant contents reopens no exclusion; reading settings reopens spec.md:260.
- **Writing settings is cheaper than it looks.** The Engine already has live, validated setters the Settings window calls: `setAppRule`, `setPreferredDisplay`, `setHotkeys`, `setAccordionPadding`, `setFocusBorderColor`/`Width` ([Engine+Settings.swift:6-72](https://github.com/diegorv/koko.spaces/blob/c9f5d31312a38ddaba093da11523c28c19a57afe/Sources/KokoPlatform/Engine/Engine+Settings.swift#L6-L72)). `koko rule set` and `koko display prefer` would be thin wrappers. Hand edits to `settings.json` need a relaunch; the Settings window applies its changes live.
- **Variant CRUD events exist but are tied to build mode.** `addVariant`, `renameVariant` and `deleteVariant` act only on the build display ([Event.swift:66-72](https://github.com/diegorv/koko.spaces/blob/c9f5d31312a38ddaba093da11523c28c19a57afe/Sources/KokoCore/Events/Event.swift#L66-L72), [WorkspaceState+Variants.swift](https://github.com/diegorv/koko.spaces/blob/c9f5d31312a38ddaba093da11523c28c19a57afe/Sources/KokoCore/Workspace/WorkspaceState+Variants.swift#L139-L177) doc comments). Issue 08 already solved the same problem for `applyTemplate`/`applyVariant` with unguarded twins (issues/08:13).
- **Seat editing has no event at all.** A seat is recorded only by snapping a live window (docs/spec/build-mode-and-templates.md:135), and D2 forbids launching apps, so an agent cannot seat an app that is closed.
- **Two small operation gaps:** focusing a window by key (out, spec.md:261, though `Effect.focus` exists) and moving a workspace to a given display (a follow-up candidate, spec.md:259; the hotkey exists).
- **Most of AeroSpace is not worth copying.** Twenty of its 45 commands are tiling-tree, binding-mode, shell or hardware conveniences with no meaning in koko.

## Command map

Verdicts: **covered**, **partial**, **gap** (worth filling), **skip** (by design, reason given).

| AeroSpace command | koko today | koko after cli-evolution | Verdict |
|---|---|---|---|
| **Query and introspection** | | | |
| `list-windows` (filters `--workspace/--monitor/--pid/--app-bundle-id/--focused`) | `koko state` from `state.json`, windows with no key | Live `state` with `windows[].key`, `leftAlone` (03) | covered: one snapshot plus `jq` replaces filters |
| `list-workspaces` | `displays[].activeWorkspace`, `workspaces[]` | Live, plus `focusedDisplay`, `showingAll`, `variants` (03) | covered |
| `list-monitors` | `displays[]`: id, isMain, frame, visibleFrame, activeWorkspace | Adds `focusedDisplay` (03); display names excluded (spec.md:261) | partial: gap for `displays[].name` |
| `list-apps` | Bundle ids of tracked windows only | Same | skip for now (low value) |
| `list-modes` | No | No | skip: binding modes are a hotkey concept. A `buildMode` bool in `state` is a small read gap |
| `list-exec-env-vars` | No | No | skip: koko runs no commands (D2) |
| `config` (`--get/--keys/--all-keys/--config-path --json`) | No; `settings.json` on disk only | No (spec.md:260) | **gap**: settings read |
| `debug-windows` (record toggle, "not stable API") | No | No | gap, later: one-shot `explain --window` |
| `subscribe` (6 events, initial snapshot) | `deskChanged`, no payload | Unchanged; `watch` and `--wait` excluded (spec.md:257, :261) | partial: bounded wait, later |
| `echo` | — | — | skip: no `%{var}` layer |
| **Workspaces and displays** | | | |
| `workspace <name>` | `koko://switch?number=N`, hotkeys | `switch <ws> [--display]` (04) | covered |
| `workspace-back-and-forth` | Hotkey ⌃⌥⌘B, per display | No | partial: add `previousWorkspace` as a read field |
| `summon-workspace` | No; switching to a shown workspace moves focus (ADR-0010:20) | Out (spec.md:259) | skip unless the owner folds it into `move-workspace` |
| `move-workspace-to-monitor` | Hotkeys ⌃⌥⌘→/← (`moveShownWorkspace`, swap) | Follow-up candidate (spec.md:259) | **gap** |
| `focus-monitor` | Indirect | `--display` on each verb, `focusOnly` (04) | skip: not needed |
| **Window placement** | | | |
| `move-node-to-workspace` | Hotkey ⌃⌥⌘⇧N, front window | `send <ws>` (05), `send <ws> --window <key>` (09) | covered |
| `move-node-to-monitor` | No | `send --window` to the workspace that display shows; Send follows the target's display (GLOSSARY.md:45-46) | covered |
| `focus` (`--window-id`, directions, `--dfs-index`) | `Effect.focus` used by hotkeys | Focus by key out (spec.md:261) | **gap** for `--window-id`; skip directions |
| `focus-back-and-forth` | No | No | skip |
| `swap` | Drag only | Two `zone --window` calls; swapping placements out (spec.md:261) | partial |
| `move` | No | Out (spec.md:259) | skip: no tree |
| `close` | No close Effect (Effect.swift:11-22) | No | skip for now: destructive, AeroSpace reports success before the window closes (CloseCommand.swift:28-29) |
| `close-all-windows-but-current` | No | No | skip: destructive |
| `fullscreen` | No | One-zone template plus `zone 1 --window` | skip: zones replace it |
| `macos-native-fullscreen` | Left alone, never parked (ADR-0003:11) | `refused` for left-alone windows (09:23) | skip |
| `macos-native-minimize` | Left alone | Same | skip |
| `move-mouse` | No | No | skip: no workspace effect |
| **Layout tree, templates, variants** | | | |
| `layout` | Build panel | `template <name>` (08) | covered (declarative) |
| `split` | — | — | skip: zones are flat |
| `join-with` | — | — | skip: zones are flat |
| `resize` | Divider drag | No; zone editing is ADR-0012 (spec.md:262) | skip weights; gap later as `zones set` |
| `balance-sizes` | — | `variant <n>` re-arranges to seats (08) | skip: koko never re-arranges what the user arranged (UX-16) |
| `flatten-workspace-tree` | — | `variant`/`template` (08) | skip: no tree |
| **Config, callbacks, scripting** | | | |
| `reload-config` (`--dry-run`) | `settings.json` read once at launch (LiveSettingsFile.swift:5-9) | No | gap, later: live setters come first |
| `run-callback` (`--for-every-window`) | Rules affect new windows only | No | skip: an app rule "never moves a window koko already tracks" (GLOSSARY.md:72); use `send --window` |
| `mode` | Hotkeys in settings | No | skip |
| `trigger-binding` | — | Direct verbs (spec.md:293) | skip |
| `exec-and-forget` | — | No launch (D2, spec.md:258) | skip |
| `eval` | — | `apply plan.json` out (spec.md:261) | gap, later: all-or-nothing plan |
| `test` | — | `--if-rev`, JSON `changed` | skip |
| `test-not` | — | Same | skip |
| `true` | — | — | skip |
| `false` | — | — | skip |
| `enable` | Hotkey ⌃⌥⌘0 show all | `show-all` (06) | partial: no "pause management", not needed now |
| **Other** | | | |
| `volume` | — | — | skip: not window management |

## What koko does better for agents

All of this is specced in cli-evolution, not built, except where noted.

- **One read gives the whole desk.** `koko state` returns displays with frames, workspaces, windows, zones with fractional geometry and accordion marks, and seated apps per zone in one JSON document ([ReadModel.swift:82-96](https://github.com/diegorv/koko.spaces/blob/c9f5d31312a38ddaba093da11523c28c19a57afe/Sources/KokoCore/ReadModel/ReadModel.swift#L82-L96)). AeroSpace needs several `list-*` calls joined on ids and has no zone geometry.
- **Optimistic concurrency.** `--if-rev` is checked inside the serial Engine loop, so check and change are atomic, with exit 5 on conflict (spec.md:129, :134). AeroSpace has no revision; its nearest tools are `test` and `--fail-if-noop`.
- **Dry run on every mutation** (spec.md:72). AeroSpace's only dry run is `reload-config --dry-run` (ReloadConfigCmdArgs.swift:9).
- **Structured replies and errors.** Replies carry `ok`, `changed`, `focusOnly`, `display`, `revision`, `messages`; errors carry a code and the valid `choices`; exit classes 3/4/5/69 separate "fix the selector", "refused", "re-plan" and "koko is down" (spec.md:105-131). AeroSpace mutations print nothing, failures share exit 2 (ExitCode.swift:10-23), and runtime errors are plain text (cmdResolveTargetOrReportError.swift:16).
- **No typo-created workspaces.** AeroSpace's `Workspace.get(byName:)` creates any unknown name (Workspace.swift:22-29). koko has explicit `new` (07) and answers `no_such_workspace` with choices.
- **Named, persisted arrangements.** Variants store zones, accordion marks and seats per display configuration (VariantDefinition.swift:7-11, GLOSSARY.md:68), up to nine per workspace (Workspace.swift:8), and exist today. AeroSpace has no named layout or save/restore; its closest feature is `after-startup-command`.
- **Stable display key.** `<uuid>#<index>` survives a replug (ADR-0010:13). AeroSpace's `monitor-id` is a sort position.
- **Reads do not touch the layout.** Every AeroSpace request, `list-*` included, runs `layoutWorkspaces()` (server.swift:90, refresh.swift:73-81). A koko read emits no core Events (spec.md:31).
- **Safety boundary.** Socket in a 0700 folder, 0600 file, peer uid check (spec.md:158). AeroSpace uses `/tmp/<appId>-<user>.sock` with no peer check found (commonUtil.swift:5, server.swift:5-49).
- **Liveness and fallback.** `ping` reports `trust` and `ready` (issues/01:26), and `state` falls back to `state.json` with `source: "file"` (issues/03:3). AeroSpace exits 2 with "Is AeroSpace.app running?".
- **A shipped agent skill** teaches the read, dry-run, act-with-`--if-rev`, re-read loop (issues/10:5-12). AeroSpace has nothing comparable.

## Gaps for agent customization, ranked

Sizes: S (one resolver plus an existing event or Engine call), M (new core event or new read shape), L (new protocol behaviour). Note on `--if-rev`: the revision key covers only the read model (spec.md:134), so it guards no settings write and does not move on a focus change.

### 1. Read template and variant contents

- **Problem:** an agent cannot choose a template by shape or predict what `koko variant 2` will do. Seats appear only for the active variant, through `zones[].apps` (ReadModel.swift:94-96).
- **Synopsis:** `koko template show <name>` returns `{name, builtIn, zones:[{number,x,y,width,height,accordion}]}`. `koko variant show <ws> <name|n> [--display <d>]` returns zones, seats (bundle ids per zone) and placements, for the current display configuration only.
- **Reuses:** the read model builder and `UserSettings` templates. Variant contents must come from the Engine state: `settings.json` holds a copy of variants without placements, and `state.json` is the truth (persistence-and-recovery.md:161-165). The read model reads only `state.currentConfiguration` (ReadModel.swift:163-165).
- **Conflicts:** none in spec.md. It is not the excluded `affected` diff.
- **Size / priority:** S-M / **now** (first follow-up, or folded into Issues 03 and 08).

### 2. Read settings

- **Problem:** an agent asked to "put Slack on workspace 3 automatically" cannot see the existing app rules (`{app, workspace}`, AppRule.swift:4), preferred displays, hotkeys, focus border or accordion padding.
- **Synopsis:** `koko settings [--section appRules|preferredDisplays|hotkeys|appearance]` prints JSON from the Engine's live `settings`, plus the file path.
- **Reuses:** the Engine's `settings`; read path, no events. Plays the role of AeroSpace's `config --get --json`.
- **Conflicts:** reopens spec.md:260 ("Settings from the CLI"), which does not separate reads from writes.
- **Size / priority:** S / **now**, if the owner reopens the line.

### 3. App rules and preferred displays

- **Problem:** the agent can route an app only by asking the owner to open the Settings window.
- **Synopsis:** `koko rule set <bundle-id> <ws-number>`, `koko rule remove <bundle-id>`, `koko display prefer <ws-number> <display>|--clear`. `--dry-run` reports the change; replies carry the new value.
- **Reuses:** `Engine.setAppRule` (Engine+Settings.swift:53), `Engine.setPreferredDisplay` (:72), `Event.appRulesChanged` (Event.swift:56). It runs in the loop like `koko save`, which calls an Engine path without a core Event (issues/08:9).
- **Note:** a rule affects only new windows (GLOSSARY.md:72). To move open windows, the agent reads the rules and runs `send --window` (Issue 09). Do not port `run-callback --for-every-window` as `rules apply`; it contradicts that definition and UX-16.
- **Conflicts:** reopens spec.md:260.
- **Size / priority:** S / **follow-up**.

### 4. Variant add, rename, delete

- **Problem:** the agent can use only variants a person built in the panel.
- **Synopsis:** `koko variant add <name> [--display <d>]` (copies the active variant), `koko variant rename <name|n> <new-name> [--display <d>]`, `koko variant delete <name|n> --yes [--display <d>]`. A tenth variant is `refused`.
- **Reuses:** `addVariant`, `renameVariant`, `deleteVariant` (Event.swift:66-72), through unguarded twins as Issue 08 does for `applyVariant` (issues/08:13). Name rules from `Workspace.refusal(forVariantName:renaming:)`.
- **Limits:** the events act only on a workspace a display shows, so `--workspace <hidden>` has no event behind it. Reordering has no event. `add --template` is two steps (`variant add`, then `template`).
- **Conflicts:** reopens spec.md:260.
- **Size / priority:** M / **follow-up**.

### 5. Seat editing without a live window

- **Problem:** the analog of "Slack goes to zone 2 of variant Chat" for a closed app. Today seats are recorded only by snapping a window (build-mode-and-templates.md:135), and D2 forbids launching. The agent also cannot see a missing app (GLOSSARY.md:191-193): a workspace member whose app quit.
- **Synopsis:** `koko seat add <bundle-id> --zone <n> [--variant <v>] [--display <d>]`, `koko seat remove <bundle-id> [--variant <v>] [--display <d>]`. Current display configuration only. Moves no window unless the variant is active and the app's window is shown.
- **Reuses:** `VariantSeat` data (VariantSeat.swift:4-6). Needs a new core event.
- **Wording:** a rule picks the workspace; a seat picks the zone and "never switches a display", and a rule wins over a seat (GLOSSARY.md:68, :72). Together they give "Slack in the right zone of Comms".
- **Conflicts:** none listed in spec.md; new scope.
- **Size / priority:** M / **follow-up**.

### 6. Focus a window by key

- **Problem:** Issue 09 accepts that a window snapped without focus can stay behind (issues/09:57). An agent that arranges a workspace cannot bring forward the window it means.
- **Synopsis:** `koko focus --window <key> [--dry-run] [--if-rev <rev>]`. Refused when the window's workspace is not shown, as `zone --window` is (issues/09:25), and for left-alone windows.
- **Reuses:** `Effect.focus` (Effect.swift:15).
- **Conflicts:** reopens spec.md:261 (no reason is given there).
- **Size / priority:** S / **follow-up**.

### 7. Move a workspace to a display

- **Problem:** "put the Spotify workspace on the external display" (ADR-0011:7) has no verb.
- **Synopsis:** `koko move-workspace <ws> --display <d> [--dry-run] [--if-rev <rev>]`. Shown on another display: the two displays swap. Hidden: same as `switch <ws> --display <d>`. Already there: `changed:false`. One display: `refused`.
- **Reuses:** the `moveShownWorkspace` swap ([WorkspaceState+MoveWorkspace.swift:21-36](https://github.com/diegorv/koko.spaces/blob/c9f5d31312a38ddaba093da11523c28c19a57afe/Sources/KokoCore/Workspace/WorkspaceState+MoveWorkspace.swift#L21-L36)), generalised to an explicit pair. Needs a new event taking two display ids, since the current one acts from the target display by direction (Event.swift:62).
- **Conflicts:** spec.md:259 lists it as a follow-up candidate; ADR-0010:53 approves "move this workspace to the other monitor". Making `--display` optional with a focused default would turn it into summon, which spec.md:259 excludes.
- **Size / priority:** M / **follow-up**.

### 8. Small read-model additions

- **Synopsis:** `displays[].name` with a `--display name:<text>` selector (case-insensitive, `ambiguous` on a shared name); `displays[].previousWorkspace` (from `desk.previous`, per display, ADR-0010:18); `workspaces[].preferredDisplay`; `buildMode`.
- **Why:** owners say "the Dell", not a UUID (AeroSpace matches monitor names by regex, MonitorDescription.swift:15-30). `previousWorkspace` lets an agent undo its own switch without a stateful `switch --previous` verb.
- **Not proposed:** `focusedWindow`. Focus does not move the revision, so reading it and then acting without `--window` stays racy. The rule stays "always pass `--window`" (issues/10:17).
- **Conflicts:** display names reopen spec.md:261. Build mode on/off is excluded there, but showing it is a read. `preferredDisplay` as a read does not touch spec.md:260's write exclusion, but is part of the settings decision.
- **Size / priority:** S / **follow-up**.

### 9. Zone geometry and accordion marks

- **Problem:** a template can be created only by copying a live layout (`koko save`). Custom zone shapes have no CLI path.
- **Synopsis:** `koko zones set --display <d> --file zones.json [--dry-run] [--if-rev]` (applies to the active variant in one event, with the `template` remap); `koko template define <name> --file zones.json`; `koko zone <n> --accordion horizontal|vertical|off [--display <d>]`.
- **Reuses:** the `chooseTemplate` remap; `setAccordion` (Event.swift:50) with an unguarded twin. ADR-0012 already accepts a draft applied as one event and layouts with holes (ADR-0012:14-15).
- **Conflicts:** reopens spec.md:262 (zone editing) and spec.md:261 (accordion marks).
- **Size / priority:** M-L / **later**.

### 10. Template rename, overwrite, delete

- **Synopsis:** `koko template rename|overwrite <name> ...`, `koko template delete <name> --yes`. Rename and overwrite exist in the panel; delete exists nowhere (build-mode-and-templates.md:202).
- **Conflicts:** reopens spec.md:260.
- **Size / priority:** S-M / **later**.

### 11. `explain --window <key>`

- **Synopsis:** returns `leftAlone` with its reason (minimized, native fullscreen or hidden app, ADR-0003:11), workspace, placement, zone, the matching app rule and whether the active variant seats the app.
- **Why:** replaces `debug-windows` for the "why was this refused" question; helps an agent write rules without guessing.
- **Conflicts:** none; new.
- **Size / priority:** M / **later**.

### 12. Bounded wait for a change

- **Problem:** a reply means the state was written, not that windows landed (issues/10:22), and `deskChanged` has no payload.
- **Synopsis:** `koko state --since <revision> --timeout <s>`. Returns the new state when the revision differs; on timeout exits 0 with `changed:false`. Not 69, which means koko is down (spec.md:130).
- **Conflicts:** reopens spec.md:257 and :261; the owner answers keep "no `--wait`" as a stated limit. A held request must not block the serial loop. Polling on `revision` is the cheap alternative.
- **Size / priority:** L / **later**.

### 13. All-or-nothing plan, and hand-edit reload

- `koko apply <plan.json|-> [--dry-run] [--if-rev R]`: resolve every step first, apply nothing if any is refused, reply with each step's result. Replaces `eval`. Reopens spec.md:261. L, later.
- `koko settings check [--file f]` and `koko settings reload`: needed only if agents edit `settings.json` by hand. Costly: it reverses persistence-and-recovery.md:217, must handle the variants copy (:161-165), keep the bar top inset non-live (Engine+Settings.swift:19-22), and cannot reuse `AppRule.decode`, which drops bad entries silently (AppRule.swift:17-34). Gaps 2-4 make it mostly unnecessary. M, later.

Smaller items, not ranked: `koko swap --window <a> --window <b>` and `koko place --window <key> --free <x,y,w,h>` (both out, spec.md:261), and `koko new --template <t>` (saves one revision).

## Not worth copying

- **Tree verbs:** `split`, `join-with`, `move`, `resize` weights, `balance-sizes`, `flatten-workspace-tree`, directional `focus` and `swap`. koko zones are flat (spec.md:259), and `variant`/`template` are the explicit reset. `balance-sizes` would also break UX-16.
- **Binding modes:** `mode`, `list-modes`, `trigger-binding`. koko has direct verbs for the daily actions (spec.md:293).
- **Shell layer:** `--format`, `--count`, `echo`, `test`, `test-not`, `true`, `false`, `--stdin`. An agent parses JSON; `--if-rev` and `changed` are stronger than single-field tests.
- **Process spawning and hooks:** `exec-and-forget`, `list-exec-env-vars`, `exec-on-workspace-change`, `on-focus-changed` and the `AEROSPACE_*` env context. D2 rules out launching apps (spec.md:258), the bar bridge's `deskChanged` covers the status-bar use, and an agent acts from outside.
- **Force assignment:** `workspace-to-monitor-force-assignment`. ADR-0010:39 leaves it unbuilt and ADR-0011 chose a soft preferred display.
- **Cycling and back-and-forth verbs:** `workspace next|prev`, `focus-monitor`, `focus-back-and-forth`, `workspace-back-and-forth`. Keyboard conveniences; an agent switches by selector.
- **Native fullscreen, minimize, AeroSpace fullscreen, close:** left-alone windows are never parked (ADR-0003:11), a one-zone template replaces fullscreen, and close is destructive with no confirmation of the result.
- **`move-mouse`, `volume`:** no effect on workspaces, zones or variants.
- **Title-matching rules:** AeroSpace documents that title matching can fail for windows whose title arrives late (guide.adoc:588-589).

## Open questions for the owner

1. **Settings from the CLI (spec.md:260).** Reopen it for reads only (Gap 2), or also for app rule and preferred display writes through the existing Engine setters (Gap 3)?
2. **Authoring variants.** Should agents add, rename and delete variants (Gap 4) and edit seats for closed apps (Gap 5), or should variants stay built by hand in the panel?
3. **`move-workspace`.** Require `--display`, or default to the focused display, which also gives summon (excluded at spec.md:259)?
4. **Spec.md:261 items.** Which to reopen: focus by key (Gap 6), display names (Gap 8), accordion marks (Gap 9)?
5. **Waiting.** Keep the verify gap as a stated limit, or add the bounded `state --since` (Gap 12)?
6. **Hand edits.** If reload stays out, should the CLI offer a supported quit (`Event.quit`, Event.swift:86) so an agent can edit `settings.json` and relaunch?

## Sources

koko:
- [spec.md](https://github.com/diegorv/koko.spaces/blob/c9f5d31312a38ddaba093da11523c28c19a57afe/.scratch/cli-evolution/spec.md) (scope :255-262, contract :102-159, release gate :293); [owner-answers-2026-11-23.md](owner-answers-2026-11-23.md)
- Issues [01](../issues/01-koko-ping-answers-over-a-per-user-socket.md), [03](https://github.com/diegorv/koko.spaces/blob/c9f5d31312a38ddaba093da11523c28c19a57afe/.scratch/cli-evolution/issues/03-koko-state-reads-the-live-desk-with-a-revision.md), [04](../issues/04-koko-switch-switches-a-display-with-dry-run-and-if-rev.md), [05](../issues/05-koko-send-and-koko-zone-move-the-front-window.md), [06](../issues/06-koko-rename-delete-and-show-all.md), [07](../issues/07-koko-new-creates-a-named-workspace-without-the-prompt.md), [08](https://github.com/diegorv/koko.spaces/blob/c9f5d31312a38ddaba093da11523c28c19a57afe/.scratch/cli-evolution/issues/08-koko-template-variant-and-save-without-build-mode.md), [09](https://github.com/diegorv/koko.spaces/blob/c9f5d31312a38ddaba093da11523c28c19a57afe/.scratch/cli-evolution/issues/09-koko-send-and-koko-zone-move-a-window-by-its-key.md), [10](https://github.com/diegorv/koko.spaces/blob/c9f5d31312a38ddaba093da11523c28c19a57afe/.scratch/cli-evolution/issues/10-a-claude-code-skill-teaches-agents-the-koko-loop.md)
- [GLOSSARY.md](https://github.com/diegorv/koko.spaces/blob/c9f5d31312a38ddaba093da11523c28c19a57afe/GLOSSARY.md); ADRs [0003](../../../../docs/adr/0003-park-off-screen-not-native-spaces.md), [0010](https://github.com/diegorv/koko.spaces/blob/c9f5d31312a38ddaba093da11523c28c19a57afe/docs/adr/0010-a-workspace-per-display.md), [0011](https://github.com/diegorv/koko.spaces/blob/c9f5d31312a38ddaba093da11523c28c19a57afe/docs/adr/0011-a-workspace-may-prefer-a-display.md), [0012](../../../../docs/adr/0012-zone-editor-draft-and-holes.md); [ux-decisions.md](https://github.com/diegorv/koko.spaces/blob/c9f5d31312a38ddaba093da11523c28c19a57afe/docs/decisions/ux-decisions.md); [open-questions.md](https://github.com/diegorv/koko.spaces/blob/c9f5d31312a38ddaba093da11523c28c19a57afe/docs/decisions/open-questions.md)
- Specs: [koko-state.md](https://github.com/diegorv/koko.spaces/blob/c9f5d31312a38ddaba093da11523c28c19a57afe/docs/spec/koko-state.md), [build-mode-and-templates.md](https://github.com/diegorv/koko.spaces/blob/c9f5d31312a38ddaba093da11523c28c19a57afe/docs/spec/build-mode-and-templates.md), [persistence-and-recovery.md](https://github.com/diegorv/koko.spaces/blob/c9f5d31312a38ddaba093da11523c28c19a57afe/docs/spec/persistence-and-recovery.md), [bar-bridge.md](https://github.com/diegorv/koko.spaces/blob/c9f5d31312a38ddaba093da11523c28c19a57afe/docs/spec/bar-bridge.md); [.scratch/archived/cli-control/discovery.md](../../cli-control/discovery.md)
- Code: `Sources/KokoCore/ReadModel/KokoCommand.swift`, `ReadModel/ReadModel.swift`, `Events/Event.swift`, `Events/Effect.swift`, `Settings/AppRule.swift`, `Settings/VariantDefinition.swift`, `Settings/VariantSeat.swift`, `Hotkeys/HotkeySettings.swift`, `Workspace/Workspace.swift`, `Workspace/WorkspaceState+Variants.swift`, `Workspace/WorkspaceState+MoveWorkspace.swift`, `Workspace/WorkspaceState+Switch.swift`, `Workspace/ClosedAppPolicy.swift`; `Sources/KokoPlatform/Engine/Engine+Settings.swift`, `Settings/LiveSettingsFile.swift`, `BarSnapshot/LiveDeskChangeNotifier.swift`

AeroSpace (`tmp/AeroSpace`, commit `6ed6af6`):
- `docs/aerospace-*.adoc` (45 command docs), `docs/guide.adoc`
- `Sources/Common/cmdArgs/impl/` (`ListWindowsCmdArgs`, `ListWorkspacesCmdArgs`, `ListMonitorsCmdArgs`, `ListModesCmdArgs`, `ConfigCmdArgs`, `SubscribeCmdArgs`, `ReloadConfigCmdArgs`, `RunCallbackCmdArgs`, `LayoutCmdArgs`, `WorkspaceCmdArgs`, `MoveNodeToWorkspaceCmdArgs`, `MoveNodeToMonitorCmdArgs`, `EnableCmdArgs`), `Sources/Common/cmdArgs/ExitCode.swift`, `ArgParser.swift`, `Sources/Common/util/commonUtil.swift`, `Sources/Common/model/AeroSpaceEnvVars.swift`, `Sources/Common/model/MonitorDescription.swift`
- `Sources/AppBundle/server.swift`, `subscriptions.swift`, `layout/refresh.swift`, `tree/Workspace.swift`, `config/parseConfig.swift`, `command/impl/` (`WorkspaceCommand`, `SummonWorkspaceCommand`, `MoveWorkspaceToMonitorCommand`, `WorkspaceBackAndForthCommand`, `MoveNodeToWorkspaceCommand`, `MoveNodeToMonitorCommand`, `CloseCommand`, `MacosNativeMinimizeCommand`, `ReloadConfigCommand`, `RunCallbackCommand`, `ListWindowsCommand`, `ListAppsCommand`), `mouse/moveWithMouse.swift`, `Sources/Cli/_main.swift`

Not verified: whether a koko window key stays stable across launches, whether macOS can raise a window without focusing it, the `eval` grammar, and whether AeroSpace's `list-apps` includes apps with no window.
