VERDICT: APPROVED

Reviewed `main...565199f5` independently against current audit-hardening Issue 01. No source changes made during review.

## Acceptance criteria

- [met] Use production process/result handling with injected children to distinguish successful readable capture, positively established absence and unknown/failure. — `backup.ts:39` uses production `Proc` results and reads the exported regular file. `backup.test.ts:20,51` exercises successful capture and uncertain results through FakeMac's injected children behind real `makeProc`. No absence detector is verified; absence therefore follows the criterion's explicit fail-closed fallback rather than being claimed as established.
- [met] Reject timeout, signal termination, spawn error, unclassified nonzero exit, missing output and unreadable output before publishing a completed backup. Include an exit-zero result marked timed out. — `backup.ts:42-49` rejects each case; the failure table at `backup.test.ts:51` verifies no completed backup or manifest. The timeout-zero child advances the process clock before returning exit zero; unreadable output is a regular mode-000 file with an independent EACCES assertion.
- [met] Prove at the session boundary that rejected capture prevents fresh-state removal, seeding and scenario execution; preserve the existing cleanup for a previously running Koko. — `session.test.ts:272` runs the real session for every failure, checks unchanged owner files, absent seed and completed backup, no scenario body, released caffeinate, and exactly one relaunch of previously running Koko; successful retry executes the body and restores the owner files.
- [met] Establish absence through documented, discriminating evidence. Until such evidence is verified, fail closed with an actionable diagnostic rather than treating generic status/stderr as absence. — `backup.ts:34-49`, the corrected real-e2e specification and original Issue 02 explicitly document unsupported absence detection. Missing-domain stderr is tested as uncertainty; the error names the domain, destination, underlying error and retry action.
- [met] Before defaults import or deletion, successfully preserve the current domain or establish its absence. Inspection/preservation failure performs neither mutation and leaves recovery pending. — `restore.ts:323` awaits the same checked capture before the only defaults import. `restore.test.ts:229` verifies all capture failures cause zero import/delete calls, retain pending, and then successfully retry into a new displaced directory with preserved current bytes.
- [met] Treat legacy absent-domain records without trustworthy evidence conservatively; they alone cannot authorize deletion. — `restore.ts:303` refuses legacy absence before changing files; `restore.test.ts:213` checks both present and absent current domains remain unchanged, no import/delete occurs, and pending is retained.
- [met] Verify success, failure and retry with temporary homes and fake processes; do not run defaults operations against the owner's live domain as an automated regression. — The new backup, session and replay tests use FakeMac temporary homes and injected process children. Successful capture and restoration controls remain tested; session and replay failure tables each include successful retries. Review ran no live suite, smoke command, native input helper or real defaults command.

## Findings

None. The change stays within defaults-capture uncertainty. Recovery phase ordering, general recovery-input validation and native process management are unchanged.

## Verification

- `relay check-records` reported no record for this tree: 0 test files cited from records, 13 independently executed.
- `bun test src/safety/backup.test.ts src/safety/restore.test.ts src/safety/session.test.ts src/safety/preflight.test.ts src/safety/koko-life.test.ts src/safety/harness-01.test.ts src/safety/lock.test.ts src/run.test.ts src/restore-cli.test.ts src/drivers/apps.test.ts src/drivers/koko.test.ts src/drivers/wire.test.ts src/probe/probe.test.ts`: 179 passed, 0 failed, 1704 assertions. These files cover the changed production modules and FakeMac consumers.
- `bun run typecheck`: passed.
- Configured `swift build --build-tests`: passed after retry with approved cache access; the initial sandbox attempt could not write the compiler's module cache. Five compiler warnings concern unchanged Swift tests (unused results in FocusedDisplaySwitchTests and CrossingDisplaysTests; redundant require in EngineObservingTests).
- Configured `scripts/lint.sh`: passed. `git diff --check main...HEAD`: passed.
- All checks used relay's bounded runner; none reached its time limit. The full suite remains delivery's responsibility. Separate owner-run live sign-off is neither executed nor claimed.
