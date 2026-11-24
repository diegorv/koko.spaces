# 25: The throwaway Chrome profile stays after a run

**What to build:** Kind: harness bug. After a live run that launched the throwaway Chrome, its profile stays on disk, and the report's Leftovers section says "Other: none". Issue 07's last Part B box ("the throwaway Chrome profile is gone") and owner decision 12 expect it gone.

Evidence, live run 1 (2026-11-24): after both probe runs (`20261124-150544-4c0bbbd`, aborted by owner input in P11, and `20261124-150939-4c0bbbd`, ran to its end), `$TMPDIR/koko-e2e-<runId>/` still held `chrome-profile/` (41 entries, 69 MB each) and an empty `vscode-probe-p07/`. Chrome itself was quit (`osascript … quit`, then no `Google Chrome` process). Both reports: "Leftovers … Other: none".

Change (test first, temp-dir root and fake `Proc`): the teardown removes the run's temp folder (or at least `chrome-profile/`) once Chrome is confirmed gone, also on the abort replay; when it cannot, the Leftovers section names the folder. A Chrome still running with that `--user-data-dir` keeps the folder and is listed.

Also seen, smaller: `$TMPDIR` holds 296 `koko-e2e-fs-*` and many `koko-e2e-run-*` folders from 04:57 on, which look like `bun test` temp roots that are never removed. Check and clean up in the same change if they are the self-tests'.

**Blocked by:** none

**Status:** needs-triage

## Comments
