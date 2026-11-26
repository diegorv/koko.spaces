# Issue 01 discovery

- `e2e/src/safety/backup.ts:107` classified every nonzero defaults export as absence.
- `e2e/src/safety/restore.ts:294` ignored displaced-export failures before importing or deleting defaults.
- `e2e/src/safety/session.ts:242` already relaunches a previously running Koko after capture failure; preserve that cleanup.
- Add a shared capture function that requires a clean process result and a readable regular output file. Unknown capture throws before publishing the backup.
- No discriminating evidence of domain absence has been verified. Missing-domain stderr remains uncertainty, so newly absent domains fail closed with an actionable diagnostic. Legacy absence records remain readable but cannot authorize deletion.
- Require capture of the current defaults before importing the backup; leave recovery pending on failure. Do not redesign recovery phases or validate all recovery inputs (later issues).
- Extend `FakeMac` with injected export child failures, then use its real `makeProc` boundary for backup, session and restore regressions, including timeout with exit zero, signals, spawn errors and unreadable output.
- Verify successful capture, failure without defaults mutation, retained session cleanup and retry using temporary homes only. Update the old real-e2e contract while preserving owner-only sign-off.
