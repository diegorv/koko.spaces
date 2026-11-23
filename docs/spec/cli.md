# koko CLI

The `koko` command asks the running app over a per-user socket and prints its reply, for scripts, Raycast and agents. Today three commands ask the app: `koko ping`; `koko state`, which falls back to the runtime state file when koko is not running and whose JSON is described in [koko state](koko-state.md); and `koko switch`, the first command that changes the desk, which sets the contract every later one reuses (selectors, reply, error and exit codes, `--json`, `--dry-run`, `--if-rev`, busy states). The decision behind the socket is [ADR-0013](../adr/0013-cli-over-a-per-user-socket.md), and the plan for the rest of the commands is `.scratch/cli-evolution/spec.md`.

## Behaviors

### koko ping

`core` · `tested`

`koko ping` sends `{"command":"ping","protocol":1}` and prints the reply on standard output as one line of JSON with sorted keys and a trailing newline, then exits 0:

```json
{"app":"0.4.0 (57)","ok":true,"pid":68444,"protocol":1,"ready":true,"revision":"68444:13","trust":"trusted"}
```

`app` is the app's version and build, as "<short version> (<build>)", `pid` the app's process id, `ready` whether koko has had its first launch (`state.isLaunched`), `revision` the Engine's revision token, `"<pid>:<n>"`, which agents pass back exactly as they got it, and `trust` one of `"trusted"`, `"untrusted"` and `"revoked"`. The app answers while untrusted and before its first launch. It reads readiness, trust and the revision in one read between two steps of its Engine's loop, so the three always match. Once koko is quitting, the reply is the error `shutting_down` (exit 4). `ping` always prints JSON and takes no flag: `koko ping --json` and `koko ping extra` are usage errors (exit 2).

When the reply's `app` differs from the client's own build, the client writes "koko: warning: koko <app> is running, and this is koko <own>" on standard error; the output and the exit status do not change. A client with no version of its own (a `swift run` build) prints no warning.

Evidence: `Sources/KokoCore/Command/CommandRequest.swift`, `Sources/KokoCore/Command/CommandReply.swift`, `Sources/KokoCore/ReadModel/KokoCommand.swift`, `Sources/KokoPlatform/Engine/Engine+ReadModel.swift` (`reply(to:app:)`), `Sources/KokoSpaces/KokoSpacesApp.swift`, `KokoCommandTests."ping prints koko's reply and exits 0"`, `EngineRequestTests."ping reads readiness, trust and the revision between two loop steps"`, `EngineRequestTests."a state read after finish gives nil and the socket answers shutting_down"`, `KokoCommandTests."a reply from another build prints a warning on stderr"`, `CommandReplyTests."a ping reply encodes as one sorted line"`, `CommandReplyTests."each trust reading has its own text"`, `CommandRequestTests."ping encodes as one sorted line with the protocol"`

### koko state

`core` · `tested`

`koko state` sends `{"command":"state","protocol":1}`. The app answers between two steps of its Engine's loop with the read model's text (`{"app":…,"ok":true,"protocol":1,"state":"…"}`), and the client prints that text as it is plus a newline, so the output is byte for byte what the file path prints, with `source: "live"`, the `revision`, `pid`, `trust` and `focusedDisplay`. When koko is not running (no socket file, or a refused connection) the client reads `state.json` instead and writes one line on standard error saying so; `koko state --offline` reads the file and never asks. When koko accepts the connection but does not reply within 5 s, or replies `protocol_mismatch`, the client exits 69 and reads no file. The keys, the fallback and its messages are in [koko state](koko-state.md).

Evidence: `Sources/KokoCore/ReadModel/KokoCommand.swift` (`liveState`), `Sources/KokoCore/Command/CommandParser.swift`, `Sources/KokoPlatform/Engine/Engine+ReadModel.swift`, `CommandRequestTests."state encodes as one sorted line with the protocol"`, `CommandReplyTests."a state reply carries the read model's text as it is"`, `KokoCommandTests."state prints the live read model when koko answers"`, `KokoCommandTests."state falls back to state.json with source file and a line on stderr when koko is not running"`, `KokoCommandTests."state --offline never asks koko"`, `KokoCommandTests."state with koko not responding exits 69 and reads no file"`, `LiveCommandSocketTests."state over the socket returns the engine's read model"`

### koko switch

`core` · `tested` · `multi-display`

```
koko switch <workspace> [--display <display>] [--dry-run] [--if-rev <revision>] [--json]
```

A switch does exactly what ⌃⌥⌘ and a digit does, on the display it names (see [Which display a switch acts on](switching-and-show-all.md#which-display-a-switch-acts-on)). The flags come in any order after `switch`. The client sends `{"command":"switch","display":…,"dryRun":…,"ifRevision":…,"protocol":1,"workspace":…}`, with `display` and `ifRevision` left out when not given; the selectors travel as typed and are resolved in the app, inside the Engine's loop, against the desk at that moment, because only the loop knows the current desk.

The app resolves the display first, then the workspace (`CommandResolver`). A numbered workspace becomes the hotkey's `switchToNumber(n, display:)`, any other `switchTo(id, display:)`, both on the resolved display, and the Engine handles that event as it handles the hotkey's. A workspace another display already shows moves the focus there and no window, as the hotkey does: the reply has `focusOnly: true`, and `display` is that other display. A switch to the workspace the display already shows re-asserts the desk and replies `ok: true, changed: false`.

Raycast: a script command calls the binary by its full path, since Raycast's `PATH` may not hold `~/.local/bin`:

```sh
#!/bin/sh
# @raycast.schemaVersion 1
# @raycast.title Workspace 2 on the main display
# @raycast.mode silent
~/.local/bin/koko switch 2 --display main
```

Success prints nothing, so Raycast shows nothing; `koko switch 9 --display main` with no workspace 9 exits 3 with "koko: No workspace 9" on standard error.

Evidence: `Sources/KokoCore/Command/CommandParser.swift` (`parseSwitch`), `Sources/KokoCore/Command/CommandResolver.swift`, `Sources/KokoPlatform/Engine/Engine+Command.swift`, `CommandParserTests."switch takes a workspace, a display and the mutation flags"`, `CommandParserTests."switch without a workspace, with an unknown flag or with --if-rev and no value is a usage error"`, `CommandRequestTests."switch encodes its selectors and flags as one sorted line"`, `CommandResolverTests."switch 2 resolves to switchToNumber on the focused display"`, `CommandResolverTests."an unnumbered workspace resolves to switchTo with its id and display"`, `CommandResolverTests."a workspace the other display shows resolves with focusOnly and that display"`, `EngineRequestTests."a switch is answered after state.json is written, with the new revision and the display used"`, `EngineRequestTests."a switch to a workspace the other display shows answers focusOnly and moves no window"`, `LiveCommandSocketTests."koko switch over the socket switches the desk and the windows get their restores"`

### Workspace and display selectors

`core` · `tested` · `multi-display`

A workspace is:

- `1`...`9`, a workspace number (exactly one digit);
- `id:<n>`, a workspace id as `koko state` prints it, the only way to reach an unnumbered workspace or one whose name is all digits;
- anything else, a name, matched exactly but without case. A name two workspaces share is `ambiguous`, with their `id:` selectors as choices.

An unknown workspace is `no_such_workspace`, with the selectors that exist as choices: each workspace's number, or `id:<n>` when it has none, the numbered ones first by number, then the others by id.

A display is:

- `focused`, the default: the display a hotkey acts on (`focusedDisplay ?? main`, ADR-0010), resolved when the request runs. With no main display known it is `no_such_display`;
- `main`, the main display;
- `1`...`n`, counting the displays in reading order (main first, then by x, then by y). The count shifts when the main display changes, for example when the lid closes;
- `<uuid>#<index>`, a display key as `koko state` prints it. Quote it in a shell: zsh keeps a `#` inside a word, but a `#` at the start of a word begins a comment, so write `koko switch 2 --display '37D8832A-2D66-02CA-B9F7-8F30A301B230#0'`.

A number, as a workspace id or a display ordinal, is plain ASCII digits: `+1`, `01` and `id:03` are not numbers, so they match nothing.

A display that is not connected, an ordinal out of range, or a malformed key is `no_such_display`, with the connected keys in reading order as choices. The CLI never relies on the core's silent fallback to the target display.

Evidence: `Sources/KokoCore/Command/CommandResolver.swift` (`display(_:in:)`, `workspace(_:in:)`), `CommandResolverTests."main, a reading-order ordinal and a key each name their display"`, `CommandResolverTests."an unknown number gives no such workspace with the selectors that exist"`, `CommandResolverTests."a display that is not connected gives no such display with the connected keys"`, `CommandResolverTests."a name is matched without case and a shared name is ambiguous"`, `CommandResolverTests."with no main display known, the focused display is no such display"`

### The reply of a command that changes the desk

`core` · `tested`

Without `--json`, a success prints nothing and an error prints `koko: <message>` on standard error. With `--json`, standard output gets the reply as one line of JSON, for successes and errors alike:

```json
{"app":"0.4.0 (57)","changed":true,"display":"37D8832A-2D66-02CA-B9F7-8F30A301B230#0","dryRun":false,"focusOnly":false,"messages":[],"ok":true,"protocol":1,"revision":"68444:13","workspace":null}
```

```json
{"app":"0.4.0 (57)","error":{"choices":["1","2","3","id:9"],"code":"no_such_workspace","message":"No workspace 7"},"ok":false,"protocol":1,"revision":"68444:12"}
```

- `changed` is whether the revision moved, or with `--dry-run` whether it would. The focused display is not in the revision, so a focus-only switch is normally `changed: false, focusOnly: true`. When it ends show all it is `changed: true`, because show all is in the read model and so in the revision. Ending build mode alone keeps `changed: false`: build mode is not in the read model.
- `revision` is the revision once the command was handled; an error reply from the app carries it too.
- `display` is the key of the display the command acted on, `focusOnly` is true when the switch only moved the focus, `messages` holds the command layer's lines first (which the HUD never shows; `switch` adds none) and then the core's HUD texts, which the HUD still shows. `workspace` is null for `switch`.

An error the client decides with no reply from the app (`usage`, `not_running`, `not_responding`, `path_too_long`, and `protocol_mismatch` when the reply's own `protocol` is not 1) still prints `koko: <message>` on standard error, and with `--json` among the arguments it prints `{"error":{"choices":[],"code":…,"message":…},"ok":false}` on standard output, with no `app`, `protocol` or `revision`. So an agent that parses standard output always gets one JSON object; this holds for `ping --json` and `state --json` too, which are usage errors. A reply whose error code the client does not know is handled as `protocol_mismatch`, since the app and the client ship in one bundle; it keeps the reply's `app`, `protocol` and `revision`, so with `--json` it prints as a reply, not in the client-decided shape.

Evidence: `Sources/KokoCore/Command/CommandReply.swift`, `Sources/KokoCore/ReadModel/KokoCommand.swift` (`answer`, `clientError`), `CommandReplyTests."a mutation reply encodes every key, null included, as one sorted line"`, `CommandReplyTests."an Engine's error reply carries the revision"`, `CommandReplyTests."an error code the client does not know decodes as a protocol mismatch"`, `KokoCommandTests."success prints nothing, --json prints the reply, an error prints its message on stderr"`, `EngineRequestTests."a focus-only switch that ends show all says changed"`

### Error codes and exit codes

`core` · `tested`

The JSON code is the contract; the exit code groups codes for shells.

| Exit | Codes |
| --- | --- |
| 0 | ok, no-op included |
| 1 | `koko state` fell back to `state.json`, and the file is missing, unreadable or undecodable |
| 2 | `usage`, decided before any connection: an unknown command or flag, a missing workspace, a second workspace, `--display` or `--if-rev` with no value |
| 3 | `no_such_workspace`, `no_such_display`, `no_such_zone`, `no_such_template`, `no_such_variant`, `no_such_window`, `ambiguous` |
| 4 | `not_trusted`, `not_ready`, `refused`, `shutting_down` |
| 5 | `revision_conflict` |
| 69 | `not_running`, `not_responding`, `protocol_mismatch`, `path_too_long` |

Each reply code maps to its exit status in one switch with no default, so a new code does not compile until it has one. `not_running` and `not_responding` are not reply codes: no reply carries them.

Evidence: `Sources/KokoCore/Command/CommandErrorCode.swift`, `Sources/KokoCore/Command/CommandTransportResult.swift`, `KokoCommandTests."each error code maps to its exit code"`

### --dry-run and --if-rev

`core` · `tested`

Both go to the Engine's request path unchanged, so every later command that changes the desk gets them. The Engine checks, inside its loop and in this order: trust (`not_trusted`), the first launch (`not_ready`), then `--if-rev` (`revision_conflict` when the current revision is not the one given), and only then resolves the selectors. So the check and the change are atomic. A dry run handles the switch's events on a copy of the state: it replies with what `changed` would be and the display it would use, and writes, moves and focuses nothing; the revision stays.

Evidence: `Sources/KokoPlatform/Engine/Engine.swift` (`answer`), `EngineRequestTests."a dry-run switch moves no window and keeps the revision"`, `EngineRequestTests."a switch with a stale --if-rev is refused with the current revision"`

### Busy states: a command does what its hotkey would

`core` · `tested`

The CLI adds no `busy` refusal for a drag in progress, an open prompt (the name prompt, or the Engine's rename, template, variant or hotkey-recording prompts) or a pending desk re-assert, and queues nothing. The switch's event goes to the reducer exactly as ⌃⌥⌘N's does: with the name prompt open, `koko switch` closes it, as the hotkey does; whatever the reducer does with the hotkey's event during a drag, the CLI does, and `changed` says whether the desk moved.

Evidence: `EngineRequestTests."a switch while the name prompt is open closes it, as the hotkey does"`, `RandomEngineRun` (`sendCommand`, which sends switches at any step)

### Help and --version never connect

`core` · `tested` · `hand-checked`

`koko --help`, `-h`, `help`, a command's `--help` or `-h` (`koko switch --help` among them), usage errors and `koko --version` never touch the socket or the state file, so they work with koko closed. A command's `--help` prints the general help, which holds every command's usage. `koko --version` prints `koko <version (build)>` and exits 0 (`koko unknown` for a build with neither value). Run through the `~/.local/bin/koko` link, the binary finds its app bundle from its executable's real path, because `Bundle.main` looks beside the link.

Evidence: `Sources/KokoCore/Command/CommandParser.swift` (`parse`), `Sources/KokoCLI/KokoCLI.swift`, `KokoCommandTests."help, a command's help, --version and usage errors never ask koko"`, `AppVersionTests."the wire text is the short version and the build"`. The link was checked by hand on an ad hoc signed copy of the bundle (Issue 01 Comments).

### The socket

`core` · `tested`

The app listens on `~/Library/Application Support/dev.diegorv.koko-spaces/socket/koko.sock`.

- The `socket/` folder is set to mode 0700 on every start, also when it already exists, and the socket file to 0600 after `bind`.
- The server closes any connection whose peer uid (`getpeereid`) is not its own.
- Each connection carries one JSON request line of at most 64 KiB (65,536 bytes before the newline) and gets one reply line, then closes. A longer line, or a line that is not request JSON, is closed without a reply. A client that sends nothing within 2 s is dropped, and the next client is answered.
- At start, an existing socket file is probed with `connect`: a refused connection means a stale file, which is removed and replaced; an accepted one means another server holds the path, so the app logs it and does not listen.
- A path longer than 103 bytes (the 104-byte `sun_path` less its NUL) is refused: the app logs it and does not listen, and the client never connects.
- The listener starts right after `engine.start()`, so only the copy that passed the single-instance check listens. It is not a trust-gated service. When termination begins, it stops and its file is removed, before the windows come back.

Evidence: `Sources/KokoPlatform/CommandSocket/CommandSocketPath.swift`, `Sources/KokoPlatform/CommandSocket/LiveCommandSocketServer.swift`, `Sources/KokoCore/Command/CommandPeer.swift`, `Sources/KokoSpaces/AppDelegate.swift:18-23`, `CommandSocketPathTests."the socket is in its own folder in koko's support folder"`, `CommandSocketPathTests."a path longer than 103 bytes is refused"`, `CommandPeerTests."only the server's own uid is let in"`, `LiveCommandSocketTests."a client gets the server's reply"`, `LiveCommandSocketTests."the socket is 0600 in a 0700 folder"`, `LiveCommandSocketTests."a stale socket file is replaced"`, `LiveCommandSocketTests."a socket another server holds is not taken"`, `LiveCommandSocketTests."a request line over 64 KiB is closed without a reply"`, `LiveCommandSocketTests."a line that is not request JSON is closed without a reply"`, `LiveCommandSocketTests."a client that sends nothing is dropped and the next client is answered"`, `LiveCommandSocketTests."stop removes the socket file"`, `LiveCommandSocketTests."a path longer than 103 bytes is neither listened on nor connected to"`

### Exit 69: not running, not responding, protocol mismatch

`corner case` · `tested`

Each case prints one line on standard error and exits 69:

- No socket file, or the connection is refused: "koko: koko is not running".
- No complete reply line within 5 s of the connect, or the connection closes before a reply: "koko: koko is not responding".
- A request whose `protocol` is not 1 gets the error reply `protocol_mismatch`, even when the rest of it does not decode, and the client prints "koko: <message>". A reply whose own `protocol` is not 1 is handled the same way, with the client's own message.
- A socket path longer than 103 bytes: "koko: socket path too long: <path>".

Evidence: `Sources/KokoPlatform/CommandSocket/LiveCommandSocketClient.swift`, `Sources/KokoCore/Command/CommandTransportResult.swift`, `Sources/KokoCore/Command/CommandErrorCode.swift`, `KokoCommandTests."ping with koko not running says so on stderr and exits 69"`, `KokoCommandTests."ping with koko not answering says so and exits 69"`, `KokoCommandTests."a protocol mismatch reply prints its message and exits 69"`, `KokoCommandTests."a socket path that is too long is named and exits 69"`, `LiveCommandSocketTests."no server gives not running"`, `LiveCommandSocketTests."a server that never replies gives not responding within the timeout"`, `LiveCommandSocketTests."a request with another protocol gets protocol_mismatch"`, `CommandRequestTests."another protocol is a mismatch even when the rest does not decode"`, `CommandReplyTests."a reply in another protocol decodes as a protocol mismatch, whatever its other keys"`

## Not covered

- Commands that change the desk other than `switch`. (Why: later Issues of `.scratch/cli-evolution/`.)
- A reply comes after the state write, not after the windows land, because effects are not awaited; a window left at its park point is only logged. (Why: the verify gap the spec states.)
- A peer of another user being closed is tested only as the pure uid check; the live tests run as one user. (Why: a second user cannot be faked in a test.)
- The app's own socket at launch and at quit is not tested end to end; the server is tested with a stub handler and with the Engine's `reply(to:app:)` on fakes. (Why: the composition root has no test seam; checked by reading `KokoSpacesApp.init` and `AppDelegate.applicationShouldTerminate`.)

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| `1` | `protocol` of every request and reply | `Sources/KokoCore/Command/CommandProtocol.swift` (`version`) |
| `socket/koko.sock` in `dev.diegorv.koko-spaces` | The socket's path in Application Support | `Sources/KokoPlatform/CommandSocket/CommandSocketPath.swift`, `Sources/KokoCLI/KokoCLI.swift` (`bundleID`) |
| 0700, 0600 | Modes of the `socket/` folder and the socket file | `Sources/KokoPlatform/CommandSocket/LiveCommandSocketServer.swift` (`start`, `bindListener`) |
| 103 bytes | Longest socket path | `Sources/KokoPlatform/CommandSocket/CommandSocketPath.swift` (`maxLength`) |
| 64 KiB | Longest request line | `Sources/KokoPlatform/CommandSocket/LiveCommandSocketServer.swift` (`maxLineLength`) |
| 2 s | A client that sends nothing is dropped | `LiveCommandSocketServer.init` (`idleTimeout`) |
| 5 s | The client waits for a reply after the connect | `LiveCommandSocketClient.init` (`timeout`) |
| 3 | Exit status: no such workspace, display, zone, template, variant or window, `ambiguous` | `Sources/KokoCore/Command/CommandErrorCode.swift` |
| 4 | Exit status: `not_trusted`, `not_ready`, `refused`, `shutting_down` | `Sources/KokoCore/Command/CommandErrorCode.swift` |
| 5 | Exit status: `revision_conflict` | `Sources/KokoCore/Command/CommandErrorCode.swift` |
| 69 | Exit status: not running, not responding, protocol mismatch, path too long | `Sources/KokoCore/Command/CommandTransportResult.swift`, `Sources/KokoCore/Command/CommandErrorCode.swift` |
