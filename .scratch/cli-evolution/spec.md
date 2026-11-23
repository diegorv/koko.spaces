# CLI evolution

Status: ready-for-agent

On 2026-11-23 the owner asked for a `koko` command that drives the running app: a functional CLI for scripts, Raycast and Claude Code agents. By the owner's own choice, this request reopens three earlier decisions:

- [MVP 02 scope](../../docs/decisions/mvp-02-scope.md) cut "a CLI that changes anything" (line 52) and kept `koko state` read-only, with no socket.
- The [cli-control spec](../archive/cli-control/spec.md) was archived, and this spec replaces it. Its research ([discovery.md](../archive/cli-control/discovery.md)) still stands where its "Corrections from the checker" section confirms it. This spec keeps that plan's transport, reply, revision, dry-run, if-rev and exit-code ideas. It drops these parts: the plan's order (MVP 02, then the template-with-apps slice, then a prerequisites batch), the prerequisites batch as a separate feature (Issues 02 and 03 here cover it), the premise that the CLI acts "on the main display only", and two v2 verbs, `build on|off` (see Out of Scope) and `save <name>` (see the Premises row on roadmap decision 9-order and owner decision 16).
- [Future candidates](../../docs/decisions/future-candidates.md) cut dry-run, revision guards, the exit-code table and the confirmation flag from a first CLI (its CLI row at line 98 and its CLI cut list at lines 154-157). The owner's 2026-11-23 definition of a functional CLI asks for them, so this feature keeps them.

It also takes up question 5 of the [aeroespace-fork spec](../aeroespace-fork/spec.md), which asked whether the owner wants an outside control surface for agents, Raycast or scripts. Option C left the question unanswered. This feature answers yes, built as a koko feature.

It contradicts no accepted ADR:

- [ADR-0005](../../docs/adr/0005-runtime-state-written-before-effects.md) is kept: a reply comes after the state write.
- [ADR-0009](../../docs/adr/0009-bar-bridge-before-the-cli.md) ordered the bar bridge first. The bridge has landed, and its contract (`snapshot.json`, `deskChanged`, `koko://switch`) does not change. ADR-0009 says the snapshot file "can go" once the CLI serves the same state (line 23). This feature does not take that step.
- [ADR-0010](../../docs/adr/0010-a-workspace-per-display.md) and [ADR-0011](../../docs/adr/0011-a-workspace-may-prefer-a-display.md) replace the archived spec's "main display only" premise, and this spec follows them.
- ADR-0013, written by Issue 01, records the socket transport. ADR-0012 belongs to other work.

The owner's decisions D1-D5 and the roadmap decisions named in the archived spec apply as written. Where code that landed since changes what a decision means, the Premises table says so.

## Problem Statement

Today koko can be driven only by its hotkeys, its menu, dragging, and one URL (`koko://switch?number=N`, with an optional `display`). A script or a Raycast command can use the URL to switch by number on a display, and can do nothing else. The URL gets no answer: it is fire-and-forget, and a refused switch is silent.

An agent can read `state.json` through `koko state`. That output can lag the live desk, because koko writes a title-only change 3 s late. It does not show the focused display, trust or window keys. To act, the agent can only synthesise key presses and drags, and the release gate showed that this is fragile: macOS ignores synthetic ⌘Tab, launcher panels lose keys, and drags land on toolbar buttons. Nothing tells a caller whether a command changed anything, or whether it was refused and why.

## Solution

- The running app listens on a per-user Unix socket. The `koko` binary is already in the bundle, and `scripts/install.sh` links it onto `PATH`. The binary sends one request per connection and gets one structured reply.
- Every request goes through the Engine's serial loop, reads included. A mutation is checked first: trust, ready, busy and `--if-rev`. A pure resolver in KokoCore then turns it, against the current state, into Events or into a refusal with the valid choices. The Engine handles those Events exactly as it handles a hotkey's. The reply comes after the state write and says whether anything changed, the new revision and the display used.
- `koko state` asks the running app for the live read model, which carries a revision. When koko is not running, it falls back to `state.json` as today and says so.
- `--dry-run` and `--if-rev` work on every mutation, starting with the first one (`switch`).
- The daily commands are `switch`, `send`, `zone`, `rename`, `delete`, `show-all`, `new`, `template` and `variant`. Windows can also be addressed by key, and a Claude Code skill teaches agents the loop.
- Help, usage errors and `--version` never connect, so they work with koko closed.

## What exists and what it becomes

| Piece | Today | After this feature |
|---|---|---|
| `Engine.send(_:)` | Fire-and-forget, the only way in | Unchanged, for hotkeys, the menu, the pointer and the URL. `perform` sits next to it on the same stream (Issue 02) |
| `didHandle`, `queuedEventCount` | Test seams | Unchanged |
| `ReadModel` (schema 5, already `Equatable`) | Built only from `state.json` by the offline `koko state` | Schema 6. The same type serves the socket and the file, and live-only fields are null from the file. It also gains `showingAll`, each workspace's `variants` and `windows[].leftAlone` (Issue 03). With titles, app names and live fields stripped, it is also what the revision compares (Issue 02) |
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

Every mutation also takes: --json, --dry-run, --if-rev <revision>
ping, state and templates always print JSON and take no --json (a usage error).
Every command takes: --help (works without koko running). koko --version prints the client build offline.
```

- Without `--window`, `send` and `zone` act on the front window of the focused display, as ⌃⌥⌘⇧N and ⌃⌥⌘F-n do. "Front window" means the window koko's own focus tracking last saw focused. From Raycast, that is the window the owner was using. From a terminal, it is the terminal, if koko tracks it. These two commands take no `--display`.
- `delete` without `--yes` is a usage error unless it is a `--dry-run`. No other command asks for confirmation (roadmap decision 11, which supersedes D4).
- To leave show all, use `koko switch`, because the core has no "show all off" event.

**Workspace selector.**

- `1`...`9` is a workspace number.
- `id:<n>` is a workspace id as `koko state` prints it. It is the only way to reach an unnumbered workspace (OQ-7) or a workspace whose name is all digits.
- Anything else is a name, matched exactly and case-insensitively. A name that two workspaces share is `ambiguous`.

**Display selector.**

- `focused` is the default. It is the display a hotkey would act on, `focusedDisplay ?? main` (`WorkspaceState.targetDisplay`, ADR-0010), resolved inside the loop when the request runs.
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
- `changed` is true when the revision moved, or, with `--dry-run`, when it would move. A no-op, such as switching to the workspace already shown, is `ok: true, changed: false`.
- `display` is the display the command acted on, or null for a command with no display (`rename`, `show-all`). `send --window` also gives null when the window ends up parked (Issue 09).
- `focusOnly` is true when `switch` named a workspace that another display shows. As with the hotkey, focus moves there and no window moves. `display` is then that other display.
- `messages` holds lines from the command layer first, then the core's HUD texts for the command, for example "No zone 4". The HUD still shows the core's texts, as it does for the hotkey. The command-layer lines are informational and the HUD never shows them: `delete`'s destination line (Issue 06) and the "Zone ids changed" line of `template` and `variant` (Issue 08).
- `workspace` is `{"id", "number", "name"}` for `new`, and null otherwise.
- The client prints a warning on stderr when `app` differs from its own build.

**Error codes and exit codes.** The JSON code is the contract. The exit code groups codes for shells.

| Exit | Codes |
|---|---|
| 0 | ok, no-op included |
| 1 | `koko state` fell back to `state.json`, and the file is missing, unreadable or undecodable (unchanged) |
| 2 | usage, decided by the client before any connection: unknown command or flag, missing argument, blank name, `delete` without `--yes` |
| 3 | `no_such_workspace`, `no_such_display`, `no_such_zone`, `no_such_template`, `no_such_variant`, `no_such_window`, `ambiguous` |
| 4 | `not_trusted`, `not_ready`, `busy`, `refused` (with a reason), `shutting_down` |
| 5 | `revision_conflict` |
| 69 | `not_running` (no socket, or connection refused), `not_responding` (no reply within 5 s), `protocol_mismatch`, `path_too_long` (the socket path is longer than 103 bytes) |

**Busy.** Every mutation is refused with `busy` in three cases (Issue 04):

- while a drag is in progress (`state.drag != .idle`);
- while any prompt is open: the new-workspace name prompt (`state.namePrompt`), or the Engine's `renaming`, `isNamingTemplate`, `renamingTemplate`, `isNamingVariant`, `renamingVariant` or `isRecordingHotkey`;
- while a desk re-assert is pending (`state.isDeskReassertPending`).

`template` and `variant` add a fourth case: build mode on a display other than the one named (Issue 08, ADR-0012). Build mode on the named display is allowed, and `switch` and `new` end build mode instead of refusing.

The command is never queued. The agent reads the state again and retries.

**Revision.** An in-memory counter on the Engine. After each loop step, the Engine builds a revision key and bumps the counter by one when the key differs from the last one. A loop step is an event, the landed parks folded in before it, or a request. The key is the read model built with no titles, no app names and no live fields (no focused display, trust, revision or pid). So a title change or a click never invalidates `--if-rev`, and any change to membership, placement, zones, names, the shown workspaces, show all, the active variant or a window's left-alone mark does. Build mode is not in the read model, so ending it alone does not move the revision. `--if-rev R` is checked inside the loop, immediately before the request is resolved, so the check and the change are atomic.

**`koko ping`.** It needs no trust and no launch:

```json
{"app":"0.4.0 (57)","ok":true,"pid":68444,"protocol":1,"ready":true,"revision":"68444:13","trust":"trusted"}
```

**`koko state`.** It prints the read model (`docs/spec/koko-state.md`) at schema 6. Every schema 5 key stays. Schema 6 adds:

- at the top level: `source` (`"live"` or `"file"`), `revision`, `pid`, `ready` (`state.isLaunched`, which turns true once the first `launched` event has given koko its workspaces), `trust` (`"trusted"`, `"untrusted"` or `"revoked"`) and `focusedDisplay` (a display key);
- `showingAll` (`desk.view == .showingAll`), from both sources;
- `windows[].key` and `windows[].leftAlone`;
- `zones[].number`;
- each workspace's `variants`: `[{"active", "name", "number"}]` in variant order, `number` 1-based.

From the file, `revision`, `pid`, `trust` and `focusedDisplay` are null. They exist only in the running app, and koko never saves the focused display.

The output stays pretty-printed JSON with sorted keys and a trailing newline, and stdout stays pure JSON (`scripts/smoke/kk.py` parses it). When the socket is absent or refuses the connection, `koko state` reads `state.json` as today and writes one line on stderr saying so. When koko accepts the connection but does not answer within 5 s, `koko state` exits 69 and does not fall back, so a hung app never looks like a stale desk.

**`koko templates`.** It prints a JSON array of template names: the built-ins first (`BuiltInTemplates.all`), then the owner's.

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
| Roadmap decision 9-order's "the CLI starts with both" template apply and `save` holds | Not as written. 9-order tied `save` to D1's template with apps, so `save` meant saving the active workspace with its apps. Templates are now zones only, and the preset is a variant's live seats (row above), so "born with save" now means only "save a zone layout". The default (owner decision 16: not built) departs from 9-order, and the owner must confirm it. If the owner wants 9-order as written, `koko save <name>` joins Issue 08 |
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
7. As an agent, I want to apply a template or a variant to a display without build mode, and to create a named workspace in one step, so that I can build a layout from a terminal.
8. As an agent, I want to send a window that is not in front to a workspace, and put it in a zone, by its key and without taking the keyboard, so that I can arrange windows from my terminal.
9. As the owner, I want `koko --help` and `koko state` to work with koko closed, so that the tool never looks broken.
10. As the owner, I want only my own user to reach the socket, so that the CLI does not widen what other processes on the Mac can do.
11. As the owner, I want a Claude Code skill that teaches agents this loop, so that a session can arrange my desk without being taught each time.

## Implementation Decisions

- **Pure parts in KokoCore** (Foundation only, SW-14; deterministic, SW-43):
  - `CommandRequest` and `CommandReply`: Codable, encoded on one line with `.sortedKeys`, with exact-JSON tests.
  - `CommandParser`: argv in; a request, help or a usage error out; no I/O.
  - `CommandErrorCode`: a `String`, `Codable`, `CaseIterable` enum with a case for every reply error code in the table, mapped to its exit code by one switch with no default (SW-40, Issue 04).
  - `CommandResolver`: takes the request, `WorkspaceState` and a small context (templates, Engine prompt flags) and returns `[Event]`, command-layer messages and a `CommandResolution` (the display it chose, `focusOnly`, `workspace`), or a `CommandError` with choices. It checks up front what the reducer refuses silently: an unknown workspace, display, zone, template, variant or window; busy; a refused delete (`deleteDestination` is nil); a blank name; no front window; a left-alone window; show all for `zone`.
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
  - Each new event gets a branch in `RandomEvents` and `RandomEngineRun`, and the twelve invariants (`Invariant.swift`) keep holding.
- **Templates** come from `BuiltInTemplates.all` plus `settings.templates`. The Engine passes them to the resolver, and names are matched case-insensitively, as the build panel does.
- **What `koko state` becomes:** live first, with the file as fallback. `source` says which it used, and `--offline` skips the socket.
- **No launches** (D2, roadmap decision 2): no command produces an app launch, and today no effect can. This is a written rule for future `Effect` cases.
- **No ask rule, no terminal protection** (roadmap decision 11, D5). `delete --yes` is the only confirmation, and a command may park the agent's own terminal.
- **Focus.** `switch`, and `send` and `zone` without `--window`, focus as their hotkeys do. `send --window` and `zone --window` move no keyboard focus.
- **Verify gap.** A reply comes after the state write, not after the windows land, because effects are not awaited. A window left at its park point is only logged, and the read model has no field for it. The skill and `docs/spec/cli.md` state this limit.
- **Docs.**
  - Issue 01 creates `docs/spec/cli.md`, and each later Issue adds to it.
  - Issue 03 changes `docs/spec/koko-state.md`, its row in `docs/spec/README.md` (line 63, "Read-only") and the glossary's "Read model" entry.
  - Glossary entries for Command socket, Reply, Revision and Dry run are added in the Issue that introduces each term.

## Testing Decisions

- Test first, with Swift Testing and sentence-named tests (SW-19, SW-20), one suite per file (SW-42).
- KokoCoreTests cover the pure parts: the parser, the resolver, the wire types, the read model and the exit-code mapping, with exact-JSON strings and fixture A (the owner's two displays). Every new event is tested as `(state, event) -> (state, effects)`, with the invariants checked (SW-23).
- `KokoCommand.run` is tested with fake `ask` and `readStateFile` closures. Help and usage cases assert that neither closure is called.
- KokoPlatformTests cover the Engine request path on the main actor with the existing fakes (`FakeWindowSystem`, `FakeRuntimeStateFile` with a held write, `FakeTrustSource`, `FakeScheduler`, `CallLog`) (SW-22). They cover: the reply ordered after the write, the revision, a dry run that touches nothing, if-rev checked at handling time, `shutting_down`, untrusted and not ready.
- The real socket gets a few Live tests on a short temp path, `<temporaryDirectory>/k-<8 hex>/s.sock`, kept short for the 104-byte limit and removed with `defer`. They wait with a deadline, never a fixed sleep. One end-to-end test wires a real client and a real server to an Engine built from fakes, and asserts the reply and `FakeWindowSystem.calls`. It needs no display and no Accessibility.
- The owner checks the installed app, Raycast, the two displays and the skill (SW-24, Issue 11). `scripts/smoke.sh cli` drives the installed app.

## Out of Scope

- An MCP server, a `watch` stream (`deskChanged` stays the only push), and moving the bar from `snapshot.json` to the socket.
- Launching or reopening apps (D2).
- Tiling-tree verbs, direction addressing, summon, focus-display and next-monitor commands (MVP 03 scope, ADR-0010 "not built"). A `move-workspace` verb (⌃⌥⌘→/← exist as `moveShownWorkspace`) is a candidate for a follow-up.
- Settings from the CLI: hotkeys, app rules, preferred displays, border and inset. Also saving, renaming or overwriting templates, and adding, renaming or deleting variants.
- `--wait`, an `affected` diff in replies, `apply plan.json` transactions, an exclusive-agent mode, focusing a window by key, swapping placements, free-frame placement, accordion marks, display names in the read model, and turning build mode on or off.
- Zone layout editing. The zone layout editor (ADR-0012) is a separate feature.

## Owner decisions

Each question has a recommended default, and the Issues are written on that default. No Issue is `needs-info`, and the core path (Issues 01-04) depends on none of these answers. An owner answer that differs from the default changes only the Issues named.

1. **When a command has no `--display`, which display does it act on?** Default: the focused display (`focusedDisplay ?? main`), as a hotkey does under ADR-0010. It is resolved inside the loop when the request runs, and the reply names the display it used. The skill tells agents to always pass `--display` on two displays. (Issues 04, 07, 08)
2. **When koko is not running, does `koko state` fall back to `state.json` or fail?** Default: fall back as today, with `source: "file"`; null `revision`, `pid`, `trust` and `focusedDisplay`; and one line on stderr. `--offline` forces the file. Exit codes 0 and 1 keep their meaning, so `kk.py` and offline use keep working. An app that accepts the connection but stays silent gives exit 69, with no fallback. (Issue 03)
3. **What does the revision count?** Default: changes of the read model, leaving out window titles, app names, the focused display and the live fields (trust, pid). A title change or a click therefore never causes a `revision_conflict`. It is an opaque `<pid>:<counter>` token, kept in memory only, that restarts on every launch. (Issues 02, 03)
4. **During a drag, an open prompt (name, rename, template, variant, hotkey recording) or a pending desk re-assert, are mutations refused or queued?** Default: refused with `busy` (exit 4), never queued. Otherwise a CLI switch would close a prompt the owner is typing in, and a queued command could fire later without the owner knowing. `template` and `variant` are also `busy` while build mode is on another display. (Issues 04, 08)
5. **`koko switch` to a workspace already shown on another display: refuse it, or reproduce the hotkey's focus-only move?** Default: reproduce the hotkey. Focus moves there, no window moves, and the reply has `focusOnly: true` with that display. A `move-workspace` verb is a follow-up candidate. (Issue 04)
6. **Exit-code map: keep 1 for `koko state` file errors and add 3, 4, 5 and 69?** Default: 0 for ok or no-op; 1 for a state-file fallback error (as today); 2 for usage; 3 for not found or ambiguous; 4 for not trusted, not ready, busy, refused or shutting down; 5 for a revision conflict; 69 for not running, not responding or a protocol mismatch. The JSON error code is the contract. (Issues 01, 04)
7. **Does `koko new` keep the name prompt and build mode, or create the workspace directly?** Default: create it directly with a new `createWorkspace` event: named (or "Workspace n"), shown on the display, with no prompt and no build mode. The hotkey keeps its prompt. (Issue 07)
8. **D1 asked for a template with apps, and roadmap decision 4b makes such an apply replace members. The preset landed as variant seats, and templates stay zones only. Is `koko variant` the preset apply, and does `koko template` need `--yes`?** Default: yes, `koko variant` is the preset apply. `koko template` needs no `--yes`, because a zones-only template moves no window out of the workspace. Only `delete` needs `--yes` (roadmap decision 11). (Issue 08)
9. **OQ-12: does `koko zone <n> --window <key>` count as a user intent that records a seat, and what happens to a window in a hidden workspace?** Default: yes, it records a seat, as ⌃⌥⌘F-n does. A window whose workspace is not shown is refused with "not shown", and the agent switches first. (Issue 09)
10. **Do `send --window` and `zone --window` move the keyboard focus, as the hotkeys do?** Default: no. They produce no focus effect, so the agent's terminal keeps the keyboard. The front-window forms and `switch` focus as their hotkeys do. (Issue 09)
11. **Workspace selector grammar: how are numbers, ids and all-digit names told apart?** Default: `1`...`9` is always a number. `id:<n>` is a workspace id, and the only way to reach an unnumbered workspace or an all-digit name. Anything else is a name, matched exactly and case-insensitively. A shared name gives `ambiguous`. (Issue 04)
12. **Transport: is POSIX `AF_UNIX` with a 0700 folder, a 0600 socket and a `getpeereid` uid check enough, or should koko port AeroSpace's Network.framework code or add a token file?** Default: POSIX `AF_UNIX` with `getpeereid`, in its own 0700 `socket/` folder inside koko's Application Support folder. Nothing is ported from AeroSpace (its socket is in `/tmp`, with no peer check and no frame cap). No token file. ADR-0013 records it. (Issue 01)
13. **Are arguments parsed by a hand-written parser or by the swift-argument-parser dependency?** Default: hand-written, in KokoCore. This keeps the package dependency-free, and keeps help and usage pure and testable offline. (Issue 01)
14. **Where does the Claude Code skill live, and how is it installed?** Default: the source is `skills/koko/SKILL.md` in the repo. `scripts/bundle.sh` copies it into `Contents/Resources/skills/koko/`, and `scripts/install.sh` links `${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills/koko` to the installed copy, as it links `~/.local/bin/koko`. The owner adds the allow rule and the sandbox socket path himself. (Issue 10)
15. **Verify gap: a reply comes after the state write, not after the windows land. Should this feature close the gap with `--wait` or a stuck-window field?** Default: no. It stays a stated limit in the skill and in `docs/spec/cli.md`. A bounded `--wait` would wait for every app's effect lanes, not just this request's. Revisit after the owner's check (Issue 11). (no Issue)
16. **Should the CLI save, rename or overwrite templates (the cli-control v2 `save`, roadmap decision 9-order's "born with save")?** Default: not in this feature. This departs from 9-order as written (see Premises), so the owner confirms it. The preset is the variant's seats, recorded live with no save step (UX-1), and saving a template is a settings path that runs outside the loop. Add it as a follow-up Issue if daily use asks for it. If the owner keeps 9-order as written instead, Issue 08 adds `koko save <name>`: it saves the focused display's zones as a user template with their accordion marks, through the Engine's existing template-save path: `UserSettings.saveTemplate` then `writeSettings([.templates])`, as `Engine.confirmSaveTemplate` does (`Sources/KokoPlatform/Engine/Engine+Templates.swift:18-26`), without its prompt and build-display guards. (Issue 08 only if the owner chooses it)
17. **How is this feature ordered against work in flight (daily-workflow-gaps Issues 18 and 19, MVP 03 Issue 17's spec pass)?** Default: Issues 01-03, 05 and 06 can start now. Run 04, 07, 08 and 09, which change `Event` in `RandomEvents` and `RandomSequenceTests`, after 18 and 19 merge, or rebase on them. If MVP 03 Issue 17's spec pass runs later, it lists read model schema 6. There is no formal cross-folder Blocked by. (Issues 04, 07, 08, 09)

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
| 08 | koko template and koko variant rearrange a display without build mode | 04 | ready-for-agent |
| 09 | koko send and koko zone move a window by its key | 05 | ready-for-agent |
| 10 | A Claude Code skill teaches agents the koko loop | 05, 06, 07, 08, 09 | ready-for-agent |
| 11 | Owner's check of the CLI on the machine | 10 | ready-for-human |

- 01 (the socket and `koko ping`) and 02 (the Engine request path) share no code and can run in parallel.
- 03 needs both, and gives a live `koko state`.
- 04 is the first mutation, with `--dry-run` and `--if-rev`. Once 04 is installed, the owner can call `koko switch` from Raycast.
- 05, 06, 07 and 08 each need only 04, and can run in any order.
- 09 needs 05, because it adds `--window` to the same `send` and `zone` commands.
- 10 needs 05-09.
- 11 is the owner's check on the machine. Its items 1-5 can run as soon as 04 is installed.

Issues 04, 07, 08 and 09 change `Event` and edit `Tests/KokoCoreTests/Support/RandomEvents.swift` and `Tests/KokoCoreTests/RandomSequenceTests.swift`, as daily-workflow-gaps Issues 18 and 19 do. Run them after those merge, or rebase on them. They also conflict with each other, and the relay runs them one at a time. Issue 03 moves the read model to schema 6 and changes `docs/spec/koko-state.md`; if MVP 03 Issue 17's spec pass runs later, it should list schema 6.

Create the ledger with `/relay-lite:ledger cli-evolution`, never by hand. Each Issue cites the spec sections it needs, because the relay agent reads only the docs listed in `.agent-relay-lite/config.json` and the Issue itself.
