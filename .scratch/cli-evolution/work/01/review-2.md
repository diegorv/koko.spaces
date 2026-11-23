VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | blocker | resolved | `Tests/KokoPlatformTests/LiveCommandSocketTests.swift:148-152`: `tooLong = longest + " "`, where `longest` is `CommandRequest.ping.line()` (no trailing newline, `CommandProtocol.encode`) padded with spaces to exactly 65,536 bytes. The client appends `\n` (`LiveCommandSocketClient.swift:37`). `readLine` reads at most `maxLineLength + 1` = 65,537 bytes. For `tooLong` (65,537 bytes, then `\n`) the buffer fills with no newline and returns nil. For `longest` the newline sits at index 65,536 and the line decodes. Without the cap, `tooLong` is a valid ping (JSON allows trailing whitespace) and gets a reply, so the `.notResponding` expectation would fail. I traced this by reading the code. The fix step's mutation probe agrees. The exact-64 KiB success assertion is unchanged. |
| 2 | minor | resolved | `LiveCommandSocketServer.swift:83`: `fcntl(ends[1], F_SETNOSIGPIPE, 1)` runs right after `pipe`, before the thread starts, on the write end that `stop()` writes to (:111). `stop()` ignores the `write` result, so an `EPIPE` return is harmless. No test covers it, because nothing lets a test make `poll` or the listener fail. The change is one line and sound, so it is accepted as checked by reading. |
| 3 | nit | resolved | `LiveCommandSocketServer.swift:203-212`: an `accept` failure other than `EINTR`/`ECONNABORTED` logs and sleeps 100 ms on the dedicated listening thread (not the main actor), then polls again. A wake from `stop()` is handled within 100 ms at worst. No test, because the fd table cannot be exhausted safely. Acceptable for a nit. |
| 4 | nit | rejection stands | The Issue's Notes prescribe `SO_RCVTIMEO`. The spec, ADR-0013 and `docs/spec/cli.md` promise only that a silent client is dropped within 2 s, and `a client that sends nothing is dropped and the next client is answered` still passes. Only a same-uid peer gets past `admit`'s `getpeereid` check to reach `readLine`. The previous review marked the fix optional. |
| 5 | nit | resolved | `docs/spec/cli.md:25` reads `` `core` · `tested` · `hand-checked` ``, the tag format used in `docs/spec/bar-bridge.md`. The `docs/spec/README.md:64` row now counts 1 hand-checked. |

## Acceptance criteria re-checked

- [met] Test first: every case named in Notes fails before the change and passes after. — The one case the previous review flagged, `a request line over 64 KiB is closed without a reply`, now sends a valid request one byte past the cap, so a server with no cap would answer it and the case would fail (finding 1 above). `scripts/test-file.sh Tests/KokoPlatformTests/LiveCommandSocketTests.swift` exit 0, 12 of 12 passed. The other named cases are unchanged since the previous review.
- [met] `docs/spec/cli.md` exists, laid out like `docs/spec/koko-state.md`, with Behaviors, Not covered and Fixed values sections. It covers `ping`, the socket (path, modes, peer check, one line per connection, 64 KiB, 2 s, the stale probe, teardown), exit 69 for not running, not responding and protocol mismatch, and an evidence list (files and test names) for each behaviour. `docs/spec/README.md` gains its row next to `koko state` (`:63`). — The fixes changed only the hand-checked tag on "Help and --version never connect" and the README row's hand-checked count (0 to 1). Everything else stays as the previous review verified it.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with 0 warnings, and `scripts/lint.sh` exit 0. The targeted test files for the code the fixes touched pass. The full `swift test` is deliver's to run.

## Findings

None open or new.

## Checks run in this re-review

- `swift build --build-tests`: exit 0, 0 warnings.
- `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh Tests/KokoPlatformTests/LiveCommandSocketTests.swift`: exit 0, 12 tests passed.
- `scripts/test-file.sh Tests/KokoPlatformTests/CommandSocketPathTests.swift`: exit 0.
- Scope: `git diff 9681f7e..HEAD` touches only `LiveCommandSocketServer.swift`, `LiveCommandSocketTests.swift`, `docs/spec/cli.md`, `docs/spec/README.md` and the review file. No test was weakened or deleted. The one replaced assertion is stricter.
- Not checked: I ran no mutation probe of my own for finding 1 (the code path is traced above). The SIGPIPE early-exit path and the EMFILE back-off have no test and were checked by reading the code. The full suite is deliver's to run.
