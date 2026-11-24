VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | major | resolved | 8fab6d7: SKILL.md:52 now ends "When a window does not show, tell the owner which window did not land." The false re-switch remedy is gone. Neither the skill nor cli.md's verify gap section (cli.md:427-433) offers it anywhere else (searched both for "re-switch", "puts its windows back"). The new wording matches cli.md:431 and the worked example's last step. |
| 2 | major | resolved | 30d875e: cli.py records `old_ids` from the new workspace before the template, applies "60 / 40", asserts the shape against `koko templates`' "60 / 40" zones and that `old_ids` is non-empty and disjoint from the new ids, and keeps the "Zone ids changed" message check. "60 / 40" is a built-in with two zones, (0,0,0.6,1) and (0.6,0,0.4,1) (BuiltInTemplates.swift:15), so its shape differs from Halves (:11) and the shape check can now fail. `zone 2 --window` still has a zone 2. |
| 3 | minor | resolved | ef90c06: the inner `finally` sleeps 1 s, writes the backup, then `kk.check(kk.relaunch(), …)` and a byte-for-byte re-read. I checked that the relaunch cannot itself undo the restore: `Engine.quit()` only awaits a settings write already in flight (Engine.swift:294-301), and the `.quit` event writes no settings. `LiveSettingsFile.load` writes only when the file is missing (`fileReadNoSuchFile` branch), so an existing restored file is read, not rewritten. Docstring (cli.py:11-13) and the smoke.sh `cli` usage line say koko is relaunched. Not run against the live app (Issue 11). |
| 4 | minor | resolved | ef90c06: when `backup is None` the `finally` removes `kk.SETTINGS`, ignoring FileNotFoundError, before the relaunch. koko then writes its defaults on launch, which is koko's own meaning of a missing file. The byte-for-byte re-check is correctly skipped in that branch. |
| 5 | nit | rejection stands | Out of the Issue's file list. The fix step recorded it under "## Resolution" in review.md for the main session's ledger. Not a blocker. |

## Acceptance criteria re-checked

- [met] `scripts/smoke/cli.py` covers every case in What to build, checks that HOME is shown on the main display before any change, switches back to HOME after the stale-revision case, uses only setup's windows and the workspace it creates, and restores `settings.json` byte for byte in a `finally`. `scripts/smoke.sh` lists `cli` in its usage, and `scripts/smoke.sh nope` prints the usage through `teardown`. — The template case now fails when `template` does nothing (previous finding 2). The restore is in the nested `finally`, removes a file that did not exist, relaunches koko and re-checks the bytes (cli.py:202-218). The precondition exit 2 still comes before any change (cli.py:81-84). `scripts/smoke.sh nope` exits 64 and its last usage line is `teardown`, with the `cli` line just above it. Not run against the live app (Issue 11 item 8).
- [met] `skills/koko/SKILL.md` exists with frontmatter (`name`, `description`), the seven steps of the loop, every rule listed in What to build, the settings example with both links, and the worked example. Every command and flag in it is in `docs/spec/cli.md`'s command index, checked one by one and recorded in Comments. — The only change since review 1 is line 52, which still states the verify gap rule the Issue asks for, and it no longer contains the false remedy.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0, each read from its own exit status. No Swift source or test changed on the branch, so no unit test file applies. The full suite is deliver's to run.

## Findings

1. minor — docs/spec/cli.md:452 — The smoke check paragraph still says the new workspace takes `template Halves`, and it says only that `settings.json` is restored. The fixes made cli.py apply "60 / 40", assert that the zone ids changed, and relaunch koko after the restore (removing the file when it was missing). Fix: change `template Halves` to `template '60 / 40'` (its zone ids checked as new) and add that koko is relaunched to read the restored file. cli.md is in the Issue's file list.

## Checks run by this review

- `swift build --build-tests`: exit 0. `scripts/lint.sh`: exit 0.
- `bash -n scripts/install.sh scripts/bundle.sh scripts/smoke.sh`: exit 0. `python3 -I -m py_compile scripts/smoke/cli.py` (PYTHONPYCACHEPREFIX=/tmp/pyc): exit 0.
- `scripts/smoke.sh nope`: exit 64, the usage ends at `teardown`.
- Scope: the fix commits touch only skills/koko/SKILL.md, scripts/smoke/cli.py, scripts/smoke.sh and the workflow's review.md. No test was weakened or deleted.
- Not run: `scripts/smoke.sh cli` against the live app (Issue 11) and the full suite (deliver).

## Resolution

1. Fixed: docs/spec/cli.md smoke check paragraph now says `template '60 / 40'` (its zone ids checked as new), and that the `finally` restores `settings.json` byte for byte (or removes it when it did not exist) and relaunches koko to read the restored file.
