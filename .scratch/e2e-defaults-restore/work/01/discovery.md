# Issue 01 discovery: compare koko's defaults domain by its contents

No `spec.md` in the feature folder; the Issue is the spec.

## Files that change (paths under `e2e/`)

- `src/safety/backup.ts:39-51`: beside `captureDefaults`, add `domainDigest(proc, plist)`: the sha256 of
  `plutil -convert xml1 -o - <plist>`. Checked on this Mac: two binary plists with the same three keys in
  reverse order have different bytes and the same XML sha256 (plutil sorts a dictionary's keys).
- `src/safety/restore.ts:468-491` (`kokoDefaults`): `currentSha` becomes `currentDigest`; the
  "defaults changed during recovery" guard and the read-back compare digests; the read-back compares with
  the digest of the verified prepared backup file.
- `src/safety/restore.ts:528-546` (`kokoFiles`): record `beforeImportSha` and `preparedDefaults.currentDigest`
  as the captured domain's digest. `verifiedBytes(displaced, …current.sha256)` stays bytes (file integrity).
- `src/safety/restore.ts:45`: doc comment on `beforeImportSha`: the domain's content digest.
- `src/restore-cli.ts:159-163`: the drift check compares the current domain's digest with
  `doc.beforeImportSha ?? digest(backup/defaults.plist)`.
- `src/core/guard.ts:201`: also allow the read-only `plutil -convert xml1 -o - <path>`.
- `src/safety/fake-mac.ts:216, 358-362`: the fake answers `plutil -convert xml1 -o - <path>` with the file's
  lines sorted (a fake plist holds one key per line); `defaultsImportReversesKeys` makes an import store the
  lines reversed, as the real export after an import lists the keys in another order.

Unchanged, by the Issue: the manifest's `defaults.sha256` and every `verifiedBytes` check of a file.

## Tests (first, seen failing)

- `src/restore-cli.test.ts`: (1) a reordering import passes `koko-defaults`, koko relaunches, re-home runs,
  pending/ retires (prior art: the re-home-record test near line 225 and `crashAt`); a drift check against
  the backup in another key order is not "defaults domain changed".
- `src/safety/restore.test.ts`: (2) a read-back with a differing value fails with the read-back error;
  (3) a second `koko-defaults` on the same executor after a reordering import is not refused.
  Prior art: `afterARun` and the defaults retry tests near line 230.
- `src/core/guard.test.ts`: the xml1-to-stdout form passes; an in-place `-convert xml1` is refused.

## Risks and defaults taken

- A pending `restore.json` written before this change holds a byte sha in `beforeImportSha`; it then
  differs from the content digest and the restore refuses as before (fail safe, resolvable by hand).
- Criterion 3 reads as the Issue's case: the pre-import domain holds the backup's values (the run did not
  change them). A retry after a run that did change the domain is still refused: not widened here.
- Each compare adds one `plutil` call (5 s bound); a plutil failure fails the stage like an export failure.
