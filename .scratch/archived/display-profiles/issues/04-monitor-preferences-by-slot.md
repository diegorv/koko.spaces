# 04: Monitor preferences per profile, by slot

**What to build:** A workspace's preferred monitor is a slot of the active profile (`koko prefer <ws> <slot>`), not a display key. It decides which workspace a monitor that has just arrived gets, when no saved arrangement covers that combination.

**Blocked by:** 01

**Status:** resolved

**Notes:**

- Storage: `preferredDisplays` moves into the profile, keyed by workspace number, valued by slot. The existing `koko prefer` keys are migrated to slots only where a rule of the profile names that monitor; the others are dropped with a line in the Comments of the build's result.
- Reading the preference: only when a monitor arrives and the combination has no saved arrangement (Issue 03). Pick the lowest-numbered hidden workspace whose preference is that slot; else the lowest-numbered hidden empty one; else a new one. A workspace another monitor shows is never picked.
- Nothing else reads it in this Issue. Steering of switches is Issue 11 of `cli-agent-session-gaps`, which is not in this ledger.
- `koko prefer <ws> --clear` removes the preference. `koko rules` and `koko state` show the slot, or `none`.
- Settings: the Displays page shows the slot of each workspace's preference. Editing it in Settings is optional here.

- [x] Test first, in `Tests/KokoCoreTests`: a monitor with slot `externo 01` arrives with no arrangement; the hidden workspace preferring `externo 01` is shown on it, not the lowest-numbered empty one.
- [x] Test first: with no workspace preferring the slot, the lowest-numbered hidden empty workspace is used; with none, a new one.
- [x] Test first: a workspace another monitor shows is never taken, even when it prefers the new slot.
- [x] Test first: a combination with a saved arrangement ignores the preference (the saved arrangement decides).
- [x] Test first: switching profiles reads that profile's preferences only.
- [x] Test first, in `Tests/KokoPlatformTests`: `koko prefer <ws> <slot>` and `--clear` round-trip; an unknown slot is a usage error.
- [x] Specs, the glossary and the skill updated.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-27: opened from the display-profiles spec (`.scratch/display-profiles/spec.md`).

- 2026-11-28, branch `issue/04-monitor-preferences-by-slot`: docs(display-profiles): Issue 04 discovery; feat: keep monitor preferences in the active profile, by slot; test: read the preferred slots where no display is connected; test(e2e): koko state at schema 10, koko prefer and koko rules by slot; docs: monitor preferences by slot in the specs, ADR-0011, glossary and skill; style: swift format the preference test changes; refactor: compute the preferred displays once per filler pick; docs(display-profiles): Issue 04 review; test: a gone monitor's returning workspace is never the preference pick; test: hide the returning workspace before the second monitor arrives; docs(display-profiles): Issue 04 re-review round 2. Deliver: Review round 1: APPROVED (.scratch/display-profiles/work/04/review.md, by claude), with 4 minor findings. A fix round then ran in deliver. - Finding 1 (no test covered the !isReturning guard in the preference pick): fixed. New MonitorPreferenceTests case "a gone monitor's returning workspace is never taken, even when it prefers the new slot". The DELL unplugs, leaving workspace 3 as its returning workspace. The panel switches back, so 3 is hidden. A second DELL in the same slot then arrives with no saved arrangement and does not get workspace 3. With the guard removed, this test fails. - Finding 4 (Displays page note left out the saved-arrangement condition): fixed. SettingsWindowModel.workspaceDisplaysNote now says "when no saved arrangement covers the combination", and the SettingsWindowModelTests assertion was updated to match. - Finding 2 (a --switch rule, a move's filler and a replug's filler still read the preference): rejected for this step. Keeping these readers keeps behavior those features already had, and removing them would change behavior the Issue does not ask to change. The owner still needs to confirm this reading. If the literal reading holds, removing the readers is a follow-up. - Finding 3 (owner-only: the Issue's Comments should name the old koko prefer keys the migration drops): rejected for this step. Only the owner's own settings.json can say which keys drop, and that file is outside the repo. The migration rule in docs/spec/persistence-and-recovery.md applies until the owner adds that line. Checks: typecheck plus lint exit 0; MonitorPreferenceTests 8/8 pass; SettingsWindowModelTests 22/22 pass. Tests: exit=0 at 68e98116 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/display-profiles/04-deliver.log). Reviews: round 1: APPROVED (.scratch/display-profiles/work/04/review.md, by claude); round 2: APPROVED (.scratch/display-profiles/work/04/review-2.md, by claude).
