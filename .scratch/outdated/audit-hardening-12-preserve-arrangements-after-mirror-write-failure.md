# 12: Preserve arrangements when a variant mirror write fails

**What to build:** Variant changes survive failed or interrupted settings mirroring, including relaunch, without losing placements or arrangements and without breaking intentional offline edits.

**Files:** .scratch/audit-hardening/issues/12-preserve-arrangements-after-mirror-write-failure.md, Sources/KokoCore/RuntimeState/, Sources/KokoCore/Settings/, Sources/KokoCore/Workspace/WorkspaceState.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift, Sources/KokoCore/Workspace/WorkspaceState+VariantDefinitions.swift, Sources/KokoCore/Events/Event.swift, Sources/KokoPlatform/RuntimeState/, Sources/KokoPlatform/Settings/, Sources/KokoPlatform/Engine/Engine.swift, Sources/KokoPlatform/Engine/Engine+Variants.swift, Sources/KokoPlatform/Engine/Engine+Settings.swift, Sources/KokoPlatform/Engine/Engine+RuntimeState.swift, Sources/KokoPlatform/Engine/Engine+Launch.swift, Sources/KokoPlatform/Engine/Engine+Termination.swift, Sources/KokoSpaces/KokoSpacesApp.swift, Tests/KokoCoreTests/RuntimeStateCodecTests.swift, Tests/KokoCoreTests/SettingsCodecTests.swift, Tests/KokoCoreTests/UserSettingsTests.swift, Tests/KokoCoreTests/VariantDefinitionsTests.swift, Tests/KokoCoreTests/RelaunchTests.swift, Tests/KokoPlatformTests/EngineVariantsTests.swift, Tests/KokoPlatformTests/EngineSettingsTests.swift, Tests/KokoPlatformTests/EngineRuntimeStateTests.swift, Tests/KokoPlatformTests/EngineDispatchTests.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, Tests/KokoPlatformTests/LiveSettingsFileTests.swift, Tests/KokoPlatformTests/LiveRuntimeStateFileTests.swift, Tests/KokoPlatformTests/Support/FakeRuntimeStateFile.swift, Tests/KokoPlatformTests/Support/FakeScheduler.swift, docs/spec/persistence-and-recovery.md, Sources/KokoPlatform/Engine/Engine+VariantRecovery.swift, Tests/KokoPlatformTests/VariantMirrorRecoveryTests.swift, Tests/KokoPlatformTests/EngineTemplatesTests.swift

**Blocked by:** 09

**Status:** wontfix

**Priority:** P1

## Evidence and scope

The audit reproduced the loss with production persistence and reconciliation code using temporary files. Restoring writability and draining shutdown did not retry an unchanged failed mirror. Related contract: daily-workflow-gaps Issue 01. Follow Issue 09's approved policy rather than introducing a different precedence rule.

## Scheduling and scope limits

Implement after the mirror decision. The earlier Gather and seat-boundary patches are small wins; they are not technical prerequisites.

## Acceptance criteria

- [x] Begin with a failing regression that successfully persists a variant rename while failing its mirror write, then relaunches from both files and inspects the subsequently persisted arrangements.
- [x] Preserve variants, placements, seats, accordion marks and distinct connected/disconnected display configurations across failed rename, add and delete mirroring. Use representative regressions for distinct reconciliation paths rather than a Cartesian test matrix across every field and display.
- [x] Cover renumber exchanges and transitions between numbered and unnumbered workspaces; stale definitions never migrate to the wrong workspace.
- [x] Retain pending work after failure and recover at the retry opportunities approved in Issue 09 without requiring another variant edit. Older queued writes cannot supersede newer definitions.
- [x] Preserve unrelated settings fields and the documented outcomes of genuine offline edits, including the approved conservative bootstrap/conflict behavior. Do not introduce a historical migration framework.
- [x] Inject interruption between persistence steps and repeated write failure. Verify recovery through real codecs and temporary files, not only recorded save callbacks.
- [x] Keep normal first-variant relaunch behavior and write-before-window-effects ordering. Orderly quit follows the bounded policy from Issue 09.

E2E: presets-01, koko-01

## Comments

- 2026-11-26: Owner-requested prioritization review; renumbered from audit-hardening 02 to 12. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
- 2026-11-26: Individual planning review by a dedicated reviewer: approved with no blocking findings in priority, scope, dependencies or references. Implementation criteria and any outstanding policy decisions remain open.
- 2026-11-26, regression and review. The real-file rename regression at `4155f645` reproduced loss of the disconnected arrangement. Round one found two additional cases involving repeated write failures and an ordinary settings save. The fixes at `6d6c37a1` and `f6ce932a` passed independent re-review. The first delivery suite then exposed receipt mismatches in four template cases. The final fix at `3323cec3` keeps the confirmed definitions and receipt together. Independent review verified the fix and the offline-edit control at `4042f459`.
- 2026-11-26, local delivery. After the receipt fix, the complete suite passed at `4042f459` with 1,775 Swift tests and 541 Bun tests. Bun skipped the compiled native selftest. TypeScript, the configured Swift build and repository lint passed. Owner AFK verification is pending for presets-01, koko-01. [Full suite log](/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/audit-hardening/10-14-deliver-2.log).
- 2026-11-28: its code is on main (merged); the owner closed the open validation as wontfix and moved it to `.scratch/outdated/`, so audit-hardening could be archived.
