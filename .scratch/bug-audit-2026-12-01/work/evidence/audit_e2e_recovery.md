# E2E backup and recovery audit

Reviewed commit `8a893529923ce3ef7d343f73a1893a4cae272249`. The backup capture, fresh start, scope of file replacement, prepared payload verification, process checks, stage ordering and verification, manual resolution, and standalone recovery were reviewed against the recovery contract in the real-E2E spec. FakeMac kept the tests inside temporary homes.

## High priority — recovery stays blocked after an unreadable manifest is restored

A crashed experiment can leave Koko using the suite's settings. If the completed backup's manifest cannot be read on the first recovery attempt, the owner follows the instruction to correct the problem and retry. Restoring the identical original manifest still leaves both the ordinary retry and the named manual resolution unusable. The backup bytes survive, but user configuration remains displaced from the active location and the existing pending run blocks the next E2E session. There is no evidence of irreversible file loss.

Reproduction from repository root: `bun test tmp/audit-2026-12-01/recovery-manifest.test.ts`. The real restore CLI runs against a FakeMac freshly crashed after seeding. The fixture renames the manifest aside, calls recovery, verifies that no files have been displaced by that attempt, and renames the original inode back. With unchanged file modification times, build and defaults, the next CLI call returns 1 where the test expects 0. Named `--resolve` also returns 1. The exact observed evidence was `retry: 1, manual: 1, pending: true, ownerSettingsActive: false` and `recovery evidence changed for koko-files` twice.

An unreadable manifest creates a temporary placeholder step (e2e/src/safety/restore.ts, lines 183–197). The first attempt persists a binding for that placeholder, including its error string and null manifest, before file preparation (restore.ts, lines 254–257). The stage binding hashes the full target, and the constructor rejects its replacement before checking whether the stage had any effects (e2e/src/safety/recovery-progress.ts, lines 23–27 and 43–53). The CLI constructs that object before handling manual resolution (e2e/src/restore-cli.ts, lines 105–107 and 137–139).

The existing missing-manifest test covers only the first refusal. The existing successful repair test changes payload bytes while the manifest stays identical. Neither exercises this retry.

Acceptance: prevalidation failure preserves all original data and a retry after the original manifest is restored recovers the owner's files/defaults and retires the run. Continue verifying run identity, manifest integrity and every payload before mutation. Keep previously completed cleanup receipts and never repeat an ambiguous or completed mutation. If identity cannot be verified, preserve pending state and make the documented named manual repair or acceptance available. Make already-created records with a failed or never-started file step recoverable with equivalent evidence.

## Existing tickets and validation

The canonical support file omitted when it is a symlink and the ambiguous harness PID check already have Nov 30 issues 11 and 12. The missing-manifest retry differs from those issues and the older general recovery work, whose present tests cover payload repair and frozen completed work. No additional independent P0 or P1 was verified in this scope.

The five existing Bun suites for backup, filesystem, re-homing, restore execution and standalone CLI passed 120/120 with 818 assertions. The added focused regression separately failed at the indicated expectation.
