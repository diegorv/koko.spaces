VERDICT: APPROVED

Re-review, round 2, of the fix commits `1ead2830..28ddf85f` (870c03d1, 28ddf85f).

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `EngineDispatchTests.swift:1478-1488`: once the flush has returned and closed the file, the test reads the day file again and asserts that the records seen at the reply are non-empty and have the same `seq` list as the final file. So the last record queued before the reply must be on disk at the reply. The `flushed` flag and the ` quit` check stay. |
| 2 | minor | resolved | `Engine.swift:89-91,232,237` adds a `flushLog: EventLog` init parameter, default `EventLog(.termination)` (unified log only). `KokoSpacesApp.swift` is unchanged, so production still writes only to the unified log. `Engine+Termination.swift:46` uses it for both lines. The tests assert exactly `["quit flushed \(k) records in 0 ms"]` (normal path; `k` is `finish()`'s return; the clock moves past the 1 s bound first, so a missing `flushTimeoutCall?.cancel()` would add the "unfinished" line) and `["quit flush unfinished after 1 s; terminating"]` (bound path, after the late flush returns). I did not repeat the cancel mutation. Reading the code: without the cancel at :63, the scheduled closure at :48 would fire on `advance(by: flushTimeout)` and log a second line, so the test would fail. |
| 3 | nit | resolved | `persistence-and-recovery.md:55` now cites `Engine+Termination.swift:6-9`, `:18-68`, which match the current file (constants at :4-9, `terminate` through `answerTermination` at :18-68). |
| 4 | minor | resolved | `EventLogFileTests.swift:153-156`: a comment states the 200 ms margin and its false-failure-only direction. That is the review's second option. |

## Acceptance criteria re-checked

- [met] **The lines after the flush:** `quit flushed <k> records in <ms> ms` goes to the unified log, as does `quit flush unfinished after 1 s; terminating` when the bound cuts the flush. Neither is written to the file, which is closed by then. — Both lines go through `self.flushLog` (`Engine+Termination.swift:46,49,57`). Its default is `EventLog(.termination)` with no file (`Engine.swift:232`), and the composition root does not pass one, so the day file never gets them. Both texts are now asserted exactly in `EngineDispatchTests.swift:1488,1516`.
- [met] **No flush wired:** an Engine built without the flush replies as it does today, so the existing quit tests pass unchanged. — `Engine+Termination.swift:44` is unchanged by the fixes. The `trustedEngine` helper only gained a defaulted `flushLog` parameter, and no existing test body changed. EngineDispatchTests passed at this tree (relay record).
- [met] **Docs:** — `persistence-and-recovery.md:53` and `:257` and `menu-bar-and-login.md:166` are unchanged by the fixes. The only doc change is the evidence line references at `:55`, now correct.
- [met] **Tests, written first and seen failing:** — The fixes make test 1's file assertion stronger (the `seq` equality with the final file) and add exact log-line assertions to tests 1 and 2. No assertion was removed or weakened (diff `1ead2830..HEAD`).

## Findings

None open or new.

## Checks run

- Typecheck `swift build --build-tests && scripts/lint.sh` (relay timeout 540): exit 0.
- Cited from relay records, not re-run (2 files), each "passed at this tree, relay record":
  - `scripts/test-file.sh Tests/KokoPlatformTests/EngineDispatchTests.swift`
  - `scripts/test-file.sh Tests/KokoPlatformTests/EventLogFileTests.swift`
- Test files I ran myself: 0. No command hit its bound (no exit 124).
- Not run: the full suite (the ship driver runs it) and the `E2E: quick` lane.
