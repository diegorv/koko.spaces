# core-command-wire: logging audit

Slice: `Sources/KokoCore/Command/` wire files (parser, request, reply, errors, transport result, protocol, peer, saved-arrangement detail).
The slice is pure value code with no `os` import. It has no log calls. Every gap below is a decision or a swallowed failure whose trace has to be written by a caller (the socket server, the socket client, `KokoCLI.main`, `KokoCommand.run`).

Callers I read to be sure who logs what (not part of the slice, quoted only for context):
`Sources/KokoPlatform/CommandSocket/LiveCommandSocketServer.swift`, `LiveCommandSocketClient.swift`, `CommandLogLine.swift`, `Sources/KokoCLI/KokoCLI.swift`, `Sources/KokoCore/ReadModel/KokoCommand.swift` (lines 20-130).

## 1. Files read (in full)

| File | Lines |
|---|---|
| Sources/KokoCore/Command/CommandParser.swift | 1001 |
| Sources/KokoCore/Command/CommandReply.swift | 619 |
| Sources/KokoCore/Command/CommandRequest.swift | 599 |
| Sources/KokoCore/Command/SavedArrangementDetail.swift | 268 |
| Sources/KokoCore/Command/CommandErrorCode.swift | 42 |
| Sources/KokoCore/Command/CommandTransportResult.swift | 23 |
| Sources/KokoCore/Command/CommandProtocol.swift | 16 |
| Sources/KokoCore/Command/CommandPeer.swift | 10 |

Total 2578 lines, 8 files.

## 2. Existing logs

No `Logger`, `EventLog`, `print` or `os` import in the 8 files. Zero log calls in the slice.

Adjacent log calls that report on this slice's decisions (outside the slice, so listed for context only, not counted):

| file:line | category | level | public | private | day file? | problem |
|---|---|---|---|---|---|---|
| LiveCommandSocketServer.swift:240 `drop(reason)` -> `CommandLogLine.dropped` | socket (EventLog) | notice | `? dropped <why>`: other user uid N, unknown peer, timeout, closed, too long, not request JSON | none | yes | `badJSON` hides why the decode failed (gap 01). `unknown peer` and `closed` drop the errno (gap 09). |
| LiveCommandSocketServer.swift:298-299 `handled` | socket (EventLog) | `.debug` for a successful read, notice otherwise | command wire name, flags, `-> ok [changed] rev N display acted ended [..] wait/took ms`, or `-> <code> rev N` | selectors, names, messages, choices | yes for mutations, refusals and errors; no for successful reads (`.debug`) | A refusal logs only its code. The reason is in the private part, which the day file drops (gap 04). Selector values are private even when they are plain numbers (gap 06). The line is written before the reply is encoded and sent (gap 02). |
| LiveCommandSocketServer.swift:302 `protocolMismatch` | socket (EventLog) | notice | `? protocol N -> protocol_mismatch` | none | yes | Level is notice for a version skew that fails every command. Does not name the peer (gap 10). |
| LiveCommandSocketServer.swift:317 | socket (bare Logger) | notice | `could not write a reply: <errno text>` | none | no | A reply the client never got, after the `handled` line said `ok`. Never persisted although it matters (gap 02). |
| LiveCommandSocketServer.swift:320 | socket (bare Logger) | error | `cannot encode a reply: <error>` | none | no | Same: the client sees "koko is not responding", the day file says `ok` (gap 02). The command name is not in the line. |
| LiveCommandSocketServer.swift:105, 126, 155 | socket (bare Logger) | notice | `listening`, `stopped listening`, `removed a stale socket` | none | no | Lifecycle, fine at notice, but they are not in the day file, so "was the socket up at 14:02?" is unanswerable after 16 h. The listening line has no path and no protocol version (gap 10). |

The client process (`koko`, `LiveCommandSocketClient`, `KokoCLI.main`) writes no log at all: no Logger, no file.

## 3. Gaps, by priority

Conventions: "proposed line" says category, level, public text, private part (SW-28). "Day file" says whether it should be written through `EventLog` (`socket` or `events`, notice or above, public part only). The `koko` CLI process does not log today. A CLI log needs a path to the day file: `EventLogFile` opens with `O_APPEND`, so a second process can append one short line. That is a design question for the lead (cross-cutting note A). A CLI line should use category `socket` with a leading `cli ` token. `koko log --category` only accepts `events` and `socket` (Parser 501-504).

### P1

#### core-command-wire-01
- File: `CommandRequest.swift:119-127` (`decode(line:)`), `:106-112` (`Decoded.invalid`). Caller `LiveCommandSocketServer.swift:259-260`.
- Symbol: `CommandRequest.decode`, two `try?`.
- Silent today: header failure (not JSON, no `protocol`) and body failure (unknown `command`, missing `dryRun`, `workspace`, `window`, wrong type) both collapse into `.invalid`. The server logs `? dropped not request JSON` and closes with no reply, so the CLI prints "koko is not responding".
- Bug I could not diagnose: a script or old `koko` binary (the CLI symlinked into PATH can be an older build than the running app) sends `zone 3` or a command the app does not know. The log says "not request JSON", which is false for well-formed JSON. Nothing says which key or command broke it.
- Proposed line: `? dropped not request JSON: <reason> bytes <n>` where reason is one of `not json`, `no protocol`, `unknown command`, `missing <key>`, `wrong type <key>`, `bad value <key>`. Core change: `Decoded.invalid(Reason)` with a pure enum filled from `DecodingError` (`keyNotFound(key,_)`, `typeMismatch(_, ctx)`, `dataCorrupted`). Key names are public. Private part: the raw `command` string when it is unknown.
- Logs through: `CommandLogLine.DropReason.badJSON` carries the reason; `LiveCommandSocketServer.admit` logs it (platform).
- Level: notice, category `socket`. Day file: yes.
- Volume: rare.
- Format cost: the e2e harness does not parse `? dropped` lines (checked `e2e/src`), so the change is cheap.
- Priority: P1.

#### core-command-wire-02
- File: `CommandProtocol.swift:11-15` (`encode`), `CommandReply.swift:456` (`line()`), `CommandRequest.swift:115` (`line()`). Doubles that can fail encoding: `SavedArrangementDetail.swift:94-96` (zone rect), `:145` (`Frame` of a free placement, `frame` from `Frame.swift:5-9`), `CommandReply.swift:197-201` (`TemplateZone`). Caller `LiveCommandSocketServer.swift:310-321`.
- Symbol: `CommandProtocol.encode` uses a default `JSONEncoder`, whose `nonConformingFloatEncodingStrategy` is `.throw`. A NaN or infinite frame makes the whole reply fail to encode.
- Silent today: `answer` logs the `handled` line (`-> ok`, notice) first, then `send` fails to encode and logs through the bare `logger.error("cannot encode a reply: …")`. That never reaches the day file and has no command name. The same for the write failure at `:317`. The client gets a closed connection and prints "koko is not responding".
- Bug I could not diagnose: `koko arrangement show` for a saved arrangement with a free-placement frame that held a non-finite value. The day file reads `arrangement-show -> ok`, the CLI says "not responding", and the cause (an encode error naming the key path) is gone after 16 h. I did not verify that a real Frame can hold NaN; the path is possible, not reproduced.
- Proposed line: `? reply not sent <command wire name> <encode|write>: <EncodingError coding path or errno text>` at `.error`. Coding path is key names only (public), e.g. `arrangement.workspaces[0].windows[1].frame.x`. No private part.
- Who logs: the platform `send`/`answer` through `EventLog(.socket)` at `.error`, replacing the bare Logger. Alternatively encode before writing the `handled` line and log one combined line.
- Day file: yes. Volume: rare.
- Priority: P1.

#### core-command-wire-03
- File: `CommandTransportResult.swift:4-10` (`notRunning`, `notResponding`), `CommandReply.swift:458-460` (`decode`), `CommandRequest.swift:115`. Callers `LiveCommandSocketClient.swift:17, 26, 31, 37, 42, 46, 49, 55`.
- Symbol: `CommandTransportResult`.
- Silent today: `.notResponding` stands for seven causes: request encode failed (17), `socket()` failed (26, e.g. EMFILE), write failed (37), deadline passed (42), `poll` error or timeout (46), EOF or read error before a full line (49), and a reply line that does not decode (55, `try?`). `.notRunning` stands for every `connect` errno (31): ENOENT, ECONNREFUSED, EACCES, ENOTSOCK. The CLI writes no log, so none of this is kept anywhere.
- Bug I could not diagnose: the user runs `koko switch 3` after an app update. The new app answered in a shape the old `koko` cannot decode (a missing key, a bad `savedAt` date at `CommandReply.swift:365-367`). The CLI prints "koko is not responding" while the app's socket log shows the request `ok`. The two logs disagree and the real reason, a `DecodingError` key path, was discarded by `try?`.
- Proposed line (CLI process): `cli <command wire name> -> <not_running errno N | not_responding at connect|write|wait|read|decode: <detail>>` at notice. Detail is an errno text or a `DecodingError` key path, both public. Private: none.
- Who logs: `LiveCommandSocketClient.send` knows each return site; keep the enum as it is and add a `diagnostic: String` returned by a `sendDiagnosed` (or log inside the client). Adding payloads to `CommandTransportResult` cases is the other route, but `KokoCommand.liveState` compares `result == .notRunning` (`KokoCommand.swift:67`) and tests pin the cases, so it costs more.
- Day file: yes if the CLI can append (note A); otherwise unified log category `cli` (notice, about 16 h).
- Volume: once per failed `koko` call.
- Priority: P1.

#### core-command-wire-04
- File: `CommandReply.swift:393-405` (`Failure`: `code`, `message`, `choices`), `CommandErrorCode.swift:18-19` (`refused`), also `ProfileChange.swift:172` and `CommandResolver.swift:1097` (34 `refused(` sites in the resolver, outside the slice).
- Symbol: `CommandReply.Failure`.
- Silent today: `refused` is the catch-all ("the message says why"). `CommandLogLine.outcome` (platform) writes only `[failure.code.rawValue] rev N` in the public part. The message and the choices go in the private part, which the day file drops. So the day file reads `switch -> refused rev 12 wait 0 ms took 1 ms` and nothing else.
- Bug I could not diagnose: "my hotkey or script did nothing". Was it refused because the workspace number is taken, the last workspace cannot be deleted, a template was not found, the display has no slot? Only the live unified log with `--info` sees the private message, and only for 16 h.
- Proposed: a stable public `reason` slug on `Failure` (e.g. `number_taken`, `last_workspace`, `name_exists`, `slot_unknown`, `uuid_invalid`), set at each `refused(...)` site. Keep it off the wire by leaving it out of `Failure`'s Codable keys, so the protocol and the CLI output do not change. A `message` stays private as today.
- Public line: `switch -> refused reason <slug> rev 12 …`. For `no_such_*` add `choices <n>` (count, public). Private: message and choices as today.
- Who logs: `CommandLogLine.outcome` (platform) reads `failure.reason`. The slug is made in core (resolver, `ProfileChange`) and travels in the return value, so purity holds.
- Day file: yes (public). Volume: per refused command, rare.
- Cost: `Failure` is `Equatable`; tests compare failures, so decide whether `reason` takes part in `==` (I would exclude it).
- Priority: P1.

#### core-command-wire-05
- File: `CommandParser.swift:42-96` (dispatch and `default` at 94), and every `.usage(problem:)` return from 43 to 1000: parse functions at 100-870, helpers `windowKey` 900-909, `wholeNumber` 913-916, `displayGiven` 921-924, `helpOrDisplay` 929-933, `MutationFlags.read` 966-999 (`unknown option` 994, `needs a value` 989). Also the `.help` returns at 51, 101, 122, 145, 221, 244, 266, 293, 322, 350, 368, 392, 416, 444, 473, 483, 512, 534, 554, 577, 615, 669, 734, 762, 794, 822, 850, 930.
- Symbol: `CommandParser.parse` and `Parsed.usage`.
- Silent today: every client-side refusal is printed to stderr and forgotten. `koko` never contacts the app for it, so neither the socket log nor the Engine line sees the call. `KokoCLI.main` writes no log for any outcome.
- Bug I could not diagnose: a Shortcut, a script or a hotkey calls `koko zone 02 --window front`. The parser refuses `02` (`wholeNumber` rejects a leading zero, 913-916), exit 2, stderr that nobody reads. The owner sees "nothing happened" and the app log has no trace of a call. The same for `koko rename 3 3` (digits-only name, 882-886), a missing `--display` (all display-scoped commands, e.g. 133, 156, 336, 382), `delete` without `--yes` (335), and `--help` anywhere turning a command into help with exit 0 (see gap 13).
- Proposed line (CLI process, after `KokoCommand.run`): `cli <first word> <status exit N: ok|usage|help|not_running|…> flags [--dry-run --json …] operands <n>` at notice. Public: first argument if it is one of the known command words, flag names from the fixed vocabulary (`--dry-run`, `--json`, `--yes`, `--seat`, …), the operand count, the exit status and the parse kind (`usage`, `help`, `offline`, `socket`). For `usage`, public also the static prefix of the problem text, that is, the text before the first `: ` (every problem text is `<static words>: <typed operand>` or fully static, so the cut keeps the typed part private). Private: the full argv and the whole problem text.
- Who logs: `KokoCLI.main` after `KokoCommand.run`; `KokoCommand.Outcome` (core, pure) gets a small `trace` value built from `Parsed`. No change to the parser's returns.
- Day file: yes if the CLI can append (note A). Volume: once per `koko` call; a polling script is possible, so make `ping` and `state` successes `.debug`/unlogged and everything else notice.
- Priority: P1.

### P2

#### core-command-wire-06
- File: `CommandRequest.swift:12-103` (selector fields as typed: `workspace`, `display`, `into`, `variant`, `slot`, `combination`), consumed by `CommandLogLine.parts(of:)`.
- Symbol: selectors as typed.
- Silent today: every selector (`workspace`, `display`, `into`, `variant`) is in the private part, even when it is `5` or `focused`. A `no_such_workspace` or `no_such_display` line therefore does not say which number was asked for.
- Bug I could not diagnose: `koko switch 9 --display 2` returned `no_such_display`; the day file shows neither the workspace nor the display asked for.
- Proposed: in `CommandLogLine.parts`, put a selector in the public part when it is only ASCII digits (a workspace number, a variant number) or one of the fixed keywords of the selector grammar (`focused`, `front`, and the like; the lead should confirm the list against `CommandResolver`). Names, bundle ids and anything else stay private. Public text: `ws 5 display 2`.
- Who logs: `CommandLogLine` (platform); data from the request, no core change.
- Day file: yes. Volume: per command. Priority: P2.

#### core-command-wire-07
- File: `CommandReply.swift:65-102` (`Mutation`: `changed`, `isFocusOnly`, `workspace`, `messages`, `ended`).
- Symbol: `Mutation`.
- Silent today:
  - `changed == false` is a success. The day file shows `ok rev N` with no reason. A `switch` that did nothing (already shown, hidden target not found on the display, rule ignored) cannot be told from one that moved.
  - `isFocusOnly` is not in the public part, so a `focus-display` that moved only the focus looks like a no-op.
  - The created workspace (`mutation.workspace`) appears only as its name in the private part (`hidden(of:)`); its id is not public unless the resolver also sets `acted.workspace` (I did not verify).
  - `messages` (the core's announce texts, which are HUD text and therefore private) carry the reason of a no-op, so the day file loses it.
- Bug I could not diagnose: "koko new --display 2 worked but where is the workspace?" and "switch said ok but nothing moved".
- Proposed: add a public `note` slug to `Mutation` (not on the wire: `Mutation` has a custom `encode`, so leaving it out is natural), e.g. `already_shown`, `no_change`, `focus_only`. Log `focus-only`, `created ws <id>#<n>` in the public part. Core fills the slug from the resolver; platform prints it.
- Day file: yes. Volume: per mutation. Priority: P2.

#### core-command-wire-08
- File: `CommandReply.swift:505-570` (`init(from:)`): `:508-515` protocol mismatch, `:546-553` the `else` that reads a ping, `:556-564` unknown error code.
- Symbol: `CommandReply.init(from:)`.
- Silent today:
  - A reply in another protocol keeps only `app` (`try?` with `?? ""` at 512). Everything else is dropped.
  - An error code this client does not know is rewritten to `protocol_mismatch` and the real `wire.message` and `choices` are dropped.
  - An `ok` reply whose keys match none of the known shapes falls into the ping branch, which throws `keyNotFound(pid)`. The client then turns that into "not responding" (gap 03). The real problem (an unknown reply kind) is hidden by an unrelated key name.
- Bug I could not diagnose: a newer app than the `koko` on PATH: new error code or reply kind shows as a protocol or "not responding" error with no trace of what the app said.
- Proposed line (CLI, same line as gap 03): `cli … reply protocol <n> app <x>`, `reply unknown error code <code>`, `reply unknown shape keys [..]`. Public: protocol number, app version text, code string, top-level key names. Private: `wire.message`. Also keep `wire.message` inside the rewritten failure so stderr shows it.
- Who logs: `LiveCommandSocketClient` (platform) or `KokoCommand.answer`. Core change is to make the decode error specific (e.g. throw an `unknownReply(keys:)` instead of reaching the ping branch).
- Day file: yes if CLI can append. Volume: rare. Priority: P2.

#### core-command-wire-09
- File: `CommandPeer.swift:7-9` (`isAllowed`), `CommandTransportResult.swift:12-22` (exit status 69 for four different causes). Callers `LiveCommandSocketServer.swift:244-247`, `readLine` 263-282.
- Symbol: `CommandPeer.isAllowed`, `DropReason`.
- Silent today: the uid check logs `another user, uid N` (good, public). But `getpeereid` failing logs `unknown peer` without errno, and `readLine` maps every non-positive read that is not EINTR/EAGAIN to `.closed`, so a peer that closed and a real read error (ECONNRESET, EBADF) look the same. Accepted connections (the normal case) log no peer at all, not even a pid (`LOCAL_PEERPID` via `getsockopt` is available).
- Bug I could not diagnose: "something keeps connecting and closing" or a flood of drops; the log cannot say which process.
- Proposed line: `? dropped unknown peer errno <n>`, `? dropped closed read error <errno text>` at notice (socket, day file); and on the `handled`/`dropped` lines add `peer pid <n>` (public, a number). Volume: rare for drops; the pid word adds about 10 bytes per request.
- Who logs: platform server; `CommandPeer` stays a pure uid compare.
- Priority: P2.

### P3

#### core-command-wire-10
- File: `CommandErrorCode.swift:5-28`, level choice in `CommandLogLine.level` (platform).
- Silent today: every failure is logged at `.default` (notice) whatever its code. `protocol_mismatch` (a skew that fails every command), `not_trusted` (Accessibility revoked, so every command fails) and `shutting_down` look like ordinary user errors such as `no_such_workspace`.
- Proposed: `.error` for `protocol_mismatch` (including the line at `LiveCommandSocketServer.swift:302`) and `not_trusted`; `.notice` for the rest. Add the server's protocol version and socket path to the `listening` line (`:105`) at notice, through `EventLog(.socket)` so the day file records when the socket was up. Volume: rare. Priority: P3.

#### core-command-wire-11
- File: `SavedArrangementDetail.swift:201-202, 205-207, 210, 212, 219-237 (221-223, 229, 235), 239`.
- Symbol: `SavedArrangementDetail.init(_:profile:combination:in:appName:)`.
- Silent decisions (all fall back to `nil`/first and show only as `null` in the reply):
  - `:201` `uniquingKeysWith: first` hides duplicate workspace ids in the state, an invariant break.
  - `:202` the same for two slots that saved one display. The input is a Dictionary, so "first" is not stable between processes: the reported `slot` of a free placement can flip between runs.
  - `:206` a shown workspace deleted since becomes `null`.
  - `:210` `shownBy` takes the first slot showing the workspace, also unordered.
  - `:212` a variant with no zone layout gives zero zones; `:229` a zone placement whose zone is not in that layout gets `zoneNumber null`.
  - `:221-223` a member gone since, or with no tracked window, gives nil app, bundle id, title, key; `:235` a display with no slot gives nil.
- Bug I could not diagnose: `koko arrangement apply` left windows unplaced; `arrangement show` shows `null` zone numbers but the apply path (resolver, other slice) makes the same silent choices and the log does not say which placement it skipped.
- Proposed: an `.debug` count in the `arrangement-show` handled line (platform, from the reply): `workspaces N shown-gone M members-gone K zone-missing Z`. These counts are public numbers. The titles, app names and frames in this reply are private data and must not be logged. The lead should ask the apply-path auditor for a per-placement reason there.
- Day file: no (`.debug`, read). Volume: per `arrangement show`. Priority: P3.

#### core-command-wire-12
- File: `CommandReply.swift:261-266` (`DisplaySlot.all`, `?? SlotRule.unclassified` at 264), `:185-189` (`TemplateEntry`, `first { $0.zone == index + 1 }?.direction`).
- Symbol: fallbacks to a default.
- Silent today: a display no rule matches is reported `unclassified` (fine, documented), but nothing records at display-change time that a display fell back; the `rules` read reply is logged as `ok` only. A template accordion that points to a zone number outside the layout is ignored without trace.
- Proposed: the slot of each display belongs in the Engine's displays-changed line (cross-reference to the displays auditor); here, `rules`/`templates` reads (`.debug`) add counts: `displays N unclassified M`, `templates N`. Priority: P3. Volume: per read.

#### core-command-wire-13
- File: `CommandParser.swift:958` (`values` "the last wins"), `:966-999` (`MutationFlags.read`), `:988-990`, `:101` and the other 28 `--help` checks, `:714, :723`, `:280, :378, :459, :602, :708, :747, :778` (trim and blank checks), `:339` (`into` vs workspace compared lowercased).
- Symbol: parser-side rewrites.
- Silent today, none visible to the user:
  - a repeated value flag (`--display a --display b`) silently keeps `b`;
  - a value that starts with `-` is read as the next flag (`--name -x` fails with "needs a value");
  - `-h` or `--help` anywhere turns the whole command into help with exit 0, even when it was meant as an operand where the parser does not honour `--` (switch, move-workspace, swap, send, zone, focus, renumber, delete, show-all, new, prefer, log);
  - a UUID is rewritten to capitals before it is sent (714, 723).
- Proposed: these are visible in the CLI invocation line of gap 05 only if the argv is logged. Public part: add `repeated <flag>` and `help-by <flag>` words when the parser sees them. That needs `MutationFlags` to count repeats (a small pure addition) and `Parsed` to carry the facts. Private: the argv.
- Day file: with gap 05. Volume: rare. Priority: P3.

#### core-command-wire-14
- File: `CommandReply.swift:47-62` (`Ping`), `:17-45` (`Outcome`), and the read outcomes `.state`, `.templates`, `.rules`, `.profiles`, `.arrangements`, `.arrangement`.
- Silent today: `CommandLogLine.outcome` logs a `ping` as `ok rev N` and every other read as `ok`. `ready` and `trust` are not logged, so "koko was running but not launched / Accessibility revoked at 09:40" cannot be reconstructed afterwards. Reads are `.debug` and never reach the day file.
- Proposed: public `ready <bool> trust <trusted|untrusted|revoked> pid <n>` on the ping line, and `state bytes <n>` for `.state`. Level: keep `.debug`, but write the ping line at notice when `ready` is false or `trust` is not `trusted`, so the day file records the unhealthy state. Volume: a poller may call `ping` every second; keep the healthy case at `.debug`. Priority: P3.

#### core-command-wire-15
- File: `CommandRequest.swift:208, 242, 262, 277` (`decodeIfPresent(...) ?? false` for `seat`, `off`, `gather`, `switch`) and the whole `init(from:)` 175-368, which ignores keys it does not read.
- Symbol: defaulted and ignored request keys.
- Silent today: a request from a newer client with an extra key is accepted and the key is ignored; a missing optional flag silently means `false`. Nothing records it.
- Bug I could not diagnose: a newer `koko` sends `--gather`/`--seat`/`--switch` to an app whose decode ignores a key it does not know, and the flag silently has no effect. Same bundle makes this rare; a stale link in PATH makes it possible.
- Proposed: in `decode`, compare `container.allKeys` with the keys the command reads and return the extras in a `Decoded.request(_, ignoredKeys:)`; the server adds `ignored [key,…]` (public key names) to the `handled` line. Priority: P3. Volume: rare.

## 4. Cross-cutting notes for the lead

A. The `koko` CLI is a separate process that logs nothing, and gaps 03, 05, 08, 13 only exist there. The decision needed: the CLI appends one short line to the day file (`EventLogFile` opens with `O_APPEND | O_CREAT`, `EventLogFile.swift:103`, so small appends from two processes interleave safely; pruning stays the app's job) or the CLI logs to the unified log only (category `cli`, about 16 h). I recommend the file: a line through `EventLog(.socket)` with a leading `cli ` token needs no new category, and `koko log --category` (Parser 501-504) needs no change.

B. Pattern for a pure core that must not log: return a public slug beside the message. `Failure.reason` (gap 04) and `Mutation.note` (gap 07) are the same idea as a reducer returning a "why" with its effects. Keep the slug off the wire (custom `CodingKeys`) so `koko --json`, the e2e driver and the protocol stay as they are. The slug set must be closed and documented next to `CommandErrorCode`.

C. A public/private split rule for typed text that is cheap and mechanical: digits-only or fixed keywords are public, everything else private (gap 06). For parser problems, the text before the first `: ` is static and public, the rest is private (gap 05). I checked that every `.usage(problem:)` in the parser follows the `<static>: <typed>` shape or is fully static.

D. The `handled` line is written before the reply is encoded and sent (`LiveCommandSocketServer.swift:296-317`), so it describes what the Engine decided, not what the client received. Either write one line after the send, or log the send failure through `EventLog` at `.error` (gap 02).

E. A silent `try?` in this slice always ends in the same user-visible text, "koko is not responding" (gaps 01, 02, 03, 08). That one message hides at least eleven different causes. Any fix that adds a reason string helps all four.

F. Not verified: the selector keyword list for gap 06; whether the resolver sets `acted.workspace` for `new` (gap 07); that a NaN `Frame` can reach a saved arrangement (gap 02). I did not run the app or any test; findings are from reading the source.
