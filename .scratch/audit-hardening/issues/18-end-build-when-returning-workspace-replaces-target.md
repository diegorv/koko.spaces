# 18: End build mode when replug replaces its workspace

**What to build:** When returning-workspace assignment replaces the workspace on the build display, build mode ends instead of silently redirecting its panel and later edits to the replacement workspace.

**Files:** .scratch/audit-hardening/issues/18-end-build-when-returning-workspace-replaces-target.md, Sources/KokoCore/Workspace/WorkspaceState+DisplayAssignment.swift, Tests/KokoCoreTests/DisplayChangeKeepsWorkspacesTests.swift, Tests/KokoPlatformTests/EngineEveryDisplayTests.swift, docs/spec/build-mode-and-templates.md, docs/spec/displays.md

**Blocked by:** none

**Status:** ready-for-agent

**Priority:** P3

## Evidence and scope

The build-context check runs before held-workspace takeback. The valid scenario uses an empty survivor that automatically holds the disconnected display's workspace, then enters build mode before replug. Manually switching away/back clears the hold and is not an equivalent reproduction.

Follow-up to mvp-03-multi-display Issue 14 and the archived modes audit. It does not depend on the planned zone layout editor and does not change intentional free Shift-drop ownership during replug.

## Scheduling and scope limits

Deferred corner case: automatic held-workspace takeover, build entry, then replug. Recheck final build target identity and use existing Done cleanup; no new replug policy.

## Acceptance criteria

- [ ] Reproduce automatic takeover, build entry and replug; the returning workspace goes back, the survivor receives its normal replacement, and build mode ends as Done would.
- [ ] Verify normal view, cleared build display, closed build-owned template/variant prompts and absent build panel/overlay through Engine observation handling.
- [ ] Cover mouse button up/down: context cleanup happens even when physical desk reassertion remains deferred until release.
- [ ] Cover previous-workspace replacement and fallback assignment while preserving all workspaces and completed edits.
- [ ] Keep building when the connected build display retains the same workspace, including resolution/main-display changes and changes on another display.
- [ ] Preserve explicit owner claims, returning/held rules and previous-workspace bookkeeping. Do not exempt build mode from takeback or add a new confirmation policy.

## Comments

- 2026-11-26: Owner-requested prioritization review; renumbered from audit-hardening 18 to 18. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
