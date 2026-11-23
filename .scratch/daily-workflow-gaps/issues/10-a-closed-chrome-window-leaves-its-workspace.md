# 10: A closed Chrome window leaves its workspace

**What to build:** Found in the hand check on the owner's Mac (2026-11-22, main at ea13107 and 3ded00b, arrangement A). A Google Chrome window closed by its close button (through Accessibility, as the smoke's teardown does, or by the check) stays a member of its workspace: `koko state` keeps listing it ("about:blank - Google Chrome - …", placement zone or free, shown) while `tell application "Google Chrome" to count windows` says 0. Its CoreGraphics id stays in the window list, off screen, at the closed window's frame (for example 377983 at (-242,-996,1920,996), 379360 at (0,87,1920,803)), so the next scan never sees it go. It happened after every Chrome window the check closed. A workspace holding only such a window is not empty for koko. With this Issue, a closed window leaves its workspace on the next scan as `docs/spec/windows-come-and-go.md` ("When you close a window") says, Chrome included.

**Blocked by:** none

**Status:** resolved

**Notes:**

- Reproduce first on the real Mac: open a Chrome window (`open -na "Google Chrome" --args --new-window about:blank`), close it with its close button, wait two scans, and record `koko state`, the CG window list entry (on screen or not, its frame) and Chrome's AppleScript window count. Then the same with ⌘W and with Chrome's last window, to see which paths leave the CG id behind.
- koko forgets a window when its id is gone from the CoreGraphics window list (`WorkspaceState+Observed.swift`, `WindowListReader.swift` reads `optionOnScreenOnly`), and `AccessibilityWatcher.swift` subscribes to `kAXUIElementDestroyedNotification`. Find which signal Chrome gives for a closed window that keeps its CG id (no AX element for it: `ax window <id> title` prints "not found"), and decide which one koko trusts.
- A parked window is off screen too, so "off screen" alone cannot mean "gone": the fix must tell a parked window from a closed one.
- Only Chrome showed it. Other Chromium and Electron apps (VS Code, Claude, KokoBrain) were not checked.

- [x] Test first: a core or Engine test with a window whose CG id stays listed but whose app no longer has it (the signal found above) fails before the fix and passes after it; the window leaves its workspace and its placements.
- [x] A parked window of the same app is not forgotten.
- [x] `docs/spec/windows-come-and-go.md` says how a closed window that keeps its CG id is noticed.
- [x] The typecheck check and the full suite pass.
- [x] Manual check after install (agent on the owner's Mac, recorded in Comments): a Chrome window closed with its close button, with ⌘W, and Chrome's last window, each leave `koko state` within two scans; a parked Chrome window in a hidden workspace stays.

## Comments
- 2026-11-22, owner: run it (triaged to ready-for-agent).
- 2026-11-22, agent (branch issue/10-a-closed-chrome-window-leaves-its-workspace): a window CoreGraphics still lists closes once its app sent the destroyed notification and no longer lists it; a parked window of the same app stays. Observations carry the destroyed window ids; `docs/spec/windows-come-and-go.md` explains it. Full suite: 856 tests in 72 suites passed. Reviews: round 1 CHANGES_REQUESTED, fixed; round 2 APPROVED. The manual Chrome check on the owner's Mac is still open.
- 2026-11-22, hand check by the agent on the owner's Mac (main at c0e28dc installed, Issues 09 and 10 in): Chrome running with no window of the owner's. A window closed by its close button (another Chrome window still open): gone from state.json after 0.5 s. A window closed with ⌘W: gone after 0.5 s. A window sent to hidden workspace 4 (parked): still tracked in workspace 4 after 8 s; closed by its close button: gone after 0.5 s. Chrome's last window closed: gone after 0.5 s, and no Chrome window is left tracked (Chrome's own count 0). Pass.
- 2026-11-23, full regression on the owner's Mac (main at 11c065d installed, arrangement A; smoke setup, desk_check, zones (4 of 5: one run saw the border a moment after focusing a free window), inset, parking, prompts, race (20 of 20) and displays passed; displays failed once in B on the owner's T3 Code window, free and 1712 pt wide on the AW, which comes back 1920 wide after a round trip through the 1470 pt MacBook): Pass. Chrome window closed by the close button, ⌘W, a parked one and the last one each leave state.json in 0.5 s; a parked one stays until closed.
