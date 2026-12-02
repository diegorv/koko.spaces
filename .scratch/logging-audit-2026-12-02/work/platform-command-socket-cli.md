# Logging audit: platform-command-socket-cli

Slice: the command socket (server in the app, client in the `koko` binary), its log-line builder, and the CLI entry point. I also read, only to judge the slice, `EventLog.swift`, `EventLogFile.swift` (write path), `KokoSpacesApp.swift:95-110`, `AppDelegate.swift:15-25`, `CommandRequest.decode`, `CommandErrorCode`, `KokoCommand.answer/liveState`.

## 1. Files read (in full)

| File | Lines |
|---|---|
| Sources/KokoPlatform/CommandSocket/CommandLogLine.swift | 289 |
| Sources/KokoPlatform/CommandSocket/CommandSocketPath.swift | 53 |
| Sources/KokoPlatform/CommandSocket/LiveCommandSocketClient.swift | 66 |
| Sources/KokoPlatform/CommandSocket/LiveCommandSocketServer.swift | 323 |
| Sources/KokoPlatform/CommandSocket/SocketCalls.swift | 38 |
| Sources/KokoCLI/KokoCLI.swift | 48 |
| Total | 817 |

## 2. Existing logs

Key facts that shape the table:
- The server holds an `EventLog(.socket, file:)` (`requestLog`, from `KokoSpacesApp.swift:105`) but uses it only for the three request-time lines (drop, handled, protocol mismatch). Every lifecycle and failure line uses the bare `static let logger` (category `socket`), so none reaches the day files.
- `EventLog.log` defaults to `.default` (= notice), which the file keeps. `.debug` is not kept.
- The client, `SocketCalls`, `CommandSocketPath`, `CommandLogLine` (it only builds text) and `KokoCLI` have no log call at all.

| file:line | category | level | public part | private part | day file? | problem |
|---|---|---|---|---|---|---|
| LiveCommandSocketServer.swift:65 | socket (bare Logger) | error | `socket path too long, not listening: <path>` | none | no | Never persisted though the app then has no CLI at all. The path holds the account name (`/Users/<name>/...`) and is public; the length is not given. |
| :71 | socket (bare) | error | `cannot create the socket folder: <error>` | none | no | Not persisted. `\(error)` of a `CocoaError` prints the path in its user info. |
| :77 -> :131 (`failed`) | socket (bare) | error | `cannot chmod the socket folder, not listening: <strerror>` | none | no | Not persisted. Text only, no errno number. Same `failed()` is reached from :84, :140, :142, :152, :154, :163, :167, :172 (see the next rows for the callers). |
| :84 -> :131 | socket (bare) | error | `cannot pipe, not listening: <strerror>` | none | no | `close(listener)` and `unlink` run before `failed("pipe")` reads `errno` (lines 82-84), so a failing `unlink`/`close` would overwrite the error that is reported. Capture `errno` first. |
| :140, :142, :152, :154 -> :131 | socket (bare) | error | `cannot stat the socket / open a probe socket / probe the socket / remove the stale socket, not listening: <strerror>` | none | no | Not persisted. |
| :147 | socket (bare) | error | `another server holds the socket, not listening: <path>` | none | no | Not persisted. Does not say who holds it (pid). This is the "relaunch while the old app lingers" case, and `koko ping` then reaches the old process. |
| :155 | socket (bare) | notice | `removed a stale socket` | none | no | Not persisted. No file type or mode of what was unlinked. |
| :163, :167, :172 -> :131 | socket (bare) | error | `cannot open the socket / bind the socket / chmod or listen on the socket, not listening: <strerror>` | none | no | Not persisted. "chmod or listen" lumps two calls. |
| :105 | socket (bare) | notice | `listening` | none | no | The only proof the socket was up is in the unified log, which keeps notice about 16 hours. Not in `koko log`. |
| :126 | socket (bare) | notice | `stopped listening` | none | no | Same. Also `EventLogFile` loses queued records at quit, so this line may not land even if it moved. |
| :201 | socket (bare) | error | `cannot poll the socket: <strerror>` | none | no | The accept thread then exits (line 202) and the app keeps running with a dead socket. Not persisted, no errno number. |
| :206 | socket (bare) | error | `the listening socket failed, not listening any more` | none | no | Same. Does not say which `revents` bit (`POLLERR`, `POLLHUP`, `POLLNVAL`). |
| :215 | socket (bare) | error | `cannot accept a connection: <strerror>` | none | no | Not persisted. Repeats up to 10 times a second while `EMFILE` lasts (100 ms back-off), so a file line needs a throttle. `EINTR` and `ECONNABORTED` are silent on purpose. |
| :240 (via `drop`, 245, 247, 257, 260) | socket via EventLog | notice (`.default`) | `? dropped <another user, uid N / unknown peer / no request before the timeout / closed before a request / request too long / not request JSON>` | none | yes | The line has no peer pid, no elapsed time, no byte count and no errno. `.closed` joins EOF, `ECONNRESET` and any other read error. `.unknownPeer` has no errno. |
| :298 (`handled`) | socket via EventLog | `.debug` for a successful read, else `.default` | `<name> [words] [dry-run] [if-rev R] -> ok [changed] rev R [display K] [acted ws ID#N window KEY variant N] ended [..] wait N ms took N ms`, or `-> <error_code> [rev R]` | selectors, names, bundle ids, messages, error message and choices | yes except a successful read | Good shape. Problems: (a) a failed request loses the selector in the public part (`switch -> no_such_workspace rev R`), so the day file cannot tell what was asked; (b) written after the handler returns, so a handler that never returns leaves no trace; (c) written before the reply is sent, so a lost reply still reads `ok`; (d) `wait` includes the request-line read in `admit` and any head-of-line wait on the accept thread, not just the queue; (e) a failure is `.default`, never `.error`, so `refused`, `shutting_down` and `not_trusted` look like a user typo. |
| :302 (`protocolMismatch`) | socket via EventLog | notice (`.default`) | `? protocol N -> protocol_mismatch` | none | yes | Fine. No peer pid. |
| :317 | socket (bare) | notice | `could not write a reply: <strerror>` | none | no | Wrong sink and level: the request is already logged `ok` in the day file, the client got nothing, and this line is not there. No request name, no byte count. |
| :320 | socket (bare) | error | `cannot encode a reply: <error>` | none | no | Same: no request name; not persisted. |

## 3. Gaps

Ordered by priority. "Day file" means the line should go through `requestLog` (`EventLog(.socket, file:)`) on the server, or, for the client, see platform-command-socket-cli-05.

### P1

#### platform-command-socket-cli-01: the socket fails to start and nobody can tell
- Location: LiveCommandSocketServer.swift:62-107 (every `return false`: 65, 71, 77, 78, 79, 84, 140, 142, 147, 152, 154, 163, 167, 172), `failed` at :129-133; the result is dropped at KokoSpacesApp.swift:106 (`commandSocket.start()`, `@discardableResult`).
- Silent today: the app runs fine, with no socket. All failure lines are bare-logger errors that stay in the unified log only.
- Bug I could not diagnose: after an update, the old copy is still quitting and holds the socket (line 147). The new copy runs with no socket. `koko state` serves the stale `state.json` with exit 0 ("koko is not running, so this is the desk ... as koko last saw it"), and `koko switch` says "koko is not running". `koko log` shows nothing, and by the next day the unified log is gone.
- Proposed line (via `requestLog`, which is `EventLog(.socket)`): `.error`, `not listening: <step> failed errno <n> <strerror>` for every step, where step is one of `create folder`, `chmod folder`, `stat`, `open probe`, `probe`, `remove stale`, `open`, `bind`, `chmod`, `listen`, `pipe`. For path too long: `not listening: socket path is <n> bytes, the most is 103`. For line 147: `not listening: another server holds the socket, pid <pid>` (pid from `getsockopt(probe, SOL_LOCAL, LOCAL_PEERPID)` on the connected probe; the constants may need literal values 0 and 2, check on build). Private part: the path (it holds the account name).
- Also: make `start()` return its failure reason, or have the app log `.fault` "command socket not started" so one line exists even if a new path forgets to log.
- Day file: yes.
- Volume: rare (once per launch at most).
- Priority: P1.

#### platform-command-socket-cli-02: the accept thread dies and the socket goes dead without a trace
- Location: LiveCommandSocketServer.swift:198-208 (poll failure, listener revents), :225-228 (`yield` returns `.terminated`), the `defer` at :187-191, the answer task at :97-101.
- Silent today: the thread returns after only a bare-logger error. The listener closes, but the socket file stays, and `wakeFD` stays non-nil, so `stop()` still believes the server listens. A client then gets `ECONNREFUSED` on a file that exists, which the client reports as `.notRunning` ("koko is not running") while koko is running. `.terminated` and the end of `for await` have no line at all.
- Bug I could not diagnose: "koko says it is not running but the menu bar item is there". Every `koko state` returns the stale file.
- Proposed lines (via `requestLog`):
  - `.fault`, `listener stopped: poll failed errno <n> <strerror>` (line 201).
  - `.fault`, `listener stopped: listening socket revents 0x<hex>` (line 206).
  - `.error`, `listener stopped: stream ended, <n> connections answered` (line 225-228, and in the `defer`; keep a local count in `acceptConnections`).
  - On the `stop()` path (line 204), `.debug` is enough: `listener stopped: asked to stop`.
- Private part: none.
- Day file: yes (fault and error).
- Volume: rare.
- Priority: P1. Follow-up for the lead (not logging): the thread could unlink the socket or the server could restart it.

#### platform-command-socket-cli-03: a reply is lost after the request was already logged as ok
- Location: LiveCommandSocketServer.swift:307 (`await send`), :312-322 (`send`), SocketCalls.swift:7-18 (`writeAll`).
- Silent today: `send` has no request name, so its two lines (notice at :317, error at :320) cannot be matched to a `handled` line, and neither reaches the day file. A mutation was applied (`handled ... -> ok changed rev R`), the client got no reply and printed "koko is not responding" (exit 69).
- Bug I could not diagnose: an agent says "switch failed, not responding" and retries, but the desk had switched. The day file shows only the `ok` line, so the retry looks like a double command.
- Proposed line: `.error`, `<name> reply not delivered: <write failed errno <n> <strerror> after <w> of <t> bytes | encode failed: <error type>>`. Pass the request name (the `CommandLogLine.handled` head) into `send`, and make `writeAll` return the bytes written. Map `EAGAIN` to `client did not read within <idleTimeout> ms`, and `EPIPE` to `client closed first`.
- Private part: none.
- Day file: yes.
- Volume: rare (a client that timed out at 5 s or was killed).
- Priority: P1.

#### platform-command-socket-cli-04: a request that never finishes leaves no line
- Location: LiveCommandSocketServer.swift:287-308 (`answer`), the serial loop at :97-101.
- Silent today: `handled` is written only after `await handler(request)` returns. Requests are answered one at a time, so one stuck handler (the Engine busy, a deadlock) makes every later `koko` command time out at the client's 5 s (`LiveCommandSocketClient.swift:11`), and the server shows nothing: no line for the stuck request, none for the queued ones.
- Bug I could not diagnose: "koko is not responding" for a minute after a display change. The day file has no line until the handler returns, and then only `took 40000 ms`.
- Proposed line: at the start of `answer`, same level rule as `handled` (`.debug` for a read, `.default` for the rest): `<name> [words] received wait <n> ms`. Add `queued <n>` if the server keeps a counter (increment at `yield`, decrement at the end of `answer`). In `handled`, add the word `late` when `waited + took` exceeds the client timeout (5000 ms), because the client has already given up and the reply will go to a closed socket.
- Private part: the selector words, as in `handled`.
- Day file: yes for a mutation; no for a read.
- Volume: one per command (rare for mutations; reads may be polled).
- Priority: P1.

#### platform-command-socket-cli-05: the client cannot say why it did not connect or send
- Location: LiveCommandSocketClient.swift:17 (`try? request.line()` -> `.notResponding`), :24 (`.pathTooLong`), :26 (`socket()` fails -> `.notResponding`), :31 (every connect failure -> `.notRunning`), :37 (write failure -> `.notResponding`), `KokoCLI.swift:31` (`ask`).
- Silent today: `CommandTransportResult` has three failure cases, and the errno is dropped. `ENOENT` (no socket file: app never started or quit), `ECONNREFUSED` (stale file: crashed app, or the listener died, see 02), `EACCES`/`EPERM` (folder mode wrong) and `ENOTSOCK` all become "koko is not running". `socket()` failing with `EMFILE` becomes "not responding". An encode error becomes "not responding".
- Bug I could not diagnose: "koko is not running" from an agent shell while the app is up. The three real causes (no file, refused, no access) need different fixes, and the CLI prints the same message.
- Proposed line: Logger `dev.diegorv.koko-spaces` category `socket` (the CLI has no category of its own; if the lead prefers, `cli`, per SW-28 one per area), `.error`: `cli <name> not delivered: <encode failed | socket() errno <n> | connect errno <n> <strerror> | write errno <n> <strerror>>`. `<name>` is the wire command name only; the encoder error text goes private.
- Day file: the unified log is enough for a first step (the CLI process dies at once but os_log lines are not lost on exit). To reach the day file the CLI would need a synchronous append: `EventLogFile.write` is an async stream that is dropped at process exit (`EventLogFile.swift:13-15`). The append itself is `O_APPEND` and safe across processes (:103), so a sync variant is possible; a design call for the lead.
- Volume: rare, only on failure. A polling script against a stopped koko could do one per poll.
- Priority: P1.

#### platform-command-socket-cli-06: the client cannot say why there was no reply, or that the reply did not decode
- Location: LiveCommandSocketClient.swift:42 (deadline passed), :45-46 (`poll` fails for a reason other than `EINTR`, or returns 0 = timeout), :48-49 (`read` returns 0 = server closed, or fails), :55 (`try? CommandReply.decode` fails).
- Silent today: all become `.notResponding`. Four different situations look alike: the server took longer than 5 s (04), the server closed without a reply (a drop, 08, or a lost reply, 03), a read error, and a reply the client cannot decode.
- Bug I could not diagnose: the app is newer or older than the CLI, the server answers `ok` (its day-file line says so) and the CLI prints "koko is not responding". The reply `decode` error is thrown away by `try?`, so nobody learns that it was a version skew and not a hang.
- Proposed line: same sink as 05, `.error`: `cli <name> no reply: <timeout after <n> ms | server closed after <n> bytes | poll errno <n> | read errno <n> <strerror> | reply did not decode, <n> bytes>`. Private part: the `DecodingError` description and the first 200 bytes of the reply (it can hold names).
- Also add, at `.notice`, one line per invocation that did get a reply: `cli <name> -> <ok|error_code> took <n> ms` (see 20). It lets a day file reader see the client side of each request.
- Volume: rare on failure; one per invocation for the success line.
- Priority: P1.

#### platform-command-socket-cli-07: socket options that fail are ignored
- Location: SocketCalls.swift:24 (`setsockopt SO_NOSIGPIPE`), :31 (`setsockopt` for `SO_RCVTIMEO` / `SO_SNDTIMEO`), LiveCommandSocketServer.swift:89 (`_ = fcntl(F_SETNOSIGPIPE)`), :249-252 (`admit` calls the helpers).
- Silent today: if `SO_RCVTIMEO` is not set, `readLine` blocks in `read` for as long as the peer holds the connection open, and `admit` runs on the one accept thread. One failed `setsockopt` freezes the whole socket: every later client sees a connect that succeeds and no reply, and the server logs nothing, because no line is written until a drop or an answer. If `SO_NOSIGPIPE` fails, a write to a closed peer kills the app with SIGPIPE.
- Bug I could not diagnose: the socket stops answering with no drop line and no error.
- Proposed line: make both helpers return `Bool` or the errno, and at the server call sites log `.error`: `setsockopt <SO_RCVTIMEO|SO_SNDTIMEO|SO_NOSIGPIPE> failed errno <n> <strerror>, dropping the connection` (then drop the connection instead of reading on). For :89: `.error`, `fcntl F_SETNOSIGPIPE on the wake pipe failed errno <n>`.
- Private part: none.
- Day file: yes.
- Volume: rare (almost never).
- Priority: P1 by the rule (a failure swallowed with no trace), low odds.

### P2

#### platform-command-socket-cli-08: dropped-connection lines carry too little
- Location: LiveCommandSocketServer.swift:239-261 (`admit`, `drop`), :267-283 (`readLine`), CommandLogLine.swift:19-33 and :58-69.
- Silent today: `? dropped closed before a request` joins EOF, `ECONNRESET` and any other read error (:276, `guard read > 0 else { throw .closed }`), and `unknownPeer` hides the errno (:245). Nothing says who connected or how long the thread was held. `SO_RCVTIMEO` applies to each `read`, not to the whole line, so a client that sends one byte every 1.9 s holds the single accept thread (and every other client) for a very long time; the drop line, if it ever comes, does not say how long.
- Bug I could not diagnose: "koko hangs for a few seconds after I run a script": a client connected and sent nothing (2 s `timeout` drop) while every other command waited behind it. The log has no way to see the connection that caused the wait.
- Proposed line: extend `dropped` with public fields: `pid <pid>` (from `LOCAL_PEERPID`, which `getpeereid` does not give), `after <n> ms`, `read <n> bytes`, and for `.closed` either `EOF` or `errno <n> <strerror>`; for `.unknownPeer` the errno. Level stays `.default`. Private part: for `.badJSON` the first 120 bytes of the line (it may hold names), as `private:`.
- Day file: yes (already).
- Volume: rare. A second copy of koko probing the socket (`removeStaleSocket`, :143) produces one `closed` drop on the holder per launch attempt.
- Priority: P2.

#### platform-command-socket-cli-09: lifecycle lines are not in the day files
- Location: LiveCommandSocketServer.swift:105 (`listening`), :126 (`stopped listening`), :155 (`removed a stale socket`), :113-127 (`stop`).
- Silent today: all three are bare-logger notices, so `koko log` cannot show when the socket came up or went away. Together with 01 and 02 this is the only way to see a window in which the CLI could not have worked.
- Bug I could not diagnose: "was the socket even up at 14:02?" After 16 hours the answer is gone.
- Proposed lines (via `requestLog`): `.notice`, `listening pid <pid> mode 0600`; `.notice`, `stopped listening after <n> requests, <m> queued unanswered`; `.notice`, `removed a stale socket (<file type>, mode <octal>)`. Private part: none.
- Day file: yes.
- Volume: rare (once per launch and quit).
- Priority: P2. Note for the lead: `EventLogFile` loses queued records at quit (`EventLogFile.swift:14-15`), and `stop()` runs in `applicationShouldTerminate` before `engine.terminate`, so the "stopped" line may be lost unless the file is flushed (`finish()`) before exit.

#### platform-command-socket-cli-10: stop() hides what it abandons and what failed
- Location: LiveCommandSocketServer.swift:113-127: `unlink` result ignored (:115), `write(wakeFD...)` result ignored (:117), `task?.cancel()` (:124) with connections still buffered in the stream, in-flight `await handler` (:295).
- Silent today: connections already accepted and queued when the app quits are never answered. The fd of a queued `Connection` is not closed (the loop that would close it is cancelled), so those clients wait 5 s and print "koko is not responding". A request that the Engine already ran may not get its reply. A failed `unlink` leaves a stale file for the next launch (which logs only "removed a stale socket" if it gets that far). A failed wake write leaves the thread blocked in `poll` forever.
- Bug I could not diagnose: a `koko` command run during quit applied or did not apply, and the log does not say.
- Proposed lines: `.notice`, `stop: <n> connections queued, not answered` (needs the counter from 04); `.error`, `stop: unlink failed errno <n> <strerror>`; `.error`, `stop: wake write failed errno <n>`. Private part: none.
- Day file: yes.
- Volume: rare.
- Priority: P2.

#### platform-command-socket-cli-11: a failed request loses what it asked for
- Location: CommandLogLine.swift:99-243 (`parts(of:)`, every `hidden:` selector), :255 (`failure` outcome), :267-278.
- Silent today: selectors, names and display selectors are all private, so the day file shows `switch -> no_such_workspace rev R` or `send window w1 -> ambiguous`. A user's workspace selector is usually a number ("3") or a short name; display selectors are slots or keys. Only `acted` (set on success) tells what a successful command touched.
- Bug I could not diagnose: "koko switch 4 failed with no_such_workspace" in a script run: was the selector 4, "04" or a name? Private parts are dropped from the files.
- Proposed line: add to the public part the kind and length of each hidden selector, never the text: `workspace=number` when all digits (a digit string is a number, not a typed name), `workspace=text(<len>)` otherwise, same for `display`, `into`, `slot`. Example: `switch workspace=number display=text(5) -> no_such_workspace rev R`. For a digit selector, the number itself may be public (`workspace=#4`); that is an id, not a name. Private part: unchanged.
- Day file: yes.
- Volume: one per command (unchanged).
- Priority: P2. Cost: the e2e harness parses `socket` lines? I checked only that `e2e/src/oracles/events.ts` parses `events`; the lead should grep e2e for `socket` before changing the head text.

#### platform-command-socket-cli-12: accept errors are in the unified log only, and unthrottled
- Location: LiveCommandSocketServer.swift:209-219 (`accept` fails), :214-217, :221-224 (`admit` returned nil, `close(fd)`).
- Silent today: `EMFILE`/`ENFILE` is logged at error (bare) every 100 ms while it lasts. `EINTR` and `ECONNABORTED` are silent (fine). Not in the day file.
- Bug I could not diagnose: "the app ran out of file descriptors" (a leak elsewhere) shows up only as `koko` not answering; the day file has no hint, and a naive move to the day file would write 10 lines a second.
- Proposed line: `.error`, `cannot accept: errno <n> <strerror>, <count> in a row`, written for the first failure and then at most once a minute (keep a counter and a last-written time in the loop); and `.notice`, `accept recovered after <count> failures` on the next success. Private part: none.
- Day file: yes.
- Volume: rare, throttled.
- Priority: P2.

#### platform-command-socket-cli-13: the CLI says nothing about which source answered `koko state`
- Location: KokoCLI.swift:16-37, :23-29 (`readStateFile` returns nil on `fileReadNoSuchFile`), :33 (`readSettingsFile`), :34-36 (output, exit); KokoCommand.liveState (outside the slice, the decision).
- Silent today: whether `koko state` came from the live socket or from the stale `state.json` is a stderr sentence, not a log line. A read error other than "no such file" is thrown into `KokoCommand`. `appVersion()` (:43-47) returns an unknown version silently when the bundle is not found, which also turns off the version-skew warning.
- Bug I could not diagnose: an agent acted on a stale desk (the file) and the log cannot show that the live socket was down at the time (see 05, 06).
- Proposed line: one `.notice` per invocation, unified log: `cli <name> -> <live | file fallback | error_code | not_running | not_responding> exit <status> took <n> ms app <version|unknown>`. Private part: arguments are not logged.
- Day file: see 05 (sync append needed).
- Volume: one per `koko` invocation (agents may run dozens per minute).
- Priority: P2.

### P3

#### platform-command-socket-cli-14: successful reads are invisible
- Location: CommandLogLine.swift:74-77 (`level`), CommandLogLine.swift:79-87 (`isRead`).
- Silent today: `ping`, `state`, `templates`, `rules`, `profile-list`, `display-rule-list`, `arrangement-list`, `arrangement-show` succeeding are `.debug`, so the day file cannot show that a client reached the app.
- Proposed line: keep `.debug` per request, and add one `.notice` roll-up at most once a minute, only when there were reads: `reads last 60 s: state <n> ping <n> other <n> slowest <ms> ms`. Public only.
- Day file: yes. Volume: at most 1 per minute. Priority: P3. The e2e harness may poll `ping`/`state`; the roll-up keeps that quiet.

#### platform-command-socket-cli-15: failure level is never above `.default`
- Location: CommandLogLine.swift:75 (`if case .failure = reply.outcome { return .default }`).
- Proposed: `.error` for `refused`, `shutting_down`, `protocol_mismatch` (and the server-written mismatch at LiveCommandSocketServer.swift:302); keep `.default` for the `no_such_*`, `ambiguous`, `usage`, `revision_conflict`, `not_ready`, `not_trusted` that a typo or a state causes. It makes `koko log --level error` useful. Day file: yes. Volume: rare. Priority: P3.

#### platform-command-socket-cli-16: small silent branches in the server
- Location and proposal (all `.debug` unless noted, none reach the day file):
  - LiveCommandSocketServer.swift:63 `start()` called twice returns true silently: `already listening`.
  - :225-228 `yield` returns `.terminated`: `connection closed, the server is stopping` (`.debug`).
  - :303-305 `.invalid` reaching `answer` ("never happens"): do not log, but note that a future caller bypassing `admit` would close a connection with no line.
  - :214 `EINTR`/`ECONNABORTED` from `accept`: `accept interrupted` (`.debug`, rare).
  - :74-77 the folder is re-chmoded every start: log `socket folder mode was <octal>, set to 0700` only when it differed (`.notice`; needs a `stat` first).
- Priority: P3.

#### platform-command-socket-cli-17: the path length and the "path cannot be built" case are conflated
- Location: CommandSocketPath.swift:31 (`isTooLong`), :35-39 (`withAddress` returns nil for both `fileSystemPath == nil` and too long), LiveCommandSocketClient.swift:24, :31.
- Silent today: `isTooLong` is also true when `withUnsafeFileSystemRepresentation` yields nil, so the message "socket path too long" would then be wrong. On the client, the `connect` guard at :31 treats a nil from `withAddress` as `.notRunning`.
- Proposed: put the byte count in the 01 line (`socket path is <n> bytes, the most is 103`) and a `path cannot be encoded` variant. Priority: P3 (no real path today is near the limit: bundle id is fixed).

#### platform-command-socket-cli-18: timing words cannot separate the three waits
- Location: LiveCommandSocketServer.swift:220-221, :294-297; CommandLogLine.swift:38-50.
- Silent today: `waited = started - acceptedAt` includes the request-line read in `admit` and any head-of-line delay (08), and the main-actor queue, all as one number.
- Proposed: log `read <n> ms` (time in `admit`) next to `wait` and `took`; compute `acceptedAt` before `admit`, `admittedAt` after it. `.default`, public. Priority: P3.

## 4. Cross-cutting notes for the lead

- Route every server line through `requestLog`. The server already has the file-backed `EventLog(.socket)`; only `answer` uses it. The bare `logger` is used for exactly the lines a post-mortem needs (listening, failed to listen, accept thread dead, reply lost). One rule fixes 01, 02, 03, 09, 10, 12: keep the static `Logger` only for `.debug`.
- `failed(_:)` should take the errno as a parameter and print both the number and `strerror`; `SocketCalls.errorText` can return `"<text> (errno <n>)"`. Capture `errno` into a local immediately after the failing call (the `pipe` path at :81-85 reads it after `close`/`unlink`).
- Peer pid: `getsockopt(fd, SOL_LOCAL, LOCAL_PEERPID, ...)` gives the pid that `getpeereid` does not. A tiny `SocketCalls.peerPID(fd)` helper serves 01 (holder of the socket), 04, 08. I wrote the constants from memory; check them against `<sys/un.h>`.
- A request id (a counter in the server) printed on the `received` line, the `handled` line, and carried into the Engine's `events` line for the same request, would let a day file reader join a `socket` line with the `events` line it caused. Today the only link is the timestamp. This costs a format change; the e2e oracle parses `events` lines, so add it as a trailing word or key.
- The client side has no log at all and a CLI process is short-lived. `EventLogFile.write` is an async stream that is lost at exit; for `koko` a synchronous `O_APPEND` write (as `EventLogFile.append` does at :103) of `EventLogRecord(category: .socket, ...)` would put client lines in the same day files. The writer is already safe for several processes. Otherwise use the unified log, with `.error` for failures.
- `CommandTransportResult` has three failures where the causes are at least eight. If the lead adds detail to the type (a `reason` in the case, or a side-channel to the logger), the CLI could also print it to stderr, not only log it. That is a product change; I only note it.
- Privacy (SW-28): the socket path is logged public in :65 and :147 and holds the account name; I would make it private. `\(error)` public at :71 and :320 can embed file paths in `CocoaError`; prefer the error's domain and code as public and the description as private.
- Not verified by me: whether any e2e oracle parses `socket` lines (I read only the task's note about `events`); whether `LOCAL_PEERPID` is exposed to Swift under that name; the real queue depth under load.
