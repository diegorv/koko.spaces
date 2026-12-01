# 11: Refuse a harness backup that cannot restore a canonical Koko file

**Status:** ready-for-agent
Priority: High (owner settings link can disappear after a successful-looking restore)
**Blocked by:** none

## Problem

With a symlink at `settings.json`, backup lists the name as both skipped and absent. Fresh start replaces the link with a regular seed. Restore can verify that the name is absent and report success even though the owner originally had a link there. This can occur with Koko initially stopped. The original external dotfile can survive while Koko loses access to it.

## Expected behavior

A backup-taking session must establish that each of `settings.json`, `state.json` and `snapshot.json` is a regular file or genuinely absent before it quits the owner's Koko. If it finds a nonregular or uninspectable entry, it reports the path and preserves the owner's configuration. Recovery must refuse an older manifest whose evidence explicitly identifies a skipped canonical entry.

## Files

`e2e/src/safety/backup.ts`, `session.ts`, `restore-payloads.ts`, `restore.ts` and their backup, session and restore unit tests. Implementation details and fixtures are in the [discovery](../work/11/discovery.md), [evidence](../work/11/evidence.md) and [validation](../work/11/validation.md).

## Acceptance criteria

- [ ] All backup-taking selections refuse an existing canonical symlink, directory, other nonregular entry or indeterminate inspection before acquiring the run lock or quitting Koko. The diagnostic identifies the path.
- [ ] FakeMac assertions cover absolute, relative and dangling links. Link type, exact link text, referent bytes or absence, other owner files, defaults and initial process state survive admission refusal.
- [ ] A direct backup refuses unsupported canonical entries. A change after admission cannot produce an absent declaration for a link or publish an incomplete backup. Later checks stop fresh start or recovery before replacing an observed unsupported entry.
- [ ] An old schema-1 manifest marking `settings.json` both skipped and absent fails recovery before live file displacement or defaults import. Current owner data, pending evidence and the original backup remain available for inspection.
- [ ] Genuine absence, regular file round trips, unrelated skipped entries and report-only selections retain their existing behavior. The tests use temporary owner paths and fake processes.

## Comments

- 2026-11-30: Source inspected at `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`. The trace assumes a canonical link exists when the backup is taken. The implementation and unit checks are future work.
