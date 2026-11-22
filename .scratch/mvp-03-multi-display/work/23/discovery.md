# Issue 23 discovery: the smoke's Terminal setup leaves one window, its own

Base: main at af240d2. Scripts only (`scripts/smoke/`); no koko code changes. Repeats Issue 20's pattern (work/20): every window the smoke drives is recorded in OWNED by id; only what differs is listed.

## What the code does today

- `kk.py:392` decides `launched` with `running()` once, before the command; `kk.py:394` then picks `open -a` (not running) or the app's `more` AppleScript (`do script ""`, iTerm's `create window`). When the app is not running after all (still quitting after a teardown, or quit in between), the AppleScript launches it: the launch window plus the scripted one, recorded as not launched, so teardown never quits it.
- `kk.py:466-470` `release()` sends `quit` and forgets the entries without waiting or checking that the app exited; a quit refused or hanging on the Automation prompt leaves Terminal running, with no record, and the next setup takes its window for the owner's.
- `kk.py:283-288` `osa()` and `kk.py:398` (the app's command) have no timeout: an app that does not answer, or a pending Automation prompt, hangs the check (osascript's own AppleEvent timeout is 2 min).
- Seen on the owner's Mac (14:58, another run): a fresh `open -a Terminal` launch showed one onscreen window, the recorded one, so the fresh-launch path itself is sound.

## Plan

1. `kk.py` `run_answered(args, what)`: runs a command with a 10 s timeout; on timeout, or an Apple event refused (-1743) or timed out (-1712), fails a check naming it and returns None. `osa()` and `open_window`'s command go through it.
2. `open_window`: `launched` = no process of the app that ran before the command still runs (pids before and after), so a launch by the AppleScript counts. Apps whose launch opens a window of their own (Terminal, iTerm: `launch_window` in APPS): when the smoke launched them, keep the newest new window, close the other new ones (all of a process the smoke started), and check the app shows exactly that one window.
3. `release()`: after `quit`, waits up to 10 s for the recorded pid to exit; returns each quit app with whether it exited. `teardown.py` checks it ("quit Terminal (launched by the smoke)") and ends with `kk.finish()`, so a Terminal left running fails teardown.

## Prior art

Issue 20's `open_window` / `release` (work/20), `kk.wait`, `kk.check`.

## Defaults taken

- VS Code (`code -n`): a launch restores the owner's own windows with the new one; they are the owner's session, so open_window keeps failing the check there rather than close or drive them (unchanged). With VS Code running, `code -n` opens one window.
- iTerm gets the same rule as Terminal (its `open -a` launch opens a default window; `create window` on a quitting iTerm launches it with two).
- Kept window: the newest new one (the scripted window when an AppleScript launched the app).
- Manual check (arrangement A, full suite on the owner's Mac) drives the desk; another run was using the Mac during this build, so it is left open for an agent run when the Mac is free.

## Risks

- With "Close windows when quitting an application" off, a Terminal or iTerm launch restores the owner's last windows; the smoke then closes them (they belong to a process it started and quits at teardown).
- A 10 s limit on `code -n` or `open -na` may be tight on a cold start; only AppleScript callers had hung.
- Not verifiable here without driving the desk: criteria 1, 2 and 4 need the manual run.
