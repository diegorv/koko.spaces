# CLI evolution

This archived plan records the original CLI contract. Source and decision line numbers refer to the [2026-11-23 baseline](https://github.com/diegorv/koko.spaces/tree/e4cd69e8105da4a8b8360bb22abfddb7b6fe7a67). For current commands, selectors and replies, see the [CLI reference](../../../docs/spec/cli.md).

On 2026-11-23 the owner asked for a `koko` command that drives the running app: a functional CLI for scripts, Raycast and Claude Code agents. By the owner's own choice, this request reopens three earlier decisions:

- [MVP 02 scope](../../../docs/decisions/mvp-02-scope.md) cut "a CLI that changes anything" (line 52) and kept `koko state` read-only, with no socket.
- The [cli-control spec](../cli-control/spec.md) was archived, and this spec replaces it. Its research ([discovery.md](../cli-control/discovery.md)) still stands where its "Corrections from the checker" section confirms it. This spec keeps that plan's transport, reply, revision, dry-run, if-rev and exit-code ideas. It drops these parts: the plan's order (MVP 02, then the template-with-apps slice, then a prerequisites batch), the prerequisites batch as a separate feature (Issues 02 and 03 here cover it), the premise that the CLI acts "on the main display only", and the v2 verb `build on|off` (see Out of Scope). `save <name>` stays, now meaning a zones-only template (see the Premises row on roadmap decision 9-order).
- [Future candidates](../../../docs/decisions/future-candidates.md) cut dry-run, revision guards, the exit-code table and the confirmation flag from a first CLI (its CLI row at line 98 and its CLI cut list at lines 154-157). The owner's 2026-11-23 definition of a functional CLI asks for them, so this feature keeps them.

It also takes up question 5 of the [aeroespace-fork spec](../aeroespace-fork/spec.md), which asked whether the owner wants an outside control surface for agents, Raycast or scripts. Option C left the question unanswered. This feature answers yes, built as a koko feature.

It contradicts no accepted ADR:

- [ADR-0005](../../../docs/adr/0005-runtime-state-written-before-effects.md) is kept: a reply comes after the state write.
- [ADR-0009](../../../docs/adr/0009-bar-bridge-before-the-cli.md) ordered the bar bridge first. The bridge has landed, and its contract (`snapshot.json`, `deskChanged`, `koko://switch`) does not change. ADR-0009 says the snapshot file "can go" once the CLI serves the same state (line 23). This feature does not take that step.
- [ADR-0010](../../../docs/adr/0010-a-workspace-per-display.md) and [ADR-0011](../../../docs/adr/0011-a-workspace-may-prefer-a-display.md) replace the archived spec's "main display only" premise, and this spec follows them.
- ADR-0013, written by Issue 01, records the socket transport. ADR-0012 belongs to other work.

The owner's decisions D1-D5 and the roadmap decisions named in the archived spec apply as written. Where code that landed since changes what a decision means, the Premises table says so.

## Problem Statement

Today koko can be driven only by its hotkeys, its menu, dragging, and one URL (`koko://switch?number=N`, with an optional `display`). A script or a Raycast command can use the URL to switch by number on a display, and can do nothing else. The URL gets no answer: it is fire-and-forget, and a refused switch is silent.

An agent can read `state.json` through `koko state`. That output can lag the live desk, because koko writes a title-only change 3 s late. It does not show the focused display, trust or window keys. To act, the agent can only synthesise key presses and drags, and the release gate showed that this is fragile: macOS ignores synthetic ⌘Tab, launcher panels lose keys, and drags land on toolbar buttons. Nothing tells a caller whether a command changed anything, or whether it was refused and why.

## Solution

- The running app listens on a per-user Unix socket. The `koko` binary is already in the bundle, and `scripts/install.sh` links it onto `PATH`. The binary sends one request per connection and gets one structured reply.
- Every request goes through the Engine's serial loop, reads included. A mutation is checked first: trust, ready and `--if-rev`. A pure resolver in KokoCore then turns it, against the current state, into Events or into a refusal with the valid choices. The Engine handles those Events exactly as it handles a hotkey's. The reply comes after the state write and says whether anything changed, the new revision and the display used.
- `koko state` asks the running app for the live read model, which carries a revision. When koko is not running, it falls back to `state.json` as today and says so.
- `--dry-run` and `--if-rev` work on every mutation, starting with the first one (`switch`).
- The daily commands are `switch`, `send`, `zone`, `rename`, `delete`, `show-all`, `new`, `template` and `variant`. Windows can also be addressed by key, and a Claude Code skill teaches agents the loop.
- After the skill, Issues 11-15 let an agent author what it applies: app rules and preferred displays, variants, seats, focus by key and `move-workspace`.
- Help, usage errors and `--version` never connect, so they work with koko closed.

## What exists and what it becomes

| Piece | Today | After this feature |
|---|---|---|
| `Engine.send(_:)` | Fire-and-forget, the only way in | Unchanged, for hotkeys, the menu, the pointer and the URL. `perform` sits next to it on the same stream (Issue 02) |
| `didHandle`, `queuedEventCount` | Test seams | Unchanged |
| `ReadModel` (schema 5, already `Equatable`) | Built only from `state.json` by the offline `koko state` | Schema 6. The same type serves the socket and the file, and live-only fields are null from the file. It also gains `showingAll`, each workspace's `variants` with their zones and seated apps, `windows[].leftAlone` and `displays[].name` (Issue 03). With titles, app names and live fields stripped, it is also what the revision compares (Issue 02) |
| `BarSnapshot`, compare-before-post, `snapshot.json`, `deskChanged` | Bar contract, protocol 1 | Unchanged. Not merged into the read model |
| `KokoCommand.run` | Pure function with an injected file reader; `state` and help only | The same pure design, with a hand-written parser and an injected `ask` transport closure |
| `KokoCLI.swift` | 30 lines of glue | Still glue: the socket client (KokoPlatform), the file reader, stdout, stderr and the exit code |
| `koko state` | Reads `state.json`; exit 0, 1 or 2 | Live first, file fallback, with `source` saying which. `--offline` forces the file. Exit codes 0, 1 and 2 keep their meaning |
| `koko://switch` | Launcher path | Unchanged. It gets no agent commands |
| `scripts/install.sh` | Links `~/.local/bin/koko` | Also links the skill. The PATH warning no longer names only `koko state` |

## Contract

The CLI is the supported interface. The socket's wire format is private to the app and the `koko` binary, which ship in the same bundle, and `protocol` versions it. A change to the commands, the reply keys or the exit codes is a change for every script and for the skill.

**Commands.**

```
koko ping
koko state [--offline]
koko templates
koko switch <workspace> [--display <display>]
koko send <workspace> [--window <key>]
koko zone <n> [--window <key>]
koko rename <workspace> <name>
koko delete <workspace> --yes [--display <display>]
koko show-all
koko new [--name <name>] [--display <display>]
koko template <name> [--display <display>]
koko variant <name|n> [--display <display>]
koko save <name> [--overwrite] [--display <display>]

koko rules
koko rule-set <bundle-id> <workspace>
koko rule-remove <bundle-id>
koko prefer <workspace> (<display> | --clear)
koko variant-add <name> [--display <display>]
koko variant-rename <name|n> <new-name> [--display <display>]
koko variant-delete <name|n> --yes [--display <display>]
koko seat <bundle-id> <zone> [--variant <name|n>] [--display <display>]
koko unseat <bundle-id> [--variant <name|n>] [--display <display>]
koko focus <window-key>
koko move-workspace <workspace> --display <display>

Every mutation also takes: --json, --dry-run, --if-rev <revision>
ping, state, templates and rules always print JSON and take no --json (a usage error).
Every command takes: --help (works without koko running). koko --version prints the client build offline.
```

- Without `--window`, `send` and `zone` act on the front window of the focused display, as ⌃⌥⌘⇧N and ⌃⌥⌘F-n do. "Front window" means the window koko's own focus tracking last saw focused. From Raycast, that is the window the owner was using. From a terminal, it is the terminal, if koko tracks it. These two commands take no `--display`.
- The commands from `rules` on are Issues 11-15 (see Tickets).
- `delete` and `variant-delete` without `--yes` are a usage error unless it is a `--dry-run`. No other command asks for confirmation (roadmap decision 11, which supersedes D4; the owner added `variant-delete` on 2026-11-23).
- To leave show all, use `koko switch`, because the core has no "show all off" event.

**Workspace selector.**

- `1`...`9` is a workspace number.
- `id:<n>` is a workspace id as `koko state` prints it. It is the only way to reach an unnumbered workspace (OQ-7) or a workspace whose name is all digits.
- Anything else is a name, matched exactly and case-insensitively. A name that two workspaces share is `ambiguous`.

**Display selector.**

- `focused` is the default (replaced by explicit-cli Issue 01: `--display` is now required). It is the display a hotkey would act on, `focusedDisplay ?? main` (`WorkspaceState.targetDisplay`, ADR-0010), resolved inside the loop when the request runs.
- `main` is the main display.
- `1`...`n` counts displays in reading order (`displaysInReadingOrder`): main first, then by x, then by y. The count shifts when the main display changes, for example when the lid closes.
- `<uuid>#<index>` is the stable key, as `koko state` prints it. Quote it in a shell.

A display that is not connected gives `no_such_display`. The CLI never relies on the core's silent fallback to the target display.

**Window key.** `windows[].key` in `koko state`: the window key's raw value. It stays stable while koko tracks the window, including across native-tab swaps.

**Zone number.** `zones[].number` in `koko state`: 1-based, in layout order, as in ⌃⌥⌘F-n. Every template or variant apply mints new zone ids, so zone ids are not selectors.

**Reply.** With `--json`, the reply object is printed on stdout, for successes and errors alike. Without it, a success prints nothing and an error prints `koko: <message>` on stderr.

Some errors are decided by the client, with no server reply: `usage`, `not_running`, `not_responding`, `protocol_mismatch` when the reply's own `protocol` is not the client's (a server's `protocol_mismatch` reply is a server reply and prints as one), and `path_too_long` (socket path longer than 103 bytes). With `--json` among the arguments, the client prints `{"error":{"choices":[],"code":…,"message":…},"ok":false}` on stdout for these, with no `app`, `protocol` or `revision`. It still prints `koko: <message>` on stderr, and the exit code follows the table. So an agent that parses stdout always gets one JSON object.

```json
{"app":"0.4.0 (57)","changed":true,"display":"37D8832A-2D66-02CA-B9F7-8F30A301B230#0","dryRun":false,"focusOnly":false,"messages":[],"ok":true,"protocol":1,"revision":"68444:13","workspace":null}
```

```json
{"app":"0.4.0 (57)","error":{"choices":["1","2","3","id:9"],"code":"no_such_workspace","message":"No workspace 7"},"ok":false,"protocol":1,"revision":"68444:12"}
```

- `revision` is opaque, `"<pid>:<counter>"`, and agents pass it back exactly as they got it. It restarts on every launch, and the pid keeps an old value from ever matching.
- `changed` is true when the revision moved or the command wrote settings (`save`, `rule-set`, `rule-remove`, `prefer`), or, with `--dry-run`, when it would. A settings write does not move the revision (see Revision). A no-op, such as switching to the workspace already shown, is `ok: true, changed: false`.
- `display` is the display the command acted on, or null for a command with no display (`rename`, `show-all`, `rule-set`, `rule-remove`, `prefer`). `send --window` also gives null when the window ends up parked (Issue 09).
- `focusOnly` is true when `switch` named a workspace that another display shows. As with the hotkey, focus moves there and no window moves. `display` is then that other display. `koko focus` also replies `focusOnly: true`, with the window's display (Issue 14).
- `messages` holds lines from the command layer first, then the core's HUD texts for the command, for example "No zone 4". The HUD still shows the core's texts, as it does for the hotkey. The command-layer lines are informational and the HUD never shows them: `delete`'s destination line (Issue 06), the "Zone ids changed" line of `template` and `variant` (Issue 08) and of `variant-delete` when it deletes the active variant (Issue 12), and `seat`'s open-window line (Issue 13).
- `workspace` is `{"id", "number", "name"}` for `new`, and null otherwise.
- The client prints a warning on stderr when `app` differs from its own build.

**Error codes and exit codes.** The JSON code is the contract. The exit code groups codes for shells.

| Exit | Codes |
|---|---|
| 0 | ok, no-op included |
| 1 | `koko state` fell back to `state.json`, and the file is missing, unreadable or undecodable (unchanged) |
| 2 | usage, decided by the client before any connection: unknown command or flag, missing argument, blank name or bundle id, `delete` or `variant-delete` without `--yes` |
| 3 | `no_such_workspace`, `no_such_display`, `no_such_zone`, `no_such_template`, `no_such_variant`, `no_such_window`, `ambiguous` |
| 4 | `not_trusted`, `not_ready`, `refused` (with a reason), `shutting_down` |
| 5 | `revision_conflict` |
| 69 | `not_running` (no socket, or connection refused), `not_responding` (no reply within 5 s), `protocol_mismatch`, `path_too_long` (the socket path is longer than 103 bytes) |

**Busy states.** A command acts as the same hotkey does. The CLI adds no `busy` refusal for a drag in progress, an open prompt (the name prompt, or the Engine's rename, template, variant or hotkey-recording prompts) or a pending desk re-assert: its Events go through the reducer exactly as the hotkey's do. If the reducer closes the name prompt on a switch, a CLI `switch` closes it too. If it ignores the event during a drag, the reply is `ok: true, changed: false`. Nothing is queued (owner answer, 2026-11-23).

**Revision.** An in-memory counter on the Engine. After each loop step, the Engine builds a revision key and bumps the counter by one when the key differs from the last one. A loop step is an event, the landed parks folded in before it, or a request. The key is the read model built with no titles, no app names and no live fields (no focused display, trust, revision or pid). So a title change or a click never invalidates `--if-rev`, and any change to membership, placement, zones, names, the shown workspaces, show all, the active variant, any variant's zones or seats, or a window's left-alone mark does. Templates, app rules and preferred displays are settings and not in the read model, so writing them never moves the revision; on those commands `--if-rev` guards only what they resolved from the desk, and two writers of the same key are last-writer-wins, as in the Settings window. Build mode is not in the read model, so ending it alone does not move the revision. `--if-rev R` is checked inside the loop, immediately before the request is resolved, so the check and the change are atomic.

**`koko ping`.** It needs no trust and no launch:

```json
{"app":"0.4.0 (57)","ok":true,"pid":68444,"protocol":1,"ready":true,"revision":"68444:13","trust":"trusted"}
```

**`koko state`.** It prints the read model (`docs/spec/koko-state.md`) at schema 6. Every schema 5 key stays. Schema 6 adds:

- at the top level: `source` (`"live"` or `"file"`), `revision`, `pid`, `ready` (`state.isLaunched`, which turns true once the first `launched` event has given koko its workspaces), `trust` (`"trusted"`, `"untrusted"` or `"revoked"`) and `focusedDisplay` (a display key);
- `showingAll` (`desk.view == .showingAll`), from both sources;
- `windows[].key` and `windows[].leftAlone`;
- `windows[].windowID` and `windows[].pid`: the CoreGraphics window id and app pid of the window's live binding, from both sources and outside the revision key (owner request for the [real-e2e plan](../real-e2e/spec.md), Issue 03);
- `zones[].number`;
- `displays[].name`: the name macOS gives the display, or null. It is a live field, outside the revision key;
- each workspace's `variants`: `[{"active", "name", "number", "zones"}]` in variant order, `number` 1-based. `zones` lists the variant's zones for the current display configuration in layout order, each `{"accordion", "apps", "height", "number", "width", "x", "y"}` with `apps` the seated bundle ids, and is `[]` for a variant with no layout there. A variant zone has no `id` and no `display`.

From the file, `revision`, `pid`, `trust`, `focusedDisplay` and `displays[].name` are null. They exist only in the running app, and koko never saves the focused display.

The output stays pretty-printed JSON with sorted keys and a trailing newline, and stdout stays pure JSON (`scripts/smoke/kk.py` parses it). When the socket is absent or refuses the connection, `koko state` reads `state.json` as today and writes one line on stderr saying so. When koko accepts the connection but does not answer within 5 s, `koko state` exits 69 and does not fall back, so a hung app never looks like a stale desk.

**`koko templates`.** It prints a JSON array of templates, each `{"builtIn", "name", "zones"}`, with `zones` in the variant zone shape without `apps`: the built-ins first (`BuiltInTemplates.all`), then the owner's. The `choices` of `no_such_template` stay names.

**`koko rules`.** It prints `{"appRules": [{"app", "workspace"}], "preferredDisplays": [{"display", "workspace"}]}` from the running app's settings, app rules in rule order and preferred displays by workspace number (Issue 11).

**Socket.** `~/Library/Application Support/dev.diegorv.koko-spaces/socket/koko.sock`.

- The `socket/` folder is created with mode 0700, and the socket file gets 0600. The server closes any connection whose peer uid (`getpeereid`) is not its own.
- One request per connection: a single JSON line of at most 64 KiB, then a single reply line, then close. The server drops a client that sends nothing within 2 s.
- A path longer than 103 bytes is refused. The app logs it and does not listen, and the CLI says `socket path too long`.
- The listener starts after the single-instance check and is not trust-gated.
- At start, the server probes an existing socket file with `connect`. A refused connection means a stale file from a crash, so the server unlinks it and replaces it. An accepted connection means another server owns the path, so the server leaves it alone and logs that.
- The socket is closed and unlinked when termination begins.

## Premises checked against the code

Checked on 2026-11-23, on main at e4cd69e.

| Premise | Result |
|---|---|
| A socket or a request/reply path exists | No. `Engine.send` is fire-and-forget (`Sources/KokoPlatform/Engine/Engine.swift:201-202`), and no socket code exists in Sources |
| The reducer says when it refuses | No. `handle(_:)` returns only `[Effect]` (`WorkspaceState+Handle.swift:17`). Refusals return `[]`, and a few become `.announce` texts |
| A revision exists | No. The bar's compare-before-post (`Engine+RuntimeState.swift:94-120`) is the precedent for comparing projections |
| The read model covers several displays | Yes, at schema 5 (`ReadModel.swift:141`): `displays[]` with `activeWorkspace`, and `display` on windows and zones. It has no focused display, revision, trust or window key |
| "Main display only" (cli-control) holds | No. Workspaces are one pool, each display shows one, and hotkeys act on the transient focused display (ADR-0010). Only app rules read a preferred display (ADR-0011) |
| D1's preset is a template with apps | No longer. The preset landed as a variant's seats (daily-workflow-gaps Issue 04, resolved): seats are recorded live, with no save step, and a variant change arranges every window to its seat (`activateVariant`). Templates stay zones only (MVP 02 "Your own templates"). So `koko variant` is the preset apply, and roadmap decision 4b's "a template with apps replaces members" does not apply |
| Roadmap decision 9-order's "the CLI starts with both" template apply and `save` holds | Yes, by the owner's answer of 2026-11-23. 9-order tied `save` to D1's template with apps. Templates are now zones only and the preset is a variant's live seats (row above), so `koko save <name>` saves the focused display's zones as a user template. It joins Issue 08 |
| koko can launch an app (D2, roadmap decision 2) | No. `Effect` has no launch case (`Sources/KokoCore/Events/Effect.swift`), and `closedAppPolicy` is stored but never read. D2 holds with no work. A future launch effect must never be reachable from a CLI command. The archived prerequisite "a switch knows where it came from" is not needed |
| Template and variant apply work outside build mode | No. `chooseTemplate` is a no-op unless `display == desk.buildDisplay` (`WorkspaceState+BuildMode.swift:67-68`). `chooseVariant` needs the build display (`WorkspaceState+Variants.swift:110-113`, through `workspaceOnBuildDisplay`) |
| `newWorkspace` can create a named workspace in one step | No. It opens the name prompt and enters build mode (`WorkspaceState+Switch.swift:64-85`). The minting is already its own function, `mintWorkspace` (`:91-103`) |
| Among the events a command needs, only `switchToNumber`, `delete` and the build-mode events take a display | Yes (`Event.swift`). `switchTo(WorkspaceID)` has one non-test producer, the status menu (`StatusMenuModel.swift:88`) |
| `sendFrontWindow` refuses during show all | No. It sends, parks nothing and focuses nothing (`WorkspaceState+Send.swift:33-37`). `putFrontWindowInZone` does refuse during show all (`WorkspaceState+Zone.swift:12-13`) |
| `isLaunched` means the launch finished | It means `!workspaces.isEmpty` (`WorkspaceState.swift:106`), which turns true when `launched` is handled |
| `koko` is bundled and linked onto `PATH` | Yes. `scripts/bundle.sh` copies it to `Contents/MacOS/koko`, and `scripts/install.sh` links `~/.local/bin/koko` |

## User Stories

1. As the owner, I want a Raycast command that runs `koko switch 2 --display main`, so that I can switch a chosen display from the launcher and get an error when workspace 2 does not exist.
2. As the owner, I want `koko send 3` and `koko zone 2` to do what ⌃⌥⌘⇧3 and ⌃⌥⌘F2 do, so that scripts can repeat my daily moves.
3. As a script, I want stable exit codes and silent success, so that `koko switch 2 && …` composes.
4. As an agent, I want `koko state` to return the live desk with a revision, trust, readiness, the focused display, window keys and zone numbers, so that I can plan without guessing.
5. As an agent, I want each command to tell me whether it changed anything, which display it used, and, when it was refused, why and what the valid choices are, so that I can verify and recover.
6. As an agent, I want `--dry-run` and `--if-rev` on every mutation, so that I can check a plan and never act on a desk that changed under me.
7. As an agent, I want to apply a template or a variant to a display without build mode, save a display's zones as a template, and create a named workspace in one step, so that I can build a layout from a terminal.
8. As an agent, I want to send a window that is not in front to a workspace, and put it in a zone, by its key and without taking the keyboard, so that I can arrange windows from my terminal.
9. As the owner, I want `koko --help` and `koko state` to work with koko closed, so that the tool never looks broken.
10. As the owner, I want only my own user to reach the socket, so that the CLI does not widen what other processes on the Mac can do.
11. As the owner, I want a Claude Code skill that teaches agents this loop, so that a session can arrange my desk without being taught each time.
12. As an agent, I want to read every variant's and template's zones, and to set app rules, preferred displays, variants and seats, so that I can author a preset and not only apply one a person built.

## Implementation Decisions

- **Pure parts in KokoCore** (Foundation only, SW-14; deterministic, SW-43):
  - `CommandRequest` and `CommandReply`: Codable, encoded on one line with `.sortedKeys`, with exact-JSON tests.
  - `CommandParser`: argv in; a request, help or a usage error out; no I/O.
  - `CommandErrorCode`: a `String`, `Codable`, `CaseIterable` enum with a case for every reply error code in the table, mapped to its exit code by one switch with no default (SW-40, Issue 04).
  - `CommandResolver`: takes the request, `WorkspaceState` and a small context (templates, app rules and preferred displays) and returns `[Event]`, command-layer messages and a `CommandResolution` (the display it chose, `focusOnly`, `workspace`), or a `CommandError` with choices. It checks up front what the reducer refuses silently: an unknown workspace, display, zone, template, variant or window; a refused delete (`deleteDestination` is nil); a blank name; no front window; a left-alone window; show all for `zone`; a window not on screen for `zone --window` and `focus`.
  - `KokoCommand.run` keeps its closure-injection shape and gains an `ask` closure that returns a reply, `notRunning` or `notResponding`.
- **Platform parts in KokoPlatform:**
  - `CommandSocketPath`: one path builder shared by the app and the CLI. Like `LiveRuntimeStateFile`, it takes the folder as a parameter, so tests use a short temp path.
  - `LiveCommandSocketServer`: raw POSIX (`socket`, `bind`, `listen`, `accept`), because the peer uid check needs the fd and Network.framework hides it. The blocking `accept` and line read run on one dedicated thread, which feeds one ordered `AsyncStream` (SW-3, SW-7). A main-actor task consumes the stream, asks the Engine and writes the reply. The server is not a `Service`: services are trust-gated, and the socket must answer while koko is untrusted.
  - `LiveCommandSocketClient`: blocking `connect`, `poll` and `read` with a 5 s deadline and `SO_NOSIGPIPE`, for the synchronous `KokoCLI.main`.
  - Nothing is ported from AeroSpace, whose socket lives in `/tmp` with no peer check and no frame cap, so ADR-0008 does not apply.
- **No new dependency.** The parser is hand-written. The package has no dependencies, and swift-argument-parser would be the first.
- **Engine request path** (Issue 02):
  - The stream element becomes an envelope holding either an `Event` or a request with its reply continuation. `send(_:)` keeps its signature.
  - `perform(_ request:) async -> EngineReply` enqueues a request. A mutation request carries an optional if-revision, a dry-run flag and a main-actor `resolve` closure from `WorkspaceState` to a resolution or a refusal. The resolution holds the events, command-layer `messages`, a caller payload that comes back in the reply, and an optional closure that refines the payload from the state before and after the events (Issue 02). Issue 04's `CommandResolution` (display, `focusOnly`, `workspace`) is that payload, and Issue 07 fills `workspace` through the refine closure.
  - The loop answers each request between events, in this order:
    1. for mutations, trust is `.trusted` and `state.isLaunched` is true, else `not_trusted` or `not_ready`;
    2. the if-revision matches, else `revision_conflict`;
    3. `resolve` runs against the current state;
    4. for a dry run, the events are handled on a copy (SW-13);
    5. for a real run, each event goes through `process(_:)` in turn, inside the same loop turn;
    6. the revision is bumped;
    7. the reply is sent after the last write.
  - A yield that is not `.enqueued` (after `finish()`) is answered `shutting_down` at once, so `perform` never hangs.
  - Effects are not awaited.
  - `didHandle` stays as it is, because the ADR-0005 order tests depend on it. The server never sends `.quit`.
  - Reads (`state`, and `ping`'s revision) are served on the loop too, so a read never pairs a new state with an old revision while a `persist` is pending.
  - The revision key needs a pure way to build the read model without titles or app names. App-name lookups never run on the loop for the key, for the same reason `BarSnapshot` is built inside its task (`Engine+RuntimeState.swift:94-120`).
- **Displays.**
  - `Event.switchTo` gains `display: DisplayID?`. As for `switchToNumber`, nil means the target display.
  - New core events: `applyTemplate(Template, on:)`, `applyVariant(Int, on:)`, `createWorkspace(name:display:)`, `sendWindow(WindowKey, to: WorkspaceID)` and `putWindowInZone(WindowKey, zone: Int)`. They have no build-mode guard and no prompt, and they reuse the existing rule bodies (`chooseTemplate`'s remap, `activateVariant`, `mintWorkspace`, `moveMember`, `snap`).
  - The existing events keep their guards and call the same code.
  - Issues 12-15 add unguarded twins of `addVariant`, `renameVariant` and `deleteVariant`, `seatApp(BundleID, zone:variant:on:)` and `unseatApp(BundleID, variant:on:)`, which address a variant's arrangement (zone 1-based, variant 0-based), `focusWindow(WindowKey)` and `swapShownWorkspaces(from: DisplayID, to: DisplayID)`. Issue 11 adds no event: it returns the existing `appRulesChanged`.
  - Each new event gets a branch in `RandomEvents` and `RandomEngineRun`, and the twelve invariants (`Invariant.swift`) keep holding.
- **Templates** come from `BuiltInTemplates.all` plus `settings.templates`. The Engine passes them to the resolver, and names are matched case-insensitively, as the build panel does.
- **What `koko state` becomes:** live first, with the file as fallback. `source` says which it used, and `--offline` skips the socket.
- **No launches** (D2, roadmap decision 2): no command produces an app launch, and today no effect can. This is a written rule for future `Effect` cases.
- **No ask rule, no terminal protection** (roadmap decision 11, D5). `delete --yes` and `variant-delete --yes` are the only confirmations, and a command may park the agent's own terminal.
- **Focus.** `switch`, `move-workspace`, and `send` and `zone` without `--window`, focus as their hotkeys do. `send --window` and `zone --window` move no keyboard focus. `koko focus` moves it on purpose (Issue 14). `rule-set`, `rule-remove`, `prefer`, `seat` and `unseat` move no window and no focus. `variant-add`, `variant-rename` and `variant-delete` move no focus, and only `variant-delete` of the active variant moves windows (Issue 12).
- **Verify gap.** A reply comes after the state write, not after the windows land, because effects are not awaited. A window left at its park point is only logged, and the read model has no field for it. The skill and `docs/spec/cli.md` state this limit.
- **Docs.**
  - Issue 01 creates `docs/spec/cli.md`, and each later Issue adds to it.
  - Issue 03 changes `docs/spec/koko-state.md`, its row in `docs/spec/README.md` (line 63, "Read-only") and the glossary's "Read model" entry.
  - Glossary entries for Command socket, Reply, Revision and Dry run are added in the Issue that introduces each term.

## Testing Decisions

- Test first: each listed behaviour has a test that fails before the change. Swift Testing (SW-19), sentence-named tests and `@Test(arguments:)` tables (SW-20), one suite per file (SW-42).
- KokoCoreTests cover the pure parts: the parser, the resolver, the wire types, the read model and the exit-code mapping, with exact-JSON strings and fixture A (the owner's two displays). Every new event is tested as `(state, event) -> (state, effects)`, with the invariants checked (SW-23).
- `KokoCommand.run` is tested with fake `ask` and `readStateFile` closures. Help and usage cases assert that neither closure is called.
- KokoPlatformTests cover the Engine request path on the main actor with the existing fakes (`FakeWindowSystem`, `FakeRuntimeStateFile` with a held write, `FakeTrustSource`, `FakeScheduler`, `CallLog`) (SW-22). They cover: the reply ordered after the write, the revision, a dry run that touches nothing, if-rev checked at handling time, `shutting_down`, untrusted and not ready.
- The real socket gets a few Live tests on a short temp path, `<temporaryDirectory>/k-<8 hex>/s.sock`, kept short for the 104-byte limit and removed with `defer`. They wait with a deadline, never a fixed sleep. One end-to-end test wires a real client and a real server to an Engine built from fakes, and asserts the reply and `FakeWindowSystem.calls`. It needs no display and no Accessibility.
- The owner checks the installed app, the two displays and the skill by hand (SW-24): see Release gate. Issues carry no manual-check boxes, because the relay agent cannot tick them. `scripts/smoke.sh cli` drives the installed app.

## Out of Scope

- An MCP server, a `watch` stream (`deskChanged` stays the only push), and moving the bar from `snapshot.json` to the socket.
- Launching or reopening apps (D2).
- Tiling-tree verbs, direction addressing, summon, focus-display and next-monitor commands (MVP 03 scope, ADR-0010 "not built"). A `move-workspace` verb with a required `--display` is Issue 15; `--display focused` is accepted as an explicit summon, because the caller typed it.
- Settings from the CLI: hotkeys, border, inset and accordion padding. Also renaming or deleting templates. In, by the owner's answers: saving and overwriting a template (`koko save`, `--overwrite`, Issue 08), app rules and preferred displays (Issue 11), and adding, renaming or deleting variants (Issue 12).
- `--wait`, an `affected` diff in replies, `apply plan.json` transactions, an exclusive-agent mode, swapping placements, free-frame placement, accordion marks, and turning build mode on or off. Focusing a window by key (Issue 14) and display names in the read model (Issue 03) are in, by the owner's answers.
- Zone geometry from the CLI (`zones set`, `template define`) waits for the zone-layout-editor feature. `explain --window`, template rename and delete, and a variant's remembered placements are deferred ([cli-additions-decision.md](work/cli-additions-decision.md)).
- Zone layout editing. The zone layout editor (ADR-0012) is a separate feature.

## Owner answers

The owner answered on 2026-11-23 ([work/owner-answers-2026-11-23.md](work/owner-answers-2026-11-23.md)). The Contract and Implementation Decisions state each answer as a fact; this list says where.

- **CLI commands skip the name prompt and build mode; the hotkeys keep them.** `koko new` creates the named workspace directly (`createWorkspace`, Issue 07). `koko template` and `koko variant` apply outside build mode (Issue 08).
- **`koko save <name>` is in** (roadmap decision 9-order, Premises). It saves the focused display's zones, with their accordion marks, as a user template through the Engine's template-save path (`UserSettings.saveTemplate`, then `writeSettings([.templates])`, as `Engine.confirmSaveTemplate` does), without its prompt or build-display guard (Issue 08).
- **`zone --window` records the app's seat**, as ⌃⌥⌘F-n does (OQ-12). A window whose workspace is not shown is refused; the agent switches first (Issue 09).
- **Busy states act as the hotkey does**, with no `busy` refusal (Contract, Busy states).
- **`send --window` and `zone --window` move no keyboard focus** (Implementation Decisions, Focus).
- **`koko state` falls back to `state.json`** when koko is not running (Contract, `koko state`).
- **The verify gap stays a stated limit**: no `--wait`, no stuck-window field (Implementation Decisions, Verify gap).
- **No `--display` means the focused display**, and a `switch` to a workspace another display shows moves focus only (ADR-0010; Contract, Display selector and Reply). Replaced by explicit-cli Issue 01 (2026-11-24): `--display` is required on every display-scoped command, and `--display focused` names the focused display.
- **Workspace selector**: number, `id:<n>` or name (Contract, Workspace selector).

A second round on the same day ([work/owner-answers-2026-11-23-cli-additions.md](work/owner-answers-2026-11-23-cli-additions.md)) took every proposal in [work/cli-additions-decision.md](work/cli-additions-decision.md), which follows [work/aerospace-cli-comparison.md](work/aerospace-cli-comparison.md):

- **Reads of what an agent applies:** every variant's zones and seats in `koko state`, and each template's zones in `koko templates` (Issues 03, 08).
- **Display names** in `koko state` (Issue 03).
- **`changed: true` for a settings write**, and **`koko save --overwrite`** (Issue 08).
- **App rules and preferred displays**, read and written (Issue 11); **variant add, rename and delete**, with `--yes` on delete (Issue 12); **seats with no window** (Issue 13); **focus by key** (Issue 14); **`move-workspace` with a required `--display`** (Issue 15).
- **Order:** Issues 11-15 run after Issue 10, and each adds its lines to the skill.

Engineering choices that are not owner calls are fixed in the Contract and Implementation Decisions: the revision key, the exit-code map, the POSIX socket with `getpeereid` (ADR-0013, Issue 01), the hand-written parser (SW-8: no dependency), and the skill's location (Issue 10).

## Release gate

Before the feature is called done, the owner checks the installed CLI by hand (SW-24), with every item on the same installed commit, recorded with the date in [work/release-gate.md](work/release-gate.md). A failure becomes a follow-up Issue. Items 1 and 3-5 can run once Issue 04 is installed; items 8-9 need Issue 10.

Before item 1: record the installed commit, `koko --version` and `koko ping`'s `app`. Back up `settings.json` (`cp -p` to `$TMPDIR`), because several commands write it (`zone`, `save`, `template`, `variant`, and the commands of Issues 11-13); at the end quit koko from its menu, copy it back, check `cmp` prints nothing and relaunch. Never close or quit Herdr or T3 Code; quit only apps the check launched. The displays are in `docs/decisions/mvp-03-scope.md` (arrangement A: MacBook main, AW2724HF above; arrangement B: AW main; lid closed: AW alone). MVP 03 Issue 17's hand check uses the same arrangements and can run alongside.

1. **Socket and ping.** `ls -ld` on `socket/` shows `drwx------`; `ls -l` on `koko.sock` shows `srw-------`; `koko ping` answers with exit 0. After quitting from the menu the socket file is gone; after `kill -9` and a relaunch, `koko ping` answers again (stale file replaced).
2. **Removed** (owner, 2026-11-24): Raycast asks for an account before it lets you add a script command, so it is no longer checked. The number stays so the other items keep theirs.
3. **Arrangement A.** `koko switch <n> --display '<key>'` on each display (quote the key: `#` starts a zsh comment). With `--display focused`, the command follows the focused display (`sleep 3; koko switch 2 --display focused --json`, click a window on the AW meanwhile; explicit-cli Issue 01 made `--display` required). A switch to the workspace the other display shows replies `focusOnly: true`.
4. **Arrangement B, then lid closed.** `koko state` lists the displays, and `--display 1` follows the main display.
5. **koko closed.** `koko --help` works, `koko ping` exits 69, `koko state` prints `"source": "file"`. With koko running, `koko state` shows `"source": "live"` and a revision that moves after ⌃⌥⌘2 and not after a click.
6. **Trust.** Before the Accessibility grant, or with it revoked, `koko ping` shows `trust` untrusted (or revoked) and `koko switch 2` exits 4.
7. **Busy states.** While a window is being dragged, `koko switch 3` from a second terminal does what ⌃⌥⌘3 does during a drag; with the new-workspace name prompt open, `koko switch 2` closes it as the hotkey does. Record both replies.
8. **Commands.** `send`, `zone`, `rename`, `delete --yes`, `show-all`, `new`, `template`, `variant` and `save` each do what the matching hotkey or panel action does, and `--dry-run` moves nothing. `zone --window <key>` and `send --window <key>` move a window that is not in front without taking the keyboard. `rules`, `rule-set`, `rule-remove` and `prefer` (Issue 11): `koko rule-set <bundle id of an app the check launched> <n>` shows on the Settings window's Apps page at once, and that app's next new window opens in workspace n; `koko prefer <n> '<key>'` shows on the Displays page; `koko rules` prints both; a `--dry-run` of each leaves `settings.json` byte for byte as it was (`cmp`). Issue 12: `variant-add`, `variant-rename` and `variant-delete --yes` do what the panel's New variant…, Rename… and Delete… do, outside build mode and on the display named, and `variant-delete` without `--yes` exits 2. `seat` and `unseat` (Issue 13): `seat <bundle-id> <n> --variant <m>` moves no window and `koko state` shows the app in that variant's `zones[].apps`; with a window of that app parked in a hidden workspace, `koko variant <m>` then gathers it into zone n; `unseat` removes the seat. `koko focus <key>`, run from a terminal on the MacBook for a window shown on the AW2724HF (arrangement A), raises that window and the keyboard moves to it; record whether macOS refused the activation (Issue 14). `move-workspace` (Issue 15): on arrangement A, `koko move-workspace <n> --display '<key>'` swaps the two displays' workspaces as ⌃⌥⌘→ does, puts a hidden workspace on the display named, and answers `changed: false` for a workspace that display already shows. Each of Issues 11-15 adds its commands to this item, checked on the commit that includes it.
9. **Smoke and skill.** `scripts/smoke.sh setup`, `cli`, `desk_check`, `teardown` pass in that order. A fresh Claude Code session with the skill (confirm where `install.sh` linked it) arranges a workspace with `koko` only: reads the state, dry-runs, applies a variant, places a window by key, verifies. The transcript shows `--dry-run` and `--if-rev`, no synthesised hotkeys, no app launched.
10. **Bar.** The bar still updates when the CLI switches a workspace (`deskChanged` unchanged).

## Tickets

In [`issues/`](issues/), numbered in the order they can run:

| # | Issue | Blocked by | Status |
|---|---|---|---|
| 01 | koko ping answers over a per-user socket | none | ready-for-agent |
| 02 | The Engine answers a request after the state is written, with a revision | none | ready-for-agent |
| 03 | koko state reads the live desk with a revision | 01, 02 | ready-for-agent |
| 04 | koko switch switches a display, with --dry-run and --if-rev | 03 | ready-for-agent |
| 05 | koko send and koko zone move the front window | 04 | ready-for-agent |
| 06 | koko rename, koko delete and koko show-all | 04 | ready-for-agent |
| 07 | koko new creates a named workspace without the prompt | 04 | ready-for-agent |
| 08 | koko template, koko variant and koko save work without build mode | 04 | ready-for-agent |
| 09 | koko send and koko zone move a window by its key | 05 | ready-for-agent |
| 10 | A Claude Code skill teaches agents the koko loop | 05, 06, 07, 08, 09 | ready-for-agent |
| 11 | koko rules, rule-set, rule-remove and prefer read and write app rules and preferred displays | 08, 10 | ready-for-agent |
| 12 | koko variant-add, variant-rename and variant-delete work without build mode | 08, 10 | ready-for-agent |
| 13 | koko seat and koko unseat seat an app in a zone without a window | 03, 08, 10 | ready-for-agent |
| 14 | koko focus brings a window forward by its key | 09, 10 | ready-for-agent |
| 15 | koko move-workspace puts a workspace on a display | 04, 10 | ready-for-agent |

- 01 (the socket and `koko ping`) and 02 (the Engine request path) share no code and can run in parallel.
- 03 needs both, and gives a live `koko state`.
- 04 is the first mutation, with `--dry-run` and `--if-rev`. Once 04 is installed, the owner can call `koko switch` from Raycast.
- 05, 06, 07 and 08 each need only 04, and can run in any order.
- 09 needs 05, because it adds `--window` to the same `send` and `zone` commands.
- 10 needs 05-09.
- After 10, the owner runs the Release gate.
- 11-15 come after 10 and are independent of each other. Suggested order: 11, 12, 13, 14, 15. Each adds its commands to `docs/spec/cli.md` and to the skill.

Issues 04, 07, 08, 09, 12, 13, 14 and 15 change `Event` and edit `Tests/KokoCoreTests/Support/RandomEvents.swift` and `Tests/KokoCoreTests/RandomSequenceTests.swift`. They conflict with each other, and the relay runs them one at a time. Issue 04 adds the one `RandomEngineRun` input that drives CLI requests through `perform`; Issues 07, 08, 09 and 11-15 add only `RandomEvents` branches for their new events and extend that input's command choice. Issue 03 moves the read model to schema 6 and changes `docs/spec/koko-state.md`; if MVP 03 Issue 17's spec pass runs later, it should list schema 6.

Create the ledger with `/relay-lite:ledger cli-evolution`, never by hand. Each Issue cites the spec sections it needs, because the relay agent reads only the docs listed in `.agent-relay-lite/config.json` and the Issue itself.
