
- 2026-11-22, retest of (3) by the agent (same install, rule TextEdit → 4, workspace 4 preferring the AW, MacBook on ws1 and AW on ws2 with the keyboard on Herdr before every launch):
  - A file opened with TextEdit not running (`open -a TextEdit nota.txt`, as from Finder): the AW shows ws4 with the window, the MacBook keeps ws1. Pass 2 of 2.
  - `open -a TextEdit` (as a Dock click), then ⌘N: the AW shows ws4 with the window, the MacBook keeps ws1, TextEdit has the keyboard. Pass 3 of 3.
  - AppleScript `activate` + `make new document` with TextEdit not running: the MacBook switches to ws4 and the window stays there; the AW keeps ws2. Fail 3 of 3.
  - So the gap is narrower than the first run said: the two everyday paths work, and only a launch driven by `activate` + `make new document` skips the preferred display. The rule and preferred display were cleared after the retest.
