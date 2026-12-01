# 12. Refuse standalone recovery when the harness PID cannot be identified

**Status:** ready-for-agent
Priority: High
**Blocked by:** none

## Problem

A live suite holds `pending/lock`, but `inspectLock` can classify the holder as crashed when the start-time lookup returns an error. The standalone CLI can then claim the recovery directory, quit the suite's Koko and put the owner's files back while the suite still controls the desk. The SQLite claim serializes standalone restores only. The code path was traced at `4c3bf683`. Whether the necessary process lookup failure occurs on the owner's Mac remains unverified.

## Expected behavior

A matching holder or an inconclusive identity check refuses recovery before any mutation. A verified absent PID or an independently established different start time permits the existing recovery sequence to inspect its other preconditions. The operator can retry an uncertain lookup without modifying the recovery record.

## Files

`e2e/src/safety/lock.ts`, `e2e/src/restore-cli.ts`, `e2e/src/safety/preflight.ts`, `e2e/src/safety/fake-mac.ts` and their focused lock, preflight and restore CLI tests. The discovery specifies the process arguments, classification table, existing-lock compatibility and fake fixtures. [Discovery](../work/12/discovery.md) · [Evidence](../work/12/evidence.md) · [Validation](../work/12/validation.md)

## Acceptance criteria

- [ ] Lock inspection distinguishes alive, conclusively crashed and uncertain holders. Lookup timeout, signal, failed or malformed output, and thrown process errors cannot authorize recovery. The lock PID must be a positive safe integer.
- [ ] A clean missing-row response requires an independent complete PID census before absence is accepted. A verified difference between comparable start times preserves recovery after PID reuse. New locks use a stable comparison format. Legacy locks remain readable and ambiguous legacy comparisons refuse.
- [ ] With an active FakeMac fixture after fresh start, all CLI modes return code 2 on uncertainty, name the run and PID, and advise retry. The SQLite claim, pending/done entries, owner files and defaults, fake process table and Koko quit/launch counters remain as they were before the request.
- [ ] A healthy retry for the same holder still reports it active. A later retry after the fake holder exits can complete ordinary recovery. An expired heartbeat alone never admits recovery.
- [ ] New experimental runs also reject an uncertain holder with a retry diagnostic. Existing crash recovery, build and drift checks, and serialization of concurrent standalone clients keep their tested behavior.

## Comments

- 2026-11-30: The three-agent review traced the code, challenged the admission conditions and prepared the implementation plan. The proposed checks have not run.
