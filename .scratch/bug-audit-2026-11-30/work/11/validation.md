# 11 validation: a linked settings file must survive harness admission

Static review of commit `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`. Tests below are proposed. No fixtures, app commands or tests were run.

## Independent check of the failure

- `e2e/src/safety/backup.ts:67` walks the directory with `lstatSync`. A symlink (including one pointing to a regular file) goes into `skipped`. Line 141 computes `absent` from the regular-file list alone. A link at the canonical name therefore produces both signals. The manifest stores its name but no link text.
- The primary trigger requires a scenario with fresh state or a declared backup, a link at `settings.json` through backup, and successful ordinary preflight, defaults export and backup publication. Start with the owner's Koko closed to isolate this from any writes it might make while quitting. The session seeds from the backup copy, falls back to null when it cannot read one and replaces the link's directory entry with a regular seed by rename. The referent survives. A dangling link also loses its original link text. See `e2e/src/safety/session.ts:154`, `:164`, `:191`, `:210`, `e2e/src/safety/fs.ts:33`.
- `currentFiles` can label a live entry “non-regular” (`backup.ts:85`), but the session records the run inventory after fresh start (`session.ts:220`). By then the settings entry is regular. `prepareRecovery` validates presence versus absence against the backup directory and never consults `skipped` (`restore-payloads.ts:73`). Recovery displaces the seed and verifies the new absence (`restore.ts:440`, `:538`, `:544`). A relaunch could later create a default file and hide the missing path. Neither outcome restores the link.
- `backup.test.ts:20` establishes how a link named `link` is classified but supplies a regular `settings.json`. `restore.test.ts:883` covers both/neither for regular files and absence. It misses the contradiction between a skipped canonical name and an absent one. `harness-01` checks the files enumerated by the manifest (`e2e/scenarios/harness/harness-01-backup-fresh-koko-restore.scenario.ts:47`), leaving this omission invisible.
- An all-`nothing` selection without `needs.backup` bypasses the affected block. An ordinary missing settings file has no directory entry and legitimately goes into `absent`. Avoid treating `existsSync` returning false as proof that an entry is missing: a dangling link has the same result. The archived requirement for known files already distinguishes those cases (real-e2e Issue 02, line 70).

## Proposed regression fixtures

Use `sessionOn(new FakeMac())` and the fake backend in `e2e/src/safety/session-harness.ts:45`. Each case gets its own `mac.home`. Put the original regular file aside using the existing fixture helper. Create all referents in a sibling folder under that temporary home, outside `mac.paths.kokoFolder`. Record the original link with `readlinkSync` and its entry type with `lstatSync`.

| Input | Expected observations with refusal at admission |
| --- | --- |
| Absolute symlink to temporary dotfiles with distinctive valid settings, Koko initially stopped | A refusal naming `settings.json` precedes seed, launch and scenario body. The same link text and type remain. Target bytes, original state, snapshot and defaults remain intact. |
| Relative symlink to those dotfiles, Koko initially running | The same refusal precedes the very first owner quit at `session.ts:204`. Assert starting PID/running state, quit and launch counts, and the original relative link text. Returning an absolute link to the same referent would fail this test. |
| Dangling relative symlink | The refusal preserves the link, keeps the target absent and names the canonical entry in its diagnostic. Assert `lstatSync` and `readlinkSync` separately from checking referent absence. |
| Regular settings file, genuinely absent settings, and unrelated link | Regular contents still round-trip. Genuine absence uses the manifest's absent evidence. A noncanonical skipped name keeps the existing backup enumeration contract. |
| All-`nothing` scenario without backup and a linked settings file | Existing report-only path completes without touching owner files. Include a separate `start: nothing` case **with** `needs.backup: true` to prove admission follows backup intent. |

A backup-boundary test should add a link after normal admission (the injectable `boundary("quit")` precedes backup) and assert that capture refuses without publishing a manifest, writing a seed or running scenarios. Assert the existing link and referent survive. A direct test of `backup` using `backedUp` at `backup.test.ts:14` covers callers independent of preflight. Treat permission or inspection failures as indeterminate. Only ENOENT in a verifiable parent establishes absence. If a directory occupies a canonical filename, the walker recurses into it instead of adding its name to `skipped`. Inspect the canonical directory entry itself for this case.

## Recovery of an existing interrupted run

Extend the fixture family at `e2e/src/safety/restore.test.ts:883`. Create a backup in which `settings.json` was genuinely absent at capture, then add `settings.json` to `manifest.skipped` to reproduce the old record. Keep the current file and defaults as distinct sentinels. There must be no `backup/files/settings.json` entry, otherwise the existing payload guard would already make the test pass. Assert failure naming the conflicted entry before displacement/import, unchanged sentinels, and preservation of pending evidence for manual recovery. Run the same control with a genuinely absent file and a skipped unrelated name. Never infer a target path from file bytes.

## Scope and limitations

This is harness admission and recovery behavior. No E2E sign-off line or live desktop reproduction is needed for the proposed tests. Issue 12 concerns process identity during recovery and is independent. Both may add tests to the safety harness. A preflight guard alone leaves standalone backup callers and old pending manifests exposed. Copying referent bytes alone cannot restore relative or dangling links. Supporting owner links throughout restore would require explicit link metadata and a broader contract. The narrow default above refuses known non-regular entries before they can be replaced.
