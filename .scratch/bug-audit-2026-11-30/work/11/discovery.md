# 11 discovery: preserve linked owner settings when the harness requests a backup

At source commit `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`, start with Koko stopped and a
`settings.json` symlink in its support folder. Select a scenario that requires a backup. The link
enters `skipped` and `absent` in the same manifest. The first fresh start renames a regular seed
over that link. Recovery can then report success after removing the seed. The external dotfile
still exists, but the original settings path no longer points to it. This follows from the source
under ordinary successful I/O. It has not been reproduced on an owner's machine.
See [the source trace](evidence.md), [the fixture matrix](validation.md) and [Issue 11](../../issues/11-backup-settings-symlink.md).

## Files that change

Paths below are relative to `e2e/src/`.

- `safety/backup.ts:53,67,95,141`. Classify the three canonical entries named in `knownKokoFiles`
  by inspecting the actual owner paths. Export one helper shared by admission, capture and
  mutation guards. Inspect the support directory itself, then use `lstatSync` on each canonical
  name. Return the regular and proven-absent names, or throw a diagnostic with the canonical path
  and the unsupported entry type or inspection error. Obtain `Manifest.absent` from this result.
- `safety/session.ts:154,172,191,204`. Compute the existing backup-selection predicate once.
  Include the canonical-path check in preflight only for that selection, before `onStarted`,
  `takeLock` and the first owner quit. Recheck immediately before the initial quit following
  asynchronous reads. Check again in each `freshStart` before quit and after it returns, before
  the first removal or seed write. The post-quit capture also calls the helper itself.
- `safety/restore-payloads.ts:65`. Validate legacy manifest evidence in `prepareRecovery` before
  preparing a copy or authorizing displacement. When a canonical name is in `skipped`,
  raise `RecoveryMismatch("prevalidation", name, ...)`. Keep the existing present/absent and
  backup-payload checks. An old skipped entry has no recorded link text to reinstall.
- `safety/restore.ts:495,513,531`. For a valid manifest, check the live canonical entries before
  a recovery quit and again just before marking files restored and displacing the live folder.
  This also covers a link introduced after the backup. Report a mismatch and retain pending
  evidence if the new live layout needs the owner's attention.
- `safety/backup.test.ts`, `safety/session.test.ts` and `safety/restore.test.ts`. Use the existing
  `backedUp`, `sessionOn`, recovery executor, FakeMac and temporary home fixtures.

## Plan (test first, one commit each)

1. **Prove capture distinguishes a missing file from a link.** In `backup.test.ts`, put the fixture's
   regular settings aside and install links to a fake dotfile under the same temporary home,
   outside Koko's folder. Cover absolute link text, relative link text and a dangling link.
   Require rejection naming the entry, unchanged link type/text, unchanged target bytes or
   continued target absence, and no published backup. Parameterize a canonical directory at
   each of the three names. Its walker entry may have children but no matching `skipped` name.
   Implement the classifier and use it before copying. Compare its canonical regular set to
   the walker's regular entries, and recheck the classifications after async capture immediately
   before publishing. A changed classification must fail capture. Keep the existing regular-file,
   genuinely missing-file and unrelated skipped-link controls.
2. **Refuse the selection before the first effect.** In `session.test.ts`, use `sessionOn(mac)`
   with a running Koko and a relative settings link. Require `kind: "refused"`, no owner quit,
   no new Koko launch, no scenario callback or lock, and unchanged state, snapshot, defaults,
   link text and referent. Repeat with Koko initially stopped, and with a `nothing` scenario
   declaring `needs.backup`. A report-only selection must still complete. Add the selection-scoped
   preflight check and the guard immediately before the initial quit.
3. **Protect later boundaries.** Introduce a link from the fake `boundary("quit")` after admission.
   The direct capture must refuse before publishing or seeding. Then introduce a link after a
   valid capture at `boundary("backup")` and assert each fresh-start path detects it before
   removing other canonical files. Include a change during the awaited fresh-start quit.
   In recovery of a valid backup, a newly linked live entry must stay in place, with its
   referent untouched and its original link text preserved. Ensure the file recovery reports
   failure before displacement or defaults import and leaves pending evidence. Preserve the
   normal recovery of the owner's previously running Koko when a backup-stage refusal happens
   after it was already stopped, using its existing recovery record.
4. **Make interrupted schema-1 runs safe to retry.** Start from an otherwise valid backup of a
   genuinely absent `settings.json`. Add that name to the legacy `skipped` list while retaining
   it in `absent`. No settings payload may exist in the backup, or the current check would fail
   for a different reason. Give the live settings and defaults recognizable values. Require a
   path-specific prevalidation mismatch, unchanged live values, no displaced files or defaults
   import and retention of the backup and pending record. Implement the manifest guard in
   `prepareRecovery`. Repeat using a skipped unrelated name and a genuinely absent canonical
   file as the successful control. Inspect retry and defaults-only entry points for the same
   prevalidation before payload installation or import.
5. At implementation time, run the three named Bun unit-test files in a temp-home/FakeMac
   setup. Completion requires both positive round trips and all refusal assertions above.
   These checks are planned; the discovery used source inspection only.

## Defaults taken

- Keep manifest schema 1. Accept regular files and names proven absent in an inspectable directory.
  When the support directory itself is genuinely absent, retain the existing first-use behavior.
  Reject a symlink or other non-directory at the support-folder boundary. Treat permission and
  other inspection failures as unknown. Inspect entries without following their link targets.
- Refuse backups for all three canonical nonregular entries. A user with an owner link keeps the
  original link and can select a report-only scenario. The refusal names the affected path.
- Preserve legacy backup bytes and the recovery record. For contradictory evidence, tell the
  owner to inspect their dotfile arrangement manually. The manifest does not contain the old
  link target. No automatic repair can infer that target.
- Issues 10 and 12 can proceed independently. Coordinate edits to the shared session or recovery
  tests at merge time.

## Risks / not done

- A process outside the harness can change an entry between a check and a filesystem operation.
  Rechecking after awaits covers the specified transitions. Atomic protection against arbitrary
  concurrent filesystem replacement would require a different acquisition strategy.
- Some old manifests may have insufficient evidence to distinguish a genuinely absent canonical
  file from an empty directory formerly at that path. The legacy guard acts on evidence the
  manifest or staged payload actually contains. Do not claim that already lost links are recoverable.
- Supporting linked configurations throughout fresh start and replay, and changing the Swift app's
  own settings writer, are separate work. This change concerns harness admission and recovery.
