# 23: The smoke's Terminal setup leaves one window, its own

**What to build:** Since Issue 20, `scripts/smoke.sh setup` launches Terminal and then runs `do script ""`, so Terminal opens two windows: the default one a launch makes, and the one `do script` makes. Setup records only the second as its doc window. The first stays tracked by koko, untracked by the smoke, and takes the keyboard back: `kk.focus` on the recorded window then fails ("the Terminal window … has the keyboard"), and `prompts main` and `prompts other` send, minimize and restore the wrong window. `race` then finds the recorded window not shown ("Terminal: None"). Teardown leaves both windows and Terminal running ("no longer the smoke's"). Seen on 2026-11-22 in two full runs (setup listed Terminal 367801 at (0,57) and 367810 at (74,73)).

**Files:** scripts/smoke/

**Blocked by:** none

**Status:** resolved

**Notes:**

- When setup launches Terminal itself, use the window the launch opens (or close it and keep the `do script` one), so the smoke owns exactly one Terminal window. When Terminal was already running, open one new window and leave the owner's windows alone, as Issue 20 says.
- Check the same for the other apps that open a window on launch (iTerm, VS Code with `code -n`).
- Running these from a Herdr terminal needs the Automation permission for Herdr to control Terminal and iTerm (granted by the owner on 2026-11-22). When an AppleScript call times out or is refused, the check says so and fails instead of hanging.

- [x] After `setup` on a Mac where Terminal was not running, Terminal has exactly one window and it is the recorded doc window; `teardown` closes it and quits Terminal.
- [x] `scripts/smoke.sh prompts main`, `prompts other`, `race main` and `race other` pass their Terminal steps (the 0 ms Spotify run of `race` is a known corner case and is reported, not fixed here).
- [x] An AppleScript call to an app that does not answer within 10 s fails the check with a message instead of hanging.
- [x] Manual check (agent on the owner's Mac, arrangement A; recorded in Comments): the full suite runs and only known corner cases fail.
- [x] `python3 -m py_compile` passes on every changed script, and the typecheck check and the full suite pass.

## Comments

- 2026-11-22, branch `issue/23-smoke-setup-owns-one-terminal-window`: AppleScript calls (only `osascript`) fail their check after 10 s without an answer; a Terminal or iTerm the smoke launches keeps only its own window; setup fails when Terminal shows a window besides doc; teardown fails when an app it launched does not quit. Review fixes: launch with more than one new window records none again, closing none; 10 s limit only for AppleScript; the setup one-window check; `exited` instead of the builtin `quit`. Tests: full suite (`swift test`) at 5932d91, 651 tests in 63 suites passed; `swift build --build-tests`, `scripts/lint.sh`, `py_compile` pass. No test covers scripts/smoke/. Reviews: round 1 CHANGES_REQUESTED, round 2 APPROVED, round 3 APPROVED. Criteria 1, 2 and 4 still need the manual run on the owner's Mac.

- Hand check, 2026-11-22, by the agent on the owner's Mac (arrangement A, main at ca9fd10 installed, smoke at c0ab0eb with the owner's real apps): setup left exactly one Terminal window, its own, and teardown quit Terminal. prompts and race passed their Terminal steps after `ax` learned to find a minimized Terminal window (c0ab0eb: CoreGraphics' single-window query returns nothing for it). The full suite fails only at the known 0 ms race corner case.
