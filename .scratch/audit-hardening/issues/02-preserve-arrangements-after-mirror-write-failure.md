# 02: Preserve arrangements when a variant mirror write fails

**What to build:** Variant changes survive failed or interrupted settings mirroring, including relaunch, without losing placements or arrangements and without breaking intentional offline edits.

**Blocked by:** 01 — Decide how variant mirrors reconcile after an interrupted write.

**Status:** ready-for-agent

**Priority:** P1

## Evidence and scope

The audit reproduced the loss with production persistence and reconciliation code using temporary files. Restoring writability and draining shutdown did not retry an unchanged failed mirror. Related contract: daily-workflow-gaps Issue 01. Follow Issue 01's approved policy rather than introducing a different precedence rule.

## Acceptance criteria

- [ ] Begin with a failing regression that successfully persists a variant rename while failing its mirror write, then relaunches from both files and inspects the subsequently persisted arrangements.
- [ ] Preserve variants, placements, seats, accordion marks and distinct connected/disconnected display configurations across failed rename, add and delete mirroring.
- [ ] Cover renumber exchanges and transitions between numbered and unnumbered workspaces; stale definitions never migrate to the wrong workspace.
- [ ] Retain pending work after failure and recover at the retry opportunities approved in Issue 01 without requiring another variant edit. Older queued writes cannot supersede newer definitions.
- [ ] Preserve unrelated settings fields and the documented outcomes of genuine offline edits, including the approved legacy/conflict behavior.
- [ ] Inject interruption between persistence steps and repeated write failure. Verify recovery through real codecs and temporary files, not only recorded save callbacks.
- [ ] Keep normal first-variant relaunch behavior and write-before-window-effects ordering. Orderly quit follows the bounded policy from Issue 01.
