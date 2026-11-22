# 23: The smoke's Terminal setup leaves one window, its own

**What to build:** Since Issue 20, `scripts/smoke.sh setup` launches Terminal and then runs `do script ""`, so Terminal opens two windows: the default one a launch makes, and the one `do script` makes. Setup records only the second as its doc window. The first stays tracked by koko, untracked by the smoke, and takes the keyboard back: `kk.focus` on the recorded window then fails ("the Terminal window … has the keyboard"), and `prompts main` and `prompts other` send, minimize and restore the wrong window. `race` then finds the recorded window not shown ("Terminal: None"). Teardown leaves both windows and Terminal running ("no longer the smoke's"). Seen on 2026-11-22 in two full runs (setup listed Terminal 367801 at (0,57) and 367810 at (74,73)).

**Files:** scripts/smoke/

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- When setup launches Terminal itself, use the window the launch opens (or close it and keep the `do script` one), so the smoke owns exactly one Terminal window. When Terminal was already running, open one new window and leave the owner's windows alone, as Issue 20 says.
- Check the same for the other apps that open a window on launch (iTerm, VS Code with `code -n`).
- Running these from a Herdr terminal needs the Automation permission for Herdr to control Terminal and iTerm (granted by the owner on 2026-11-22). When an AppleScript call times out or is refused, the check says so and fails instead of hanging.

- [ ] After `setup` on a Mac where Terminal was not running, Terminal has exactly one window and it is the recorded doc window; `teardown` closes it and quits Terminal.
- [ ] `scripts/smoke.sh prompts main`, `prompts other`, `race main` and `race other` pass their Terminal steps (the 0 ms Spotify run of `race` is a known corner case and is reported, not fixed here).
- [ ] An AppleScript call to an app that does not answer within 10 s fails the check with a message instead of hanging.
- [ ] Manual check (agent on the owner's Mac, arrangement A; recorded in Comments): the full suite runs and only known corner cases fail.
- [ ] `python3 -m py_compile` passes on every changed script, and the typecheck check and the full suite pass.

## Comments
