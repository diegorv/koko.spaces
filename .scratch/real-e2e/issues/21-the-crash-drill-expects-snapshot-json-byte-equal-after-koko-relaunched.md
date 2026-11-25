# 21: The crash drill expects snapshot.json byte-equal after koko relaunched

**What to build:** Kind: drift. Issue 07's crash drill (Part B step 4.5) says that after `bun run e2e:restore`, "`settings.json` and `snapshot.json` must match" their copies in `done/<runId>/`, and only `state.json` may differ when koko wrote it after the relaunch. On the owner's Mac koko rewrites `snapshot.json` at every launch: the bar snapshot carries koko's pid, and the first snapshot is written by the launch (`docs/spec/bar-bridge.md`, "the first snapshot written, by the launch, has an active workspace"). So `snapshot.json` can never be byte-equal after a relaunch, and step 4.5 cannot pass as written.

Evidence, live run 1 (2026-11-24, crash drill run `20261124-150424-4c0bbbd`, report of the restore in Issue 07's Comments):
- `cmp` of `~/Library/Application Support/dev.diegorv.koko-spaces/snapshot.json` against `~/Library/Application Support/koko-spaces-e2e/done/20261124-150424-4c0bbbd/backup/files/snapshot.json`: differ at line 28. The JSON diff is one key: `"pid": 77034` (backup) → `"pid": 79271` (the relaunched koko). The file's mtime is the relaunch's (15:04:48).
- The file the restore found and moved aside (`done/…/displaced/1/snapshot.json`) equals the backup byte for byte, and `e2e:restore` printed "4 files put back, every sha256 matches" before "koko relaunched": the restore itself put the right bytes back.
- `settings.json` and `state.json.bad` are byte-equal.

Decide one:
- Treat `snapshot.json` as `state.json` is treated: it may differ after the relaunch, and the restore's sha line printed before the relaunch is the evidence. Change Issue 07's step 4.5 (and the spec's Safety section if it says the same), or
- compare `snapshot.json` with the `pid` key dropped.

Either way, change only the acceptance text and, if the second, the drill's comparison; koko's behaviour is as designed.

**Blocked by:** none

**Status:** resolved

## Comments

- 2026-11-25, owner decision: the first option. `snapshot.json` may differ after the relaunch, as `state.json` may, with the restore's sha line as the evidence. Issue 07's step 4.5 is changed to say so; the drill's code is unchanged, and koko's behaviour is as designed.
