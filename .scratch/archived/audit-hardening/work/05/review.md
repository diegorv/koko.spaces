VERDICT: APPROVED

Independently reviewed the Issue 05 policy at `e720658a` against the owner’s three decisions and the acceptance criteria of Issues 05, 06 and 07.

## Acceptance criteria

- [met] Record a short essential-recovery table for files/defaults, display arrangement, modified settings, app readiness and window re-homing; distinguish optional cleanup and unresolved work requiring manual intervention. An unmatched essential target cannot be silently counted as restored. — The essential-outcomes table covers original files and defaults, changed display arrangement and settings, readiness of Koko and suite-stopped owner apps, owner windows and required release. The contract keeps unmatched windows pending and lists the optional suite-resource cleanup separately.
- [met] Define overall result and exit precedence first: failed essential recovery cannot yield unconditional PASS/0, scenario results stay visible and signal outcomes retain their meaning. This decision is sufficient to unblock Issue 06 without implementing Issue 07. — The ordered verdict table keeps the first abort and its signal exit. In the main runner essential failure produces FAIL/1, retirement-only failure CHECK/1, and optional leftovers preserve the scenario baseline with warnings. Scenario counts remain visible in Markdown and JSON. The standalone restore CLI retains its existing unsuccessful result for an executed failed step.
- [met] Define durable completion for destructive work and retirement-only retries. A stage entered before mutation is not evidence that it completed. — The retry section binds completion evidence to a run and target after verification. Stage entry only establishes the possibility of a mutation. It separates file and defaults completion and limits a retirement-only retry to moving the pending record.
- [met] When a partial stage, interrupted completion record or legacy record leaves replay safety ambiguous, refuse automatic replay and provide actionable manual recovery guidance. A generic override cannot authorize replay of completed mutations. — Only a never-started or proven effect-free operation is eligible for safe automatic retry, with a current drift check. A missing completion record, uncertain import, partially applied stage or ambiguous legacy record preserves evidence and requires named manual action. A generic override cannot authorize replay.
- [met] Keep unfinished essential recovery pending and describe how manual resolution is recorded without claiming the harness automatically recovered it. Fine-grained automatic app/window resumption and historical inference are out of scope. — Manual repair and explicit acceptance are recorded as separate owner choices with a reason or evidence for a specific run and stage. The original history survives. Dependent stages still require their own safety conditions or manual resolution, so accepting a closed app cannot silently retire unresolved windows.
- [met] Preserve the distinction between experimental input, required release and recovery; keep standalone restore input-free. — The essential release operation remains available under the existing authorization. The stop latch remains in effect for experimental work and the standalone recovery contract stays input-free.
- [met] Record owner approval and three worked outcomes for Issues 06 and 07: scenarios pass but essential recovery fails; only retirement fails; partial recovery is ambiguous after an owner edit. — The dated Issue 05 comment records the three survey choices. The worked cases cover a passing scenario run with an unmatched window, a failed retirement after successful recovery, and interruption during a defaults import followed by an owner edit.

## Findings

None.

## Verification

Checked the contract against the main runner’s scenario verdict and signal exit, the standalone restore CLI’s return for failed steps, and the current planner’s file-failure dependency gates. The spec identifies the new rules as the approved target for Issues 06 and 07. The branch diff contains four documentation files. Sources, tests, E2E code and scripts match main. The diff check passed.
