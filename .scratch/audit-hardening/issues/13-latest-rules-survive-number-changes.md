# 13: New windows follow the latest rules after workspace numbers change

**What to build:** Reorder, renumber and delete cannot enqueue an old rule snapshot that overrides a later accepted rule/preferred-display change. The next new window follows the rule shown in Settings and saved on disk.

**Files:** .scratch/audit-hardening/issues/13-latest-rules-survive-number-changes.md, Sources/KokoPlatform/Engine/Engine.swift, Sources/KokoPlatform/Engine/Engine+Settings.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, Tests/KokoPlatformTests/EngineSettingsTests.swift, docs/spec/cli.md, docs/spec/windows-come-and-go.md, .scratch/archived/cli-evolution/issues/11-koko-rules-rule-set-rule-remove-and-prefer.md

**Blocked by:** none

**Status:** ready-for-agent

**Priority:** P2

## Evidence and scope

Production Engine probes reproduced core/settings divergence and wrong newcomer routing after queued reorder/renumber/delete followed by rule-set. The saved settings remained correct while the core used an older snapshot. A fully drained serial control passed.

Archived cli-evolution Issue 11 explicitly deferred the related Settings-versus-CLI race. This follow-up addresses stale rule synchronization as one behavior, including that producer, rather than preserving an obsolete exception that would undermine the guarantee.

## Scheduling and scope limits

Prioritize for CLI/agent workflows. Fix stale rule snapshots without rewriting unrelated settings persistence.

## Acceptance criteria

- [ ] Force a queued number-changing event followed by a CLI rule mutation through the real Engine with a gated boundary; after all derived work drains, core, Settings and decoded temporary settings agree.
- [ ] Cover reorder, renumber, delete cleanup, rule-set, rule-remove and preferred-display edits, including a Settings-window mutation interleaved with a CLI request.
- [ ] Assert the next observed window's actual membership, switch/focus behavior and connected preferred-display selection. Eventual list agreement alone is insufficient.
- [ ] No stale intermediate snapshot may misroute a newcomer before a later corrective event. Preserve unrelated settings and legitimate number-following rules.
- [ ] Keep serial, no-op, refused and dry-run controls correct; a refusal or dry-run does not synchronize speculative changes into live state.
- [ ] Document the retired limitation and run the relevant Engine rule/request regressions without weakening their existing semantics.

E2E: presets-03

## Comments

- 2026-11-26: Owner-requested prioritization review; renumbered from audit-hardening 14 to 13. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
- 2026-11-26: Individual planning review by a dedicated reviewer: approved with no blocking findings in priority, scope, dependencies or references. Implementation criteria and any outstanding policy decisions remain open.
