# 11 evidence: a settings link is recorded as absent

Source inspected at `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`. This finding concerns the E2E harness. A settings link is a directory entry the owner expects to find at the same path after a run. The harness can replace that entry and then report successful file restoration. The trace assumes the link exists when backup enumerates the folder. Take a stopped Koko and an otherwise ordinary support folder to exclude any independent settings write by the app.

## Expected contract

The archived backup issue requires regular files to be copied, other entries to be listed as skipped, and only known files that **did not exist** to be called absent. Restore requires proof of either a copy or absence for each of the three known files. The archived decision to start fresh after taking the owner's backup describes the same lifecycle. The current manifest has no record type for the target text or identity of a link. See `.scratch/archived/real-e2e/issues/02-backup-restore-and-preflight-protect-the-owners-state.md:44–49,70` and `.scratch/archived/real-e2e/spec.md:22,127`.

## Trace from classification to apparent success

1. `e2e/src/safety/session.ts:172–175,191–210` runs preflight, then chooses backup when a selected scenario starts from a desk or requests a backup. It may quit the owner's running Koko before calling `backup`. A report-only selection can bypass this whole block.
2. `e2e/src/safety/backup.ts:67–81,113–121` enumerates entries with `lstatSync`. A symlink, including a dangling one, goes into `skipped`. No payload is copied. `backup.ts:131–148` additionally puts every known filename outside the regular-files list in `absent`, including the same `settings.json`. Published schema-1 manifests can therefore carry two incompatible descriptions of one owner path.
3. `e2e/src/safety/session.ts:164–169,215–220` tries to read the absent backup payload, catches the error, and seeds from the missing-owner-settings case. `freshStart` writes the seed to the live settings path (`session.ts:154–161`). `e2e/src/safety/fs.ts:31–35` renames a sibling temporary file over the final path. With an ordinary sibling temp file, this replaces the settings link entry. The original external dotfile retains its bytes. The backup contains neither its link text nor its settings payload.
4. `e2e/src/safety/restore-payloads.ts:69–81` compares backed-up filenames against `absent`, then verifies absence in the backup payload directory. Both checks accept the incomplete backup. Neither consults `skipped`. This differs from a symlink injected into a staged backup, which `verifiedBytes` and `verifyAbsentFiles` already reject.
5. `e2e/src/safety/restore.ts:440–445,535–551` moves the current seed aside, reinstalls prepared regular payloads, and verifies that recorded absent paths are absent. At verification `settings.json` has no entry and the file step can succeed. An owner app relaunched afterwards may create a new regular file. Neither result reconnects the dotfile.

## Guards and counterexamples

- `e2e/src/safety/fs.ts:59–71` refuses to unlink a symlink. That protects the explicit state/snapshot removal but does not cover the settings rename. A failure after capture also cannot repair an invalid manifest.
- `e2e/src/safety/backup.ts:85–92` can fingerprint nonregular entries as `non-regular`; `session.ts:220` records run files **after** the seed replaces the link. That fingerprint has no link target from which to recover it.
- `e2e/src/safety/backup.test.ts:22,41` exercises a skipped link named `link` and genuinely absent known files separately. `restore.test.ts:717,886` tests an unsafe backup source and inconsistent present/absent declarations. None of those cases supplies the skipped-and-absent known entry produced by this path.
- A valid regular settings file participates in payload hashing. A genuinely missing file can correctly remain absent. A generic skipped entry does not imply that a fresh start directly overwrites it. Preserve those distinctions in the implementation.

## Repair boundary

Use the three existing `knownKokoFiles` as the scope. Add a shared non-following classification that accepts a regular file or proven absence. An existing directory, FIFO, link, or an inspection error must produce a specific refusal. Use `lstat` on the candidate itself so dangling links are detected. A directory at a known filename can contain children without the directory itself appearing in `found.skipped`; filtering only `skipped` would miss it. Avoid adding this check to every report-only selection.

Run the classification before acquiring the session lock or quitting Koko on a backup-taking selection. Recheck while capturing the backup, and before any fresh start can replace support files after an await. Verify absent entries against the inspected owner directory where it exists. Keep the existing first-use behavior when the support directory is genuinely absent. If live recovery observes a newly introduced link after a valid backup, preserve it and stop for reconciliation where destructive replacement would otherwise occur. A check at preflight alone leaves a gap while the app is quitting. Document what the checks can guarantee against ordinary state changes and avoid promising atomicity across external filesystem replacements.

At recovery prevalidation, reject any old schema-1 manifest that explicitly lists a known file in `skipped` even if it also appears in `absent`. Fail before current support files are displaced or defaults imported. Keep the run pending and identify the affected path for manual recovery. Older manifests without contradictory evidence and the normal regular/absent cases should retain their established behavior. The owner may still have the external target, but the old manifest does not identify which one it was.

Supporting links end-to-end would require a new manifest representation, explicit target policy, safe staging of the link text, recreation at its original parent, drift handling, and retry semantics. Refusing backup-taking runs for this unsupported layout needs no manifest migration or reading the external dotfile. Changes to the Swift app's own atomic settings writer and general support-folder tree preservation are separate decisions.

Static confidence is high for the selection that reaches backup with an existing settings link. Runtime frequency and the state of any owner's machine remain unknown. No app, build, test or E2E was executed for this document.
