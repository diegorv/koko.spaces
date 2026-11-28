VERDICT: APPROVED

Re-review, round 2, of the fixes after 5812ce9 (`git diff 5812ce9..HEAD`: 2ccbc09, be92ec7, 0bee78a, 7d8c9e0, 692838e). Files: `scripts/smoke/kk.py`, `scripts/smoke/setup.py`, `scripts/smoke/teardown.py`, `scripts/smoke/displays.py`, and the review's Resolution.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | blocker | resolved | `launch_window` is gone from `APPS`, its comment and `open_window` (`grep -rn launch_window scripts Tests Sources` finds nothing). `kk.py:443`: an app with no `blank` that shows more than one new window again goes through the title filter. That leaves none, so the check fails and records none, and no `window_action(..., "close")` is left in `open_window`. The pid-based `launched` (`kk.py:427`) stays. `release` still waits for the recorded pid to exit (`kk.py:488-489`), so the quitting case the closing was meant to cover is handled at its source. |
| 2 | major | rejection stands (repro), guard resolved | Guard: `setup.py:39` records Terminal's window ids before `open_window(DOC, "doc")`. `setup.py:67-68` fails unless the only on-screen Terminal window outside them is doc. Parked windows keep a one-point sliver and stay CG on-screen (GLOSSARY "Park"), so a stray window that ended up in another workspace is caught too. Terminal's off-screen 500x500 window is filtered out. Repro: the fix step ran main's `open_window` / `release` against the real Terminal. The fresh-launch and running-with-no-windows paths each gave one window, and the permission check refused the quitting-race probe on the owner's desk. That evidence holds, and no further code change can settle it without the desk. The cause of the owner's 367801 / 367810 state is still unexplained. The manual run (criteria 1, 2 and 4) is where it is decided, and the guard now makes a second window a named failure instead of a silent one. |
| 3 | minor | resolved | `kk.py:295`: the timeout applies only when `args[0] == "osascript"`. Probe here with `KOKO_SMOKE_BIN` in the scratchpad, touching no app: `kk.osa("delay 12")` returned `'ERROR: no answer'` after 10.0 s and printed `FAIL  osascript delay 12 answers within 10 s`. `kk.run_answered(["sleep", "11"], "sleep")` returned exit 0 after 11.0 s and added no failure. The -1743 / -1712 check still covers every command. |
| 4 | nit | resolved | The loop variable is `exited` in `teardown.py:12-13` and `displays.py:229-230`. The rename dropped the space after the comma (finding 1 below). |

## Acceptance criteria re-checked

- [not met] After `setup` on a Mac where Terminal was not running, Terminal has exactly one window and it is the recorded doc window; `teardown` closes it and quits Terminal. — Not run on the desk, by this review or by the fix step's full `setup`. From the code: a fresh `open -a` records the single new window with `launched` True (`kk.py:427-449`). A second window now fails setup's check (`setup.py:67-68`), and `release` waits for Terminal's pid to exit, with teardown failing if it does not (`kk.py:488-489`, `teardown.py:12-13`). The fix step's Terminal-only repro gave one window and a clean quit twice. The owner's two-window state is still unreproduced, so the manual run on the desk decides this.
- [not met] `scripts/smoke.sh prompts main`, `prompts other`, `race main` and `race other` pass their Terminal steps (the 0 ms Spotify run of `race` is a known corner case and is reported, not fixed here). — Not run: these drive the real desk. `prompts.py` and `race.py` are unchanged, and they pass only if criterion 1 holds.
- [met] An AppleScript call to an app that does not answer within 10 s fails the check with a message instead of hanging. — Probe above: `osa("delay 12")` failed after 10.0 s with `FAIL  osascript delay 12 answers within 10 s`. Narrowing the timeout to osascript (be92ec7) keeps every AppleScript call covered: `osa` and the osascript `more` / Finder commands all start with `osascript`.
- [not met] Manual check (agent on the owner's Mac, arrangement A; recorded in Comments): the full suite runs and only known corner cases fail. — Not done. The Issue's Comments section is still empty.
- [met] `python3 -m py_compile` passes on every changed script, and the typecheck check and the full suite pass. — `python3 -m py_compile scripts/smoke/kk.py scripts/smoke/setup.py scripts/smoke/teardown.py scripts/smoke/displays.py`: exit 0. `swift build --build-tests`: exit 0. `scripts/lint.sh`: exit 0. No Swift or test file changed. The full suite is deliver's to run.

## Findings

1. **nit**, `scripts/smoke/teardown.py:13` and `scripts/smoke/displays.py:230`: the rename in 0bee78a dropped the space after the comma (`kk.check(exited,f"quit …")`). Every other `kk.check(` call in `scripts/smoke/` has the space. Fix: `kk.check(exited, f"quit …")`.

## Other checks

- Typecheck: `swift build --build-tests` exit 0, then `scripts/lint.sh` exit 0, both run in the worktree.
- Tests: no test file covers `scripts/smoke/`, and no test asserts the changed names or messages (`launch_window` appears nowhere in `Sources`, `Tests` or `scripts`). The full suite was not run (deliver's).
- Regressions and scope: the fixes touch only `scripts/smoke/` and the review file. They delete no test or check. The new setup check adds a failure path and weakens none.
- Risk for deliver: criteria 1, 2 and 4 rest on the manual run on the owner's desk. This branch does not contain a change shown to remove the reported second Terminal window, because that cause is unknown. It makes that window fail setup by name, and it closes the teardown-to-setup quitting race.

## Resolution

1. nit (`teardown.py:13`, `displays.py:230`): fixed, the space after the comma is back in both `kk.check(exited, f"...")` calls.
2. risk: not a finding; nothing to change in code. Criteria 1, 2 and 4 stay for the manual run on the owner's desk.
