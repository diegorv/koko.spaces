# 03: Stop new experimental actions after an E2E abort

**What to build:** Once owner activity or a termination signal aborts a run, no later experimental action in the current step can reach an external driver. Required release and explicitly scoped recovery remain available.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

**Priority:** P1

## Evidence and scope

Real runner/driver probes with fake process boundaries accepted further actions after owner abort, SIGINT and SIGTERM. Step-boundary checks stopped the next step but not the current one. The owner-abort assertion was not wired into production action admission.

Follow-up to real-e2e Issues 02, 04 and 07. Issue 26's owner-input detection and Issue 22's drag targeting do not implement this admission guarantee. Preserve Issue 27's authorized recovery of suite-created Chrome windows.

## Acceptance criteria

- [ ] Through production wiring with fake external boundaries, latch each abort cause between actions in one step and prove subsequent experimental actions never reach the spawner or mutation adapter.
- [ ] Cover keyboard, pointer, prompt, canary, AX mutation, desktop action, application-lifecycle and Koko mutation routes actually used by scenarios/probes. Recheck admission after asynchronous preparation.
- [ ] Preserve the first abort reason and skip later steps/probes. A swallowed exception cannot reopen experimental admission.
- [ ] Permit observations, necessary release operations and explicitly scoped recovery actions without giving the scenario body permission to resume experimentation.
- [ ] Recovery retains its existing authorization rules, including suite-created-window cleanup; this ticket does not authorize quitting or closing arbitrary owner apps/windows.
- [ ] Distinguish new-action rejection from an external operation already in progress. Test that distinction without claiming an executing synchronous native event can be recalled.
- [ ] Keep native lock/protected-target checks and signal handling. Verify with fakes; any live input check requires a separately scheduled owner-approved run.
