# Audit discovery workflow

Worktree: `/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-bug-audit`.
All reads and writes use this worktree. The original checkout remains on main.
Scope: documentation for twelve reported findings, with three independent agents per finding. Implementation and execution are future work.

## Constraints

- Read source, tests, GLOSSARY.md, relevant docs/adr files, CLAUDE.md, docs/agents/issue-tracker.md and docs/agents/triage-labels.md. Compare archived issues where relevant.
- Read the exact discovery reference: `.scratch/archived/real-e2e/work/06/discovery.md`.
- Source may have changed since the original audit. Verify each claim against this worktree and cite the current commit and file:line evidence.
- Run no tests, builds, app commands, E2E, probes, simulations, package installs, or desktop operations. Read files and write the assigned Markdown artifacts only. Future commands are documentation, never instructions to execute now.
- Preserve code and existing documents. Do not switch branches, commit, delegate, or edit another agent's output.
- Use English in repository documents to match the reference. Report progress to the coordinator in Portuguese.
- Treat the prior finding as a claim to challenge. Separate a demonstrable code path, an environmental assumption, and an unverified runtime manifestation. Do not invent evidence, test results, or readiness.

## Roles and owned outputs

Evidence agent: own `work/NN/evidence.md`. Trace the trigger through callers and state transitions; explain the expected contract, actual path, affected files, existing defenses/tests, counterexamples, known prior issues, and minimal fix options. Record static confidence and unanswered questions. Keep it under 130 lines.

Validation agent: own `work/NN/validation.md`. Independently try to falsify the finding; inspect existing tests/fakes and discover the correct regression seam. Specify concrete fixtures, events, assertions that distinguish wrong/right, negative controls, integration risks and dependencies. Verify E2E scenario identifiers by reading e2e/src/catalogue.ts, actual scenario files and the archived catalogue. Tests are proposed, not run. Keep it under 130 lines.

Synthesis agent: read both outputs and resolve disagreements against code. Own `work/NN/discovery.md` and `issues/NN-SLUG.md`. Follow the reference's four sections: `Files that change`, `Plan (test first, one commit each)`, `Defaults taken`, `Risks / not done`; include a short verified problem and evidence at the top. Name concrete symbols and paths, future checks, pass/fail criteria, dependencies and out-of-scope work. Aim at 80-140 discovery lines, less when sufficient. The issue needs Status, priority, problem, expected behavior, affected files, acceptance criteria, discovery/evidence links and Comments. Use ready-for-agent only when the fix can be executed without material unresolved design choices; otherwise needs-info or needs-triage with an exact blocker. Never resolved. For issues touching desktop behavior include a plain E2E: line above Comments, using existing identifiers and stating the precise regression's coverage gap; live validation is future owner-run work. Harness-only issues have no E2E line. Any issue dependencies distinguish ordering for shared code from true correctness blockers.

## Findings to investigate

| ID | Slug | Claim and starting points |
| --- | --- | --- |
| 01 | arrangement-removal-profile | A confirmation opened for profile A removes the same combination from newly active B. KokoSpaces/DisplaysPageView.swift remove confirmation and KokoCore/Workspace/WorkspaceState+SavedArrangements.swift removeArrangement. |
| 02 | startup-active-profile | An observation during initial runtime read overwrites settings.activeProfile with nil before launch. KokoPlatform/Engine/Engine.swift process, Engine+Trust, Engine+Launch, Engine+VariantRecovery. |
| 03 | unavailable-window-inventory | nil CoreGraphics inventory becomes [], leading to forgetWindow and loss of membership/placements. KokoPlatform/WindowSystem/WindowListReader.swift, LiveWindowSystem, KokoCore/Workspace/WorkspaceState+Observed and +Relaunch. |
| 04 | duplicate-workspace-recovery | Syntactically valid state.json with duplicate workspace numbers crashes VariantMirror before invalid-file recovery. KokoCore/RuntimeState/VariantMirror.swift and RuntimeStateCodec, Engine+VariantRecovery. |
| 05 | display-combination-collision | Slot A,B collides with slots A and B in saved arrangement keys; save overwrites and reconnect restores the wrong data. WorkspaceState.combination, ProfileChange.slotNameProblem, SavedArrangement and persistence. |
| 06 | missing-variant-apply | Applying a saved arrangement switches workspace before discovering its saved variant is absent, despite skipped semantics. WorkspaceState+SavedArrangements.restore and SavedArrangementTests. |
| 07 | accordion-batched-newcomers | Two newcomers in one observation get inconsistent accordion dimensions; final pass excludes windows already restored. WorkspaceState+Observed, +Zone, +Accordion and AccordionZoneTests. |
| 08 | variant-prompt-escape | Esc remains globally registered while naming/renaming a variant, ending build mode rather than cancelling only the prompt. HotkeyService.wanted, NamePromptModel, NamePromptController and EngineHotkeyTests. |
| 09 | cancel-workspace-hotplug | Hotplug consumes the hidden return workspace while a new-workspace naming prompt is open; cancel returns without dismissing it. WorkspaceState+Switch.cancelNewWorkspace and +DisplayAssignment. |
| 10 | unwired-desk-oracles | E2E afterEachStep returns [] and createDesk global checks never execute in production. e2e/src/safety/session.ts, run.ts, oracles/desk.ts, dsl/runner.ts. |
| 11 | backup-settings-symlink | A symlink settings.json is skipped by backup, marked absent, replaced by seed and not restored as a link. e2e/src/safety/backup.ts, fs.ts, session.ts, restore.ts. |
| 12 | ambiguous-process-liveness | ps failure/timeout maps to crashed and lets restore overlap an active suite. e2e/src/safety/lock.ts and restore-cli.ts, safety/owner/session/recovery ownership. |
