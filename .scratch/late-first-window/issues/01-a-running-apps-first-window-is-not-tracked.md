# 01: The first window of an app that ran with no window when koko launched is not tracked

**What to build:** a window an app opens after koko's launch is tracked, also when that app was already running with no window at the launch.

Seen on the owner's Mac on 2026-12-02, koko 0.2.709-0354a05, two displays. The Claude desktop app (`com.anthropic.claudefordesktop`, Electron) ran since 01:33 with no window, and koko was relaunched at 05:21 with Claude still windowless. At about 05:23, `open -b com.anthropic.claudefordesktop` opened Claude's window, a standard window that agent-desktop reports as visible, focused and accessible, 1900 × 939 on the AW2724HF. It never showed up in `koko state`, not after 5 s and not after a minute, and koko logged no notice line for it. After a quit and relaunch of koko, `koko state` listed it at once, in workspace 2. Not known yet: whether it happens for any app or only for Electron ones, and whether a second window of the same app is tracked.

The live e2e start `morning` (`e2e/scenarios/fixtures.ts`, `appWindow`) fails on this with `could not build morning: no Claude window in koko state` when Claude runs with no window.

**Blocked by:** None (can start immediately)

**Status:** needs-triage

- [ ] Reproduce: an app that runs with no window across koko's launch opens a window; `koko state` lists it.
- [ ] A test, written first and seen failing, at the level where the gap is (core or Engine with fakes).

## Comments

- 2026-12-02: found while running preferred-display-switch Issue 01's live sign-off (e2e run 20261202-052041-828d12e).
