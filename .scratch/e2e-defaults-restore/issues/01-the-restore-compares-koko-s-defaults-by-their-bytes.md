# 01: The restore compares koko's defaults by their bytes, so every live run ends with koko quit

**What to build:** after a live e2e run, the restore puts koko's defaults domain back, sees it holds the backed-up values, relaunches koko and re-homes the owner's windows, with no stage left to resolve by hand.

Today every run fails the restore stage `koko-defaults` with `defaults import read-back differs from the verified backup` (six of six runs on 2026-12-02, and the 2026-11-26 runs), so `relaunch-koko` and `rehome` are skipped: koko stays quit, the owner's windows stay where the run left them and `pending/` is kept until each stage is resolved with `bun run e2e:restore --resolve … repair`.

Cause, from the files the run `20261202-053759-3441c7a` kept (`done/<run>/prepared-*/`): `defaults export` writes a binary plist whose dictionary key order is not stable. The backup and the export before the import list the domain's three keys as `NSOSPLastRootDirectory, NSStatusItem Preferred Position Item-0, NSNavPanelExpandedSizeForOpenMode`; the export right after the import lists the same keys in the reverse order. Both files are 707 bytes and hold equal values (Python `plistlib`), and `plutil -convert xml1` of each gives the same sha256, but the restore compares the sha256 of the export bytes with the backup file's. It is not a race: the bytes differ, not the timing.

The fix compares the domain by its contents wherever one export of the domain is compared with another or with the backup (the read-back after the import, and the guards that refuse to import when the domain changed during recovery, which a retry after the import would also trip). The backup file's own integrity checks stay byte-for-byte: they guard a file, not the domain. A domain whose values differ from the backup still fails the read-back.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] A harness self-test, written first and seen failing: an import whose read-back holds the backup's values in another key order passes the `koko-defaults` stage, and the restore goes on to relaunch koko and re-home.
- [ ] A self-test: a read-back with a value that differs from the backup still fails `koko-defaults` with the read-back error.
- [ ] A self-test: a retry of the stage after the import (the domain already holds the backup's values, in the import's key order) is not refused as `defaults changed during recovery`.
- [ ] `cd e2e && bun test` and `bun run typecheck` pass.

## Comments

- 2026-12-02: split from `.scratch/e2e-vscode-title/issues/01-the-harness-misses-the-vs-code-project-window.md`, where the failure was first recorded. The owner asked for the fix and its relay run.
