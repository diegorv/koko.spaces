# 25: The throwaway Chrome profile stays after a run

**What to build:** Kind: harness bug. After a live run that launched the throwaway Chrome, its profile stays on disk, and the report's Leftovers section says "Other: none". Issue 07's last Part B box ("the throwaway Chrome profile is gone") and owner decision 12 expect it gone.

Evidence, live run 1 (2026-11-24): after both probe runs (`20261124-150544-4c0bbbd`, aborted by owner input in P11, and `20261124-150939-4c0bbbd`, ran to its end), `$TMPDIR/koko-e2e-<runId>/` still held `chrome-profile/` (41 entries, 69 MB each) and an empty `vscode-probe-p07/`. Chrome itself was quit (`osascript … quit`, then no `Google Chrome` process). Both reports: "Leftovers … Other: none".

Change (test first, temp-dir root and fake `Proc`): the teardown removes the run's temp folder (or at least `chrome-profile/`) once Chrome is confirmed gone, also on the abort replay; when it cannot, the Leftovers section names the folder. A Chrome still running with that `--user-data-dir` keeps the folder and is listed.

Also seen, smaller: `$TMPDIR` holds 296 `koko-e2e-fs-*` and many `koko-e2e-run-*` folders from 04:57 on, which look like `bun test` temp roots that are never removed. Check and clean up in the same change if they are the self-tests'.

**Blocked by:** none

**Status:** resolved

## Comments

- 2026-11-24, fixed in 9b5dca7 (on main; owner's choice in the live-run session: move to the Trash, no recursive delete): the restore plan has a `run-temp` step per `tmpdir` entry, after caffeinate and before retire, in the teardown, the abort replay and `e2e:restore`. Once `ps -A -o args=` lists no process with `--user-data-dir=<folder>/chrome-profile`, `trashRunTemp` renames the whole `koko-e2e-<runId>/` folder into `~/.Trash/`; it refuses anything but a real `koko-e2e-*` folder directly in the temp dir. While a Chrome still uses the profile, the folder stays and Leftovers names it. Not done: the `koko-e2e-fs-*` and `koko-e2e-run-*` folders the self-tests leave. The two profiles live run 1 left are still in `$TMPDIR`. Not verified live.

- 2026-11-25, verified live in probe run 1c (`~/Library/Application Support/koko-spaces-e2e/runs/20261125-192700-e70246b/report.md`). The teardown line reads "the run's temp folder moved to the Trash: ~/.Trash/koko-e2e-20261125-192700-e70246b". No `koko-e2e-20261125-*` folder is left in `$TMPDIR`, from this run or from the four aborted runs before it that day, and no process runs with that `--user-data-dir`. Every Leftovers line reads "none". Still left: the two 2026-11-24 profiles in `$TMPDIR` and the self-tests' `koko-e2e-fs-*` and `koko-e2e-run-*` folders.
