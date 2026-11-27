VERDICT: APPROVED

Re-review, round 2, of the fixes after `ec3cb75` (the commit that added `review.md`): `5de21d7`, `d8ad484`, `5174a24`.

## Previous findings

| # | Previous finding | Status | Evidence |
|---|---|---|---|
| 1 | minor: `koko log --json` with no or an unreadable event log printed nothing on stdout | resolved | `Sources/KokoCore/ReadModel/KokoCommand.swift:180-193`: a local `failed(code:message:)` prints `clientError(code:message:)` on stdout when `json`, keeps the `koko: <message>` stderr line and exit 1, and keeps stdout empty without `--json`. Codes `no_event_log` and `cannot_read_event_log`. Tests `KokoCommandTests."log --json with no file prints the client error object and exits 1"` (parses the JSON, checks the message) and `"log --json with a file that cannot be read prints the client error object and exits 1"`; the existing non-JSON tests are unchanged. `docs/spec/cli.md` names both codes in the `koko log` section and in the client-decided error list. |
| 2 | minor: no test gave `LiveCommandSocketServer` a file-backed `requestLog` | resolved | `Tests/KokoPlatformTests/LiveCommandSocketTests.swift:168-192` starts the server with `requestLog: EventLog(.socket, file: EventLogFile(folder:))`, sends a `rename` with "Secret Mail"/"Private Inbox", finishes the file and asserts one `socket` record whose text starts with the public `rename -> no_such_workspace rev 812:58 wait ` and no "Secret"/"Private" in the bytes. My mutation in `LiveCommandSocketServer.swift:298` (public text `line.publicPart + (line.privatePart ?? "")`) made this test fail with 2 issues; restored afterwards, worktree clean. The `ask` helper gained a `request:` parameter defaulting to `.ping`, so the other callers are unchanged. |

## Acceptance criteria re-checked

- [met] Test first: no private part reaches the file. Feed it a HUD line and a socket line with names, and check that only the public text is written. — `EventLogTests` unchanged; the new `LiveCommandSocketTests` case now covers the socket call site through the real file, and fails under a mutation that leaks the private part. LiveCommandSocketTests passed 15/15 in my run.
- [met] Test first: `koko log --last 3` with an injected reader prints the last three records. — the `log` change only touches the two failure paths; the success path and its test are unchanged. KokoCommandTests passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/KokoCommandTests.swift` (exit 0).
- [met] Docs and skill say where the file is and how to read it. — `docs/spec/cli.md` `koko log` section still names the path and flags and now the two `--json` error codes; `skills/koko/SKILL.md:120` unchanged and still names the path and `koko log` usage.
- [met] The typecheck check and the full suite pass. — typecheck `swift build --build-tests && scripts/lint.sh` under `relay timeout 540`: exit 0. Targeted tests pass (KokoCommandTests from a relay record, LiveCommandSocketTests run by me). The full suite is the ship driver's to run, once before delivery; not run here.

## Checks

- Typecheck: exit 0.
- Test files cited from relay records: 1 (`Tests/KokoCoreTests/KokoCommandTests.swift`). Test files I ran: 1 (`Tests/KokoPlatformTests/LiveCommandSocketTests.swift`, exit 0), plus two mutation runs of it (one did not compile, one failed as expected).
- No command was stopped by the runner at its bound.
- Scope: the fix commits touch only `KokoCommand.swift`, its tests, `LiveCommandSocketTests.swift`, `docs/spec/cli.md` and the review record. No test was weakened or deleted.

## Findings

1. nit — `skills/koko/SKILL.md:125`: "With `--json` every outcome is one JSON object on stdout" does not hold for a successful `koko log --json`, which prints one JSON line per record (line 120 of the same file says so). Fix: add "(`koko log --json` prints one JSON object per record)" to that sentence. Doc wording only; the code behaves as `docs/spec/cli.md` describes.
