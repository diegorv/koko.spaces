# koko CLI

The `koko` command asks the running app over a per-user socket and prints its reply, for scripts, Raycast and agents. Today two commands ask the app: `koko ping`, and `koko state`, which falls back to the runtime state file when koko is not running and whose JSON is described in [koko state](koko-state.md). The decision behind the socket is [ADR-0013](../adr/0013-cli-over-a-per-user-socket.md), and the plan for the rest of the commands is `.scratch/cli-evolution/spec.md`.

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

### Help and --version never connect

`core` · `tested` · `hand-checked`

`koko --help`, `-h`, `help`, a command's `--help` or `-h`, usage errors and `koko --version` never touch the socket or the state file, so they work with koko closed. `koko --version` prints `koko <version (build)>` and exits 0 (`koko unknown` for a build with neither value). Run through the `~/.local/bin/koko` link, the binary finds its app bundle from its executable's real path, because `Bundle.main` looks beside the link.

Evidence: `Sources/KokoCore/Command/CommandParser.swift:22-32`, `Sources/KokoCLI/KokoCLI.swift`, `KokoCommandTests."help, a command's help, --version and usage errors never ask koko"`, `AppVersionTests."the wire text is the short version and the build"`. The link was checked by hand on an ad hoc signed copy of the bundle (Issue 01 Comments).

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

- Commands that change the desk, `--json`, `--dry-run` and `--if-rev`. (Why: later Issues of `.scratch/cli-evolution/`.)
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
| 4 | Exit status: `shutting_down`, `refused` | `Sources/KokoCore/Command/CommandErrorCode.swift` |
| 69 | Exit status: not running, not responding, protocol mismatch, path too long | `Sources/KokoCore/Command/CommandTransportResult.swift`, `Sources/KokoCore/Command/CommandErrorCode.swift` |
