# 03: Every CLI request leaves one log line with its outcome

**What to build:** No log line exists for a CLI or socket request. Dry runs never reach `process` (`Engine.swift:508-510`), and refusals (`not_ready`, `revision_conflict`, `no_such_*`) return before any event runs, so they leave nothing. A connection dropped for a timeout, an over-long line or bad JSON is closed silently (`LiveCommandSocketServer.swift:213-215`, `:241`). After the 2026-11-27 session, no one could tell which commands the agent sent, which failed or why.

With this Issue, `LiveCommandSocketServer.answer` (`:263-276`), the one place that sees every request and every reply, writes one `socket` line per request. `admit` writes one line per dropped connection. Event lines that say too little gain their numbers.

**Files:** Sources/KokoPlatform/CommandSocket/CommandLogLine.swift (new), Sources/KokoPlatform/CommandSocket/LiveCommandSocketServer.swift (`answer`, `Connection` at `:35`, `admit`), Sources/KokoPlatform/Engine/EventLogLine.swift (`kind`, `:80-138`), Tests/KokoPlatformTests/CommandLogLineTests.swift (new), Tests/KokoPlatformTests/EventLogLineTests.swift, docs/spec/persistence-and-recovery.md ("Event log"), docs/spec/cli.md

**Blocked by:** 02 (the level rule)

**Status:** ready-for-agent

**Notes:**

- `CommandLogLine` is a pure enum like `EventLogLine`:
  - `handled(_ request: CommandRequest, reply: CommandReply, waited: Duration, took: Duration) -> (public: String, private: String)`
  - `dropped(_ reason: DropReason) -> String`
  - `Connection` gains `acceptedAt: ContinuousClock.Instant`, set in `acceptConnections`. That splits the latency into time waiting in the queue and time handling.
- Shape, for example:
  ```
  send window 41 dry-run if-rev 812:57 -> ok changed rev 812:58 display <uuid>#0 acted ws 7#3 window 41 ended [] wait 0 ms took 38 ms | <private>
  zone 4 seat -> no_such_zone rev 812:58 wait 0 ms took 2 ms | <private>
  ? protocol 2 -> protocol_mismatch
  ```
- What goes where follows SW-28 (`docs/swift.md:80`) and the Issue 23 rule after its security review: no titles, no names, no app names in the public part.
  - **Public:**
    - the command's wire name, and its numbers: zone, renumber target, `--window` key
    - flags: `dry-run`, `seat`, `gather`, `switch`, `off`, `overwrite`
    - the `if-rev` token, the outcome code, `changed`, the revision
    - the resolved display key; the acted workspace id and number, window key and variant number
    - `ended`, and the durations
  - **Private:** workspace and display selectors as typed (they can be names), every name argument, bundle ids (`seat`, `unseat`, `rule-set`, `rule-remove`, `acted.window.app`), `messages`, and the error `message` and `choices`.
- Levels, per Issue 02: `.notice` for mutations, refusals, errors and dropped connections; `.debug` for reads (`ping`, `state`, `rules`, `templates`), which a client may poll.
- Event lines that gain detail (public parts only):
  - `appRulesChanged rules <count> preferred [<n>:<display key> …]`
  - `rename <wsid>`
  - `chooseTemplate` and `applyTemplate`: the display key or `to <wsid>`, and `zones <n>`
  - `seatApp` and `unseatApp`: `zone <z> variant <v> in <wsid>`
  - `delete <wsid> display <key|none> into <wsid|auto>`
  - `createWorkspace`: its display
  - the variant events: index and wsid or display
  - `gather`: its display
  - `moveShownWorkspace`: its direction
  - `setAccordion`: zone and direction
  - `setAccordionPadding`: the value
- `EventLogLineTests.swift:125-127` expects exactly `"#10 rename queued 0 effects 0"`. The new `rename` line changes that string. This is the intended new output, not a loosened check: change it in the same commit and name it in the Comments.

- [ ] Test first: `CommandLogLineTests`, failing first because the type does not exist:
  - a mutation reply gives kind, flags, outcome, revision, display, acted and durations
  - a dry run says `dry-run` and the revision it did not move
  - a refusal gives its code and revision, never its message
  - names, selectors and bundle ids go only to the private part
  - a read gives its kind and revision
  - a protocol mismatch gives the version it got
  - a dropped connection gives why
- [ ] `EventLogLineTests` gains one test per enriched event above, each with its expected string written in the test.
- [ ] `answer` and `admit` write their lines, and a review reads each call site.
- [ ] The docs name the `socket` line, its parts and its levels.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-27: opened from the CLI session review (socket logging analysis).
