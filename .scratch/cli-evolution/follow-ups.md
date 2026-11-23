# cli-evolution: follow-ups

Small gaps the reviews left open. Not Issues yet: relay-lite only reads `issues/`, so nothing here runs until it becomes an Issue file.

- [ ] **`send` Engine test covers `--dry-run` and `--if-rev`.** The `send` test in `Tests/KokoPlatformTests/EngineRequestTests.swift` checks neither flag. Add cases for a dry run (no change, the reply still says what would change) and for `--if-rev` with a stale revision (refused). Source: Issue 05, `.scratch/cli-evolution/work/05/review-2.md` (optional nit).
