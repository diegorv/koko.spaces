# 06: Verify recovery inputs before installing owner state

**What to build:** Recovery validates its backup payloads before replacing files or importing defaults, and does not launch Koko against state it knows was restored incorrectly.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

**Priority:** P1

## Evidence and scope

The audit installed a corrupted settings backup before reporting its checksum mismatch and still requested relaunch. A changed defaults backup was imported without checking its recorded checksum. Displaced files can remain recoverable, but do not justify installing known-invalid state. This tightens real-e2e Issue 02's restore ordering rather than duplicating its original implementation.

## Acceptance criteria

- [ ] Reject missing or mismatching backup payloads, including defaults, before displacing current files or importing/deleting defaults; preserve current bytes on prevalidation failure.
- [ ] Verify prepared file copies before installation and retain displaced originals through subsequent failures. Report copy, install and import failures distinctly.
- [ ] Do not launch Koko or run dependent window re-homing after an essential file/defaults restoration failure. Independent safe recovery steps may continue and must be reported separately.
- [ ] Keep failed essential recovery pending and return an unsuccessful restore-CLI result with actionable diagnostics and preserved evidence.
- [ ] Preserve the successful recovery path, including domains/files genuinely absent at backup and existing byte-preservation guarantees.
- [ ] Use production planner/executor paths with temporary files and fake processes; assert command ordering and unchanged bytes, not just a failure flag.
- [ ] Update the restore contract and tests that previously expected relaunch after failed file restoration. Do not weaken unrelated recovery criteria.
