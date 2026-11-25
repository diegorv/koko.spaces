# 01: koko ping answers over a per-user socket

**What to build:** This Issue builds the transport between the `koko` binary and the running app, and its first command, `koko ping`. The owner asked on 2026-11-23 for a functional CLI (`.scratch/cli-evolution/spec.md`). That request reopens the MVP 02 cut of "a CLI that changes anything" (`docs/decisions/mvp-02-scope.md:52`). This Issue changes nothing on the desk. It only proves that the CLI can reach the app and get an answer.

The running app listens on `~/Library/Application Support/dev.diegorv.koko-spaces/socket/koko.sock`.

The socket:
- The `socket/` folder has mode 0700, and the socket file has mode 0600.
- The server closes any connection whose `getpeereid` uid differs from its own.
- Each connection carries one JSON request line of at most 64 KiB and gets one reply line, then closes. A client that sends nothing within 2 s is dropped.
- At start, the server probes an existing socket file with `connect`. A refused connection means a stale file left by a crash, so the server unlinks it and binds. An accepted connection means another server owns the path, so the server leaves it alone, logs that and does not listen.
- A path longer than 103 bytes (the 104-byte `sun_path` less its NUL) is refused. The app logs it and does not listen.
- The listener starts in `KokoSpacesApp.init` right after `engine.start()`. That is after the single-instance check. It is not a trust-gated `Service`. It is closed and its file unlinked when termination begins.

`koko ping` sends `{"command":"ping","protocol":1}` and prints the reply on stdout as one line with sorted keys and a trailing newline, then exits 0:

```json
{"app":"0.4.0 (57)","ok":true,"pid":68444,"protocol":1,"ready":true,"trust":"trusted"}
```

- `app` is the app's version and build, as "<short version> (<build>)".
- `pid` is the app's process id.
- `ready` is `state.isLaunched`.
- `trust` is `"trusted"`, `"untrusted"` or `"revoked"`.

Issue 03 adds `revision`, so this Issue writes no `revision` key. The app answers ping while untrusted and before launch. The ping handler reads `engine.trust` and `engine.state.isLaunched` on the main actor.

Failure cases. Each one prints one line on stderr and exits 69:
- No socket file, or the connection refused: `koko: koko is not running`.
- No complete reply line within 5 s of the connect, or the connection closed before a reply: `koko: koko is not responding`.
- The server answers a request whose `protocol` is not 1 with the error reply `protocol_mismatch`, and the client prints `koko: <message>`. A reply whose own `protocol` is not 1 gets the same handling.
- A socket path longer than 103 bytes: `koko: socket path too long: <path>`. The client never connects.

The client prints a warning on stderr when the reply's `app` differs from its own build. The command's output and exit status do not change. Help, `koko ping --help`, usage errors and `koko --version` never connect. `koko --version` prints `koko <version (build)>` and exits 0. `koko state` keeps reading `state.json` unchanged until Issue 03, with the same messages and exit codes 0, 1 and 2.

This Issue also writes ADR-0013 (the socket transport), adds a dated line under the cut in `docs/decisions/mvp-02-scope.md` and under the CLI row and CLI cut list in `docs/decisions/future-candidates.md`, starts `docs/spec/cli.md`, and adds two glossary entries. No Event is added. `state.json`, `settings.json`, `snapshot.json` and the `deskChanged` notification do not change.

**Files:** Sources/KokoCore/Command/CommandRequest.swift, Sources/KokoCore/Command/CommandReply.swift, Sources/KokoCore/Command/CommandParser.swift, Sources/KokoCore/Command/CommandPeer.swift, Sources/KokoCore/Command/CommandTransportResult.swift, Sources/KokoCore/ReadModel/KokoCommand.swift, Sources/KokoCore/SettingsWindow/AppVersion.swift, Sources/KokoPlatform/CommandSocket/CommandSocketPath.swift, Sources/KokoPlatform/CommandSocket/LiveCommandSocketServer.swift, Sources/KokoPlatform/CommandSocket/LiveCommandSocketClient.swift, Sources/KokoCLI/KokoCLI.swift, Sources/KokoSpaces/KokoSpacesApp.swift, Sources/KokoSpaces/AppDelegate.swift, Tests/KokoCoreTests/KokoCommandTests.swift, Tests/KokoCoreTests/CommandReplyTests.swift, Tests/KokoCoreTests/CommandPeerTests.swift, Tests/KokoPlatformTests/CommandSocketPathTests.swift, Tests/KokoPlatformTests/LiveCommandSocketTests.swift, scripts/install.sh, docs/adr/0013-cli-over-a-per-user-socket.md, docs/decisions/mvp-02-scope.md, docs/decisions/future-candidates.md, docs/spec/cli.md, docs/spec/README.md, GLOSSARY.md

**Blocked by:** none

**Status:** resolved

**Notes:**
- Spec: `.scratch/cli-evolution/spec.md`. Read the Contract section (Socket, Reply, the exit-code table, `koko ping`) and the Implementation Decisions section (pure parts in KokoCore, platform parts in KokoPlatform, No new dependency). Issue 02 (the Engine request path) runs in parallel and shares no code with this Issue. Do not touch `Engine.swift`.
- Line numbers are from main at e4cd69e. If the code has moved, find it by the names given.
- **Pure parts go in KokoCore** (Foundation only, SW-14; `scripts/lint.sh` enforces the import fence). Put them in a new `Sources/KokoCore/Command/` folder.
  - `CommandRequest`: only `.ping` for now. It encodes as `{"command":"ping","protocol":1}`.
  - `CommandReply`: Codable both ways, because the client decodes it. It encodes on one line with `.sortedKeys` and no `.prettyPrinted`. A success reply carries `app`, `ok`, `pid`, `protocol`, `ready` and `trust`. An error reply carries `app`, `error` (`{"choices":[…],"code":"…","message":"…"}`), `ok: false` and `protocol`. Neither shape writes a key that the other one has.
  - `CommandProtocol.version = 1`, or an equivalent constant that both sides read.
  - `CommandParser`: it classifies argv before any I/O as help (stdout, exit 0), usage (stderr, exit 2), offline (`state`, `--version`) or socket (`ping`). It replaces the exact-array switch at `Sources/KokoCore/ReadModel/KokoCommand.swift:39-49` and keeps today's results for `state`, help and usage: `[]` exits 2 with help on stderr, and `["status"]` and `["state","extra"]` exit 2.
  - The exit-code mapping from the spec's table, as one function from the transport result or the error code to the status. Today only 69 is reachable through it.
  - `CommandPeer.isAllowed(peerUID:serverUID:)` is the pure uid check that the server calls.
  - `KokoCommand.run(arguments:stateFilePath:readStateFile:appName:)` (`KokoCommand.swift:35-50`) gains `ask: (CommandRequest) -> CommandTransportResult` and the client's own version (for `--version` and the mismatch warning). `CommandTransportResult` is `.reply(CommandReply)`, `.notRunning`, `.notResponding` or `.pathTooLong(String)`.
  - Add a wire text to `AppVersion` (`Sources/KokoCore/SettingsWindow/AppVersion.swift:24-26`), for example "0.4.0 (57)", so the app and the client format `app` the same way. Leave the Settings footer's `text` as it is. When both values are nil (a `swift run` build), the client prints no mismatch warning.
- **Platform parts go in KokoPlatform**, in a new `Sources/KokoPlatform/CommandSocket/` folder.
  - `CommandSocketPath(folder:)` builds `<folder>/socket/koko.sock`. A convenience `init(bundleID:)` takes the folder from `URL.applicationSupportDirectory`, as `LiveRuntimeStateFile` does (`Sources/KokoPlatform/RuntimeState/LiveRuntimeStateFile.swift:15-18`). It reports a path whose file-system representation is longer than 103 bytes as too long. The app and the CLI both use this type.
  - `LiveCommandSocketServer(path:appHandler:idleTimeout:)` uses POSIX calls: `socket(AF_UNIX, SOCK_STREAM)`, `bind`, `chmod`, `listen`, `accept` and `getpeereid`.
    - Create `socket/` and set it to 0700 with `chmod`, even when the folder already exists, because umask decides the mode otherwise. After `bind`, `chmod` the socket to 0600. The 0700 folder covers the moment between the two calls. Do not change the process umask.
    - Blocking `accept`, the peer check and the line read run on one dedicated `Thread`. The read uses `SO_RCVTIMEO` set to the idle timeout, 2 s by default. The thread yields each complete request into one `AsyncStream` (SW-7). A main-actor task consumes the stream, calls the handler and writes the reply line with `SO_NOSIGPIPE` set. Do the write off the main actor (SW-3, SW-45). Then it closes the fd.
    - Read at most 64 KiB + 1 bytes. A line with no newline within 64 KiB is closed without a reply. So is a line that is not request JSON. Decode `protocol` first: a value other than 1 gets the `protocol_mismatch` reply even when the rest does not decode.
    - `stop()` closes the listener, unlinks the socket file, ends the stream and cancels the task. Do not rely on `close()` to wake a blocked `accept` on Darwin. Poll the listening fd together with a pipe that `stop()` writes to, or use an equivalent wake-up.
    - Store the thread and the task, and stop both in `stop()` (SW-11). Every `@unchecked Sendable` needs a `// Safety:` comment (SW-10). Log through `Logger(subsystem: "dev.diegorv.koko-spaces", category: "socket")` (SW-28).
  - `LiveCommandSocketClient(path:timeout:)` is synchronous, because `KokoCLI.main` is synchronous. It does a blocking `connect`, sets `SO_NOSIGPIPE`, writes the request line, then calls `poll` and `read` against one deadline, 5 s by default. `ENOENT` and `ECONNREFUSED` give `.notRunning`. A deadline that passes, or EOF before a newline, gives `.notResponding`. The timeouts on both sides are init parameters, so the tests use short ones.
- The server knows nothing about the Engine. The composition root passes a `@MainActor (CommandRequest) async -> CommandReply` handler, async from the start so that Issues 03 and 04 can await the Engine's read and `perform` without changing the server. The main-actor task awaits one request at a time, so replies keep the loop's order. For ping, it builds the reply from `engine.trust`, `engine.state.isLaunched`, `ProcessInfo.processInfo.processIdentifier` (`Engine.pid` at `Engine.swift:67` is internal to KokoPlatform) and the `AppVersion`.
- The bundle id `dev.diegorv.koko-spaces` is hard-coded at `Sources/KokoCLI/KokoCLI.swift:12`. Pass it to `CommandSocketPath(bundleID:)`, and do not refactor the other copies of the id. `KokoCLI.main` (`:14-29`) stays glue: it builds the client and passes `ask: { client.send($0) }` and its own `AppVersion(infoDictionary: Bundle.main.infoDictionary)`. Check that this value is found when the binary runs through the `~/.local/bin/koko` symlink. If it is not, resolve `Bundle.main.executableURL` through the symlink to reach the bundle. Record what you found in Comments.
- The app version comes from `AppVersion(infoDictionary:)`, which the composition root already builds for the Settings window (`Sources/KokoSpaces/KokoSpacesApp.swift:74`). Build it once and pass the same value to the Settings window and to the server.
- Wire the server in `KokoSpacesApp.init` after `engine.start()` (`KokoSpacesApp.swift:81`). Hold it in a stored property, as `showRequests` is held (`:22-23`). Hand it to `AppDelegate` as the Engine is handed (`:63`, `AppDelegate.swift:13`). Stop it in `AppDelegate.applicationShouldTerminate` (`Sources/KokoSpaces/AppDelegate.swift:16-20`) before `engine.terminate`. `SingleInstance.launch` (`Sources/KokoPlatform/Launch/SingleInstance.swift:13-21`) never runs `start` in a second copy, so a second copy never reaches the listener.
- Do not make the server a `Service`. Services start on the grant and stop on revocation (`Sources/KokoPlatform/Engine/Service.swift`), and ping must answer while koko is untrusted.
- Do not port AeroSpace's socket code. It has no frame cap and no peer check (cli-control discovery), and it lives in `/tmp`. ADR-0008 does not apply, and `THIRD_PARTY_NOTICES.md` does not change.
- Exit code 1 keeps its meaning for `koko state` file errors. `scripts/smoke/kk.py` runs `koko state` with `check=True`, so `state` must stay byte-identical.
- Help text: add `koko ping` to the usage lines, plus one sentence saying that ping asks the running app and that 69 means koko is not running or not responding. Add `koko --version`. Keep the existing sentences, because `KokoCommandTests` pins "lag" and "When koko is not running, this is the desk as koko last saw it." (`Tests/KokoCoreTests/KokoCommandTests.swift:81-88`).
- `scripts/install.sh:79`: the PATH warning becomes `add it to run koko`.
- ADR-0012 exists untracked and belongs to other work. Check that 0013 is still free when this Issue starts, and take the next free number if it is not. Do not touch 0012 or `.scratch/zone-layout-editor/`. Use the ADR format of `docs/adr/0009-bar-bridge-before-the-cli.md` (`# 13. Title`, `Status: accepted`, Context, Decision, Consequences).
- Live socket tests use a short temp path, `<FileManager.temporaryDirectory>/k-<8 hex>/`, removed with `defer`, as `Tests/KokoPlatformTests/LiveRuntimeStateFileTests.swift` does. They wait with a deadline and never with a fixed sleep, as `Tests/KokoPlatformTests/LiveDeskChangeNotifierTests.swift` does. The stub handler returns a fixed ping reply. No Engine, display or Accessibility permission is needed.
- **Test first:**
  - `KokoCommandTests."ping prints koko's reply and exits 0"` (exact stdout line)
  - `KokoCommandTests."ping with koko not running says so on stderr and exits 69"`
  - `KokoCommandTests."ping with koko not answering says so and exits 69"`
  - `KokoCommandTests."a protocol mismatch reply prints its message and exits 69"`
  - `KokoCommandTests."help, a command's help, --version and usage errors never ask koko"` (`@Test(arguments:)`). It extends the `didRead` flag at `KokoCommandTests.swift:66-78` with `didAsk`. `--version` prints `koko 0.4.0 (57)`. `["ping", "--json"]` and `["ping", "extra"]` are usage errors (exit 2): ping always prints JSON and takes no flag (spec, Commands).
  - `KokoCommandTests."a reply from another build prints a warning on stderr"` (the stdout and exit 0 are unchanged; no warning when the client's version is unknown)
  - `CommandReplyTests."a ping reply encodes as one sorted line"` (the exact JSON above; it decodes back to an equal value)
  - `CommandReplyTests."an error reply encodes with its code, message and choices"`
  - `CommandSocketPathTests."the socket is in its own folder in koko's support folder"`
  - `CommandSocketPathTests."a path longer than 103 bytes is refused"` (103 bytes is accepted)
  - `CommandPeerTests."only the server's own uid is let in"`
  - `LiveCommandSocketTests."a client gets the server's reply"`
  - `LiveCommandSocketTests."the socket is 0600 in a 0700 folder"` (also when the folder already existed at 0755)
  - `LiveCommandSocketTests."a stale socket file is replaced"` (a bound and closed socket file left at the path)
  - `LiveCommandSocketTests."a socket another server holds is not taken"` (the first server still answers)
  - `LiveCommandSocketTests."no server gives not running"`
  - `LiveCommandSocketTests."a server that never replies gives not responding within the timeout"`
  - `LiveCommandSocketTests."a request line over 64 KiB is closed without a reply"`
  - `LiveCommandSocketTests."a request with another protocol gets protocol_mismatch"`
  - `LiveCommandSocketTests."a client that sends nothing is dropped and the next client is answered"`
  - `LiveCommandSocketTests."stop removes the socket file"`

- [x] Test first: every case named in Notes fails before the change and passes after.
- [x] Guard (passes before and after): the `KokoCommandTests` cases for `koko state`, the missing, unreadable and undecodable file, help and usage still pass unchanged. Only the help text changes, gaining `ping` and `--version`.
- [x] `docs/adr/0013-cli-over-a-per-user-socket.md` records:
  - the per-user Unix socket in its own 0700 folder, the 0600 socket and the peer uid check;
  - one JSON line per request with a 64 KiB cap, and `protocol` in every message. The socket uses `protocol` instead of `schemaVersion` because it is not a file (SW-35);
  - why the socket is not trust-gated, and why it starts after the single-instance check;
  - the stale-socket probe and the teardown at termination;
  - the rejected alternatives: `/tmp`, TCP, Network.framework (it hides the fd that `getpeereid` needs) and a port of AeroSpace's code;
  - that the owner's 2026-11-23 request reopens the MVP 02 cut and the archived cli-control spec, and that the ADR contradicts no accepted ADR (ADR-0009's bar bridge landed first and is unchanged).
- [x] `docs/decisions/mvp-02-scope.md` gains a dated line under the cut at `:52`: the owner reopened it on 2026-11-23, see `.scratch/cli-evolution/spec.md` and ADR-0013.
- [x] `docs/decisions/future-candidates.md` gains a dated line under its "CLI, first version" row (`:98`) and another under its CLI cut list (`**CLI**`, `:154-157`): on 2026-11-23 the owner took up the CLI in `.scratch/cli-evolution`, which keeps dry-run, revision guards, the confirmation flag and the exit-code table. Find both by their text if the lines have moved.
- [x] `docs/spec/cli.md` exists, laid out like `docs/spec/koko-state.md`, with Behaviors, Not covered and Fixed values sections. It covers `ping`, the socket (path, modes, peer check, one line per connection, 64 KiB, 2 s, the stale probe, teardown), exit 69 for not running, not responding and protocol mismatch, and an evidence list (files and test names) for each behaviour. `docs/spec/README.md` gains its row next to `koko state` (`:63`).
- [x] `GLOSSARY.md` gains Command socket and Reply, written in the format of the existing entries (`**Term**:`, a definition, `_Avoid_:`), using the domain-modeling skill.
- [x] `scripts/install.sh:79` reads `add it to run koko`. `bash -n scripts/install.sh` passes.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-23, build: `Bundle.main.infoDictionary` is **not** found through a symlink. On an ad hoc signed copy of `scripts/bundle.sh`'s app, `Contents/MacOS/koko --version` printed `koko 0.1.0 (1)`, but a link to it printed `koko unknown`. `KokoCLI.appVersion()` now resolves `Bundle.main.executableURL` through the link and reads the bundle three folders up; after that, both printed `koko 0.1.0 (1)`. A plain `swift build` binary still prints `koko unknown`, so it prints no mismatch warning.
- 2026-11-23, deliver (branch `issue/01-koko-ping-answers-over-a-per-user-socket`): `koko ping` over a per-user command socket, ADR-0013, `docs/spec/cli.md`, glossary entries and doc updates. Reviews: round 1 CHANGES_REQUESTED, fix round, round 2 APPROVED with no findings. Full suite: 940 tests in 77 suites passed, exit 0.
