# 13: New windows follow the latest rules after workspace numbers change

**What to build:** Reorder, renumber and delete cannot enqueue an old rule snapshot that overrides a later accepted rule/preferred-display change. The next new window follows the rule shown in Settings and saved on disk.

**Files:** .scratch/audit-hardening/issues/13-latest-rules-survive-number-changes.md, Sources/KokoPlatform/Engine/Engine.swift, Sources/KokoPlatform/Engine/Engine+Settings.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, Tests/KokoPlatformTests/EngineSettingsTests.swift, docs/spec/cli.md, docs/spec/windows-come-and-go.md, .scratch/archived/cli-evolution/issues/11-koko-rules-rule-set-rule-remove-and-prefer.md

**Blocked by:** none

**Status:** wontfix

**Priority:** P2

## Evidence and scope

Production Engine probes reproduced core/settings divergence and wrong newcomer routing after queued reorder/renumber/delete followed by rule-set. The saved settings remained correct while the core used an older snapshot. A fully drained serial control passed.

Archived cli-evolution Issue 11 explicitly deferred the related Settings-versus-CLI race. This follow-up addresses stale rule synchronization as one behavior, including that producer, rather than preserving an obsolete exception that would undermine the guarantee.

## Scheduling and scope limits

Prioritize for CLI/agent workflows. Fix stale rule snapshots without rewriting unrelated settings persistence.

## Acceptance criteria

- [x] Force a queued number-changing event followed by a CLI rule mutation through the real Engine with a gated boundary; after all derived work drains, core, Settings and decoded temporary settings agree.
- [x] Cover reorder, renumber, delete cleanup, rule-set, rule-remove and preferred-display edits, including a Settings-window mutation interleaved with a CLI request.
- [x] Assert the next observed window's actual membership, switch/focus behavior and connected preferred-display selection. Eventual list agreement alone is insufficient.
- [x] No stale intermediate snapshot may misroute a newcomer before a later corrective event. Preserve unrelated settings and legitimate number-following rules.
- [x] Keep serial, no-op, refused and dry-run controls correct; a refusal or dry-run does not synchronize speculative changes into live state.
- [x] Document the retired limitation and run the relevant Engine rule/request regressions without weakening their existing semantics.

E2E: presets-03

## Comments

- 2026-11-26: Owner-requested prioritization review; renumbered from audit-hardening 14 to 13. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
- 2026-11-26: Individual planning review by a dedicated reviewer: approved with no blocking findings in priority, scope, dependencies or references. Implementation criteria and any outstanding policy decisions remain open.
- 2026-11-26, regression and review. The regression at `33d245e5` exposed nine incorrect routing and state assertions across reorder, renumber and delete. The corrected Engine passed all three interleavings and routed the next window according to the latest settings. All three independent review rounds approved the change.
- 2026-11-26, local delivery. The first batch suite stopped on the Issue 12 template receipt checks. After the receipt fix, the complete suite passed at `4042f459` with 1,775 Swift tests and 541 Bun tests. Bun skipped the compiled native selftest. TypeScript, the configured Swift build and repository lint passed. Owner AFK verification is pending for presets-03. [Full suite log](/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/audit-hardening/10-14-deliver-2.log).
- 2026-11-28: its code is on main (merged); the owner closed the open validation as wontfix and moved it to `.scratch/outdated/`, so audit-hardening could be archived.
