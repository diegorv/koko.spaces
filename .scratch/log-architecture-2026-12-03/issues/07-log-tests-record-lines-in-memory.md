# 07: Log tests record lines in memory

**Status:** ready-for-agent
**Blocked by:** 04

**What to build:** `EventLog` writes its day-file records through a small seam, and tests that only want to read the lines a class wrote pass a recorder that keeps them in memory. The tests that use a temp-folder `EventLogFile` only as a recorder move to it; the tests of the file itself stay on the real file. The app's wiring and every log line are unchanged.

Source: the log architecture review ([work/evaluation.md](../work/evaluation.md), cost C5). `logging-audit-2026-12-02` Issue 03 said the recording sink "lands with the first Issue whose tests need it", and Issue 04 of this folder called it "another ticket"; neither ticket existed.
Decisions (added by the 2026-12-03 audit; the owner triaged the Issue on 2026-12-03):
- After Issue 04, not before it. Issue 04's proof that nothing moved rests on the file-based log tests as they are; changing their recorder right before the move would put the move on a net nobody has proven. A recorder would not make 04's pinning tests shorter: the existing helpers already return the ordered records.
- The seam sits after the level filter, so a migrated test sees exactly the records it sees today (notice and above).

## Problem and evidence

Counts on main at b1b32487 (`grep -c "EventLogFile(folder:" Tests/*/*.swift`):

- **54 temp-folder day files in 11 test files; 11 of them test the file.** `EventLogFileTests` (7) and `EventLogTests` (4) test the file and stay. The other 43 use it as a recorder: `EngineDispatchTests` (28), `VariantMirrorRecoveryTests` (6), `EngineTrustTests` (2), `LiveCommandSocketTests` (2), and one each in `AccessibilityFailureTests`, `EngineHotkeyTests`, `CarbonHotkeyRegistryTests`, `LiveMouseTapTests` and `LiveSettingsFileTests`.
- **No fake can be passed today.** `EventLog` stores the concrete `EventLogFile?` (`Sources/KokoPlatform/EventLogFile/EventLog.swift:14`) and writes it at one call, after the level filter (`:34-37`).
- **The read-back helper is written several times** (`EngineDispatchTests`, `VariantMirrorRecoveryTests`, `EventLogTests`, and inline in the others), and it can read only once, because it calls `finish()`.
- **Every log ticket copies the pattern.** `logging-audit-2026-12-02` Issues 11, 18 and 26 and this folder's Issues 01, 03 and 04 all prescribe a temp-folder file for a test that reads lines.

Multiple displays: no behavior changes.

## Acceptance criteria

- [ ] **Seam:** `EventLog` writes records through a one-method protocol that `EventLogFile` conforms to (SW-15). The composition root and every production initializer are unchanged in what they pass.
- [ ] **Recorder:** a recording fake in `Tests/KokoPlatformTests/Support` keeps the records in memory in call order (SW-22) and can be read at any point of a test, with no `finish()`.
- [ ] **Tests first:** a test of the recorder through `EventLog`, written first and seen failing: a notice line and its private part are recorded, a debug line is not, and `with(_:)` keeps the recorder.
- [ ] **The move:** the recorder-only tests take the recorder. Each changes only its setup and read-back lines (a `finish()` and file read in the test body, and a `#require` around the file read, go with the read); no `#expect` and no expected literal is edited, and the test count is unchanged. Test names stay, also the ones that say a line reaches the file, and the spec's evidence that cites them is not edited. The recorder-based read-back helpers become one; the file-based helpers of the tests that stay on the file (`EventLogTests.written(by:)`, and `flushLines` in `EngineDispatchTests`) stay.
- [ ] **What stays on the file:** `EventLogFileTests`, `EventLogTests`, and in `EngineDispatchTests` the test `at quit the last line logged is in the day file when termination is answered` (`:1794`), which finishes the file, reads it twice and compares `seq`; its two files stay. The test after it, `a flush that never returns…` (`:1829`), uses its file only as a recorder and moves. At 3f0656a8 that leaves 41 uses to move, before the ones the earlier Issues of this folder add.
- [ ] **Rule:** one sentence appended to SW-22 in the Testing section of `docs/swift.md` (no new rule id) says a test that reads log lines uses the recorder, and a temp-folder `EventLogFile` is only for tests of the file itself.
- [ ] `swift test` passes; no file under `Sources/` changes other than `EventLog.swift` and `EventLogFile.swift`, plus one new file for the protocol, named after it (SW-30).

## Comments

- 2026-12-03: Filed by the audit of this folder at b1b32487. No discovery file; re-count the uses at the run. This also moves the temp-file tests that Issues 01, 03, 04, 09 and 10 of this folder add. Unit tests of `StepLog` on its own are not part of this: the step's order lives in `process`, and only Engine tests see it. No `E2E:` line: nothing changes on the desk.
- 2026-12-03: Triaged to `ready-for-agent` by the owner.
- 2026-12-03: After a second audit, the criteria say which quit test stays on the file, that read-back lines (not only setup lines) change, where the protocol's file goes, and that the `docs/swift.md` sentence joins SW-22.
