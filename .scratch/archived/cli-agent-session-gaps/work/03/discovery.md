# Discovery: Issue 03, every CLI request leaves one log line with its outcome

Read: the Issue, `spec.md`, `docs/swift.md` (SW-19, SW-20, SW-27, SW-28, SW-40), `docs/decisions/open-questions.md`, `docs/decisions/ux-decisions.md`, the work folder of Issue 02. GLOSSARY and ADRs are not changed. Issue 02's `EventLogLine.level` and its `.notice`/`.debug` rule are reused as they are.

## Files that change

- `Sources/KokoPlatform/CommandSocket/CommandLogLine.swift` (new): the pure `socket` line text, `handled`, `protocolMismatch`, `dropped`, `level`.
- `Sources/KokoPlatform/CommandSocket/LiveCommandSocketServer.swift`:
  - `Connection` :34-38 gains `acceptedAt`; `acceptConnections` :177-222 sets it right after `accept` (:202).
  - `admit` :227-244: every `nil` return logs one line (:232 peer lookup, :235 other uid, :241 read, :243 bad JSON). The existing notice at :234 becomes the `dropped` line.
  - `readLine` :248-263 throws why no line came (timeout, closed, too long) instead of `nil`.
  - `answer` :265-279 logs the handled line (with `waited`, `took`) and the mismatch line; `.invalid` (:274) stays as it is, since `admit` never passes it.
- `Sources/KokoPlatform/Engine/EventLogLine.swift:101-159` `kind(_:)`: enrichments listed in the Issue (appRulesChanged, rename, chooseTemplate, applyTemplate, seatApp, unseatApp, delete, createWorkspace, the eight variant events, gather, moveShownWorkspace, setAccordion, setAccordionPadding). Its doc comment (:96-100) is rewritten to match.
- `Tests/KokoPlatformTests/CommandLogLineTests.swift` (new), `Tests/KokoPlatformTests/EventLogLineTests.swift`: `:126-128` rename expectation becomes `#10 rename 1 queued 0 effects 0` (the Issue's intended change); one new test per enriched event.
- `e2e/src/oracles/events.test.ts:111` and `e2e/src/fixtures/events.ts:56` (rename text); `e2e/src/fixtures/events.ts:87-97` (`added`: `test` is the Swift source text for createWorkspace, applyTemplate, applyVariant, createVariant, nameVariant, removeVariant, seatApp, unseatApp; `fixtures.test.ts` checks it is still in the source).
- `docs/spec/persistence-and-recovery.md:232-246` (Event log passage, its Evidence line); `docs/spec/cli.md:774-781` (The socket section: the `socket` line, its parts, its levels).

## Plan (smallest change that meets every criterion)

1. Red: `CommandLogLineTests` (type missing, so it does not compile); one `EventLogLineTests` case per enriched event, expected string written in the test. Run `scripts/test-file.sh` on both.
2. Green, events first: enrich `kind`, fix line 128 and the e2e literals in the same commit.
3. Green, socket: `CommandLogLine`, then the server wiring. Each drop path and each request logs once.
4. Docs, then the targeted checks: `swift build --build-tests && scripts/lint.sh`, the two Swift test files, `scripts/test-file.sh` for `LiveCommandSocketTests` (its paths changed), and `bun test` for `src/fixtures/fixtures.test.ts` and `src/oracles/events.test.ts`.

## Prior art

`EventLogLineTests` (the `laptop`, `above`, `one`, `two`, `three` values and `#expect` shape) for the events. `LiveCommandSocketTests` is the socket's test shape, but it cannot read the log (SW-24), so the socket line is tested through `CommandLogLine` alone.

## Defaults taken for open questions and gaps in the Issue text

- `DropReason`: `otherUser(uid)`, `unknownPeer` (getpeereid failed), `timeout` (EAGAIN from SO_RCVTIMEO), `closed` (EOF or read error before a newline), `tooLong`, `badJSON`. Line: `? dropped <why>`, `.notice`.
- `state`, `rules` and `templates` replies carry no revision (`CommandReply` has none; only `ping` has `Ping.revision`), so their lines have no `rev`. Test: a read gives its kind, and ping its revision.
- `handled` returns a `Line` struct (`publicPart`, `privatePart: String?`), not a tuple: `public` and `private` are keywords. A nil private part means no ` | `.
- `waited` runs from accept to the start of handling; `took` is the handler's time. `acceptedAt` is taken before `admit`, so it includes the request read.
- Level: a read that succeeds is `.debug`; every other line, including a failed read, is `.notice`.
- Enriched formats follow the Issue text: `createWorkspace display <key|none>`, `delete <wsid> display <key|none> into <wsid|auto>`, `setAccordion zone id <n> <horizontal|vertical|none>` (no display, as the Issue lists only zone and direction; `zone id` because the number is a counter-minted `ZoneID`, not the zone number the CLI shows).
- Deviation: the Issue asks `unseatApp` as `zone <z> variant <v> in <wsid>`, but `Event.unseatApp(_:variant:in:)` takes the app out of every zone and carries no zone, so the line is `unseatApp variant <v> in <wsid>`. Adding the zone needs an Event change, outside this Issue's files, so it waits for the owner.
- The one-test-per-event rule is kept literally: about 22 `@Test`s in `EventLogLineTests`.
- The `send` write-failure notice in `send` (:288) stays: it is an extra error line on a failed write, not a second outcome.

## Risks

- The wire names in `CommandLogLine` duplicate the private `Command` raw values in `CommandRequest.swift`. A new command needs both, and the exhaustive switch catches the missing case in `CommandLogLine`.
- Typed throws in `readLine` (`throws(CommandLogLine.DropReason)`) and the `catch` inference: if the compiler rejects it, use a `Result`.
- e2e: `bun install --frozen-lockfile` fails on `e2e/bun.lock:2` on main (pre-existing, Issue 02's review). The typecheck of e2e stays for the ship driver; the e2e test files are run with the existing `node_modules` if they resolve, otherwise reported as not run.
- `docs/manual-checks.md` is untouched (it already says `--level debug`).
