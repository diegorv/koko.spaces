# 18: End build mode when replug replaces its workspace

**What to build:** When returning-workspace assignment replaces the workspace on the build display, build mode ends instead of silently redirecting its panel and later edits to the replacement workspace.

**Files:** .scratch/audit-hardening/issues/18-end-build-when-returning-workspace-replaces-target.md, Sources/KokoCore/Workspace/WorkspaceState+DisplayAssignment.swift, Tests/KokoCoreTests/DisplayChangeKeepsWorkspacesTests.swift, Tests/KokoPlatformTests/EngineEveryDisplayTests.swift, docs/spec/build-mode-and-templates.md, docs/spec/displays.md

**Blocked by:** none

**Status:** wontfix

**Priority:** P3

## Evidence and scope

The build-context check runs before held-workspace takeback. The valid scenario uses an empty survivor that automatically holds the disconnected display's workspace, then enters build mode before replug. Manually switching away/back clears the hold and is not an equivalent reproduction.

Follow-up to mvp-03-multi-display Issue 14 and the archived modes audit. It does not depend on the planned zone layout editor and does not change intentional free Shift-drop ownership during replug.

## Scheduling and scope limits

Deferred corner case: automatic held-workspace takeover, build entry, then replug. Recheck final build target identity and use existing Done cleanup; no new replug policy.

## Acceptance criteria

- [x] Reproduce automatic takeover, build entry and replug; the returning workspace goes back, the survivor receives its normal replacement, and build mode ends as Done would.
- [x] Verify normal view, cleared build display, closed build-owned template/variant prompts and absent build panel/overlay through Engine observation handling.
- [x] Cover mouse button up/down: context cleanup happens even when physical desk reassertion remains deferred until release.
- [x] Cover previous-workspace replacement and fallback assignment while preserving all workspaces and completed edits.
- [x] Keep building when the connected build display retains the same workspace, including resolution/main-display changes and changes on another display.
- [x] Preserve explicit owner claims, returning/held rules and previous-workspace bookkeeping. Do not exempt build mode from takeback or add a new confirmation policy.

## Manual checks

- Follow [unplug and replug](../../docs/manual-checks.md#1-unplug-and-replug-the-aw2724hf) with an empty survivor that automatically takes the disconnected display workspace, enter build, then replug without switching away/back. Check that build ends and its prompts close. Fake Engine tests cover the same sequence before the owner hardware check.

## Comments

- 2026-11-26: Owner-requested prioritization review; audit-hardening number 18 retained. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
- 2026-11-26: Individual planning review by a dedicated reviewer: approved with no blocking findings in priority, scope, dependencies or references. Implementation criteria and any outstanding policy decisions remain open.

- 2026-11-26, local coordinated delivery of 16/18/20. Automatic held-workspace takeback ends build with Done cleanup, even while mouse-held physical moves remain deferred. Core and Engine regressions went red then green; independently approved at bd9fc88. Owner unplug/replug hardware check remains pending. Full suite: Swift 1,771; Bun 577 passed, one compiled-native selftest skipped; TypeScript/build/lint passed. Local squash only; no push. Live checks were not run during implementation. See [delivery evidence](../archived/audit-hardening/work/18/delivery.md).
- 2026-11-28: its code is on main (merged); the owner closed the open validation as wontfix and moved it to `.scratch/outdated/`, so audit-hardening could be archived.
