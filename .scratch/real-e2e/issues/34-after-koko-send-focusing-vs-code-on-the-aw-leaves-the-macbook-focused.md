# 34: After `koko send`, focusing VS Code on the AW leaves the MacBook the focused display

**What to build:** Kind: to classify (harness bug, drift or koko bug). Found by live run 2, run 4 (Issue 09): `~/Library/Application Support/koko-spaces-e2e/runs/20261126-002531-351f537/report.md`, git 351f537 (Issue 33 merged). Day-01 step 5 failed with "focus did not move to the AW after focusing window 430400", and steps 6–24 were skipped. build-01 had only its planned CHECK.

Sequence (`logs/harness.ndjson` and `logs/day-01.events.ndjson`):
- 03:26:00.126Z: `code -n …/vscode-koko-e2e-dev`, taking 7742 ms. koko logged `#33 activated`, `#34 activated` and `#36 activated` at 00:26:07 local. VS Code opened on the MacBook and was the front app.
- 03:26:13.143Z: `koko send --json 3 --window 8`, exit 0. Events: `#38 sendWindow 8 to 3 queued 1 effects 2`, then `announce on Built-in Retina Display` (00:26:13.189).
- 03:26:13.219Z: `kh windows focus 430400 --cap-ms 2000`, exit 0, 395 ms. After it, koko logged only `#39 observed … effects 0`: no `activated`.
- `focusWindow` (`e2e/scenarios/fixtures.ts:584`) then polled `focusedDisplay` for the AW and gave up.

Questions to answer from the code and the spec, before changing anything:
1. After `koko send` of the window you type in, should koko make the target display the focused one? See `docs/spec/send-and-hotkeys.md`, "the window you type in keeps the hotkeys when it moves to the other display", and `docs/spec/displays.md`: "When the window you drag across has the keyboard … the display it moved to becomes the focused display". Does that also cover a CLI send?
2. How does koko update `focusedDisplay`: only on an app activation, or also on a focused-window change inside the front app? VS Code was already the front app, so raising another of its windows activates no app.
3. What does `kh windows focus` do (`AXRaise`, `AXMain`, activate)? Does it give koko an event when the app is already in front?

Then:
- If koko behaves as its spec says and the scenario expects something else: fix the scenario (drift). For example, focus a different app first, or poll the window's own display, or use the send's own focus rule. Test first with the fakes.
- If the harness fails to make the focus move (for example, `kh windows focus` should also set `AXMain` and `AXFocused`, or activate the app again): fix it, test first.
- If koko breaks its spec (for example, the spec says the keyboard follows a send of the focused window and koko does not): **do not change koko.** Write the finding in this Issue's Comments, with the spec line and the code path, set `**Status:** needs-triage`, and stop. The owner decides on koko bugs.

**Files:** e2e/scenarios/fixtures.ts, e2e/scenarios/day/day-01-morning-the-coding-desk.scenario.ts, e2e/src/scenarios-test/fixtures.test.ts, e2e/src/scenarios-test/fakes.ts, e2e/native/kh/Windows.swift, e2e/native/kh/SelfTest.swift, e2e/src/drivers/kh.ts, e2e/src/drivers/kh.test.ts

**Blocked by:** none

**Status:** ready-for-agent

## Comments
