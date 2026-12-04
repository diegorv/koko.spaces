# 16: Every failure of the command socket and every `koko` CLI outcome is written to the day file

**Status:** wontfix
**Blocked by:** 01, 05

**What to build:** The command socket server writes each failure it hits (it cannot start, its accept thread dies, a reply is lost, a request line is dropped) to the day file, with the failing step and the errno. The `koko` CLI appends one `cli <command> -> <outcome>` record per failed or refused invocation, naming the connect errno and which "not responding" cause it hit. `koko log` gains `--since`, `--level` and `--grep`. The switch-URL lines say which rule rejected a URL.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 16)
Decisions: D1 (the private part reaches the day file in a separate `private` field, printed only with `koko log --private`) and D2 (two always-on tiers, `events-*.jsonl` and `debug-*.jsonl`) are decided by the owner. D8 (non-Engine code reaches the file through a process-wide `EventLog` sink) and D9 (the CLI appends `cli ...` records to the same day file, category `socket`, failures always, successful reads in the debug tier only) are recommended, open at triage.

## Problem and evidence

The server writes three request-time lines through `requestLog`, an `EventLog(.socket, file:)` (`Sources/KokoPlatform/CommandSocket/LiveCommandSocketServer.swift:240, 298-299, 302`). Every lifecycle and failure line uses the bare `static let logger` (`:21`), so it stays in the unified log, which kept koko's notices about 10 h when it was last checked. The `koko` process has no log call at all (`Sources/KokoCLI/KokoCLI.swift`, `Sources/KokoPlatform/CommandSocket/LiveCommandSocketClient.swift`). A failed `koko` call therefore leaves nothing on either side.

Server side. The new lines are category `socket`. "File" is Y when the line reaches the day file as soon as it goes through `EventLog`, and R when it needs the routing from Issue 05 first.

| ID | Where | Silent today | Proposed line (level, public text; private part) | File, volume |
|---|---|---|---|---|
| P1-54 | `Sources/KokoCore/Command/CommandRequest.swift:119-127`; the drop at `LiveCommandSocketServer.swift:259-260` | A header or body decode failure collapses to `.invalid` and logs `? dropped not request JSON`, which is false for valid JSON from an older CLI | `.default`, `? dropped not request JSON: <not json/no protocol/unknown command/missing <key>/wrong type <key>> bytes <n>`; none | Y, rare |
| P1-55 | `LiveCommandSocketServer.swift:287-322` (`handled` written at `:298-299`, before `send` at `:307`; the two failure lines at `:317` and `:320` are bare) | `handled ... ok` is in the file before the reply is encoded or written. An encode or write failure is unified-only, names no command, and the client prints "not responding" for a desk change that happened | `.error`, `? reply not sent <command> <encode/write>: <coding path/errno>`; none. Or write the `handled` line after the send | Y, rare |
| P1-58 | `LiveCommandSocketServer.swift:62-107` (each `return false`), `:129-133` (`failed`); the result is dropped at `Sources/KokoSpaces/KokoSpacesApp.swift:106` | Start failures are bare-logger errors with the socket path `.public`. The app runs with no socket, and `koko state` answers from the stale `state.json` with exit 0 | `.fault`, `socket not listening: <step> failed errno <e>`, step one of `create folder`, `chmod folder`, `stat`, `open probe`, `probe`, `remove stale`, `open`, `bind`, `chmod or listen`, `pipe`, or `path is <n> bytes, the most is 103`, or `another server holds the socket`; private: the path | R, rare |
| P1-59 | `LiveCommandSocketServer.swift:187-208`, `:225-228` | The accept thread's death is a bare error. The socket file stays, so the CLI sees ECONNREFUSED and says "not running" for the rest of the run | `.fault`, `socket stopped accepting: <poll errno <e>/listener failed>`; none | R, rare |
| P1-60 | `Sources/KokoPlatform/CommandSocket/SocketCalls.swift:24, 31`; `LiveCommandSocketServer.swift:89, 249-252` | The results of `setsockopt` and `fcntl` are ignored. A missing `SO_RCVTIMEO` lets one silent client hold the single accept thread | `.error`, `socket option <name> failed errno <e>`; none | R, rare |
| P2-32 | `LiveCommandSocketServer.swift:239-261`, `:267-283`; `CommandLogLine.swift:58-69` | `? dropped closed before a request` joins EOF, `ECONNRESET` and any read error; `unknownPeer` hides its errno; no peer pid | `? dropped <why> errno <e> peer pid <p>`; none | Y, rare |
| P2-33 | `CommandLogLine.swift:99-243` | Every selector is private, so a failure reads `switch -> no_such_workspace rev R` and cannot say which number was asked | Digit selectors and grammar keywords go in the public part; names stay private | Y, per command |
| P2-34 | `LiveCommandSocketServer.swift:209-219` | An accept loop that fails with `EMFILE` repeats every 100 ms, so a file line would be written ten times a second | The first failure is written at once, then at most one line per minute with the count; `accept recovered after <n> failures` on the next success | R, rare |

The errno of a failed `pipe()` is read after `close(listener)` and `unlink` have run (`LiveCommandSocketServer.swift:81-85`), so the line may carry the wrong error. The new lines read `errno` into a local straight after the failing call.

CLI side. The CLI process dies at once, and `EventLogFile.write` is an async stream that is lost at exit (`Sources/KokoPlatform/EventLogFile/EventLogFile.swift:58-60`), so these records need a synchronous append that finishes before `exit` (D9).

| ID | Where | Silent today | Proposed line (level, public text; private part) | File, volume |
|---|---|---|---|---|
| P1-56 | `LiveCommandSocketClient.swift:16-56`; `Sources/KokoCore/Command/CommandTransportResult.swift`; `KokoCLI.swift:31` | `notResponding` stands for seven causes (request not encoded `:17`, `socket()` failed `:26`, write failed `:37`, deadline `:42`, poll failed or timed out `:46`, read closed or failed `:49`, reply did not decode `:55`). `notRunning` stands for every connect errno (`:31`). The errno and the decode error are thrown away | `.error`, `cli <command> -> <not_running errno <e>/not_responding at <socket/write/wait/read/decode: <detail>>>`; the decode error text | CLI, per failed call |
| P1-57 | `Sources/KokoCore/Command/CommandParser.swift` (about `:42-1000`); `KokoCLI.swift` | A usage error or `--help` goes only to stderr | `cli <first word> exit <n> <ok/usage: <static prefix>/help> flags [..] operands <k>`; the argv. A successful `ping` or `state` is written in the debug tier only | CLI, per call |
| P1-61 | `Sources/KokoCore/ReadModel/KokoCommand.swift:181` | `koko state` reads settings with `try?`, so an unreadable or undecodable `settings.json` looks like "no preferences" | A warning on stderr, and `cli state settings <missing/unreadable/undecodable>` | CLI, rare |

Switch URL. `Sources/KokoSpaces/AppDelegate.swift:31-44` holds one text, "not a switch URL", for every rejection of `SwitchURL.number(in:)` (`Sources/KokoCore/Events/SwitchURL.swift:11-20`: scheme, host, a path, no `number` item, not a whole number, outside 1...9). A `display=` value that does not parse silently becomes nil (`SwitchURL.swift:28-32`). A nil engine is reported as "untrusted" (`AppDelegate.swift:37-38`).

| ID | Proposed line | File, volume |
|---|---|---|
| P1-62 | Category `url`, `.default`: `dropped url: <bad scheme/bad host/has a path/no number/not a number/out of range/engine not ready/untrusted>`, URL private. And `switch url display ignored: malformed`, URL private | R, rare |

The report writes the second line as `url display ignored: malformed`. That starts with `url `, and the e2e oracle parses any line shaped `url <word> ...` as a sent URL (`e2e/src/oracles/events.ts:39`), so the text is changed here. The sent-URL line `url <kind>` is unchanged.

Issue 09 (`.scratch/bug-audit-2026-12-02/issues/09-test-the-switch-url-trust-gate.md`) moves the trust gate from `AppDelegate` into `KokoPlatform`. The URL lines of this Issue go wherever the gate ends up. Issue 09 stays open.

Issue 08 (`.scratch/bug-audit-2026-12-02/issues/08-blocked-socket-is-not-not-running.md`) changes how the CLI classifies connect errors: only `ENOENT` and `ECONNREFUSED` stay "not running", and any other errno gets its own error code. This Issue only logs the outcome, and it logs the connect errno for every connect failure, so it works with the classification as it is today and with the one 08 adds. The outcome word in the `cli` record is the name of the `CommandTransportResult` case or error code at the time. Both Issues change `CommandTransportResult`, so whichever lands second rebases. Issue 08 stays open.

`koko log` has no `--since`, `--level` or text filter (`Sources/KokoCore/Command/CommandParser.swift:482-506`, consumers G14). This is the P3 item. The forms below are assumed, and triage settles them.

## Acceptance criteria

- [ ] A request line that is valid JSON but not a request of this protocol (unknown command, missing key, wrong type) drops with its own reason in `? dropped not request JSON: <reason> bytes <n>`. A line that is not JSON keeps the reason `not json`.
- [ ] A reply that is not written or not encoded leaves one `.error` record naming the command, in the file. The `handled` line is either written after the send or followed by that record.
- [ ] A server that fails to start writes a `.fault` record with the failing step and its errno, and the errno is the one of the failing call. A second server that finds the socket held writes `another server holds the socket`.
- [ ] The accept thread's end by poll error or listener failure writes a `.fault` record. A failed `setsockopt` or `fcntl` writes an `.error` record, and the connection is dropped instead of read.
- [ ] Accept failures are written once at the start, then at most once a minute with a count, and `accept recovered after <n> failures` follows the next success.
- [ ] A dropped connection's line carries `errno` and the peer pid where the platform call gives them. A digit selector is public and a typed name stays private.
- [ ] Each `notResponding` cause and each connect errno gives its own `cli <command> -> ...` outcome. No argv text, no name and no path reaches the public part.
- [ ] A `koko` invocation that fails or is refused is in the day file before the process exits. Successful `ping` and `state` calls are written in the debug tier only. `koko state` keeps its stdout and exit status when it warns about settings.
- [ ] `koko log --since <time>`, `--level <notice|error|fault>` (that level and above) and `--grep <text>` (substring of the text) keep matching records, in any order with `--last`, `--category` and `--json`, and each is applied before `--last`. A bad value is a usage error, exit 2. `docs/spec/cli.md` and `skills/koko/SKILL.md` are updated by Issue 20.
- [ ] The URL lines name the rejecting rule, say "engine not ready" apart from "untrusted", and flag a malformed `display=`. None starts with `url `.
- [ ] Every new `socket` and `url` line leaves the `processed` line and the oracle's four shapes untouched (report section 6.3).
- [ ] Tests, written first and seen failing: a socket server test with a failing write (`Tests/KokoPlatformTests/LiveCommandSocketTests.swift`, which already reads an `EventLogFile` in a temporary folder back at `:200`); CLI transport results, one test per cause and per connect errno; the filter parsing (`CommandParserTests`, `KokoCommandTests`).
E2E: quick

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: The report's source column for P1-55 also cites pcsc-04 (a request that never finishes leaves no line, because `handled` is written only after the handler returns). The proposed line of P1-55 does not cover it, so it is left to triage.
- 2026-12-02: The report says P1-57 is written "per call" with an `ok` outcome, while D9 names failures and successful reads only. A successful mutation already has the server's `handled` line, so this Issue writes a `cli` record for it only if triage asks.
- 2026-12-02: Issue 05 routes the existing bare-logger lines of the server (`LiveCommandSocketServer.swift:65, 71, 105, 126, 131, 147, 155, 201, 206, 215, 317, 320`) and keeps their text. This Issue then gives the failure ones the step, errno and level of the table above, so it waits on 05.
- 2026-12-02: `Package.swift` has no test target for `KokoCLI` or `KokoSpaces`. The `cli` record's building and the URL rejection reasons have to live in `KokoPlatform` or `KokoCore` to be tested, with `KokoCLI.swift` and `AppDelegate` only forwarding.
- 2026-12-02: Not checked: whether the peer pid is available under the name `LOCAL_PEERPID` (written from memory in the work file), and whether `O_APPEND` keeps whole lines from two processes apart (D9 relies on it).
- 2026-12-02: Stale lines of the report fixed: P1-54 cites `CommandRequest.swift:104-127`, whose decode is at `:119-127`; P1-62 cites `AppDelegate.swift:29-44`, whose loop is at `:31-44`.
- 2026-12-03: Closed as `wontfix` on the owner's choice, after the review of the remaining Issues against the code at b5214e59 ([review](../work/review-2026-12-03/review.md)). Issue 22 writes the server's start, accept-thread and reply failures to the day file, the failing step public and the system error private. `another server holds the socket` is already the trace of the one real bug here, two koko copies at once (`bug-audit-2026-12-01` Issue 04). Left: the errno number, a `.fault` level, the peer pid, the drop sub-reasons, the URL rejection reasons and the `koko log` filters, each cosmetic or not worth its cost. The CLI-side record needs a second, synchronous writer and dedup for e2e polling; `bug-audit-2026-12-02` Issue 08 puts the connect error on stderr instead. If a false `not running` persists after that, file a small Issue for a CLI transport record.
